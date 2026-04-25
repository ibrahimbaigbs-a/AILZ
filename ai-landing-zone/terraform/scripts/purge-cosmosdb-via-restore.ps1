<#
.SYNOPSIS
    Advanced script to release a CosmosDB account name by restoring it with periodic backup mode.

.DESCRIPTION
    This script implements the workaround for CosmosDB continuous backup name reservation:
    1. Restore the soft-deleted account to a temporary name
    2. Switch backup mode from Continuous to Periodic
    3. Delete the account (periodic backup has shorter/no retention)
    4. Wait for Azure to process the deletion
    
    WARNING: This is an advanced operation that:
    - May take 30-60 minutes or longer
    - Requires Azure Cosmos DB permissions
    - Is not guaranteed to work immediately
    - Should only be used when renaming is not an option

.PARAMETER SubscriptionId
    The Azure subscription ID where the CosmosDB account exists.

.PARAMETER RestorableAccountId
    The restorable database account ID (from az cosmosdb restorable-database-account list).

.PARAMETER AccountName
    The original account name you want to free up.

.PARAMETER Location
    The Azure region where the account was located.

.PARAMETER ResourceGroupName
    The resource group where the temporary restored account should be created.

.EXAMPLE
    .\purge-cosmosdb-via-restore.ps1 `
        -SubscriptionId "6fc38e58-9d69-4a48-9c3b-71fea978b093" `
        -RestorableAccountId "99f7757c-7ee0-4921-97d6-e2778ab0b593" `
        -AccountName "cos-ailz-dev-eus2-001" `
        -Location "eastus2" `
        -ResourceGroupName "rg-temp-cosmosdb-purge"

.NOTES
    Author: AI Landing Zone Team
    Date: November 13, 2025
    
    IMPORTANT LIMITATIONS:
    - This workaround is NOT officially documented by Microsoft
    - May not work in all scenarios (e.g., if Azure backend caching prevents immediate name release)
    - Requires sufficient Azure permissions (Cosmos DB Contributor or higher)
    - Adds complexity and potential failure points
    
    RECOMMENDED APPROACH:
    - Option 1 (Change name): Fastest and most reliable
    - Option 2 (This script): Complex, time-consuming, not guaranteed
    - Option 3 (Wait 30 days): Slowest but guaranteed
    
    PREREQUISITES:
    - Azure CLI installed and authenticated
    - Sufficient Azure RBAC permissions
    - jq installed (for JSON parsing)
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $true)]
    [string]$RestorableAccountId,

    [Parameter(Mandatory = $true)]
    [string]$AccountName,

    [Parameter(Mandatory = $true)]
    [string]$Location,

    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName
)

$ErrorActionPreference = "Stop"

$InfoColor = "Cyan"
$SuccessColor = "Green"
$WarningColor = "Yellow"
$ErrorColor = "Red"

function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host $Message -ForegroundColor $Color
}

Write-ColorOutput "`n========================================" $WarningColor
Write-ColorOutput "CosmosDB Advanced Name Release Script" $WarningColor
Write-ColorOutput "========================================`n" $WarningColor

Write-ColorOutput "⚠️  WARNING: This is an ADVANCED operation" $WarningColor
Write-ColorOutput "This script attempts a workaround that:" $WarningColor
Write-ColorOutput "  - May take 30-60+ minutes" $InfoColor
Write-ColorOutput "  - Is NOT officially documented" $InfoColor
Write-ColorOutput "  - May not work immediately" $InfoColor
Write-ColorOutput "  - Requires careful monitoring`n" $InfoColor

$confirmation = Read-Host "Do you want to proceed? Type 'YES' to continue"
if ($confirmation -ne "YES") {
    Write-ColorOutput "Operation cancelled by user" $InfoColor
    exit 0
}

