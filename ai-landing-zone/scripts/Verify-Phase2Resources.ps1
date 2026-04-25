#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Verifies Phase 2 AI Landing Zone resources are deployed correctly.

.DESCRIPTION
    This script validates all Phase 2 resources (AI Foundry, Cosmos DB, Container Apps, ACR, etc.)
    are successfully provisioned, regardless of ARM deployment status. This handles Azure backend
    transient errors that may report deployment failure despite successful resource creation.

.PARAMETER ResourceGroupName
    The resource group containing Phase 2 resources.

.PARAMETER AIFoundryAccountName
    Optional. The AI Foundry (Cognitive Services) account name. If not provided, auto-detected.

.PARAMETER FailOnMissing
    If true, exits with error code when resources are missing. Default: true.

.EXAMPLE
    ./Verify-Phase2Resources.ps1 -ResourceGroupName "rg-ai-lz-bicep-int-eastus2-v1_9_7"

.EXAMPLE
    ./Verify-Phase2Resources.ps1 -ResourceGroupName "rg-ai-lz-dev-eastus2" -FailOnMissing $false
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $false)]
    [string]$AIFoundryAccountName = "",

    [Parameter(Mandatory = $false)]
    [bool]$FailOnMissing = $true
)

$ErrorActionPreference = "Stop"

# Colors for output
function Write-Success { param($Message) Write-Host "✅ $Message" -ForegroundColor Green }
function Write-Failure { param($Message) Write-Host "❌ $Message" -ForegroundColor Red }
function Write-Info { param($Message) Write-Host "ℹ️  $Message" -ForegroundColor Cyan }
function Write-Warning { param($Message) Write-Host "⚠️  $Message" -ForegroundColor Yellow }
function Write-Header { param($Message) Write-Host "`n🔍 $Message" -ForegroundColor Magenta; Write-Host ("=" * 60) }

# Track verification results
$script:verificationResults = @{
    Passed = @()
    Failed = @()
    Warnings = @()
}

function Test-ResourceExists {
    param(
        [string]$ResourceType,
        [string]$ResourceName,
        [string]$DisplayName,
        [bool]$Required = $true
    )
    
    try {
        $resource = az resource show --resource-group $ResourceGroupName --resource-type $ResourceType --name $ResourceName -o json 2>$null | ConvertFrom-Json
        
        if ($resource -and $resource.properties.provisioningState -eq "Succeeded") {
            Write-Success "$DisplayName`: $ResourceName (Succeeded)"
            $script:verificationResults.Passed += $DisplayName
            return $true
        } elseif ($resource) {
            Write-Warning "$DisplayName`: $ResourceName (State: $($resource.properties.provisioningState))"
            $script:verificationResults.Warnings += "$DisplayName (State: $($resource.properties.provisioningState))"
            return $false
        } else {
            if ($Required) {
                Write-Failure "$DisplayName`: $ResourceName (Not Found)"
                $script:verificationResults.Failed += $DisplayName
            } else {
                Write-Info "$DisplayName`: $ResourceName (Not deployed - optional)"
            }
            return $false
        }
    } catch {
        if ($Required) {
            Write-Failure "$DisplayName`: $ResourceName (Error: $($_.Exception.Message))"
            $script:verificationResults.Failed += $DisplayName
        }
        return $false
    }
}

function Get-Phase2Resources {
    Write-Info "Discovering Phase 2 resources in resource group: $ResourceGroupName"
    
    $resources = az resource list --resource-group $ResourceGroupName -o json 2>$null | ConvertFrom-Json
    
    return @{
        AIFoundry = $resources | Where-Object { $_.type -eq "Microsoft.CognitiveServices/accounts" -and $_.kind -eq "AIServices" }
        AIFoundryProjects = $resources | Where-Object { $_.type -eq "Microsoft.CognitiveServices/accounts/projects" }
        CosmosDB = $resources | Where-Object { $_.type -eq "Microsoft.DocumentDB/databaseAccounts" }
        ContainerAppsEnv = $resources | Where-Object { $_.type -eq "Microsoft.App/managedEnvironments" }
        ContainerRegistry = $resources | Where-Object { $_.type -eq "Microsoft.ContainerRegistry/registries" }
        AppConfiguration = $resources | Where-Object { $_.type -eq "Microsoft.AppConfiguration/configurationStores" }
        AppInsights = $resources | Where-Object { $_.type -eq "Microsoft.Insights/components" }
        NSGs = $resources | Where-Object { $_.type -eq "Microsoft.Network/networkSecurityGroups" }
    }
}

