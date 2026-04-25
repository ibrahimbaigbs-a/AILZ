<#
.SYNOPSIS
    Configure Azure budget alerts for AI agent projects

.DESCRIPTION
    Automatically creates Azure Cost Management budgets with alert thresholds
    for AI Landing Zone agent projects. Configures email notifications at
    50%, 80%, 100%, and 120% of budget threshold.

.PARAMETER ResourceGroupName
    Name of the resource group to monitor

.PARAMETER BudgetAmount
    Monthly budget amount in USD

.PARAMETER Environment
    Environment (dev, staging, prod) - determines default budget if not specified

.PARAMETER NotificationEmails
    Comma-separated list of email addresses for budget alerts

.PARAMETER StartDate
    Budget start date (default: first day of current month)

.PARAMETER EndDate
    Budget end date (default: 1 year from start date)

.EXAMPLE
    .\configure-budget-alerts.ps1 -ResourceGroupName "rg-my-agent-dev" -BudgetAmount 500 -NotificationEmails "team@example.com"

.EXAMPLE
    .\configure-budget-alerts.ps1 -ResourceGroupName "rg-prod-agent" -Environment "prod" -NotificationEmails "ops@example.com,finance@example.com"

.NOTES
    Author: AI Landing Zone Team
    Version: 1.0
    Last Updated: December 3, 2025
    
    Requires:
    - Azure PowerShell module (Az.CostManagement, Az.Resources)
    - Contributor or Owner role on resource group
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,
    
    [Parameter(Mandatory = $false)]
    [decimal]$BudgetAmount,
    
    [Parameter(Mandatory = $false)]
    [ValidateSet('dev', 'staging', 'prod')]
    [string]$Environment,
    
    [Parameter(Mandatory = $true)]
    [string]$NotificationEmails,
    
    [Parameter(Mandatory = $false)]
    [datetime]$StartDate = (Get-Date -Day 1),
    
    [Parameter(Mandatory = $false)]
    [datetime]$EndDate = (Get-Date -Day 1).AddYears(1)
)

$ErrorActionPreference = 'Stop'

# ========================================
# Configuration
# ========================================

# Default budget amounts by environment
$DefaultBudgets = @{
    'dev'     = 600    # $600/month
    'staging' = 3000   # $3000/month
    'prod'    = 6000   # $6000/month
}

# Alert thresholds
$AlertThresholds = @(
    @{ Percentage = 50; Severity = 'Informational' }
    @{ Percentage = 80; Severity = 'Warning' }
    @{ Percentage = 100; Severity = 'Error' }
    @{ Percentage = 120; Severity = 'Critical' }
)

# ========================================
# Helper Functions
# ========================================

function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "[SUCCESS] $Message" -ForegroundColor Green
}

function Write-Warning {
    param([string]$Message)
    Write-Host "[WARNING] $Message" -ForegroundColor Yellow
}

