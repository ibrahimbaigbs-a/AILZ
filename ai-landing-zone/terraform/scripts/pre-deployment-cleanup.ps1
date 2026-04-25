<#
.SYNOPSIS
    Pre-deployment cleanup script to handle soft-deleted Azure resources that may conflict with new deployments.

.DESCRIPTION
    This script identifies and handles soft-deleted Azure resources (primarily CosmosDB accounts with continuous backup)
    that may prevent new deployments due to name conflicts. Since CosmosDB accounts with continuous backup cannot be 
    manually purged, this script provides visibility into restorable accounts and can optionally wait for them to expire.

.PARAMETER SubscriptionId
    The Azure subscription ID where resources will be deployed.

.PARAMETER Location
    The Azure region where soft-deleted resources should be checked (e.g., "eastus", "eastus2").

.PARAMETER ResourceNamePrefix
    The prefix pattern to search for in restorable CosmosDB accounts (e.g., "cos-ailz").

.PARAMETER WaitForExpiration
    If specified, the script will wait for soft-deleted resources to expire (up to 30 days retention).

.EXAMPLE
    .\pre-deployment-cleanup.ps1 -SubscriptionId "6fc38e58-9d69-4a48-9c3b-71fea978b093" -Location "eastus" -ResourceNamePrefix "cos-ailz"

.EXAMPLE
    .\pre-deployment-cleanup.ps1 -SubscriptionId "6fc38e58-9d69-4a48-9c3b-71fea978b093" -Location "eastus" -ResourceNamePrefix "cos-ailz" -WaitForExpiration

.NOTES
    Author: AI Landing Zone Team
    Date: November 13, 2025
    
    CosmosDB Continuous Backup Behavior:
    - Deleted accounts remain restorable for 30 days (continuous backup tier 30) or 7 days (tier 7)
    - Account names are reserved during the retention period
    - No manual purge operation exists for CosmosDB (unlike Key Vault or other services)
    - Accounts automatically become available after retention period expires
    
    Recommended Approach:
    1. Check for conflicting soft-deleted resources before deployment
    2. If conflicts exist, either:
       a. Choose a different resource name (update tfvars)
       b. Wait for automatic expiration (use -WaitForExpiration flag)
       c. Restore the account first, then delete it with shorter retention (requires backup policy change)
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $true)]
    [string]$Location,

    [Parameter(Mandatory = $true)]
    [string]$ResourceNamePrefix,

    [Parameter(Mandatory = $false)]
    [switch]$WaitForExpiration
)

# Set error action preference
$ErrorActionPreference = "Stop"

# Color codes for output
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

function Get-RestorableCosmosDBAccounts {
    param(
        [string]$Location,
        [string]$NamePrefix
    )
    
    Write-ColorOutput "Checking for soft-deleted CosmosDB accounts in region: $Location" $InfoColor
    
    try {
        $restorableAccounts = az cosmosdb restorable-database-account list --location $Location -o json 2>&1 | ConvertFrom-Json
        
        if ($LASTEXITCODE -ne 0) {
            Write-ColorOutput "Failed to list restorable CosmosDB accounts. Error: $restorableAccounts" $ErrorColor
            return @()
        }
        
        # Filter by name prefix if provided
        if ($NamePrefix) {
            $restorableAccounts = $restorableAccounts | Where-Object { $_.accountName -like "$NamePrefix*" }
        }
        
        return $restorableAccounts
    }
    catch {
        Write-ColorOutput "Error querying restorable CosmosDB accounts: $_" $ErrorColor
        return @()
    }
}

function Get-DaysSinceDeletion {
    param(
        [string]$DeletionTimeString
    )
    
    try {
        $deletionTime = [DateTime]::Parse($DeletionTimeString)
        $timeSpan = (Get-Date) - $deletionTime
        return [math]::Floor($timeSpan.TotalDays)
    }
    catch {
        return -1
    }
}

function Get-DaysUntilExpiration {
    param(
        [string]$DeletionTimeString,
        [int]$RetentionDays = 30
    )
    
    try {
        $deletionTime = [DateTime]::Parse($DeletionTimeString)
        $expirationTime = $deletionTime.AddDays($RetentionDays)
        $timeSpan = $expirationTime - (Get-Date)
        return [math]::Ceiling($timeSpan.TotalDays)
    }
    catch {
        return -1
    }
}

# Main execution
Write-ColorOutput "`n========================================" $InfoColor
Write-ColorOutput "Pre-Deployment Cleanup Script" $InfoColor
Write-ColorOutput "========================================`n" $InfoColor

