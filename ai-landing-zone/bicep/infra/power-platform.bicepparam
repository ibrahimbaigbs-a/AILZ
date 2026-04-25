using './main.bicep'

// =====================================================================================================================
// AI Landing Zone - Power Platform Dedicated Network Configuration (Bicep)
// =====================================================================================================================
// This parameter file configures DEDICATED primary and secondary virtual networks exclusively for Power Platform
// environments with Network Injection support for Copilot Studio Agents using private endpoints.
//
// IMPORTANT: These virtual networks are completely INDEPENDENT from the main AI Landing Zone deployment.
// Use this configuration exclusively for Power Platform deployments requiring isolated network infrastructure.
// =====================================================================================================================

// NOTE: The following parameters can be overridden via GitHub workflow inputs:
//       - location: Workflow input 'location' (global deployment location)
//       - resourceGroupName: Workflow input 'resource-group-name'
//       - primaryVNetLocation: Workflow input 'primary-vnet-location'
//       - secondaryVNetLocation: Workflow input 'secondary-vnet-location'
//       - powerPlatformLocation: Workflow input 'power-platform-location' (geography-based: unitedstates, europe, asia, etc.)
// These defaults use Azure paired regions for high availability and disaster recovery (westus <-> eastus).

// ---------------------------------------------------------------------------------------------------------------------
// Deployment Toggles - Power Platform Dedicated Components Only
// ---------------------------------------------------------------------------------------------------------------------
param deployToggles = {
  // Network components - ENABLED for Power Platform
  virtualNetwork: true
  secondaryVirtualNetwork: true
  agentNsg: true
  peNsg: true

  // Power Platform components - ENABLED
  powerPlatformEnterprisePolicy: true

  // All other components - DISABLED (use main AI Landing Zone)
  acaEnvironmentNsg: false
  aiFoundryRbac: false // Disabled: AI Foundry not deployed in Power Platform config
  apiManagement: false
  apiManagementNsg: false
  appConfig: false
  appInsights: false
  applicationGateway: false
  applicationGatewayNsg: false
  applicationGatewayPublicIp: false
  bastionHost: false
  bastionNsg: false
  buildVm: false
  containerApps: false
  containerEnv: false
  containerRegistry: false
  cosmosDb: false
  devopsBuildAgentsNsg: false
  firewall: false
  groundingWithBingSearch: false
  fabricCapacity: false
  botService: false
  logicAppStandardPlan: false
  jumpVm: false
  jumpboxNsg: false
  keyVault: false
  logAnalytics: false
  searchService: false
  storageAccount: false
  wafPolicy: false
}

// ---------------------------------------------------------------------------------------------------------------------
// Global Configuration
// ---------------------------------------------------------------------------------------------------------------------
param primaryVNetLocation = 'westus' // Primary region for Power Platform VNet
param secondaryVNetLocation = 'eastus' // Paired region for DR (westus <-> eastus)

param resourceIds = {}

param flagPlatformLandingZone = true // Set to true to create private DNS zones

// ---------------------------------------------------------------------------------------------------------------------
// CAF Naming Configuration
// ---------------------------------------------------------------------------------------------------------------------
param namingConfiguration = {
  global: {
    workload: 'pp' // Power Platform abbreviation
    environment: 'dev'
    version: 'v1'
    instance: '001'
    forceLowercase: true
  }
  resources: {
    // Exclude soft-delete resources from CAF fixed naming to force random suffix fallback
    // Setting name = '' creates empty CAF name which triggers random suffix
    keyVault: {
      name: '' // Force random suffix fallback
    }
    appConfiguration: {
      name: '' // Force random suffix fallback
    }
    apiManagement: {
      name: '' // Force random suffix fallback
    }
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// Soft-Delete Naming Strategy (Production-Ready)
// ---------------------------------------------------------------------------------------------------------------------
// Controls random suffix for resources with soft-delete (APIM, App Config, Key Vault)
// Change this value (e.g., "v1" -> "v2" -> "v3") only when encountering soft-delete conflicts
// See: ai-landing-zone/docs/SOFT_DELETE_NAMING_STRATEGY.md
param softDeleteSuffixVersion = 'v1' // Initial version for Power Platform deployment

// ---------------------------------------------------------------------------------------------------------------------
// Tagging Configuration
// ---------------------------------------------------------------------------------------------------------------------
param tags = {
  Environment: 'Dev'
  Agent: 'Power Platform'
  Owner: 'POD 4'
  Workstream: 'Copilot Studio'
  Version: 'v1'
  Deployment: 'Power Platform Dedicated'
}

// ---------------------------------------------------------------------------------------------------------------------
// Virtual Network Configuration
// ---------------------------------------------------------------------------------------------------------------------
// NOTE: Virtual network and subnet configuration for Power Platform is managed through main.bicep's
// built-in VNet parameters. Dedicated subnets for Power Platform will be configured through the main
// deployment template's subnet definitions.
//
// For Power Platform Network Injection:
// - Primary VNet: Configure PowerPlatformSubnet in primary VNet subnets
// - Secondary VNet: Configure SecondaryPowerPlatformSubnet in secondary VNet subnets
// - NSG rules: Managed through agentNsg and peNsg deployment toggles (enabled above)
//
// Address space recommendations:
// - Primary VNet: 10.210.0.0/16 (avoids conflicts with main AI LZ 10.200.0.0/16)
// - Secondary VNet: 10.211.0.0/16 (paired region for DR)
// - PowerPlatformSubnet: /24 provides 251 usable IPs per region

// ---------------------------------------------------------------------------------------------------------------------
// Power Platform Enterprise Policy Configuration
// ---------------------------------------------------------------------------------------------------------------------
// Enterprise policy enforces Network Injection for Power Platform environments
// Automatically links to PowerPlatformSubnet and SecondaryPowerPlatformSubnet
// Per Microsoft official documentation: https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure
param powerPlatformEnterprisePolicyDefinition = {
  name: 'pp-enterprise-policy-dev-001'
  location: null // Will use primary deployment location
  tags: {
    Environment: 'Dev'
    Purpose: 'Power Platform Network Injection'
  }
  identity: {
    type: 'SystemAssigned'
  }
  // virtualNetworks configuration will be handled by main.bicep deployment logic
  // to automatically link PowerPlatformSubnet from primary and secondary VNets
}

// NOTE: Power Platform Environment deployment is not currently supported via this template.
// After deploying the enterprise policy, create Power Platform environments manually through
// the Power Platform Admin Center and link them to the deployed enterprise policy for Network Injection.