function Write-ErrorMessage {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Test-AzureConnection {
    try {
        $context = Get-AzContext -ErrorAction Stop
        if (-not $context) {
            throw "Not connected to Azure"
        }
        return $true
    }
    catch {
        Write-ErrorMessage "Not connected to Azure. Run 'Connect-AzAccount' first."
        return $false
    }
}

function Get-ResourceGroupScope {
    param([string]$ResourceGroupName)
    
    try {
        $rg = Get-AzResourceGroup -Name $ResourceGroupName -ErrorAction Stop
        return $rg.ResourceId
    }
    catch {
        Write-ErrorMessage "Resource group '$ResourceGroupName' not found."
        throw
    }
}

# ========================================
# Main Execution
# ========================================

Write-Info "Configuring budget alerts for resource group: $ResourceGroupName"

# Verify Azure connection
if (-not (Test-AzureConnection)) {
    exit 1
}

# Determine budget amount
if (-not $BudgetAmount) {
    if ($Environment) {
        $BudgetAmount = $DefaultBudgets[$Environment]
        Write-Info "Using default budget for $Environment environment: `$$BudgetAmount/month"
    }
    else {
        Write-ErrorMessage "Either BudgetAmount or Environment must be specified"
        exit 1
    }
}

# Parse notification emails
$emailList = $NotificationEmails -split ',' | ForEach-Object { $_.Trim() }
Write-Info "Notification emails: $($emailList -join ', ')"

# Get resource group scope
$scope = Get-ResourceGroupScope -ResourceGroupName $ResourceGroupName
Write-Info "Resource group scope: $scope"

# Create budget name
$budgetName = "$ResourceGroupName-monthly-budget"

# Check if budget already exists
try {
    $existingBudget = Get-AzConsumptionBudget -Name $budgetName -Scope $scope -ErrorAction SilentlyContinue
    if ($existingBudget) {
        Write-Warning "Budget '$budgetName' already exists. Updating configuration..."
        $isUpdate = $true
    }
    else {
        $isUpdate = $false
    }
}
catch {
    $isUpdate = $false
}

# Create budget parameters
$budgetParams = @{
    Name      = $budgetName
    Amount    = $BudgetAmount
    Category  = 'Cost'
    TimeGrain = 'Monthly'
    StartDate = $StartDate
    EndDate   = $EndDate
    Scope     = $scope
}

try {
    if ($isUpdate) {
        Write-Info "Updating existing budget..."
        Set-AzConsumptionBudget @budgetParams -ErrorAction Stop | Out-Null
    }
    else {
        Write-Info "Creating new budget..."
        New-AzConsumptionBudget @budgetParams -ErrorAction Stop | Out-Null
    }
    
    Write-Success "Budget configured successfully"
}
catch {
    Write-ErrorMessage "Failed to configure budget: $_"
    exit 1
}

# Configure alert notifications for each threshold
Write-Info "Configuring alert thresholds..."

foreach ($threshold in $AlertThresholds) {
    $notificationKey = "ActualCost_$($threshold.Percentage)Percent"
    
    $notificationParams = @{
        BudgetName            = $budgetName
        NotificationKey       = $notificationKey
        NotificationEnabled   = $true
        NotificationThreshold = $threshold.Percentage
        ContactEmails         = $emailList
        Scope                 = $scope
    }
    
    try {
        # Check if notification exists
        $existingNotification = Get-AzConsumptionBudgetNotification `
            -BudgetName $budgetName `
            -NotificationKey $notificationKey `
            -Scope $scope `
            -ErrorAction SilentlyContinue
        
        if ($existingNotification) {
            Write-Info "  Updating $($threshold.Percentage)% threshold notification..."
            Set-AzConsumptionBudgetNotification @notificationParams -ErrorAction Stop | Out-Null
        }
        else {
            Write-Info "  Creating $($threshold.Percentage)% threshold notification..."
            New-AzConsumptionBudgetNotification @notificationParams -ErrorAction Stop | Out-Null
        }
        
        Write-Success "  ✓ $($threshold.Percentage)% threshold ($($threshold.Severity)) configured"
    }
    catch {
        Write-Warning "  Failed to configure $($threshold.Percentage)% threshold: $_"
    }
}

Write-Host ""
Write-Success "Budget alert configuration complete!"
Write-Host ""

# Display summary
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
Write-Host "Budget Alert Summary" -ForegroundColor Cyan
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
Write-Host "Resource Group:  " -NoNewline; Write-Host $ResourceGroupName -ForegroundColor Yellow
Write-Host "Budget Name:     " -NoNewline; Write-Host $budgetName -ForegroundColor Yellow
Write-Host "Monthly Budget:  " -NoNewline; Write-Host "`$$BudgetAmount USD" -ForegroundColor Green
Write-Host "Period:          " -NoNewline; Write-Host "$($StartDate.ToString('yyyy-MM-dd')) to $($EndDate.ToString('yyyy-MM-dd'))" -ForegroundColor Yellow
Write-Host "Notifications:   " -NoNewline; Write-Host "$($emailList.Count) email(s)" -ForegroundColor Yellow
Write-Host ""
Write-Host "Alert Thresholds:" -ForegroundColor Cyan

foreach ($threshold in $AlertThresholds) {
    $thresholdAmount = [math]::Round($BudgetAmount * ($threshold.Percentage / 100), 2)
    $color = switch ($threshold.Severity) {
        'Informational' { 'White' }
        'Warning' { 'Yellow' }
        'Error' { 'Red' }
        'Critical' { 'Magenta' }
    }
    
    Write-Host "  $($threshold.Percentage)% " -NoNewline
    Write-Host "(`$$thresholdAmount)" -NoNewline -ForegroundColor $color
    Write-Host " - $($threshold.Severity)" -ForegroundColor $color
}

Write-Host ""
Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Cyan
Write-Host ""

Write-Info "Next Steps:"
Write-Host "  1. Monitor budget in Azure Portal: Cost Management + Billing → Budgets"
Write-Host "  2. Check email for alert notifications at configured thresholds"
Write-Host "  3. Review actual vs forecasted costs weekly"
Write-Host "  4. Adjust budget or resources based on usage patterns"
Write-Host ""

# Generate verification link
$subscriptionId = (Get-AzContext).Subscription.Id
$portalUrl = "https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/budgets/scope/%2Fsubscriptions%2F$subscriptionId%2FresourceGroups%2F$ResourceGroupName"

Write-Info "View budget in Azure Portal:"
Write-Host "  $portalUrl" -ForegroundColor Blue
Write-Host ""
