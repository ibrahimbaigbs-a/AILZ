#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Clean up stale Azure AD device registrations for VMSS instances.

.DESCRIPTION
    This script helps clean up Azure AD device registrations that are blocking
    VMSS instance Azure AD join operations. Common scenario: VMSS was deleted
    and recreated with the same computerNamePrefix, but Azure AD devices weren't
    automatically cleaned up.

    Error code -2145648526 ("Device successfully unjoined from Azure AD") indicates
    this cleanup is needed.

.PARAMETER ComputerNamePrefix
    The VMSS computerNamePrefix (e.g., "jmpumdcnd"). Can be found via:
    az vmss show --name <vmss-name> -g <rg> --query virtualMachineProfile.osProfile.computerNamePrefix

.PARAMETER DryRun
    If specified, only lists devices without deleting them (safe mode).

.EXAMPLE
    # List devices only (dry run)
    .\cleanup-azure-ad-devices.ps1 -ComputerNamePrefix "jmpumdcnd" -DryRun

.EXAMPLE
    # Delete devices matching prefix
    .\cleanup-azure-ad-devices.ps1 -ComputerNamePrefix "jmpumdcnd"

.NOTES
    Prerequisites:
    - Azure CLI installed and authenticated (az login)
    - Permissions to delete Azure AD devices (Cloud Device Administrator role)
    - Recommended: Use DryRun first to verify devices before deletion
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$ComputerNamePrefix,

    [Parameter(Mandatory = $false)]
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Write-Host "🔍 Searching for Azure AD devices with computerNamePrefix: $ComputerNamePrefix" -ForegroundColor Cyan

# Query Azure AD for devices matching the prefix
# Note: Graph API filter requires URL encoding for single quotes
$filter = "startswith(displayName,'$ComputerNamePrefix')"

Write-Host "   Filter: $filter" -ForegroundColor Gray

try {
    # Get devices using Microsoft Graph (via az ad device list)
    Write-Host "   Querying Azure AD..." -ForegroundColor Gray
    
    $devicesJson = az ad device list --filter $filter 2>&1
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "❌ Failed to query Azure AD devices" -ForegroundColor Red
        Write-Host "   Error: $devicesJson" -ForegroundColor Red
        Write-Host "   Tip: Ensure you have 'Cloud Device Administrator' role in Azure AD" -ForegroundColor Yellow
        exit 1
    }
    
    $devices = $devicesJson | ConvertFrom-Json
    
    if (-not $devices -or $devices.Count -eq 0) {
        Write-Host "✅ No Azure AD devices found matching prefix '$ComputerNamePrefix'" -ForegroundColor Green
        Write-Host "   This is expected if devices were already cleaned up or never registered." -ForegroundColor Gray
        exit 0
    }
    
    Write-Host "📋 Found $($devices.Count) device(s) matching prefix:" -ForegroundColor Yellow
    Write-Host ""
    
    $devices | ForEach-Object {
        Write-Host "   • $($_.displayName)" -ForegroundColor White
        Write-Host "     Device ID: $($_.deviceId)" -ForegroundColor Gray
        Write-Host "     Enabled: $($_.accountEnabled)" -ForegroundColor Gray
        Write-Host "     OS: $($_.operatingSystem) $($_.operatingSystemVersion)" -ForegroundColor Gray
        
        if ($_.approximateLastSignInDateTime) {
            Write-Host "     Last Sign-In: $($_.approximateLastSignInDateTime)" -ForegroundColor Gray
        }
        
        Write-Host ""
    }
    
    if ($DryRun) {
        Write-Host "🔒 DRY RUN MODE - No devices will be deleted" -ForegroundColor Cyan
        Write-Host "   Remove -DryRun parameter to delete these devices" -ForegroundColor Gray
        exit 0
    }
    
    Write-Host "⚠️  WARNING: You are about to delete $($devices.Count) Azure AD device(s)" -ForegroundColor Yellow
    Write-Host "   This action cannot be undone. Devices will need to rejoin Azure AD." -ForegroundColor Yellow
    Write-Host ""
    
    $confirmation = Read-Host "   Type 'DELETE' to confirm deletion"
    
    if ($confirmation -ne "DELETE") {
        Write-Host "❌ Deletion cancelled" -ForegroundColor Red
        exit 1
    }
    
    Write-Host ""
    Write-Host "🗑️  Deleting devices..." -ForegroundColor Cyan
    
    $successCount = 0
    $failureCount = 0
    
    foreach ($device in $devices) {
        Write-Host "   Deleting: $($device.displayName)..." -ForegroundColor Gray -NoNewline
        
        try {
            $null = az ad device delete --id $device.deviceId 2>&1
            
            if ($LASTEXITCODE -eq 0) {
                Write-Host " ✅" -ForegroundColor Green
                $successCount++
            }
            else {
                Write-Host " ❌" -ForegroundColor Red
                $failureCount++
            }
        }
        catch {
            Write-Host " ❌ Error: $_" -ForegroundColor Red
            $failureCount++
        }
    }
    
    Write-Host ""
    
    if ($failureCount -eq 0) {
        Write-Host "✅ Successfully deleted all $successCount device(s)" -ForegroundColor Green
        Write-Host "   VMSS instances should now be able to join Azure AD" -ForegroundColor Gray
    }
    else {
        Write-Host "⚠️  Deleted $successCount device(s), failed to delete $failureCount device(s)" -ForegroundColor Yellow
        Write-Host "   Review errors above and retry if needed" -ForegroundColor Gray
    }
    
    Write-Host ""
    Write-Host "📝 Next Steps:" -ForegroundColor Cyan
    Write-Host "   1. If softDeleteSuffixVersion wasn't bumped, update dev-full-phased.bicepparam:" -ForegroundColor White
    Write-Host "      Change: softDeleteSuffixVersion = 'v3'" -ForegroundColor Gray
    Write-Host "      To:     softDeleteSuffixVersion = 'v4'" -ForegroundColor Green
    Write-Host ""
    Write-Host "   2. Redeploy Phase 3 to recreate VMSS with new computerNamePrefix" -ForegroundColor White
    Write-Host ""
    Write-Host "   3. Monitor AADLoginForWindows extension status after deployment" -ForegroundColor White
    Write-Host "      az vmss extension list --vmss-name <name> -g <rg>" -ForegroundColor Gray
}
catch {
    Write-Host "❌ Unexpected error: $_" -ForegroundColor Red
    exit 1
}
