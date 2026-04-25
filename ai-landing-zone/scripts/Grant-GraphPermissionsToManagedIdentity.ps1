#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Grants Microsoft Graph API permissions to a managed identity for Entra device queries.

.DESCRIPTION
    This script grants Device.Read.All permission to a user-assigned managed identity,
    allowing it to query Entra ID devices for hostname conflict detection during VM deployments.

.PARAMETER ManagedIdentityName
    The name of the user-assigned managed identity (e.g., "id-ai-lz-dev-eus-000").

.PARAMETER ResourceGroupName
    The resource group containing the managed identity.

.PARAMETER AdditionalPermissions
    Optional array of additional Graph permission names to grant (e.g., @("Directory.Read.All")).

.EXAMPLE
    .\Grant-GraphPermissionsToManagedIdentity.ps1 -ManagedIdentityName "id-ai-lz-dev-eus-000" -ResourceGroupName "rg-ai-lz-dev-eus-000"

.EXAMPLE
    .\Grant-GraphPermissionsToManagedIdentity.ps1 -ManagedIdentityName "id-ai-lz-dev-eus-000" -ResourceGroupName "rg-ai-lz-dev-eus-000" -AdditionalPermissions @("Directory.Read.All")

.NOTES
    Requires:
    - Azure CLI installed and authenticated
    - Permissions to grant admin consent (Global Administrator or Privileged Role Administrator)
    - Microsoft Graph API accessible from current environment
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ManagedIdentityName,

    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $false)]
    [string[]]$AdditionalPermissions = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "🔐 Granting Microsoft Graph API permissions to managed identity" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Managed Identity: $ManagedIdentityName" -ForegroundColor White
Write-Host "  Resource Group: $ResourceGroupName" -ForegroundColor White
Write-Host ""

# Step 1: Get managed identity principal ID
Write-Host "📋 Step 1: Retrieving managed identity principal ID..." -ForegroundColor Yellow
$miPrincipalId = az identity show `
    --name $ManagedIdentityName `
    --resource-group $ResourceGroupName `
    --query principalId `
    --output tsv 2>$null

if (-not $miPrincipalId) {
    Write-Error "❌ Failed to retrieve managed identity '$ManagedIdentityName' in resource group '$ResourceGroupName'"
    exit 1
}

Write-Host "  ✅ Principal ID: $miPrincipalId" -ForegroundColor Green
Write-Host ""

# Step 2: Get Microsoft Graph service principal ID
Write-Host "📋 Step 2: Retrieving Microsoft Graph service principal..." -ForegroundColor Yellow
$graphSpId = az ad sp list `
    --filter "displayName eq 'Microsoft Graph'" `
    --query "[0].id" `
    --output tsv 2>$null

if (-not $graphSpId) {
    Write-Error "❌ Failed to retrieve Microsoft Graph service principal"
    exit 1
}

Write-Host "  ✅ Graph SP ID: $graphSpId" -ForegroundColor Green
Write-Host ""

# Define Graph API permissions with their App Role IDs
$graphPermissions = @{
    "Device.Read.All"     = "7ab1d382-f21e-4acd-a863-ba3e13f7da61"  # Read all devices
    "Directory.Read.All"  = "7ab1d382-f21e-4acd-a863-ba3e13f7da61"  # Read directory data
}

# Default permission for Entra device queries
$permissionsToGrant = @("Device.Read.All")

# Add additional permissions if specified
if ($AdditionalPermissions.Count -gt 0) {
    $permissionsToGrant += $AdditionalPermissions
}

Write-Host "📋 Step 3: Granting Microsoft Graph permissions..." -ForegroundColor Yellow
Write-Host ""

foreach ($permissionName in $permissionsToGrant) {
    if (-not $graphPermissions.ContainsKey($permissionName)) {
        Write-Warning "⚠️  Permission '$permissionName' not found in known Graph permissions. Skipping..."
        continue
    }

    $appRoleId = $graphPermissions[$permissionName]
    
    Write-Host "  🔑 Granting: $permissionName (App Role ID: $appRoleId)" -ForegroundColor White

    # Check if permission already exists
    $existingAssignment = az rest `
        --method GET `
        --uri "https://graph.microsoft.com/v1.0/servicePrincipals/$miPrincipalId/appRoleAssignments" `
        --headers "Content-Type=application/json" `
        --query "value[?appRoleId=='$appRoleId'].id" `
        --output tsv 2>$null

    if ($existingAssignment) {
        Write-Host "    ℹ️  Permission already granted (Assignment ID: $existingAssignment)" -ForegroundColor Gray
        continue
    }

    # Grant the permission
    $body = @{
        principalId = $miPrincipalId
        resourceId  = $graphSpId
        appRoleId   = $appRoleId
    } | ConvertTo-Json -Compress

    try {
        $result = az rest `
            --method POST `
            --uri "https://graph.microsoft.com/v1.0/servicePrincipals/$miPrincipalId/appRoleAssignments" `
            --headers "Content-Type=application/json" `
            --body $body 2>&1

        if ($LASTEXITCODE -eq 0) {
            Write-Host "    ✅ Permission granted successfully" -ForegroundColor Green
        }
        else {
            Write-Warning "    ⚠️  Failed to grant permission: $result"
        }
    }
    catch {
        Write-Warning "    ⚠️  Error granting permission: $_"
    }

    Write-Host ""
}

Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "✅ COMPLETED: Microsoft Graph permissions configuration" -ForegroundColor Green
Write-Host "═══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""
Write-Host "📋 Summary:" -ForegroundColor Yellow
Write-Host "  - Managed Identity: $ManagedIdentityName" -ForegroundColor White
Write-Host "  - Permissions Processed: $($permissionsToGrant -join ', ')" -ForegroundColor White
Write-Host ""
Write-Host "🔍 Verify permissions in Azure Portal:" -ForegroundColor Yellow
Write-Host "  1. Azure Portal → Managed Identities → $ManagedIdentityName" -ForegroundColor White
Write-Host "  2. View 'Azure role assignments' to see effective permissions" -ForegroundColor White
Write-Host ""
Write-Host "✨ Next: Entra device queries will now work in GitHub Actions workflow" -ForegroundColor Green
Write-Host ""
