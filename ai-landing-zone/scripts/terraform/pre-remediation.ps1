param(
    [Parameter(Mandatory = $true)]
    [string]$PlanPath,

    [Parameter(Mandatory = $true)]
    [string]$PlanOutputPath,

    [Parameter(Mandatory = $true)]
    [string]$TerraformDirectory,

    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [string]$PrimaryLocation,

    [string]$VarFile,

    [string]$LocationOverride,

    [string]$FabricCapacityLocation,

    [string]$PowerPlatformLocation,

    [string]$JumpVmDefinition,

    [string]$AiFoundryWaitSeconds,

    [string]$AiSearchWaitSeconds,

    [string]$ReplaceResources
)

set-strictmode -version latest
$ErrorActionPreference = 'Stop'

function Write-Section {
    param([string]$Message)
    Write-Host "`n===== $Message =====" -ForegroundColor Cyan
}

function Write-SubStep {
    param([string]$Message)
    Write-Host "➡️  $Message"
}

if (-not (Test-Path -Path $PlanPath)) {
    Write-Host "ℹ️ Terraform plan JSON '$PlanPath' not found. Skipping pre-remediation logic."
    return
}

if (-not (Test-Path -Path $TerraformDirectory)) {
    throw "Terraform directory '$TerraformDirectory' not found."
}

if ([string]::IsNullOrWhiteSpace($SubscriptionId)) {
    throw "SubscriptionId parameter (or ARM_SUBSCRIPTION_ID env var) must be provided."
}

$json = Get-Content -Path $PlanPath -Raw | ConvertFrom-Json -Depth 100
$resourceChanges = @($json.resource_changes)

function Get-TerraformVarArgs {
    param(
        [switch]$IncludeInput,
        [switch]$IncludeLock,
        [switch]$IncludeOut,
        [switch]$IncludeReplace
    )

    $args = @()
    if ($IncludeInput) {
        $args += '-input=false'
    }
    if ($IncludeLock) {
        $args += '-lock=false'
    }
    if (-not [string]::IsNullOrWhiteSpace($VarFile)) {
        $args += "-var-file=$VarFile"
    }

    if (-not [string]::IsNullOrWhiteSpace($LocationOverride)) {
        $args += '-var'
        $args += "location=$LocationOverride"
    }
    if (-not [string]::IsNullOrWhiteSpace($ResourceGroupName)) {
        $args += '-var'
        $args += "resource_group_name=$ResourceGroupName"
    }
    if (-not [string]::IsNullOrWhiteSpace($FabricCapacityLocation)) {
        $args += '-var'
        $args += "fabric_capacity_location=$FabricCapacityLocation"
    }

    if (-not [string]::IsNullOrWhiteSpace($PowerPlatformLocation) -and $PowerPlatformLocation -ne '(use default)') {
        $args += '-var'
        $args += "power_platform_location=$PowerPlatformLocation"
    }

    if (-not [string]::IsNullOrWhiteSpace($JumpVmDefinition)) {
        $args += '-var'
        $args += "jumpvm_definition=$JumpVmDefinition"
    }
    if (-not [string]::IsNullOrWhiteSpace($AiFoundryWaitSeconds)) {
        $args += '-var'
        $args += "ai_foundry_identity_wait_seconds=$AiFoundryWaitSeconds"
    }
    if (-not [string]::IsNullOrWhiteSpace($AiSearchWaitSeconds)) {
        $args += '-var'
        $args += "ai_search_identity_wait_seconds=$AiSearchWaitSeconds"
    }

    if ($IncludeReplace -and -not [string]::IsNullOrWhiteSpace($ReplaceResources)) {
        $replaceItems = $ReplaceResources -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
        foreach ($item in $replaceItems) {
            $args += '-replace'
            $args += $item
        }
    }

    if ($IncludeOut) {
        $args += "-out=$PlanOutputPath"
    }

    return , $args
}

function Invoke-Terraform {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Command,

        [string[]]$Arguments = @(),

        [switch]$AllowFailure
    )

    $fullArgs = @("-chdir=$TerraformDirectory", $Command) + $Arguments
    Write-SubStep "terraform $Command $($Arguments -join ' ')"
    & terraform @fullArgs
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0 -and -not $AllowFailure) {
        throw "Terraform $Command failed with exit code $exitCode"
    }
    return $exitCode
}

function Test-AzureResource {
    param([string]$ResourceId)
    $null = & az resource show --ids $ResourceId 2>$null
    return ($LASTEXITCODE -eq 0)
}

