param(
    [string]$ResourceGroupName,
    [string]$VarFilePath = "dev-full.tfvars"
)

Write-Host "Fixing diagnostic setting conflicts..." -ForegroundColor Cyan
Write-Host ""

function Get-ResourceGroupFromTfvars {
    param([string]$Path)

    if (-not (Test-Path -Path $Path)) {
        return $null
    }

    $content = Get-Content -Path $Path -Raw
    $match = [regex]::Match($content, 'resource_group_name\s*=\s*"(?<rg>[^"]+)"')
    if ($match.Success) {
        return $match.Groups['rg'].Value
    }
    return $null
}

# Determine Resource Group from parameter or tfvars fallback
if (-not $ResourceGroupName -or $ResourceGroupName.Trim().Length -eq 0) {
    $ResourceGroupName = Get-ResourceGroupFromTfvars -Path $VarFilePath
    if (-not $ResourceGroupName) {
        Write-Host "Error: Unable to determine resource group. Provide -ResourceGroupName or update $VarFilePath." -ForegroundColor Red
        exit 1
    }
    Write-Host "Resource group resolved from $VarFilePath: $ResourceGroupName" -ForegroundColor Yellow
}
else {
    Write-Host "Using resource group parameter: $ResourceGroupName" -ForegroundColor Yellow
}

$subscription = az account show --query id -o tsv 2>$null
if (-not $subscription) {
    Write-Host "Error: Unable to get current subscription. Please run 'az login'." -ForegroundColor Red
    exit 1
}
Write-Host "Current Subscription: $subscription" -ForegroundColor Green

$apiVersion = "2021-05-01-preview"
$rgLower = $ResourceGroupName.ToLowerInvariant()

Write-Host "Querying existing diagnostic settings..." -ForegroundColor Yellow
$responseJson = az rest --method get \
--url "https://management.azure.com/subscriptions/$subscription/providers/Microsoft.Insights/diagnosticSettings?api-version=$apiVersion" \
--output json 2>$null

if (-not $responseJson -or $responseJson -eq "null") {
    Write-Host "No diagnostic settings returned." -ForegroundColor Green
    exit 0
}

$response = $responseJson | ConvertFrom-Json
$targets = @()

foreach ($item in $response.value) {
    $scope = $item.properties.scope
    if (-not $scope) {
        $scope = $item.properties.resourceUri
    }

    if (-not $scope) {
        continue
    }

    $scopeLower = $scope.ToLowerInvariant()
    if ($scopeLower.Contains("/resourcegroups/$rgLower/")) {
        if ($item.name -like "sendToLogAnalytics-*" -or $item.name -like "sendToAppInsights-*") {
            $targets += $item
        }
    }
}

if (-not $targets -or $targets.Count -eq 0) {
    Write-Host "No conflicting diagnostic settings found in Azure." -ForegroundColor Green
}
else {
    Write-Host "Found $($targets.Count) diagnostic setting(s) to delete:" -ForegroundColor Yellow
    $targets | ForEach-Object { Write-Host "  - $($_.name)" }

    foreach ($target in $targets) {
        $id = $target.id
        Write-Host "Deleting $id" -ForegroundColor Yellow
        az rest --method delete --url "https://management.azure.com$id?api-version=$apiVersion" 1>$null
    }

    Write-Host "Waiting 30s for Azure to finalize deletions..." -ForegroundColor Yellow
    Start-Sleep -Seconds 30
}

# Remove Terraform state entries for diagnostic settings to ensure clean recreation
$stateList = terraform state list 2>$null
if ($LASTEXITCODE -eq 0 -and $stateList) {
    $stateMatches = $stateList | Where-Object { $_ -like "azurerm_monitor_diagnostic_setting.*" }
    foreach ($stateEntry in $stateMatches) {
        Write-Host "Removing $stateEntry from Terraform state" -ForegroundColor Yellow
        terraform state rm "$stateEntry" 1>$null
    }
}

Write-Host "Diagnostic setting cleanup complete. Re-run 'terraform plan' to recreate them." -ForegroundColor Green
