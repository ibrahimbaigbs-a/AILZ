<#
.SYNOPSIS
    Grants Microsoft Graph API permissions to the AI Landing Zone managed identity for Entra ID domain join.

.DESCRIPTION
    This script grants the required Microsoft Graph API permissions to the managed identity
    used by the AI Landing Zone deployment pipeline. These permissions are required for
    the AADLoginForWindows extension to join VMs to Entra ID (Azure AD).

    Required Permissions Granted:
    - Device.ReadWrite.All: Register VMs as device objects in Entra ID
    - Directory.Read.All: Read directory information during join process

.PARAMETER ManagedIdentityName
    The name of the managed identity to grant permissions to.
    Default: id-ai-lz-dev-eus-000

.PARAMETER SubscriptionId
    The Azure subscription ID where the managed identity is deployed.
    If not provided, the current subscription context will be used.

.EXAMPLE
    .\grant-aad-join-permissions.ps1

.EXAMPLE
    .\grant-aad-join-permissions.ps1 -ManagedIdentityName "id-ai-lz-prod-eus-001" -SubscriptionId "00000000-0000-0000-0000-000000000000"

.NOTES
    Requirements:
    - PowerShell 7.0 or higher
    - Az.Accounts module installed
    - Az.Resources module installed
    - User must have Privileged Role Administrator or Global Administrator role
    - User must be authenticated to Azure (Connect-AzAccount)

    Author: AI Landing Zone Team
    Date: December 4, 2025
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
        Write-ColorOutput "`n❌ Missing required modules. Install them using:" -Color Red
        foreach ($module in $missingModules) {
            Write-ColorOutput "   Install-Module -Name $module -Scope CurrentUser" -Color Yellow
        }
        throw "Missing required PowerShell modules"
    }
}

# Function to test Azure authentication
function Test-AzureAuthentication {
    Write-ColorOutput "`n=== Checking Azure Authentication ===" -Color Cyan
    
    try {
        $context = Get-AzContext
        if (-not $context) {
            throw "Not authenticated to Azure"
        }
        
        Write-ColorOutput "✅ Authenticated as: $($context.Account.Id)" -Color Green
        Write-ColorOutput "   Tenant: $($context.Tenant.Id)" -Color Gray
        Write-ColorOutput "   Subscription: $($context.Subscription.Name)" -Color Gray
        
        return $context
    }
    catch {
        Write-ColorOutput "❌ Not authenticated to Azure. Run 'Connect-AzAccount' first." -Color Red
        throw "Azure authentication required"
    }
}

# Function to set subscription context
function Set-SubscriptionContext {
    param([string]$SubId)
    
    if ($SubId) {
        Write-ColorOutput "`n=== Setting Subscription Context ===" -Color Cyan
        Set-AzContext -SubscriptionId $SubId | Out-Null
        Write-ColorOutput "✅ Subscription set to: $SubId" -Color Green
    }
}

# Function to get managed identity
function Get-ManagedIdentity {
    param([string]$Name)
    
    Write-ColorOutput "`n=== Finding Managed Identity ===" -Color Cyan
    
    try {
        # Search for managed identity across all resource groups
        $identity = Get-AzUserAssignedIdentity | Where-Object { $_.Name -eq $Name }
        
        if (-not $identity) {
            throw "Managed identity '$Name' not found in subscription"
        }
        
        Write-ColorOutput "✅ Found managed identity: $($identity.Name)" -Color Green
        Write-ColorOutput "   Resource Group: $($identity.ResourceGroupName)" -Color Gray
        Write-ColorOutput "   Principal ID: $($identity.PrincipalId)" -Color Gray
        Write-ColorOutput "   Client ID: $($identity.ClientId)" -Color Gray
        
        # Get the service principal for this managed identity
        $sp = Get-AzADServicePrincipal -ObjectId $identity.PrincipalId
        
        if (-not $sp) {
            throw "Service principal not found for managed identity"
        }
        
        Write-ColorOutput "✅ Found service principal" -Color Green
        Write-ColorOutput "   Object ID: $($sp.Id)" -Color Gray
        Write-ColorOutput "   App ID: $($sp.AppId)" -Color Gray
        
        return $sp
    }
    catch {
        Write-ColorOutput "❌ Failed to find managed identity: $_" -Color Red
        throw
    }
}

