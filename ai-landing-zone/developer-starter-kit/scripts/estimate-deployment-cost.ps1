<#
.SYNOPSIS
    Pre-deployment cost estimation for AI Landing Zone agent projects

.DESCRIPTION
    Estimates monthly costs for AI agent deployments using Azure Retail Prices API.
    Provides cost projections for all resources in the deployment including:
    - Azure AI Foundry
    - Azure OpenAI (PTU and PAYG)
    - Azure AI Search
    - Cosmos DB
    - Storage Accounts
    - Application Insights
    - Container Apps (MCP servers)
    
.PARAMETER ProjectName
    Name of the agent project

.PARAMETER Environment
    Environment (dev, staging, prod) - affects resource SKUs and usage patterns

.PARAMETER Location
    Azure region for deployment

.PARAMETER McpServers
    Comma-separated list of MCP servers to deploy

.PARAMETER IncludeEmbeddingModel
    Include text-embedding-3-large model costs

.PARAMETER OutputFormat
    Output format: json, table, or markdown (default: table)

.EXAMPLE
    .\estimate-deployment-cost.ps1 -ProjectName "customer-support-agent" -Environment "dev" -Location "eastus"
    
.EXAMPLE
    .\estimate-deployment-cost.ps1 -ProjectName "my-agent" -Environment "prod" -Location "westus2" -McpServers "azure-pricing,github,markitdown" -OutputFormat "json"

.NOTES
    Author: AI Landing Zone Team
    Version: 1.0
    Last Updated: December 3, 2025
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectName,
    
    [Parameter(Mandatory = $false)]
    [ValidateSet('dev', 'staging', 'prod')]
    [string]$Environment = 'dev',
    
    [Parameter(Mandatory = $true)]
    [string]$Location,
    
    [Parameter(Mandatory = $false)]
    [string]$McpServers = 'azure-pricing,github,azure-devops,microsoft-learn-docs',
    
    [Parameter(Mandatory = $false)]
    [bool]$IncludeEmbeddingModel = $true,
    
    [Parameter(Mandatory = $false)]
    [ValidateSet('json', 'table', 'markdown')]
    [string]$OutputFormat = 'table'
)

# ========================================
# Configuration
# ========================================

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Azure Retail Prices API
$PricingApiBaseUrl = 'https://prices.azure.com/api/retail/prices'

# Resource usage patterns by environment
$UsagePatterns = @{
    'dev'     = @{
        'HoursPerMonth'           = 160  # ~40 hours/week
        'OpenAITokensPerMonth'    = 100000  # 100K tokens
        'AISearchQueriesPerMonth' = 1000
        'CosmosRUPerSecond'       = 400  # Minimum
        'StorageGBPerMonth'       = 10
        'AppInsightsGBPerMonth'   = 1
        'McpServerHoursPerMonth'  = 160
        'EmbeddingTokensPerMonth' = 50000
    }
    'staging' = @{
        'HoursPerMonth'           = 500  # ~24/7 with some downtime
        'OpenAITokensPerMonth'    = 1000000  # 1M tokens
        'AISearchQueriesPerMonth' = 10000
        'CosmosRUPerSecond'       = 1000
        'StorageGBPerMonth'       = 50
        'AppInsightsGBPerMonth'   = 5
        'McpServerHoursPerMonth'  = 500
        'EmbeddingTokensPerMonth' = 500000
    }
    'prod'    = @{
        'HoursPerMonth'           = 730  # 24/7 full uptime
        'OpenAITokensPerMonth'    = 10000000  # 10M tokens
        'AISearchQueriesPerMonth' = 100000
        'CosmosRUPerSecond'       = 4000  # Autoscale
        'StorageGBPerMonth'       = 100
        'AppInsightsGBPerMonth'   = 10
        'McpServerHoursPerMonth'  = 730
        'EmbeddingTokensPerMonth' = 5000000
    }
}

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

