using './main.bicep'

param deployToggles = {
  acaEnvironmentNsg: true
  agentNsg: true
  aiFoundryRbac: false // Disabled: AI Search not deployed in minimal config
  apiManagement: false
  apiManagementNsg: true
  appConfig: false
  appInsights: true
  // Application Gateway + WAF (Phase 5 - for public-facing applications)
  applicationGateway: false  // Not deployed in minimal config
  applicationGatewayNsg: false  // Not needed without Application Gateway
  applicationGatewayPublicIp: false  // Not needed without Application Gateway
  bastionHost: false
  bastionNsg: false
  buildVm: false
  containerApps: false
  containerEnv: false
  containerRegistry: false
  cosmosDb: false
  devopsBuildAgentsNsg: true
  firewall: true
  groundingWithBingSearch: false
  fabricCapacity: false
  botService: false
  logicAppStandardPlan: false
  powerPlatformEnterprisePolicy: false
  jumpVm: false
  jumpboxNsg: true
  keyVault: true
  logAnalytics: true
  peNsg: true
  searchService: false
  storageAccount: false
  virtualNetwork: true
  secondaryVirtualNetwork: false
  wafPolicy: false
}

// Virtual Network Address Space Configuration (Matches Terraform defaults)
param primaryVNetAddressSpace = '10.200.0.0/16'

param secondaryVNetAddressSpace = '10.201.0.0/16'

// Minimal deployment uses same subnet addressing as full deployment for consistency
param subnetAddressPrefixes = {
  agentSubnet: '10.200.0.0/27'
  privateEndpointSubnet: '10.200.4.0/22' // EXPANDED from /27 to /22 (1,024 IPs) for high-scale private endpoints
  bastionSubnet: '10.200.0.64/26'
  firewallSubnet: '10.200.0.128/26'
  appGatewaySubnet: '10.200.0.192/27'
  apimSubnet: '10.200.0.224/27'
  jumpboxSubnet: '10.200.96.0/20'
  acaEnvironmentSubnet: '10.200.128.0/23'
  devopsAgentsSubnet: '10.200.1.32/27'
  powerPlatformSubnet: '10.200.1.64/27'
  fabricIntegrationSubnet: '10.200.1.96/27'
  windows365Subnet: '10.200.112.0/20'
}

param secondarySubnetAddressPrefixes = {
  secondaryPrivateEndpointSubnet: '10.201.4.0/22' // EXPANDED from /27 to /22 for consistency
  secondaryPowerPlatformSubnet: '10.201.1.64/27'
  secondaryFabricIntegrationSubnet: '10.201.1.96/27'
}

param resourceIds = {}

param flagPlatformLandingZone = true

// Network Security Perimeter (NSP) Configuration for Log Analytics Workspace
// Provides granular public network access control following Microsoft best practices
// See: ai-landing-zone/docs/NETWORK_SECURITY_PERIMETER_IMPLEMENTATION_GUIDE.md
param networkSecurityPerimeterConfig = {
  // Access Mode: "Transition" (logs only, no blocking) or "Enforced" (blocks unauthorized traffic)
  // RECOMMENDATION: Use "Transition" for 30 days minimum, analyze logs, then move to "Enforced"
  accessMode: 'Transition'

  // Inbound Access Rules: Define allowed sources (leave empty in Transition mode)
  inboundAccessRules: []

  // Outbound Access Rules: Define allowed destinations (leave empty in Transition mode)
  outboundAccessRules: []

  // Diagnostic Logs: Enable access logging for Transition mode analysis
  enableDiagnosticLogs: true

  // Tags for NSP resources
  tags: {
    NSP: 'LogAnalyticsWorkspace'
    SecurityMode: 'Transition'
  }
}
