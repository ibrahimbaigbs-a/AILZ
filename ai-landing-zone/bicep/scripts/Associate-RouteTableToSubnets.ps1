<#
.SYNOPSIS
    Associates the firewall route table with compute subnets after initial deployment.

.DESCRIPTION
    Due to circular dependency constraints in Bicep (vnet -> firewall -> route table -> subnet),
    subnet route table associations cannot be completed in a single deployment pass.
    
    This script automates the association of the firewall route table with the following subnets:
    - agentSubnet (AI Foundry agents)
    - devopsAgentsSubnet (Build agents)
    - fabricIntegrationSubnet (Fabric/Logic Apps)
    - windows365Subnet (Cloud PCs) - CRITICAL for Windows 365 connectivity
    - acaEnvironmentSubnet (Container Apps)
    
    Terraform handles this natively via azurerm_subnet_route_table_association resource.
    Bicep requires this two-stage approach or manual configuration.

.PARAMETER ResourceGroupName
    The name of the resource group containing the virtual network and route table.

.PARAMETER VirtualNetworkName
    The name of the virtual network containing the subnets.

.PARAMETER RouteTableName
    The name of the route table to associate with subnets.
    Default: '{baseName}-firewall-rt'

.PARAMETER SubscriptionId
    Optional. The Azure subscription ID. If not provided, uses the current subscription.

.EXAMPLE
    .\Associate-RouteTableToSubnets.ps1 -ResourceGroupName "rg-ai-landing-zone" -VirtualNetworkName "vnet-ailz" -RouteTableName "ailz-firewall-rt"
    
    Associates the firewall route table with all compute subnets in the specified virtual network.

.NOTES
    Author: AI Landing Zone Team
    Version: 1.0.0
    Requires: Az.Network PowerShell module
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $true)]
    [string]$VirtualNetworkName,

    [Parameter(Mandatory = $true)]
    [string]$RouteTableName,

    [Parameter(Mandatory = $false)]
    [string]$SubscriptionId
)

#Requires -Modules Az.Network

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Set subscription context if provided
if ($SubscriptionId) {
    Write-Host "Setting subscription context to: $SubscriptionId" -ForegroundColor Cyan
    Set-AzContext -SubscriptionId $SubscriptionId | Out-Null
}

# Define target subnets for route table association
$targetSubnets = @(
    'agentSubnet',
    'devopsAgentsSubnet',
    'fabricIntegrationSubnet',
    'windows365Subnet',
    'acaEnvironmentSubnet'
)

Write-Host "==================================================================" -ForegroundColor Green
Write-Host "  Route Table Subnet Association Script" -ForegroundColor Green
Write-Host "==================================================================" -ForegroundColor Green
Write-Host ""

try {
    # Get virtual network
    Write-Host "📡 Retrieving virtual network: $VirtualNetworkName" -ForegroundColor Cyan
    $vnet = Get-AzVirtualNetwork -Name $VirtualNetworkName -ResourceGroupName $ResourceGroupName -ErrorAction Stop
    Write-Host "✅ Virtual network found: $($vnet.Id)" -ForegroundColor Green
    Write-Host ""

    # Get route table
    Write-Host "📡 Retrieving route table: $RouteTableName" -ForegroundColor Cyan
    $routeTable = Get-AzRouteTable -Name $RouteTableName -ResourceGroupName $ResourceGroupName -ErrorAction Stop
    Write-Host "✅ Route table found: $($routeTable.Id)" -ForegroundColor Green
    Write-Host ""

    # Associate route table with each target subnet
    $successCount = 0
    $skipCount = 0
    $errorCount = 0

    foreach ($subnetName in $targetSubnets) {
        Write-Host "🔄 Processing subnet: $subnetName" -ForegroundColor Yellow
        
        # Find subnet in virtual network
        $subnet = $vnet.Subnets | Where-Object { $_.Name -eq $subnetName }
        
        if ($null -eq $subnet) {
            Write-Host "   ⚠️  Subnet not found - skipping" -ForegroundColor DarkYellow
            $skipCount++
            continue
        }

        # Check if route table is already associated
        if ($subnet.RouteTable -and $subnet.RouteTable.Id -eq $routeTable.Id) {
            Write-Host "   ℹ️  Route table already associated - skipping" -ForegroundColor DarkCyan
            $skipCount++
            continue
        }

        try {
            # Associate route table with subnet
            $subnet.RouteTable = $routeTable
            $vnet | Set-AzVirtualNetwork -ErrorAction Stop | Out-Null
            
            Write-Host "   ✅ Successfully associated route table" -ForegroundColor Green
            $successCount++
        }
        catch {
            Write-Host "   ❌ Failed to associate route table: $_" -ForegroundColor Red
            $errorCount++
        }

        Write-Host ""
    }

    # Summary
    Write-Host "==================================================================" -ForegroundColor Green
    Write-Host "  Association Summary" -ForegroundColor Green
    Write-Host "==================================================================" -ForegroundColor Green
    Write-Host "✅ Successful associations: $successCount" -ForegroundColor Green
    Write-Host "ℹ️  Skipped (already associated or not found): $skipCount" -ForegroundColor Cyan
    if ($errorCount -gt 0) {
        Write-Host "❌ Failed associations: $errorCount" -ForegroundColor Red
    }
    Write-Host ""

    if ($errorCount -eq 0) {
        Write-Host "🎉 Route table association completed successfully!" -ForegroundColor Green
        Write-Host ""
        Write-Host "Next steps:" -ForegroundColor Cyan
        Write-Host "  1. Verify subnet route table associations in Azure Portal" -ForegroundColor White
        Write-Host "  2. Test Windows 365 Cloud PC provisioning" -ForegroundColor White
        Write-Host "  3. Verify firewall logs for routed traffic" -ForegroundColor White
    }
    else {
        Write-Host "⚠️  Route table association completed with errors. Please review output above." -ForegroundColor Yellow
        exit 1
    }
}
catch {
    Write-Host "❌ Script execution failed: $_" -ForegroundColor Red
    Write-Host "Stack trace: $($_.ScriptStackTrace)" -ForegroundColor Red
    exit 1
}
