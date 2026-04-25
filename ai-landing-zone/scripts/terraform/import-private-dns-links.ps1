# Detects Private DNS links that already exist in Azure and imports them
# into the current Terraform state so repeated deployments remain idempotent.
# Also verifies Private DNS zone uniqueness across subscription to prevent conflicts.

param(
    [Parameter(Mandatory = $true)]
    [string]$PlanPath,

    [Parameter(Mandatory = $true)]
    [string]$TerraformDirectory,

    [string]$SubscriptionId = $env:ARM_SUBSCRIPTION_ID,

    [string]$ResultPath,

    [switch]$DryRun,

    [string]$GitHubOutputPath
)

set-strictmode -version latest
$ErrorActionPreference = 'Stop'

function Write-Notice {
    param([string]$Message)
    Write-Host "::notice::$Message"
}

function Get-ExistingPrivateDnsZones {
    param([string]$SubscriptionId)
    
    Write-Host "🔍 Querying existing Private DNS zones across subscription..."
    $apiVersion = '2020-06-01'
    $uri = "https://management.azure.com/subscriptions/$SubscriptionId/providers/Microsoft.Network/privateDnsZones?api-version=$apiVersion"
    
    $zonesOutput = & az rest --method get --url $uri 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Failed to query existing Private DNS zones: $zonesOutput"
        return @{}
    }
    
    $zonesJson = $zonesOutput | ConvertFrom-Json
    $zoneMap = @{}
    
    foreach ($zone in $zonesJson.value) {
        $zoneName = $zone.name
        $zoneRg = $zone.id -replace '.*/resourceGroups/([^/]+)/.*', '$1'
        $zoneId = $zone.id
        
        if ($zoneMap.ContainsKey($zoneName)) {
            # Multiple zones with same name exist in subscription (rare but possible)
            $zoneMap[$zoneName] = @($zoneMap[$zoneName]) + @{ResourceGroup = $zoneRg; Id = $zoneId }
        }
        else {
            $zoneMap[$zoneName] = @{ResourceGroup = $zoneRg; Id = $zoneId }
        }
    }
    
    Write-Host "✅ Found $($zonesJson.value.Count) Private DNS zone(s) in subscription"
    return $zoneMap
}

if (-not (Test-Path -Path $PlanPath)) {
    Write-Warning "Terraform plan JSON '$PlanPath' was not found. Skipping Private DNS import helper."
    if ($ResultPath) {
        @{ importsPerformed = 0; importedResources = @(); totalCandidates = 0 } | ConvertTo-Json -Depth 5 | Set-Content -Path $ResultPath -Encoding utf8
    }
    if ($GitHubOutputPath) {
        "imports_performed=false" | Out-File -FilePath $GitHubOutputPath -Encoding utf8 -Append
    }
    return
}

if (-not (Test-Path -Path $TerraformDirectory)) {
    throw "Terraform directory '$TerraformDirectory' does not exist."
}

if ([string]::IsNullOrWhiteSpace($SubscriptionId)) {
    throw "SubscriptionId parameter (or ARM_SUBSCRIPTION_ID env var) must be provided."
}

$json = Get-Content -Path $PlanPath -Raw | ConvertFrom-Json
$resourceChanges = @($json.resource_changes | Where-Object {
        $_.type -eq 'azurerm_private_dns_zone_virtual_network_link' -and ($_.change.actions -contains 'create')
    })

if ($resourceChanges.Count -eq 0) {
    Write-Notice 'No Private DNS virtual network links scheduled for creation. Import helper skipped.'
    if ($ResultPath) {
        @{ importsPerformed = 0; importedResources = @(); totalCandidates = 0 } | ConvertTo-Json -Depth 5 | Set-Content -Path $ResultPath -Encoding utf8
    }
    if ($GitHubOutputPath) {
        "imports_performed=false" | Out-File -FilePath $GitHubOutputPath -Encoding utf8 -Append
    }
    return
}

Write-Host "🔍 Evaluating $($resourceChanges.Count) planned Private DNS virtual network links for pre-existing resources..."

# Query all existing Private DNS zones in subscription to detect cross-RG conflicts
$existingZones = Get-ExistingPrivateDnsZones -SubscriptionId $SubscriptionId

$stateList = @()
try {
    $stateList = (& terraform -chdir=$TerraformDirectory state list 2>$null)
}
catch {
    Write-Warning "Unable to read Terraform state list. Continuing without state pre-checks. $_"
}
$stateLookup = @{}
foreach ($entry in $stateList) {
    if ($null -ne $entry -and $entry -ne '') {
        $stateLookup[$entry] = $true
    }
}

