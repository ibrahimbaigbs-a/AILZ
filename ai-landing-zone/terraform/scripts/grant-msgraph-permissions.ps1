<#
.SYNOPSIS
    [DEPRECATED] Grants Microsoft Graph API permissions to the AI Landing Zone managed identity.

.DESCRIPTION
    ⚠️ **DEPRECATED - NO LONGER REQUIRED** ⚠️
    
    This script was created to grant Microsoft Graph API permissions for automatic Bot Service
    app registration provisioning using the msgraph Terraform provider. However, after evaluating
    the msgraph provider v0.2.0 limitations (no OData filters, unreliable client secrets, raw JSON),
    we implemented a hybrid approach instead:
    
    **Current Implementation (Hybrid Approach):**
    - Users create app registrations manually (Azure Portal, CLI, or PowerShell)
    - Terraform validates App ID exists using Azure CLI before deployment
    - No Microsoft Graph API permissions required for the managed identity
    - Production-ready, reliable solution with clear error messages
    
    **This script is kept for:**
    1. Historical documentation of the automation attempt
    2. Future reference if msgraph provider improves (v1.0+ with full OData support)
    3. Understanding what permissions would be needed for full automation
    
    **For current deployment, you do NOT need to run this script.**
    
    See: docs/BOT_SERVICE_AUTOMATION_IMPLEMENTATION_PLAN.md for details on the hybrid approach.

    ---

    Original Script Purpose:
    This script grants the required Microsoft Graph API permissions to the managed identity
    used by the AI Landing Zone deployment pipeline. These permissions are required for
    automated Bot Service app registration provisioning and validation.

    Required Permissions Granted:
    - Application.Read.All: Read all applications in the tenant
    - Application.ReadWrite.OwnedBy: Create and manage applications owned by the managed identity

.PARAMETER ManagedIdentityName
    The name of the managed identity to grant permissions to.
    Default: id-ai-lz-dev-eus-000

.PARAMETER SubscriptionId
    The Azure subscription ID where the managed identity is deployed.
    If not provided, the current subscription context will be used.

.EXAMPLE
    .\grant-msgraph-permissions.ps1

.EXAMPLE
    .\grant-msgraph-permissions.ps1 -ManagedIdentityName "id-ai-lz-prod-eus-001" -SubscriptionId "00000000-0000-0000-0000-000000000000"

.NOTES
    Requirements:
    - PowerShell 7.0 or higher
    - Az.Accounts module installed
    - Az.Resources module installed
    - User must have Privileged Role Administrator or Global Administrator role
    - User must be authenticated to Azure (Connect-AzAccount)

    Author: AI Landing Zone Team
    Date: November 18, 2025
    Version: 1.0.0
#>

[CmdletBinding()]
param (
    [Parameter(Mandatory = $false)]
    [string]$ManagedIdentityName = "id-ai-lz-dev-eus-000",

    [Parameter(Mandatory = $false)]
    [string]$SubscriptionId
)

# Set strict error handling
$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

# Function to write colored output
function Write-ColorOutput {
    param(
        [string]$Message,
        [string]$Color = "White"
    )
    Write-Host $Message -ForegroundColor $Color
}

# Function to check required modules
function Test-RequiredModules {
    Write-ColorOutput "`n=== Checking Required Modules ===" -Color Cyan
    
    $requiredModules = @('Az.Accounts', 'Az.Resources')
    $missingModules = @()
    
    foreach ($module in $requiredModules) {
        if (Get-Module -ListAvailable -Name $module) {
            Write-ColorOutput "✅ Module '$module' is installed" -Color Green
        }
        else {
            Write-ColorOutput "❌ Module '$module' is NOT installed" -Color Red
            $missingModules += $module
        }
    }
    
    if ($missingModules.Count -gt 0) {
        Write-ColorOutput "`n⚠️  Missing required modules. Install them with:" -Color Yellow
        Write-ColorOutput "Install-Module -Name $($missingModules -join ', ') -Scope CurrentUser -Force" -Color Yellow
        throw "Missing required PowerShell modules"
    }
}

# Function to check authentication
function Test-AzureAuthentication {
    Write-ColorOutput "`n=== Checking Azure Authentication ===" -Color Cyan
    
    try {
        $context = Get-AzContext
        if ($null -eq $context) {
            Write-ColorOutput "❌ Not authenticated to Azure" -Color Red
            Write-ColorOutput "Please run: Connect-AzAccount" -Color Yellow
            throw "Not authenticated to Azure"
        }
        
        Write-ColorOutput "✅ Authenticated as: $($context.Account.Id)" -Color Green
        Write-ColorOutput "   Tenant: $($context.Tenant.Id)" -Color Gray
        Write-ColorOutput "   Subscription: $($context.Subscription.Name)" -Color Gray
        
        return $context
    }
    catch {
        throw "Failed to get Azure context: $_"
    }
}