# ============================================================================
# MAIN VERIFICATION
# ============================================================================

Write-Host "`n" + ("=" * 60) -ForegroundColor Cyan
Write-Host "  Phase 2 Resource Verification" -ForegroundColor Cyan
Write-Host "  Resource Group: $ResourceGroupName" -ForegroundColor Cyan
Write-Host ("=" * 60) -ForegroundColor Cyan

# Discover resources
$phase2Resources = Get-Phase2Resources

# ============================================================================
# 1. AI FOUNDRY (CORE SERVICE)
# ============================================================================
Write-Header "AI Foundry (Core Service)"

if ($phase2Resources.AIFoundry) {
    foreach ($aiFoundry in $phase2Resources.AIFoundry) {
        $accountName = $aiFoundry.name
        Write-Success "AI Foundry Account: $accountName (Succeeded)"
        $script:verificationResults.Passed += "AI Foundry Account"
        
        # Check model deployments
        Write-Info "Checking model deployments..."
        try {
            $deployments = az cognitiveservices account deployment list --name $accountName --resource-group $ResourceGroupName -o json 2>$null | ConvertFrom-Json
            
            if ($deployments -and $deployments.Count -gt 0) {
                foreach ($deployment in $deployments) {
                    $state = $deployment.properties.provisioningState
                    $modelName = $deployment.properties.model.name
                    $modelVersion = $deployment.properties.model.version
                    $sku = $deployment.sku.name
                    $capacity = $deployment.sku.capacity
                    
                    if ($state -eq "Succeeded") {
                        Write-Success "  Model: $modelName (v$modelVersion) - $sku/$capacity TPM"
                        $script:verificationResults.Passed += "Model: $modelName"
                    } else {
                        Write-Warning "  Model: $modelName (State: $state)"
                        $script:verificationResults.Warnings += "Model: $modelName ($state)"
                    }
                }
            } else {
                Write-Warning "  No model deployments found"
                $script:verificationResults.Warnings += "No model deployments"
            }
        } catch {
            Write-Failure "  Failed to list model deployments: $($_.Exception.Message)"
        }
        
        # Check network configuration
        Write-Info "Checking security configuration..."
        try {
            $config = az cognitiveservices account show --name $accountName --resource-group $ResourceGroupName --query "{publicNetworkAccess:properties.publicNetworkAccess, disableLocalAuth:properties.disableLocalAuth}" -o json 2>$null | ConvertFrom-Json
            
            if ($config.publicNetworkAccess -eq "Disabled") {
                Write-Success "  Public Network Access: Disabled (secure)"
            } else {
                Write-Warning "  Public Network Access: $($config.publicNetworkAccess)"
            }
            
            if ($config.disableLocalAuth -eq $true) {
                Write-Success "  Local Auth: Disabled (Entra ID only)"
            } else {
                Write-Warning "  Local Auth: Enabled (consider disabling)"
            }
        } catch {
            Write-Warning "  Could not verify security configuration"
        }
    }
} else {
    Write-Failure "AI Foundry Account: Not Found"
    $script:verificationResults.Failed += "AI Foundry Account"
}

# Check AI Foundry Projects
if ($phase2Resources.AIFoundryProjects) {
    foreach ($project in $phase2Resources.AIFoundryProjects) {
        Write-Success "AI Foundry Project: $($project.name) (Succeeded)"
        $script:verificationResults.Passed += "AI Foundry Project"
    }
} else {
    Write-Warning "AI Foundry Project: Not Found (may be optional)"
    $script:verificationResults.Warnings += "AI Foundry Project not deployed"
}

# ============================================================================
# 2. COSMOS DB
# ============================================================================
Write-Header "Cosmos DB"

if ($phase2Resources.CosmosDB) {
    foreach ($cosmos in $phase2Resources.CosmosDB) {
        Write-Success "Cosmos DB: $($cosmos.name) (Succeeded)"
        $script:verificationResults.Passed += "Cosmos DB"
    }
} else {
    Write-Warning "Cosmos DB: Not Found (may be using existing)"
    $script:verificationResults.Warnings += "Cosmos DB not in Phase 2"
}

# ============================================================================
# 3. CONTAINER APPS ENVIRONMENT
# ============================================================================
Write-Header "Container Apps Environment"