$needsPlanRegeneration = $false
$remediations = @()

# Detect VMSS deletions or replacements and cancel any rolling upgrades
$vmssChanges = @($resourceChanges | Where-Object {
        ($_.type -eq 'azurerm_orchestrated_virtual_machine_scale_set' -or $_.type -eq 'azurerm_linux_virtual_machine_scale_set' -or $_.type -eq 'azurerm_windows_virtual_machine_scale_set') -and
        ($_.change.actions -contains 'delete' -or ($_.change.actions -contains 'create' -and $_.change.actions -contains 'delete'))
    })

if ($vmssChanges.Count -gt 0) {
    Write-Section 'VMSS Rolling Upgrade Cancellation'
    foreach ($vmssChange in $vmssChanges) {
        $vmssName = $vmssChange.change.before.name
        if ([string]::IsNullOrWhiteSpace($vmssName)) {
            $vmssName = $vmssChange.change.after.name
        }

        if (-not [string]::IsNullOrWhiteSpace($vmssName)) {
            Write-SubStep "Checking VMSS '$vmssName' for active rolling upgrades..."
            $vmssResourceId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.Compute/virtualMachineScaleSets/$vmssName"
            
            # Check if VMSS exists and has rolling upgrade
            $vmssExists = Test-AzureResource -ResourceId $vmssResourceId
            if ($vmssExists) {
                Write-SubStep "VMSS '$vmssName' exists. Attempting to cancel any rolling upgrades..."
                # Cancel rolling upgrade using Azure REST API
                $cancelUri = "https://management.azure.com$vmssResourceId/rollingUpgrades/cancel?api-version=2023-09-01"
                & az rest --method post --url $cancelUri 2>$null
                if ($LASTEXITCODE -eq 0) {
                    Write-SubStep "✅ Rolling upgrade cancel request sent for '$vmssName'"
                    Write-SubStep "⏳ Waiting 30 seconds for rolling upgrade cancellation to complete..."
                    Start-Sleep -Seconds 30
                }
                else {
                    Write-SubStep "ℹ️  No active rolling upgrade found for '$vmssName' (or already cancelled)"
                }
            }
        }
    }
    $remediations += 'VMSS rolling upgrade cancellation'
}

# Detect firewall deletions OR replacements (create+delete actions indicate replace)
$firewallChanges = @($resourceChanges | Where-Object { 
        $_.type -eq 'azurerm_firewall' -and 
        ($_.change.actions -contains 'delete' -or 
        ($_.change.actions -contains 'create' -and $_.change.actions -contains 'delete'))
    })