# Function to set subscription context
function Set-SubscriptionContext {
    param([string]$SubId)
    
    if ($SubId) {
        Write-ColorOutput "`n=== Setting Subscription Context ===" -Color Cyan
        try {
            Set-AzContext -SubscriptionId $SubId | Out-Null
            Write-ColorOutput "✅ Switched to subscription: $SubId" -Color Green
        }
        catch {
            throw "Failed to set subscription context: $_"
        }
    }
}

# Function to get managed identity
function Get-ManagedIdentity {
    param([string]$Name)
    
    Write-ColorOutput "`n=== Finding Managed Identity ===" -Color Cyan
    Write-ColorOutput "Searching for: $Name" -Color Gray
    
    try {
        $managedIdentity = Get-AzADServicePrincipal -DisplayName $Name
        
        if ($null -eq $managedIdentity) {
            Write-ColorOutput "❌ Managed identity '$Name' not found" -Color Red
            throw "Managed identity not found"
        }
        
        Write-ColorOutput "✅ Found managed identity: $Name" -Color Green
        Write-ColorOutput "   Object ID: $($managedIdentity.Id)" -Color Gray
        Write-ColorOutput "   App ID: $($managedIdentity.AppId)" -Color Gray
        
        return $managedIdentity
    }
    catch {
        throw "Failed to get managed identity: $_"
    }
}

# Function to get Microsoft Graph service principal
function Get-GraphServicePrincipal {
    Write-ColorOutput "`n=== Getting Microsoft Graph Service Principal ===" -Color Cyan
    
    try {
        # Microsoft Graph App ID is always 00000003-0000-0000-c000-000000000000
        $graphSP = Get-AzADServicePrincipal -ApplicationId "00000003-0000-0000-c000-000000000000"
        
        if ($null -eq $graphSP) {
            throw "Microsoft Graph service principal not found in tenant"
        }
        
        Write-ColorOutput "✅ Found Microsoft Graph service principal" -Color Green
        Write-ColorOutput "   Object ID: $($graphSP.Id)" -Color Gray
        
        return $graphSP
    }
    catch {
        throw "Failed to get Microsoft Graph service principal: $_"
    }
}

# Function to get app role by value
function Get-AppRoleByValue {
    param(
        [object]$ServicePrincipal,
        [string]$RoleValue
    )
    
    $role = $ServicePrincipal.AppRole | Where-Object { $_.Value -eq $RoleValue }
    
    if ($null -eq $role) {
        throw "App role '$RoleValue' not found in service principal"
    }
    
    return $role
}

# Function to check if permission already exists
function Test-ExistingPermission {
    param(
        [string]$ServicePrincipalId,
        [string]$ResourceId,
        [string]$AppRoleId
    )
    
    try {
        $existingAssignments = Get-AzADServicePrincipalAppRoleAssignment -ServicePrincipalId $ServicePrincipalId
        
        $exists = $existingAssignments | Where-Object {
            $_.ResourceId -eq $ResourceId -and $_.AppRoleId -eq $AppRoleId
        }
        
        return ($null -ne $exists)
    }
    catch {
        return $false
    }
}