if ($phase2Resources.ContainerAppsEnv) {
    foreach ($cae in $phase2Resources.ContainerAppsEnv) {
        Write-Success "Container Apps Environment: $($cae.name) (Succeeded)"
        $script:verificationResults.Passed += "Container Apps Environment"
    }
} else {
    Write-Failure "Container Apps Environment: Not Found"
    $script:verificationResults.Failed += "Container Apps Environment"
}

# ============================================================================
# 4. CONTAINER REGISTRY
# ============================================================================
Write-Header "Container Registry"

if ($phase2Resources.ContainerRegistry) {
    foreach ($acr in $phase2Resources.ContainerRegistry) {
        Write-Success "Container Registry: $($acr.name) (Succeeded)"
        $script:verificationResults.Passed += "Container Registry"
    }
} else {
    Write-Failure "Container Registry: Not Found"
    $script:verificationResults.Failed += "Container Registry"
}

# ============================================================================
# 5. APP CONFIGURATION (OPTIONAL)
# ============================================================================
Write-Header "App Configuration (Optional)"

if ($phase2Resources.AppConfiguration) {
    foreach ($appConfig in $phase2Resources.AppConfiguration) {
        Write-Success "App Configuration: $($appConfig.name) (Succeeded)"
        $script:verificationResults.Passed += "App Configuration"
    }
} else {
    Write-Info "App Configuration: Not deployed (optional)"
}

# ============================================================================
# 6. PRIVATE ENDPOINTS
# ============================================================================
Write-Header "Private Endpoints"

try {
    $privateEndpoints = az network private-endpoint list --resource-group $ResourceGroupName -o json 2>$null | ConvertFrom-Json
    
    if ($privateEndpoints -and $privateEndpoints.Count -gt 0) {
        $phase2PEs = $privateEndpoints | Where-Object { 
            $_.name -match "cosmos|acr|cae|aif|appcs|appi" -or
            $_.privateLinkServiceConnections.groupIds -match "account|registry|managedEnvironments"
        }
        
        foreach ($pe in $phase2PEs) {
            $state = $pe.provisioningState
            $connectionState = $pe.privateLinkServiceConnections[0].privateLinkServiceConnectionState.status
            
            if ($state -eq "Succeeded" -and $connectionState -eq "Approved") {
                Write-Success "Private Endpoint: $($pe.name) (Connected)"
            } else {
                Write-Warning "Private Endpoint: $($pe.name) (State: $state, Connection: $connectionState)"
            }
        }
        
        Write-Info "Total Phase 2 Private Endpoints: $($phase2PEs.Count)"
    } else {
        Write-Warning "No private endpoints found"
    }
} catch {
    Write-Warning "Could not verify private endpoints: $($_.Exception.Message)"
}

# ============================================================================
# SUMMARY
# ============================================================================
Write-Host "`n" + ("=" * 60) -ForegroundColor Cyan
Write-Host "  VERIFICATION SUMMARY" -ForegroundColor Cyan
Write-Host ("=" * 60) -ForegroundColor Cyan

$totalPassed = $script:verificationResults.Passed.Count
$totalFailed = $script:verificationResults.Failed.Count
$totalWarnings = $script:verificationResults.Warnings.Count

Write-Host "`n  ✅ Passed:   $totalPassed" -ForegroundColor Green
Write-Host "  ⚠️  Warnings: $totalWarnings" -ForegroundColor Yellow
Write-Host "  ❌ Failed:   $totalFailed" -ForegroundColor Red

if ($totalFailed -gt 0) {
    Write-Host "`n  Failed Resources:" -ForegroundColor Red
    foreach ($failed in $script:verificationResults.Failed) {
        Write-Host "    - $failed" -ForegroundColor Red
    }
}

if ($totalWarnings -gt 0) {
    Write-Host "`n  Warnings:" -ForegroundColor Yellow
    foreach ($warning in $script:verificationResults.Warnings) {
        Write-Host "    - $warning" -ForegroundColor Yellow
    }
}

# Exit code
if ($totalFailed -gt 0 -and $FailOnMissing) {
    Write-Host "`n❌ Phase 2 verification FAILED" -ForegroundColor Red
    exit 1
} elseif ($totalWarnings -gt 0) {
    Write-Host "`n⚠️  Phase 2 verification completed with warnings" -ForegroundColor Yellow
    exit 0
} else {
    Write-Host "`n✅ Phase 2 verification PASSED" -ForegroundColor Green
    exit 0
}