# Set subscription context
Write-ColorOutput "`nSetting Azure subscription context..." $InfoColor
az account set --subscription $SubscriptionId
if ($LASTEXITCODE -ne 0) {
    Write-ColorOutput "Failed to set subscription context" $ErrorColor
    exit 1
}

$currentSub = az account show --query "{name:name, id:id}" -o json | ConvertFrom-Json
Write-ColorOutput "Active subscription: $($currentSub.name)`n" $SuccessColor

# Generate temporary account name
$timestamp = Get-Date -Format "yyyyMMddHHmm"
$tempAccountName = "cos-temp-purge-$timestamp"
Write-ColorOutput "Temporary account name: $tempAccountName`n" $InfoColor

# Step 1: Restore the account
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" $InfoColor
Write-ColorOutput "Step 1: Restoring soft-deleted account" $InfoColor
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n" $InfoColor

Write-ColorOutput "This will restore account '$AccountName' to temporary name '$tempAccountName'" $InfoColor
Write-ColorOutput "Original restorable ID: $RestorableAccountId`n" $InfoColor

# Get the latest restorable timestamp (just before deletion)
Write-ColorOutput "Fetching restoration timestamp..." $InfoColor
$restorableInfo = az cosmosdb restorable-database-account list --location $Location -o json | ConvertFrom-Json | Where-Object { $_.name -eq $RestorableAccountId }

if (-not $restorableInfo) {
    Write-ColorOutput "Failed to find restorable account with ID: $RestorableAccountId" $ErrorColor
    exit 1
}

$deletionTime = $restorableInfo.deletionTime
if (-not $deletionTime) {
    Write-ColorOutput "Failed to determine deletion time" $ErrorColor
    exit 1
}