# Function to grant app role assignment
function Grant-AppRoleAssignment {
    param(
        [string]$ServicePrincipalId,
        [string]$ResourceId,
        [string]$AppRoleId,
        [string]$PermissionName
    )
    
    Write-ColorOutput "   Checking permission: $PermissionName" -Color Gray
    
    # Check if permission already exists
    if (Test-ExistingPermission -ServicePrincipalId $ServicePrincipalId -ResourceId $ResourceId -AppRoleId $AppRoleId) {
        Write-ColorOutput "   ⏭️  Permission '$PermissionName' already granted (skipping)" -Color Yellow
        return $false
    }
    
    try {
        New-AzADServicePrincipalAppRoleAssignment `
            -ServicePrincipalId $ServicePrincipalId `
            -ResourceId $ResourceId `
            -AppRoleId $AppRoleId | Out-Null
        
        Write-ColorOutput "   ✅ Granted permission: $PermissionName" -Color Green
        return $true
    }
    catch {
        Write-ColorOutput "   ❌ Failed to grant permission: $PermissionName" -Color Red
        throw "Failed to grant permission '$PermissionName': $_"
    }
}

# Function to grant Microsoft Graph permissions
function Grant-GraphPermissions {
    param(
        [object]$ManagedIdentitySP,
        [object]$GraphSP
    )
    
    Write-ColorOutput "`n=== Granting Microsoft Graph Permissions ===" -Color Cyan
    
    $permissionsGranted = 0
    
    # Define required permissions
    $requiredPermissions = @(
        @{
            Name        = "Application.Read.All"
            Description = "Read all applications in the tenant"
        },
        @{
            Name        = "Application.ReadWrite.OwnedBy"
            Description = "Create and manage applications owned by the managed identity"
        }
    )
    
    foreach ($permission in $requiredPermissions) {
        try {
            # Get the app role
            $appRole = Get-AppRoleByValue -ServicePrincipal $GraphSP -RoleValue $permission.Name
            
            # Grant the permission
            $granted = Grant-AppRoleAssignment `
                -ServicePrincipalId $ManagedIdentitySP.Id `
                -ResourceId $GraphSP.Id `
                -AppRoleId $appRole.Id `
                -PermissionName $permission.Name
            
            if ($granted) {
                $permissionsGranted++
            }
        }
        catch {
            Write-ColorOutput "⚠️  Error granting $($permission.Name): $_" -Color Red
            throw
        }
    }
    
    return $permissionsGranted
}

# Function to verify permissions
function Test-GrantedPermissions {
    param(
        [string]$ServicePrincipalId
    )
    
    Write-ColorOutput "`n=== Verifying Granted Permissions ===" -Color Cyan
    
    try {
        $assignments = Get-AzADServicePrincipalAppRoleAssignment -ServicePrincipalId $ServicePrincipalId
        
        if ($assignments.Count -eq 0) {
            Write-ColorOutput "⚠️  No permissions found" -Color Yellow
            return
        }
        
        Write-ColorOutput "Granted Permissions:" -Color Gray
        foreach ($assignment in $assignments) {
            Write-ColorOutput "   • $($assignment.AppRoleId)" -Color Gray
        }
    }
    catch {
        Write-ColorOutput "⚠️  Could not verify permissions: $_" -Color Yellow
    }
}

# Main execution
try {
    Write-ColorOutput "`n╔════════════════════════════════════════════════════════════════╗" -Color Cyan
    Write-ColorOutput "║  Grant Microsoft Graph Permissions to Managed Identity        ║" -Color Cyan
    Write-ColorOutput "║  AI Landing Zone - Bot Service Automation                     ║" -Color Cyan
    Write-ColorOutput "╚════════════════════════════════════════════════════════════════╝" -Color Cyan
    
    # Check prerequisites
    Test-RequiredModules
    $context = Test-AzureAuthentication
    
    # Set subscription context if provided
    Set-SubscriptionContext -SubId $SubscriptionId
    
    # Get managed identity
    $managedIdentitySP = Get-ManagedIdentity -Name $ManagedIdentityName
    
    # Get Microsoft Graph service principal
    $graphSP = Get-GraphServicePrincipal
    
    # Grant permissions
    $permissionsGranted = Grant-GraphPermissions -ManagedIdentitySP $managedIdentitySP -GraphSP $graphSP
    
    # Verify permissions
    Test-GrantedPermissions -ServicePrincipalId $managedIdentitySP.Id
    
    # Summary
    Write-ColorOutput "`n╔════════════════════════════════════════════════════════════════╗" -Color Green
    Write-ColorOutput "║                    ✅ SUCCESS                                   ║" -Color Green
    Write-ColorOutput "╚════════════════════════════════════════════════════════════════╝" -Color Green
    
    if ($permissionsGranted -gt 0) {
        Write-ColorOutput "`n✅ Granted $permissionsGranted new permission(s) to managed identity: $ManagedIdentityName" -Color Green
    }
    else {
        Write-ColorOutput "`n✅ All required permissions already granted to managed identity: $ManagedIdentityName" -Color Green
    }
    
    Write-ColorOutput "`nNext Steps:" -Color Cyan
    Write-ColorOutput "1. Verify permissions in Azure Portal:" -Color White
    Write-ColorOutput "   - Navigate to: Microsoft Entra ID > Enterprise Applications" -Color Gray
    Write-ColorOutput "   - Filter: Application type = Managed Identities" -Color Gray
    Write-ColorOutput "   - Search for: $ManagedIdentityName" -Color Gray
    Write-ColorOutput "   - Go to: Permissions > Check granted Microsoft Graph permissions" -Color Gray
    Write-ColorOutput "`n2. Proceed with Terraform deployment" -Color White
    Write-ColorOutput "   The managed identity can now provision app registrations for Bot Service" -Color Gray
    
    Write-ColorOutput "`n✨ Script completed successfully!" -Color Green
    
}
catch {
    Write-ColorOutput "`n╔════════════════════════════════════════════════════════════════╗" -Color Red
    Write-ColorOutput "║                    ❌ FAILED                                    ║" -Color Red
    Write-ColorOutput "╚════════════════════════════════════════════════════════════════╝" -Color Red
    
    Write-ColorOutput "`n❌ Error: $($_.Exception.Message)" -Color Red
    Write-ColorOutput "`nStack Trace:" -Color Yellow
    Write-ColorOutput $_.ScriptStackTrace -Color Gray
    
    Write-ColorOutput "`nTroubleshooting:" -Color Cyan
    Write-ColorOutput "1. Ensure you have Privileged Role Administrator or Global Administrator role" -Color White
    Write-ColorOutput "2. Verify you're authenticated: Connect-AzAccount" -Color White
    Write-ColorOutput "3. Check the managed identity exists: Get-AzADServicePrincipal -DisplayName '$ManagedIdentityName'" -Color White
    Write-ColorOutput "4. Ensure required modules are installed: Install-Module Az.Accounts, Az.Resources" -Color White
    
    exit 1
}