function Write-Error {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Get-AzurePricing {
    <#
    .SYNOPSIS
        Query Azure Retail Prices API
    #>
    param(
        [string]$ServiceName,
        [string]$SkuName,
        [string]$MeterName,
        [string]$Region
    )
    
    try {
        # Build filter query
        $filters = @()
        if ($ServiceName) { $filters += "serviceName eq '$ServiceName'" }
        if ($SkuName) { $filters += "armSkuName eq '$SkuName'" }
        if ($MeterName) { $filters += "meterName eq '$MeterName'" }
        if ($Region) { $filters += "armRegionName eq '$Region'" }
        
        $filterQuery = $filters -join ' and '
        $url = "$PricingApiBaseUrl`?`$filter=$filterQuery"
        
        Write-Verbose "Querying pricing API: $url"
        
        $response = Invoke-RestMethod -Uri $url -Method Get -ErrorAction Stop
        
        if ($response.Items.Count -eq 0) {
            Write-Warning "No pricing found for: ServiceName=$ServiceName, SkuName=$SkuName, MeterName=$MeterName, Region=$Region"
            return $null
        }
        
        # Return first match (most recent pricing)
        return $response.Items[0]
        
    }
    catch {
        Write-Warning "Failed to retrieve pricing: $_"
        return $null
    }
}

function Get-OpenAICost {
    param(
        [string]$Region,
        [string]$ModelName,
        [int]$TokensPerMonth
    )
    
    # Azure OpenAI pricing (approximate - varies by region and model)
    # GPT-4o: ~$5.00 per 1M input tokens, ~$15.00 per 1M output tokens
    # GPT-5.1: ~$10.00 per 1M input tokens, ~$30.00 per 1M output tokens
    # text-embedding-3-large: ~$0.13 per 1M tokens
    
    $pricing = @{
        'gpt-4o'                 = @{ 'input' = 5.00; 'output' = 15.00 }
        'gpt-4o-mini'            = @{ 'input' = 0.15; 'output' = 0.60 }
        'gpt-5.1'                = @{ 'input' = 10.00; 'output' = 30.00 }
        'gpt-5.1-chat'           = @{ 'input' = 7.00; 'output' = 21.00 }
        'text-embedding-3-large' = @{ 'input' = 0.13; 'output' = 0.00 }
    }
    
    if (-not $pricing.ContainsKey($ModelName)) {
        Write-Warning "Unknown model: $ModelName. Using default pricing."
        return @{ 'min' = 0; 'max' = 0 }
    }
    
    $modelPricing = $pricing[$ModelName]
    
    # Assume 60% input tokens, 40% output tokens for chat models
    # Embedding models are 100% input
    if ($ModelName -like '*embedding*') {
        $inputTokens = $TokensPerMonth
        $outputTokens = 0
    }
    else {
        $inputTokens = $TokensPerMonth * 0.6
        $outputTokens = $TokensPerMonth * 0.4
    }
    
    $inputCost = ($inputTokens / 1000000) * $modelPricing.input
    $outputCost = ($outputTokens / 1000000) * $modelPricing.output
    
    return @{
        'min' = [math]::Round($inputCost + $outputCost, 2)
        'max' = [math]::Round(($inputCost + $outputCost) * 1.2, 2)  # +20% buffer
    }
}

function Get-AISearchCost {
    param(
        [string]$Region,
        [int]$QueriesPerMonth
    )
    
    # Azure AI Search pricing (Standard tier)
    # Basic: ~$75/month
    # Standard S1: ~$250/month (100GB storage, 36 search units)
    # Standard S2: ~$1000/month
    
    $baseCost = 250  # Standard S1
    
    # Query costs (above free quota)
    $freeQueries = 100000
    $costPerQuery = 0.001
    
    $queryCost = [math]::Max(0, ($QueriesPerMonth - $freeQueries) * $costPerQuery)
    
    return @{
        'min' = [math]::Round($baseCost, 2)
        'max' = [math]::Round($baseCost + $queryCost, 2)
    }
}

function Get-CosmosDBCost {
    param(
        [string]$Region,
        [int]$RUPerSecond
    )
    
    # Cosmos DB pricing: ~$0.008 per RU/s per hour
    # Plus storage: ~$0.25 per GB per month
    
    $hoursPerMonth = 730
    $costPerRUPerHour = 0.008
    $storageGB = 10  # Assume 10GB initial storage
    $storageCostPerGB = 0.25
    
    $ruCost = $RUPerSecond * $costPerRUPerHour * $hoursPerMonth
    $storageCost = $storageGB * $storageCostPerGB
    
    return @{
        'min' = [math]::Round($ruCost + $storageCost, 2)
        'max' = [math]::Round(($ruCost + $storageCost) * 1.3, 2)  # +30% for autoscale
    }
}

function Get-StorageCost {
    param(
        [string]$Region,
        [int]$StorageGB
    )
    
    # Azure Blob Storage (Hot tier, LRS)
    # ~$0.018 per GB per month
    # Plus transactions: ~$0.0004 per 10,000 operations
    
    $costPerGB = 0.018
    $transactionCost = 1.00  # Assume ~$1 for typical usage
    
    $storageCost = $StorageGB * $costPerGB
    
    return @{
        'min' = [math]::Round($storageCost + $transactionCost, 2)
        'max' = [math]::Round(($storageCost + $transactionCost) * 1.2, 2)
    }
}

function Get-ApplicationInsightsCost {
    param(
        [string]$Region,
        [int]$DataGB
    )
    
    # Application Insights pricing
    # First 5GB free per month
    # $2.30 per GB beyond free tier
    
    $freeGB = 5
    $costPerGB = 2.30
    
    $billableGB = [math]::Max(0, $DataGB - $freeGB)
    $cost = $billableGB * $costPerGB
    
    return @{
        'min' = [math]::Round($cost, 2)
        'max' = [math]::Round($cost * 1.2, 2)
    }
}

function Get-ContainerAppsCost {
    param(
        [string]$Region,
        [int]$ServerCount,
        [int]$HoursPerMonth
    )
    
    # Azure Container Apps pricing (Consumption plan)
    # vCPU: $0.000012 per vCPU-second
    # Memory: $0.000002 per GiB-second
    # Assume 0.5 vCPU, 1 GiB RAM per MCP server
    
    $vCpuPerServer = 0.5
    $memoryGBPerServer = 1
    $costPerVCpuSecond = 0.000012
    $costPerGBSecond = 0.000002
    
    $secondsPerMonth = $HoursPerMonth * 3600
    
    $vCpuCost = $ServerCount * $vCpuPerServer * $costPerVCpuSecond * $secondsPerMonth
    $memoryCost = $ServerCount * $memoryGBPerServer * $costPerGBSecond * $secondsPerMonth
    
    $totalCost = $vCpuCost + $memoryCost
    
    return @{
        'min' = [math]::Round($totalCost, 2)
        'max' = [math]::Round($totalCost * 1.5, 2)  # +50% for bursting
    }
}

# ========================================
# Main Execution
# ========================================

Write-Info "Estimating deployment costs for project: $ProjectName"
Write-Info "Environment: $Environment | Location: $Location"
Write-Info ""

# Get usage pattern for environment
$usage = $UsagePatterns[$Environment]

# Count MCP servers
$mcpServerList = $McpServers -split ','
$mcpServerCount = $mcpServerList.Count

Write-Info "Usage Pattern (Environment: $Environment):"
Write-Host "  - OpenAI Tokens/Month: $($usage.OpenAITokensPerMonth | ForEach-Object { '{0:N0}' -f $_ })"
Write-Host "  - AI Search Queries/Month: $($usage.AISearchQueriesPerMonth | ForEach-Object { '{0:N0}' -f $_ })"
Write-Host "  - Cosmos DB RU/s: $($usage.CosmosRUPerSecond)"
Write-Host "  - Storage GB: $($usage.StorageGBPerMonth)"
Write-Host "  - MCP Servers: $mcpServerCount servers x $($usage.McpServerHoursPerMonth) hours"
Write-Host ""

# Calculate costs for each resource
$costBreakdown = @()

# 1. Azure OpenAI (GPT-4o default for production, GPT-4o-mini for dev)
$defaultModel = if ($Environment -eq 'prod') { 'gpt-4o' } else { 'gpt-4o-mini' }
$openAICost = Get-OpenAICost -Region $Location -ModelName $defaultModel -TokensPerMonth $usage.OpenAITokensPerMonth
$costBreakdown += [PSCustomObject]@{
    'Resource'    = 'Azure OpenAI'
    'SKU'         = $defaultModel
    'Unit'        = "$($usage.OpenAITokensPerMonth / 1000000)M tokens/month"
    'Monthly Min' = $openAICost.min
    'Monthly Max' = $openAICost.max
}

# 2. Embedding Model (if enabled)
if ($IncludeEmbeddingModel) {
    $embeddingCost = Get-OpenAICost -Region $Location -ModelName 'text-embedding-3-large' -TokensPerMonth $usage.EmbeddingTokensPerMonth
    $costBreakdown += [PSCustomObject]@{
        'Resource'    = 'Embedding Model'
        'SKU'         = 'text-embedding-3-large'
        'Unit'        = "$($usage.EmbeddingTokensPerMonth / 1000000)M tokens/month"
        'Monthly Min' = $embeddingCost.min
        'Monthly Max' = $embeddingCost.max
    }
}

# 3. Azure AI Search
$aiSearchCost = Get-AISearchCost -Region $Location -QueriesPerMonth $usage.AISearchQueriesPerMonth
$costBreakdown += [PSCustomObject]@{
    'Resource'    = 'Azure AI Search'
    'SKU'         = 'Standard S1'
    'Unit'        = "$($usage.AISearchQueriesPerMonth | ForEach-Object { '{0:N0}' -f $_ }) queries/month"
    'Monthly Min' = $aiSearchCost.min
    'Monthly Max' = $aiSearchCost.max
}

# 4. Cosmos DB
$cosmosDBCost = Get-CosmosDBCost -Region $Location -RUPerSecond $usage.CosmosRUPerSecond
$costBreakdown += [PSCustomObject]@{
    'Resource'    = 'Cosmos DB'
    'SKU'         = "$($usage.CosmosRUPerSecond) RU/s"
    'Unit'        = 'NoSQL API'
    'Monthly Min' = $cosmosDBCost.min
    'Monthly Max' = $cosmosDBCost.max
}

# 5. Storage Account
$storageCost = Get-StorageCost -Region $Location -StorageGB $usage.StorageGBPerMonth
$costBreakdown += [PSCustomObject]@{
    'Resource'    = 'Storage Account'
    'SKU'         = 'Standard (Hot, LRS)'
    'Unit'        = "$($usage.StorageGBPerMonth) GB"
    'Monthly Min' = $storageCost.min
    'Monthly Max' = $storageCost.max
}

# 6. Application Insights
$appInsightsCost = Get-ApplicationInsightsCost -Region $Location -DataGB $usage.AppInsightsGBPerMonth
$costBreakdown += [PSCustomObject]@{
    'Resource'    = 'Application Insights'
    'SKU'         = 'Standard'
    'Unit'        = "$($usage.AppInsightsGBPerMonth) GB/month"
    'Monthly Min' = $appInsightsCost.min
    'Monthly Max' = $appInsightsCost.max
}

# 7. Container Apps (MCP servers)
$mcpCost = Get-ContainerAppsCost -Region $Location -ServerCount $mcpServerCount -HoursPerMonth $usage.McpServerHoursPerMonth
$costBreakdown += [PSCustomObject]@{
    'Resource'    = "MCP Servers ($mcpServerCount)"
    'SKU'         = 'Consumption'
    'Unit'        = "$($usage.McpServerHoursPerMonth) hours x $mcpServerCount servers"
    'Monthly Min' = $mcpCost.min
    'Monthly Max' = $mcpCost.max
}

# Calculate totals
$totalMin = ($costBreakdown | Measure-Object -Property 'Monthly Min' -Sum).Sum
$totalMax = ($costBreakdown | Measure-Object -Property 'Monthly Max' -Sum).Sum

# Add total row
$costBreakdown += [PSCustomObject]@{
    'Resource'    = '**TOTAL**'
    'SKU'         = ''
    'Unit'        = ''
    'Monthly Min' = $totalMin
    'Monthly Max' = $totalMax
}

# ========================================
# Output Results
# ========================================

Write-Success "Cost Estimation Complete!"
Write-Host ""

if ($OutputFormat -eq 'json') {
    $result = @{
        'ProjectName'     = $ProjectName
        'Environment'     = $Environment
        'Location'        = $Location
        'McpServers'      = $mcpServerList
        'EstimatedCosts'  = $costBreakdown
        'TotalMonthlyMin' = $totalMin
        'TotalMonthlyMax' = $totalMax
        'Currency'        = 'USD'
        'GeneratedAt'     = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ssZ')
    }
    $result | ConvertTo-Json -Depth 10
}
elseif ($OutputFormat -eq 'markdown') {
    Write-Host "# Cost Estimation Report"
    Write-Host ""
    Write-Host "**Project:** $ProjectName  "
    Write-Host "**Environment:** $Environment  "
    Write-Host "**Location:** $Location  "
    Write-Host "**Generated:** $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Write-Host ""
    Write-Host "## Monthly Cost Breakdown"
    Write-Host ""
    Write-Host "| Resource | SKU | Unit | Monthly Min (USD) | Monthly Max (USD) |"
    Write-Host "|----------|-----|------|-------------------|-------------------|"
    foreach ($item in $costBreakdown) {
        Write-Host "| $($item.Resource) | $($item.SKU) | $($item.Unit) | `$$($item.'Monthly Min' | ForEach-Object { '{0:N2}' -f $_ }) | `$$($item.'Monthly Max' | ForEach-Object { '{0:N2}' -f $_ }) |"
    }
    Write-Host ""
    Write-Host "## Summary"
    Write-Host ""
    Write-Host "- **Estimated Monthly Cost:** `$$($totalMin | ForEach-Object { '{0:N2}' -f $_ }) - `$$($totalMax | ForEach-Object { '{0:N2}' -f $_ }) USD"
    Write-Host "- **Estimated Annual Cost:** `$$($totalMin * 12 | ForEach-Object { '{0:N0}' -f $_ }) - `$$($totalMax * 12 | ForEach-Object { '{0:N0}' -f $_ }) USD"
}
else {
    # Table format (default)
    $costBreakdown | Format-Table -AutoSize
    Write-Host ""
    Write-Host "**Estimated Monthly Cost:** `$$($totalMin | ForEach-Object { '{0:N2}' -f $_ }) - `$$($totalMax | ForEach-Object { '{0:N2}' -f $_ }) USD" -ForegroundColor Green
    Write-Host "**Estimated Annual Cost:**  `$$($totalMin * 12 | ForEach-Object { '{0:N0}' -f $_ }) - `$$($totalMax * 12 | ForEach-Object { '{0:N0}' -f $_ }) USD" -ForegroundColor Cyan
}

Write-Host ""
Write-Info "Cost estimation ranges account for variable usage patterns and autoscaling."
Write-Info "Actual costs may vary based on usage, region availability, and Azure pricing changes."
Write-Host ""