if ($firewallChanges.Count -gt 0) {
    Write-Section 'Azure Firewall public IP detachment'
    $firewallName = $firewallChanges[0].change.before.name
    if ([string]::IsNullOrWhiteSpace($firewallName)) {
        $firewallName = $firewallChanges[0].change.after.name
    }

    $actionType = if ($firewallChanges[0].change.actions -contains 'delete' -and $firewallChanges[0].change.actions -contains 'create') { 'replaced' } else { 'deleted' }
    if (-not [string]::IsNullOrWhiteSpace($firewallName)) {
        Write-SubStep "Plan indicates firewall '$firewallName' will be $actionType."
    }
    else {
        Write-SubStep "Plan indicates firewall $actionType but name was not present."
    }

    # First, destroy the firewall to deallocate Public IP
    $destroyArgs = @('-target=module.firewall[0]', '-auto-approve') + (Get-TerraformVarArgs -IncludeInput)
    Invoke-Terraform -Command 'destroy' -Arguments $destroyArgs
    Write-SubStep 'Firewall targeted destroy completed.'

    # Wait for Azure to fully deallocate the Public IP from the firewall
    Write-SubStep 'Waiting 60 seconds for Azure to deallocate Public IP from firewall...'
    Start-Sleep -Seconds 60

    # Verify Public IP is no longer allocated to firewall
    if (-not [string]::IsNullOrWhiteSpace($firewallName)) {
        $firewallResourceId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.Network/azureFirewalls/$firewallName"
        $firewallExists = Test-AzureResource -ResourceId $firewallResourceId
        if ($firewallExists) {
            Write-SubStep "⚠️  Warning: Firewall '$firewallName' still exists after destroy. Public IP may still be allocated."
        }
        else {
            Write-SubStep "✅ Firewall '$firewallName' successfully destroyed. Public IP is now detached."
        }
        
        # Additional verification: Check Public IP status to ensure it's fully detached
        Write-SubStep "Verifying Public IP detachment status..."
        $publicIpName = "$firewallName-pip"
        $publicIpJson = & az network public-ip show `
            --name $publicIpName `
            --resource-group $ResourceGroupName `
            2>&1
        
        if ($LASTEXITCODE -eq 0) {
            try {
                $publicIp = $publicIpJson | ConvertFrom-Json -ErrorAction SilentlyContinue
                if ($publicIp.ipConfiguration) {
                    Write-SubStep "⚠️  Warning: Public IP '$publicIpName' still has ipConfiguration attached."
                    Write-SubStep "    Attempting to force detachment via firewall update..."
                    
                    # Attempt to update any remaining firewall reference to release the Public IP
                    $updateResult = & az network firewall update `
                        --name $firewallName `
                        --resource-group $ResourceGroupName `
                        --public-ip-addresses "" `
                        2>&1
                    
                    if ($LASTEXITCODE -eq 0) {
                        Write-SubStep "✅ Firewall update succeeded. Waiting 30 seconds for Public IP release..."
                        Start-Sleep -Seconds 30
                    }
                    else {
                        Write-SubStep "ℹ️  Firewall update returned non-zero exit (expected if already destroyed): $updateResult"
                    }
                }
                else {
                    Write-SubStep "✅ Public IP '$publicIpName' has no ipConfiguration attached. Safe for deletion."
                }
            }
            catch {
                Write-SubStep "⚠️  Could not parse Public IP JSON: $_"
            }
        }
        else {
            Write-SubStep "ℹ️  Public IP '$publicIpName' not found or already deleted: $publicIpJson"
        }
    }

    $needsPlanRegeneration = $true
    $remediations += 'firewall'
}

$vmssAddress = 'module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set'
$vmssChange = $resourceChanges | Where-Object { $_.address -eq $vmssAddress } | Select-Object -First 1

if ($null -ne $vmssChange -and ($vmssChange.change.actions -contains 'create')) {
    $vmssName = $vmssChange.change.after.name
    if ([string]::IsNullOrWhiteSpace($vmssName)) {
        $vmssName = $vmssChange.change.before.name
    }

    if (-not [string]::IsNullOrWhiteSpace($vmssName)) {
        $vmssId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.Compute/virtualMachineScaleSets/$vmssName"
        Write-Section "JumpBox VMSS import validation ($vmssName)"

        if (Test-AzureResource -ResourceId $vmssId) {
            Write-SubStep "Existing VMSS detected at $vmssId. Importing into state before apply."
            
            # Check if AADLoginForWindows extension exists at VMSS level
            Write-SubStep "Checking AADLoginForWindows extension configuration..."
            $extensionJson = & az vmss extension show `
                --resource-group $ResourceGroupName `
                --vmss-name $vmssName `
                --name AADLoginForWindows `
                2>&1
            
            $vmssExtensionExists = $LASTEXITCODE -eq 0
            
            if ($vmssExtensionExists) {
                Write-SubStep "⚠️  AADLoginForWindows extension detected at VMSS level."
                Write-SubStep "Removing VMSS-level extension to allow Terraform to manage it..."
                
                & az vmss extension delete `
                    --name AADLoginForWindows `
                    --vmss-name $vmssName `
                    --resource-group $ResourceGroupName `
                    --no-wait `
                    2>&1 | Out-Null
                
                if ($LASTEXITCODE -eq 0) {
                    Write-SubStep "✅ VMSS-level extension removal initiated."
                }
                else {
                    Write-SubStep "ℹ️  VMSS-level extension removal returned non-zero exit (may already be removed)."
                }
            }
            else {
                Write-SubStep "AADLoginForWindows extension not present at VMSS level."
            }
            
            # Clean up VM-level extensions (orphaned from previous deployments or manual interventions)
            Write-SubStep "Checking for orphaned VM-level AADLoginForWindows extensions..."
            $instancesJson = & az vmss list-instances `
                --name $vmssName `
                --resource-group $ResourceGroupName `
                --query "[].instanceId" `
                -o tsv `
                2>&1
            
            if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($instancesJson)) {
                $instanceIds = $instancesJson -split "`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
                Write-SubStep "Found $($instanceIds.Count) VM instance(s) in VMSS. Cleaning VM-level extensions..."
                
                foreach ($instanceId in $instanceIds) {
                    $instanceId = $instanceId.Trim()
                    Write-SubStep "  Removing AADLoginForWindows from instance $instanceId..."
                    
                    & az vmss extension delete `
                        --name AADLoginForWindows `
                        --vmss-name $vmssName `
                        --resource-group $ResourceGroupName `
                        --instance-id $instanceId `
                        --no-wait `
                        2>&1 | Out-Null
                    
                    if ($LASTEXITCODE -eq 0) {
                        Write-SubStep "  ✅ VM instance $instanceId extension removal initiated."
                    }
                    else {
                        Write-SubStep "  ℹ️  VM instance $instanceId extension not found or already removed."
                    }
                }
                
                # Wait for all extension removals to propagate
                Write-SubStep "Waiting 60 seconds for VM-level extension removal to propagate across all instances..."
                Start-Sleep -Seconds 60
                Write-SubStep "✅ VM-level extension cleanup completed."
            }
            else {
                Write-SubStep "No VM instances found or VMSS does not exist yet."
            }
            
            # Clean existing state entry if present to force fresh import
            Write-SubStep "Cleaning existing VMSS state entry if present..."
            $stateRmResult = & terraform -chdir="$TerraformDirectory" state rm `
                $vmssAddress `
                2>&1
            
            if ($LASTEXITCODE -ne 0) {
                Write-SubStep "State cleanup skipped (resource not in state): $stateRmResult"
            }
            else {
                Write-SubStep "Existing state entry removed successfully."
            }
            
            # Now perform fresh import
            $importArgs = (Get-TerraformVarArgs -IncludeInput)
            $importArgs += $vmssAddress
            $importArgs += $vmssId
            Invoke-Terraform -Command 'import' -Arguments $importArgs
            Write-SubStep 'VMSS successfully imported into Terraform state with clean configuration.'
            $needsPlanRegeneration = $true
            $remediations += 'jumpvm_vmss'
        }
        else {
            Write-SubStep 'No existing VMSS detected in Azure. Skipping import.'
        }
    }
    else {
        Write-SubStep 'VMSS change detected but name unavailable; skipping import.'
    }
}