$apiVersion = '2020-06-01'
$imports = @()
$candidates = @()
$skipped = @()

foreach ($change in $resourceChanges) {
    $address = $change.address
    $after = $change.change.after
    $resourceGroup = $after.resource_group_name
    $zoneName = $after.private_dns_zone_name
    $linkName = $after.name

    if ($stateLookup.ContainsKey($address)) {
        $skipped += [pscustomobject]@{ address = $address; reason = 'already-in-state' }
        continue
    }

    if ([string]::IsNullOrWhiteSpace($resourceGroup) -or [string]::IsNullOrWhiteSpace($zoneName) -or [string]::IsNullOrWhiteSpace($linkName)) {
        Write-Warning "Plan entry $address is missing name/resource group/zone metadata. Skipping import attempt."
        $skipped += [pscustomobject]@{ address = $address; reason = 'missing-metadata' }
        continue
    }

    # Check if zone exists in a different resource group (cross-RG conflict detection and auto-remediation)
    $targetResourceId = "/subscriptions/$SubscriptionId/resourceGroups/$resourceGroup/providers/Microsoft.Network/privateDnsZones/$zoneName/virtualNetworkLinks/$linkName"
    $actualResourceId = $targetResourceId  # Will be updated if we use existing zone from different RG
    
    if ($existingZones.ContainsKey($zoneName)) {
        $existingZoneInfo = $existingZones[$zoneName]
        $existingRg = $existingZoneInfo.ResourceGroup
        
        if ($existingRg -ne $resourceGroup) {
            Write-Host ""
            Write-Host "🔄 AUTO-REMEDIATION: Private DNS zone '$zoneName' already exists in resource group '$existingRg'" -ForegroundColor Cyan
            Write-Host "   Planned RG : $resourceGroup" -ForegroundColor Cyan
            Write-Host "   Existing RG: $existingRg" -ForegroundColor Cyan
            Write-Host ""
            Write-Host "   Action: Re-targeting link to use existing zone (prevents duplicate zone creation)" -ForegroundColor Green
            Write-Host "   Rationale: Private DNS zones are subscription-scoped for name resolution." -ForegroundColor Cyan
            Write-Host "             Creating duplicate zones causes DNS conflicts and management complexity." -ForegroundColor Cyan
            Write-Host ""
            
            # Update resource ID to point to the existing zone in the different RG
            $actualResourceId = "/subscriptions/$SubscriptionId/resourceGroups/$existingRg/providers/Microsoft.Network/privateDnsZones/$zoneName/virtualNetworkLinks/$linkName"
        }
    }

    $candidates += [pscustomobject]@{ address = $address; resourceId = $actualResourceId }

    # Query the link using the actual (potentially remapped) resource ID
    $uri = "https://management.azure.com${actualResourceId}?api-version=$apiVersion"
    $azOutput = & az rest --method get --url $uri 2>&1
    if ($LASTEXITCODE -ne 0) {
        if ($azOutput -match 'NotFound' -or $azOutput -match 'ResourceNotFound') {
            Write-Notice "Link '$linkName' not found in zone '$zoneName'. Terraform will create it."
            continue
        }
        else {
            throw "Failed to query existing Private DNS link '$linkName' in zone '$zoneName': $azOutput"
        }
    }

    Write-Host "📎 Existing link detected for zone '$zoneName' (link: $linkName). Importing into Terraform state..."

    if (-not $DryRun) {
        $importOutput = & terraform -chdir=$TerraformDirectory import $address $actualResourceId 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "Terraform import failed for $address ($actualResourceId): $importOutput"
        }
        $imports += [pscustomobject]@{ address = $address; resourceId = $actualResourceId }
    }
    else {
        $imports += [pscustomobject]@{ address = $address; resourceId = $resourceId; simulated = $true }
    }
}

$result = [pscustomobject]@{
    importsPerformed  = $imports.Count
    importedResources = $imports
    totalCandidates   = $resourceChanges.Count
    skippedResources  = $skipped
}

$jsonResult = $result | ConvertTo-Json -Depth 5
Write-Host $jsonResult

if ($ResultPath) {
    $jsonResult | Set-Content -Path $ResultPath -Encoding utf8
}

if ($GitHubOutputPath) {
    $flag = if ($imports.Count -gt 0) { 'true' } else { 'false' }
    "imports_performed=$flag" | Out-File -FilePath $GitHubOutputPath -Encoding utf8 -Append
}
