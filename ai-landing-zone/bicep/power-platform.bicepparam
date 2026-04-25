using './power-platform.bicep'

// ==============================================================================
// Power Platform Dedicated Network Infrastructure Parameters
// ==============================================================================
// This parameters file configures the dedicated primary and secondary virtual
// networks for Power Platform environments with Network Injection support.
//
// IMPORTANT: This deployment is completely independent from the main AI Landing
// Zone deployment and requires a separate deployment workflow.
// ==============================================================================

// ------------------------------------------------------------------------------
// Resource Group Configuration
// ------------------------------------------------------------------------------
param resourceGroupName = 'rg-powerplatform-vnet-westus-dev-001'
param primaryVnetLocation = 'westus'
param secondaryVnetLocation = 'eastus'

// ------------------------------------------------------------------------------
// Feature Toggles
// ------------------------------------------------------------------------------
param deploySecondaryVirtualNetwork = true // Deploy secondary VNet for HA/DR
param deployNSGs = true // Deploy Network Security Groups
param deployNATGateways = true // Deploy NAT Gateways for outbound connectivity
param enableTelemetry = true // Enable telemetry for deployed resources

// ------------------------------------------------------------------------------
// Network Configuration - Primary Region (westus)
// ------------------------------------------------------------------------------
param primaryVnetAddressSpace = '10.210.0.0/16'
param primaryPowerPlatformSubnetPrefix = '10.210.1.0/24' // 251 usable IPs

// ------------------------------------------------------------------------------
// Network Configuration - Secondary Region (eastus)
// ------------------------------------------------------------------------------
param secondaryVnetAddressSpace = '10.211.0.0/16'
param secondaryPowerPlatformSubnetPrefix = '10.211.1.0/24' // 251 usable IPs

// ------------------------------------------------------------------------------
// NAT Gateway Configuration
// ------------------------------------------------------------------------------
param natGatewayIdleTimeoutInMinutes = 10 // Idle timeout for NAT Gateway connections

// ------------------------------------------------------------------------------
// Tags
// ------------------------------------------------------------------------------
param tags = {
  WorkloadName: 'PowerPlatform'
  DataClassification: 'Confidential'
  Criticality: 'High'
  BusinessUnit: 'IT'
  OpsCommitment: 'Platform Operations'
  OpsTeam: 'Cloud Platform Team'
  CostCenter: 'IT-Infrastructure'
  Owner: 'cloudplatform@contoso.com'
  Environment: 'Development'
  Compliance: 'CIS-Azure-2.0, MCSB'
}