function Invoke-PlanRegeneration {
    Write-Section 'Regenerating Terraform plan after remediation'
    $planLoop = 0

    while ($true) {
        $planLoop++
        Write-SubStep "Plan iteration $planLoop"
        $planArgs = (Get-TerraformVarArgs -IncludeInput -IncludeLock -IncludeOut -IncludeReplace)
        Invoke-Terraform -Command 'plan' -Arguments $planArgs

        $showOutput = & terraform "-chdir=$TerraformDirectory" show -json $PlanOutputPath
        if ($LASTEXITCODE -ne 0) {
            throw 'Failed to render plan JSON after regeneration.'
        }
        $showOutput | Set-Content -Path $PlanPath -Encoding utf8

        $importResultPath = Join-Path -Path $TerraformDirectory -ChildPath 'private-dns-import-result.json'
        if (Test-Path -Path $importResultPath) {
            Remove-Item -Path $importResultPath -Force
        }

        $dnsScript = Join-Path -Path $PSScriptRoot -ChildPath 'import-private-dns-links.ps1'
        $dnsLog = Join-Path -Path $TerraformDirectory -ChildPath 'private-dns-import.log'

        & pwsh -NoLogo -NoProfile -File $dnsScript -PlanPath $PlanPath -TerraformDirectory $TerraformDirectory -SubscriptionId $SubscriptionId -ResultPath $importResultPath | Tee-Object -FilePath $dnsLog
        if ($LASTEXITCODE -ne 0) {
            throw 'Private DNS import helper failed during plan regeneration.'
        }

        if (Test-Path -Path $importResultPath) {
            $importResult = Get-Content -Path $importResultPath -Raw | ConvertFrom-Json -Depth 5
            if ($importResult.importsPerformed -gt 0) {
                Write-SubStep "Imported $($importResult.importsPerformed) Private DNS link(s). Re-running plan to capture new state."
                continue
            }
        }

        break
    }

    Write-SubStep 'Plan regeneration complete. tfplan.binary and tfplan.json refreshed.'
}

if ($needsPlanRegeneration) {
    Invoke-PlanRegeneration

    if ($env:GITHUB_ENV) {
        "PRE_REMEDIATION_ACTIONS=$([string]::Join(',', $remediations))" | Out-File -FilePath $env:GITHUB_ENV -Encoding utf8 -Append
        # Signal workflow to NOT use saved plan file after state modifications
        # terraform apply tfplan.binary embeds state snapshot - stale after import
        "SKIP_SAVED_PLAN=true" | Out-File -FilePath $env:GITHUB_ENV -Encoding utf8 -Append
    }
}
else {
    Write-Host '✅ No firewall or VMSS remediation required before apply.'
}