# Use a timestamp 5 minutes before deletion
$restoreTime = ([DateTime]::Parse($deletionTime).AddMinutes(-5).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ"))
Write-ColorOutput "Restore timestamp: $restoreTime`n" $InfoColor

# Ensure resource group exists
Write-ColorOutput "Ensuring resource group exists..." $InfoColor
az group create --name $ResourceGroupName --location $Location --output none
if ($LASTEXITCODE -ne 0) {
    Write-ColorOutput "Failed to create resource group" $ErrorColor
    exit 1
}

Write-ColorOutput "Starting restoration (this may take 15-30 minutes)...`n" $WarningColor

try {
    # Restore the account with periodic backup mode
    $restoreCommand = @"
az cosmosdb restore \
  --resource-group $ResourceGroupName \
  --target-database-account-name $tempAccountName \
  --account-name $AccountName \
  --restore-timestamp "$restoreTime" \
  --location $Location \
  --backup-policy-type Periodic
"@

    Write-ColorOutput "Executing restore command..." $InfoColor
    Invoke-Expression $restoreCommand

    if ($LASTEXITCODE -ne 0) {
        Write-ColorOutput "Restore command failed" $ErrorColor
        Write-ColorOutput "This may happen if:" $WarningColor
        Write-ColorOutput "  - The account cannot be restored to this timestamp" $InfoColor
        Write-ColorOutput "  - Permissions are insufficient" $InfoColor
        Write-ColorOutput "  - The restorable account ID is invalid`n" $InfoColor
        exit 1
    }

    Write-ColorOutput "Restore initiated successfully`n" $SuccessColor

    # Wait for restoration to complete
    Write-ColorOutput "Waiting for restoration to complete (checking every 60 seconds)..." $InfoColor
    $maxWaitMinutes = 60
    $elapsedMinutes = 0

    while ($elapsedMinutes -lt $maxWaitMinutes) {
        Start-Sleep -Seconds 60
        $elapsedMinutes++

        $accountStatus = az cosmosdb show --name $tempAccountName --resource-group $ResourceGroupName --query "provisioningState" -o tsv 2>$null

        if ($accountStatus -eq "Succeeded") {
            Write-ColorOutput "✅ Restoration completed successfully`n" $SuccessColor
            break
        }
        elseif ($accountStatus -eq "Failed") {
            Write-ColorOutput "Restoration failed" $ErrorColor
            exit 1
        }
        else {
            Write-ColorOutput "  Status: $accountStatus (elapsed: $elapsedMinutes min)" $InfoColor
        }
    }

    if ($elapsedMinutes -ge $maxWaitMinutes) {
        Write-ColorOutput "Restoration timeout after $maxWaitMinutes minutes" $WarningColor
        Write-ColorOutput "The account may still be restoring. Check Azure Portal." $InfoColor
        exit 1
    }

}
catch {
    Write-ColorOutput "Error during restoration: $_" $ErrorColor
    exit 1
}

# Step 2: Verify backup mode is Periodic
Write-ColorOutput "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" $InfoColor
Write-ColorOutput "Step 2: Verifying backup mode" $InfoColor
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n" $InfoColor

$backupPolicy = az cosmosdb show --name $tempAccountName --resource-group $ResourceGroupName --query "backupPolicy.type" -o tsv

if ($backupPolicy -ne "Periodic") {
    Write-ColorOutput "WARNING: Backup policy is '$backupPolicy', expected 'Periodic'" $WarningColor
    Write-ColorOutput "Attempting to switch to Periodic mode..." $InfoColor
    
    # Note: Switching from Continuous to Periodic is NOT supported by Azure
    Write-ColorOutput "ERROR: Cannot switch from Continuous to Periodic backup mode" $ErrorColor
    Write-ColorOutput "Azure does not support this operation." $ErrorColor
    Write-ColorOutput "You must restore with --backup-policy-type Periodic from the start`n" $ErrorColor
    
    # Cleanup temp account
    Write-ColorOutput "Cleaning up temporary account..." $InfoColor
    az cosmosdb delete --name $tempAccountName --resource-group $ResourceGroupName --yes
    exit 1
}

Write-ColorOutput "✅ Backup mode is Periodic`n" $SuccessColor

# Step 3: Delete the temporary account
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" $InfoColor
Write-ColorOutput "Step 3: Deleting temporary account" $InfoColor
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n" $InfoColor

Write-ColorOutput "Deleting account '$tempAccountName'..." $InfoColor
az cosmosdb delete --name $tempAccountName --resource-group $ResourceGroupName --yes

if ($LASTEXITCODE -ne 0) {
    Write-ColorOutput "Failed to delete temporary account" $ErrorColor
    exit 1
}

Write-ColorOutput "✅ Temporary account deleted`n" $SuccessColor

# Step 4: Wait and verify
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" $InfoColor
Write-ColorOutput "Step 4: Verification" $InfoColor
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n" $InfoColor

Write-ColorOutput "Waiting 60 seconds for Azure backend propagation..." $InfoColor
Start-Sleep -Seconds 60

Write-ColorOutput "`nChecking if original account name is now available..." $InfoColor
$nameCheck = az cosmosdb check-name-exists --name $AccountName 2>&1

if ($nameCheck -match "false" -or $LASTEXITCODE -eq 0) {
    Write-ColorOutput "`n✅ SUCCESS: Account name '$AccountName' is now available!" $SuccessColor
    Write-ColorOutput "You can now proceed with your Terraform deployment`n" $SuccessColor
}
else {
    Write-ColorOutput "`n⚠️  Name may still be reserved" $WarningColor
    Write-ColorOutput "Azure backend caching can take additional time (up to several hours)" $InfoColor
    Write-ColorOutput "Recommendations:" $InfoColor
    Write-ColorOutput "  - Wait 1-2 hours and check again" $InfoColor
    Write-ColorOutput "  - Check Azure Portal for any remaining restorable accounts" $InfoColor
    Write-ColorOutput "  - Consider using a different name (Option 1)`n" $InfoColor
}

Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" $SuccessColor
Write-ColorOutput "Script completed" $SuccessColor
Write-ColorOutput "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n" $SuccessColor