# Set subscription context
Write-ColorOutput "Setting Azure subscription context: $SubscriptionId" $InfoColor
az account set --subscription $SubscriptionId
if ($LASTEXITCODE -ne 0) {
    Write-ColorOutput "Failed to set subscription context" $ErrorColor
    exit 1
}

$currentSub = az account show --query "{name:name, id:id}" -o json | ConvertFrom-Json
Write-ColorOutput "Active subscription: $($currentSub.name) ($($currentSub.id))`n" $SuccessColor

# Check for restorable CosmosDB accounts
$restorableAccounts = Get-RestorableCosmosDBAccounts -Location $Location -NamePrefix $ResourceNamePrefix

if ($restorableAccounts.Count -eq 0) {
    Write-ColorOutput "✓ No soft-deleted CosmosDB accounts found matching prefix '$ResourceNamePrefix' in region '$Location'" $SuccessColor
    Write-ColorOutput "  Deployment can proceed without name conflicts`n" $SuccessColor
    exit 0
}

# Display soft-deleted accounts
Write-ColorOutput "⚠ Found $($restorableAccounts.Count) soft-deleted CosmosDB account(s) that may cause name conflicts:`n" $WarningColor

$conflictDetected = $false
$accountsTable = @()

foreach ($account in $restorableAccounts) {
    $daysSinceDeletion = Get-DaysSinceDeletion -DeletionTimeString $account.deletionTime
    $daysUntilExpiration = Get-DaysUntilExpiration -DeletionTimeString $account.deletionTime -RetentionDays 30
    
    $accountInfo = [PSCustomObject]@{
        AccountName        = $account.accountName
        DeletionTime       = $account.deletionTime
        DaysSinceDeletion  = $daysSinceDeletion
        DaysUntilExpiration = $daysUntilExpiration
        RestorableId       = $account.id
    }
    
    $accountsTable += $accountInfo
    $conflictDetected = $true
}

$accountsTable | Format-Table -AutoSize

if ($conflictDetected) {
    Write-ColorOutput "`n========================================" $WarningColor
    Write-ColorOutput "ACTION REQUIRED: Name Conflict Detected" $WarningColor
    Write-ColorOutput "========================================`n" $WarningColor
    
    Write-ColorOutput "CosmosDB accounts with continuous backup cannot be manually purged." $WarningColor
    Write-ColorOutput "Account names remain reserved during the retention period (30 days for continuous backup tier 30).`n" $InfoColor
    
    Write-ColorOutput "Resolution Options:`n" $InfoColor
    
    Write-ColorOutput "Option 1: Change Resource Name (RECOMMENDED)" $SuccessColor
    Write-ColorOutput "  - Update the CosmosDB name in your tfvars file to use a different name" $InfoColor
    Write-ColorOutput "  - Example: Change 'cos-ailz-dev-eus-001' to 'cos-ailz-dev-eus-002' or add date suffix`n" $InfoColor
    
    Write-ColorOutput "Option 2: Wait for Automatic Expiration" $SuccessColor
    Write-ColorOutput "  - Accounts will automatically become available after retention period expires" $InfoColor
    Write-ColorOutput "  - Earliest expiration: $($accountsTable[0].DaysUntilExpiration) days" $InfoColor
    Write-ColorOutput "  - Run this script with -WaitForExpiration flag to monitor status`n" $InfoColor
    
    Write-ColorOutput "Option 3: Restore and Delete with Shorter Retention (ADVANCED)" $SuccessColor
    Write-ColorOutput "  - Restore the account, then delete it with periodic backup (shorter retention)" $InfoColor
    Write-ColorOutput "  - This is complex and not recommended for production scenarios`n" $InfoColor
    
    if ($WaitForExpiration) {
        Write-ColorOutput "WaitForExpiration flag detected - monitoring expiration status..." $InfoColor
        Write-ColorOutput "This script will check periodically until all accounts expire.`n" $InfoColor
        
        # This is a placeholder - in real scenarios you'd implement periodic checks
        # For now, just inform the user
        Write-ColorOutput "Automated waiting is not implemented in this version." $WarningColor
        Write-ColorOutput "Please manually check back in $($accountsTable[0].DaysUntilExpiration) days or choose Option 1.`n" $InfoColor
    }
    
    Write-ColorOutput "`nDeployment cannot proceed with current resource names." $ErrorColor
    Write-ColorOutput "Please resolve the name conflict before running terraform apply.`n" $ErrorColor
    
    exit 1
}
else {
    Write-ColorOutput "✓ Pre-deployment checks passed" $SuccessColor
    exit 0
}