# Function to get Microsoft Graph service principal
function Get-GraphServicePrincipal {
    Write-ColorOutput "`n=== Getting Microsoft Graph Service Principal ===" -Color Cyan
    
    try {
        # Microsoft Graph App ID is always 00000003-0000-0000-c000-000000000000
        $graphAppId = "00000003-0000-0000-c000-000000000000"
        $graphSP = Get-AzADServicePrincipal -ApplicationId $graphAppId
        
        if (-not $graphSP) {
            throw "Microsoft Graph service principal not found"
        }
        
        Write-ColorOutput "✅ Found Microsoft Graph service principal" -Color Green
        Write-ColorOutput "   Object ID: $($graphSP.Id)" -Color Gray
        
        return $graphSP
    }
    catch {
        Write-ColorOutput "❌ Failed to get Microsoft Graph service principal: $_" -Color Red
        throw
    }
}

# Function to grant a single permission
function Grant-GraphPermission {
    param(
        [string]$ServicePrincipalId,
        [string]$ResourceId,
        [string]$AppRoleId,
        [string]$PermissionName
    )
    
    try {
        # Check if permission is already granted
        $existingGrant = Get-AzADServicePrincipalAppRoleAssignment -ServicePrincipalId $ServicePrincipalId |
        Where-Object { $_.AppRoleId -eq $AppRoleId -and $_.ResourceId -eq $ResourceId }
        
        if ($existingGrant) {
            Write-ColorOutput "   ℹ️  Permission already granted: $PermissionName" -Color Yellow
            return $false
        }
        
        # Grant the permission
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

# Function to grant Microsoft Graph permissions for AAD join
function Grant-GraphPermissions {
    param(
        [object]$ManagedIdentitySP,
        [object]$GraphSP
    )
    
    Write-ColorOutput "`n=== Granting Microsoft Graph Permissions for AAD Join ===" -Color Cyan
    
    $permissionsGranted = 0
    
    # Define required permissions for AADLoginForWindows extension
    $requiredPermissions = @(
        @{
            Name        = "Device.ReadWrite.All"
            Description = "Register VMs as device objects in Entra ID"
            AppRoleId   = "1138cb37-bd11-4084-a2b7-9f71582aeddb"
        },
        @{
            Name        = "Directory.Read.All"
            Description = "Read directory information during join process"
            AppRoleId   = "7ab1d382-f21e-4acd-a863-ba3e13f7da61"
        }
    )
    
    foreach ($permission in $requiredPermissions) {
        Write-ColorOutput "`nGranting: $($permission.Name)" -Color Cyan
        Write-ColorOutput "Purpose: $($permission.Description)" -Color Gray
        
        $wasGranted = Grant-GraphPermission `
            -ServicePrincipalId $ManagedIdentitySP.Id `
            -ResourceId $GraphSP.Id `
            -AppRoleId $permission.AppRoleId `
            -PermissionName $permission.Name
        
        if ($wasGranted) {
            $permissionsGranted++
        }
    }
    
    return $permissionsGranted
}

# Function to verify granted permissions
function Test-GrantedPermissions {
    param([string]$ServicePrincipalId)
    
    Write-ColorOutput "`n=== Verifying Granted Permissions ===" -Color Cyan
    
    try {
        $assignments = Get-AzADServicePrincipalAppRoleAssignment -ServicePrincipalId $ServicePrincipalId
        
        # Expected permission IDs
        $expectedPermissions = @{
            "1138cb37-bd11-4084-a2b7-9f71582aeddb" = "Device.ReadWrite.All"
            "7ab1d382-f21e-4acd-a863-ba3e13f7da61" = "Directory.Read.All"
        }
        
        $foundPermissions = @{}
        
        foreach ($assignment in $assignments) {
            if ($expectedPermissions.ContainsKey($assignment.AppRoleId)) {
                $permName = $expectedPermissions[$assignment.AppRoleId]
                $foundPermissions[$assignment.AppRoleId] = $permName
                Write-ColorOutput "✅ Verified: $permName" -Color Green
            }
        }
        
        # Check for missing permissions
        $missingPermissions = @()
        foreach ($permId in $expectedPermissions.Keys) {
            if (-not $foundPermissions.ContainsKey($permId)) {
                $missingPermissions += $expectedPermissions[$permId]
            }
        }
        
        if ($missingPermissions.Count -gt 0) {
            Write-ColorOutput "`n⚠️  Warning: Some permissions are missing:" -Color Yellow
            foreach ($perm in $missingPermissions) {
                Write-ColorOutput "   - $perm" -Color Yellow
            }
            return $false
        }
        
        Write-ColorOutput "`n✅ All required permissions are granted and verified" -Color Green
        return $true
    }
    catch {
        Write-ColorOutput "❌ Failed to verify permissions: $_" -Color Red
        throw
    }
}

# Main execution
try {
    Write-ColorOutput "`n╔════════════════════════════════════════════════════════════════╗" -Color Cyan
    Write-ColorOutput "║  Grant Microsoft Graph Permissions for Entra ID Domain Join  ║" -Color Cyan
    Write-ColorOutput "║  AI Landing Zone - AADLoginForWindows Extension              ║" -Color Cyan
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
    $verified = Test-GrantedPermissions -ServicePrincipalId $managedIdentitySP.Id
    
    # Summary
    Write-ColorOutput "`n╔════════════════════════════════════════════════════════════════╗" -Color Cyan
    if ($permissionsGranted -gt 0 -and $verified) {
        Write-ColorOutput "║                    ✅ SUCCESS                                   ║" -Color Green
    }
    elseif ($permissionsGranted -eq 0 -and $verified) {
        Write-ColorOutput "║              ✅ ALREADY CONFIGURED                              ║" -Color Green
    }
    else {
        Write-ColorOutput "║                 ⚠️  PARTIAL SUCCESS                            ║" -Color Yellow
    }
    Write-ColorOutput "╚════════════════════════════════════════════════════════════════╝" -Color Cyan
    
    if ($permissionsGranted -gt 0) {
        Write-ColorOutput "`n📊 Summary:" -Color Cyan
        Write-ColorOutput "   - Permissions granted: $permissionsGranted" -Color White
        Write-ColorOutput "   - Managed Identity: $ManagedIdentityName" -Color White
        Write-ColorOutput "   - Status: Ready for AAD domain join" -Color Green
    }
    else {
        Write-ColorOutput "`n📊 Summary:" -Color Cyan
        Write-ColorOutput "   - All required permissions were already granted" -Color White
        Write-ColorOutput "   - Managed Identity: $ManagedIdentityName" -Color White
        Write-ColorOutput "   - Status: Ready for AAD domain join" -Color Green
    }
    
    Write-ColorOutput "`n💡 Next Steps:" -Color Cyan
    Write-ColorOutput "   1. Deploy or update the AI Landing Zone infrastructure" -Color White
    Write-ColorOutput "   2. AADLoginForWindows extension will use these permissions" -Color White
    Write-ColorOutput "   3. VMs will automatically join to Entra ID during deployment" -Color White
    
    Write-ColorOutput "`n✅ Script completed successfully`n" -Color Green
}
catch {
    Write-ColorOutput "`n╔════════════════════════════════════════════════════════════════╗" -Color Red
    Write-ColorOutput "║                      ❌ FAILED                                  ║" -Color Red
    Write-ColorOutput "╚════════════════════════════════════════════════════════════════╝" -Color Red
    
    Write-ColorOutput "`n❌ Error: $_" -Color Red
    Write-ColorOutput "`n📋 Troubleshooting:" -Color Yellow
    Write-ColorOutput "   1. Ensure you are authenticated: Connect-AzAccount" -Color White
    Write-ColorOutput "   2. Verify you have Global Administrator or Privileged Role Administrator role" -Color White
    Write-ColorOutput "   3. Check the managed identity name is correct: $ManagedIdentityName" -Color White
    Write-ColorOutput "   4. Verify the subscription ID (if provided): $SubscriptionId" -Color White
    
    Write-ColorOutput "`n🔗 For more help, see: ai-landing-zone/docs/JUMPBOX_AAD_JOIN_PERMISSIONS.md`n" -Color Cyan
    
    exit 1
}
