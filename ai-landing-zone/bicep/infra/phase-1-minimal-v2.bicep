metadata name = 'AI/ML Landing Zone - Phase 1 (Minimal with CAF Naming)'
metadata description = 'Phase 1: Core Infrastructure with CAF naming and tagging. VNet, AI Search, Storage, Key Vault, Log Analytics.'

targetScope = 'resourceGroup'

// ============================================================================
// TYPE IMPORTS
// ============================================================================

import {
  cafNamingConfigurationType
  tagsType
  networkSecurityPerimeterConfigType
} from './common/types.bicep'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Required. Per-service deployment toggles.')
param deployToggles object = {
  virtualNetwork: true
  logAnalytics: true
  diagnosticSettings: true
  keyVault: true
  storageAccount: true
  searchService: true
  aiFoundryRbac: true
  appInsights: true
  privateDnsZones: true // Deploy Private DNS Zones for private endpoints
  createDnsVnetLinks: true // Create VNet links for DNS zones
  privateEndpoints: true // Deploy private endpoints for Phase 1 services
}

@description('Optional. Controls whether to deploy the Virtual Network resource itself. Defaults to deployToggles.virtualNetwork. Used by the phased workflow to avoid re-deploying the VNet after enabling HSPE.')
param deployVirtualNetwork bool = deployToggles.virtualNetwork

@description('Optional. Controls whether to deploy Private Endpoints in this run. Defaults to deployToggles.privateEndpoints. Used by the phased workflow to defer Private Endpoints (including AMPLS) until HSPE is enabled.')
param deployPrivateEndpoints bool = deployToggles.privateEndpoints

@description('Optional. When true, deploys a dedicated subnet for the Azure Monitor Private Link Scope (AMPLS) private endpoint. Useful when the general Private Endpoint subnet is at/near platform scale constraints and AMPLS PE fails with SubnetIsFull.')
param deployAmplsPrivateEndpointSubnet bool = false

@description('Optional. Enable Microsoft Defender for Cloud subscription-level monitoring (AI, Storage, Container Registry, Key Vault).')
param enableDefenderForAI bool = true

@description('Optional. CIDR address prefix for the dedicated AMPLS private endpoint subnet. Only used when deployAmplsPrivateEndpointSubnet is true.')
param amplsPrivateEndpointSubnetAddressPrefix string = ''

@description('Optional. Application Insights instances map. Supports multiple instances (e.g., frontend and backend) with per-instance settings.')
param appInsightsDefinitions object = {
  frontend: {
    deploy: true
    applicationType: 'web'
    retentionInDays: 90
    samplingPercentage: 100
    disableIpMasking: false
    disableLocalAuth: false
    tags: {}
  }
  backend: {
    deploy: true
    applicationType: 'other'
    retentionInDays: 90
    samplingPercentage: 100
    disableIpMasking: false
    disableLocalAuth: false
    tags: {}
  }
}

@description('Optional. Azure region for Phase 1 resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Optional. CAF naming configuration with global settings and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType

@description('Optional. Tags to apply to all deployed resources.')
param tags tagsType = {}

@description('Optional. Subnet address prefixes configuration. Allows per-subnet CIDR override.')
param subnetAddressPrefixes object = {
  agentSubnet: '10.203.0.0/27'
  privateEndpointSubnet: '10.203.4.0/22' // EXPANDED from /27 to /22 (1,024 IPs) for high-scale private endpoints
  bastionSubnet: '10.203.0.64/26'
  firewallSubnet: '10.203.0.128/26'
  appGatewaySubnet: '10.203.0.192/27'
  apimSubnet: '10.203.0.224/27'
  jumpboxSubnet: '10.203.96.0/20'
  acaEnvironmentSubnet: '10.203.128.0/23'
  devopsAgentsSubnet: '10.203.1.32/27'
  fabricIntegrationSubnet: '10.203.1.96/27'
  windows365Subnet: '10.203.112.0/20'
  // PenTestSubnet: no route table — required for JIT to inject Allow rules via NSG (not Firewall DNAT).
  // Resolves: InvalidFirewallResource JIT error when Azure Firewall is Firewall Policy-managed.
  penTestSubnet: '10.203.160.0/20'
}

@description('Optional. Virtual Network address space in CIDR notation.')
param primaryVNetAddressSpace string = '10.203.0.0/16'

@description('Optional. Soft-delete suffix version for resources with soft-delete (Key Vault, App Config, APIM). Change only when encountering soft-delete conflicts.')
param softDeleteSuffixVersion string = 'v11'

@description('Optional. Network Security Perimeter configuration for Log Analytics Workspace. Provides granular public network access control.')
param networkSecurityPerimeterConfig networkSecurityPerimeterConfigType?

@description('Optional. Security Group Object IDs to grant Key Vault and App Configuration access. When specified, these groups receive Key Vault Secrets User role and App Configuration Data Reader/Owner roles.')
param securityGroupObjectIds array = []

@description('Optional. Performance configuration for Azure services. Enables high-performance defaults for AI Search, Cosmos DB, and Container Apps.')
param performanceConfiguration object = {
  aiSearch: {
    sku: 'standard'
    replicaCount: 3           // 3+ replicas required for 99.9% SLA
    partitionCount: 1
    semanticSearch: 'standard' // Enable semantic ranking (included in standard SKU pricing)
    hostingMode: 'default'
  }
}

// ============================================================================
// CAF NAMING MODULE
// ============================================================================

// Define Phase 1 resource descriptors for CAF naming
// NOTE: Storage Account and Key Vault excluded due to 24-character limit (handled separately below)
var phase1NamingDescriptors = [
  { alias: 'virtualNetwork', prefix: '', abbreviation: 'vnet', component: '', fallback: 'vnet-${location}-phase1' }
  { alias: 'logAnalytics', prefix: '', abbreviation: 'log', component: '', fallback: 'log-${location}-phase1' }
  { alias: 'searchService', prefix: '', abbreviation: 'srch', component: '', fallback: 'srch-${location}-phase1' }
  { alias: 'azureMonitorPrivateLinkScope', prefix: '', abbreviation: 'ampls', component: '', fallback: 'ampls-${location}-phase1' }
]

// ============================================================================
// LENGTH-CONSTRAINED RESOURCE NAMING (24-character limit)
// ============================================================================
// Storage Account and Key Vault both have 24-character Azure naming limit
// CAF pattern (kv-ailz-int-1-9-4-eus2-001) exceeds this limit
// Solution: Short deterministic pattern with truncation + random suffix

var workloadShort = substring(
  namingConfiguration.?global.?workload ?? 'ailz',
  0,
  min(length(namingConfiguration.?global.?workload ?? 'ailz'), 4)
)
var envShort = substring(
  namingConfiguration.?global.?environment ?? 'dev',
  0,
  min(length(namingConfiguration.?global.?environment ?? 'dev'), 3)
)
var randomSuffix = substring(uniqueString(resourceGroup().id, softDeleteSuffixVersion), 0, 8)

// Storage Account: st<workload><env><random> (e.g., stailzint7x9k4m2p = 17 chars)
var storageAccountNameFromConfig = namingConfiguration.?resources.?storageAccount.?name ?? ''
var storageAccountNameGenerated = 'st${toLower(workloadShort)}${toLower(envShort)}${randomSuffix}'
var storageAccountNameFinal = !empty(storageAccountNameFromConfig)
  ? storageAccountNameFromConfig
  : storageAccountNameGenerated

// Key Vault: kv-<workload>-<env>-<random> (e.g., kv-ailz-int-7x9k4m2p = 21 chars)
var keyVaultNameFromConfig = namingConfiguration.?resources.?keyVault.?name ?? ''
var keyVaultNameGenerated = 'kv-${toLower(workloadShort)}-${toLower(envShort)}-${randomSuffix}'
var keyVaultNameFinal = !empty(keyVaultNameFromConfig) ? keyVaultNameFromConfig : keyVaultNameGenerated

module cafNaming './helpers/caf-naming/main.bicep' = {
  name: 'cafNaming-phase1-deployment'
  params: {
    baseName: namingConfiguration.?global.?workload ?? 'ailz'
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: {}
    defaultTags: tags
    resourceDescriptors: phase1NamingDescriptors
  }
}

// ============================================================================
// MICROSOFT DEFENDER FOR CLOUD (SUBSCRIPTION-LEVEL SECURITY)
// ============================================================================

// Deploy Microsoft Defender for AI, Storage, Container Registry, and Key Vault at subscription level
// This provides automated vulnerability scanning, threat detection, and compliance monitoring
module defenderModule './components/defender/main.bicep' = if (enableDefenderForAI) {
  name: 'defender-phase1-${uniqueString(resourceGroup().id)}'
  scope: subscription()
  params: {
    enableDefenderForAI: enableDefenderForAI
    enableDefenderForKeyVault: deployToggles.keyVault
  }
}

// ============================================================================
// VARIABLES
// ============================================================================

// Extract CAF-generated names from the naming helper module
var networkAliasList = cafNaming.outputs.resourceAliases
var networkNameList = cafNaming.outputs.resourceNames

// Create index mapping for name lookups (only for CAF-named resources)
var networkAliasIndex = {
  virtualNetwork: indexOf(networkAliasList, 'virtualNetwork')
  logAnalytics: indexOf(networkAliasList, 'logAnalytics')
  searchService: indexOf(networkAliasList, 'searchService')
  azureMonitorPrivateLinkScope: indexOf(networkAliasList, 'azureMonitorPrivateLinkScope')
}

// CAF-generated resource names (VNet, Log Analytics, AI Search)
var vnetName = networkAliasIndex.virtualNetwork >= 0
  ? networkNameList[networkAliasIndex.virtualNetwork]
  : 'vnet-${location}-fallback'
var lawName = networkAliasIndex.logAnalytics >= 0
  ? networkNameList[networkAliasIndex.logAnalytics]
  : 'log-${location}-fallback'
var searchName = networkAliasIndex.searchService >= 0
  ? networkNameList[networkAliasIndex.searchService]
  : 'srch-${location}-fallback'

// Azure Monitor Private Link Scope (AMPLS)
var azureMonitorPrivateLinkScopeName = networkAliasIndex.azureMonitorPrivateLinkScope >= 0
  ? networkNameList[networkAliasIndex.azureMonitorPrivateLinkScope]
  : 'ampls-${location}-fallback'

// Application Insights naming and defaults (frontend + backend)
var appInsightsBaseName = 'appi-${toLower(workloadShort)}-${toLower(envShort)}-${location}'
var appInsightsDefaults = {
  deploy: true
  name: ''
  applicationType: 'other'
  retentionInDays: 90
  samplingPercentage: 100
  disableIpMasking: false
  disableLocalAuth: false
  tags: {}
}

var appInsightsConfigList = [
  for appInsight in items(appInsightsDefinitions): {
    key: appInsight.key
    deploy: bool((union(appInsightsDefaults, appInsight.value ?? {})).deploy)
    nameOverride: (union(appInsightsDefaults, appInsight.value ?? {})).name ?? ''
    name: !empty((union(appInsightsDefaults, appInsight.value ?? {})).name ?? '')
      ? (union(appInsightsDefaults, appInsight.value ?? {})).name
      : format('{0}-{1}', appInsightsBaseName, appInsight.key)
    applicationType: (union(appInsightsDefaults, appInsight.value ?? {})).applicationType
    retentionInDays: (union(appInsightsDefaults, appInsight.value ?? {})).retentionInDays
    samplingPercentage: (union(appInsightsDefaults, appInsight.value ?? {})).samplingPercentage
    disableIpMasking: (union(appInsightsDefaults, appInsight.value ?? {})).disableIpMasking
    disableLocalAuth: (union(appInsightsDefaults, appInsight.value ?? {})).disableLocalAuth
    tags: (union(appInsightsDefaults, appInsight.value ?? {})).tags ?? {}
  }
]

var deployAppInsights = (deployToggles.appInsights ?? false) && (deployToggles.logAnalytics ?? false)

// Azure Monitor Private Link Scope is required to enforce private ingestion/query for App Insights + Log Analytics.
// Default to enabled for backward compatibility, but allow opt-out for phased/2-stage deployments.
var deployAzureMonitorPrivateLinkScope = (deployToggles.?azureMonitorPrivateLinkScope ?? true) && deployPrivateEndpoints && deployToggles.privateDnsZones && deployToggles.virtualNetwork && deployAppInsights

// Enable Azure Monitor Diagnostic Settings (resource logs/metrics) only when
// Log Analytics is deployed in this phase.
var enableDiagnosticSettings = (deployToggles.?diagnosticSettings ?? true) && (deployToggles.logAnalytics ?? false)

// Diagnostic Settings targets
var vnetDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${vnetName}'
    workspaceResourceId: logAnalytics!.outputs.resourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: [
      {
        categoryGroup: 'allLogs'
      }
    ]
    metricCategories: [
      {
        category: 'AllMetrics'
      }
    ]
  }
] : []

var keyVaultDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${kvName}'
    workspaceResourceId: logAnalytics!.outputs.resourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: [
      {
        categoryGroup: 'allLogs'
      }
    ]
    metricCategories: [
      {
        category: 'AllMetrics'
      }
    ]
  }
] : []

// Storage diagnostic categories vary; use a conservative default that matches
// the Terraform baseline (Transaction metrics) and avoid invalid log categories.
var storageDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${storageName}'
    workspaceResourceId: logAnalytics!.outputs.resourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: []
    metricCategories: [
      {
        category: 'Transaction'
      }
    ]
  }
] : []

var aiSearchDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${searchName}'
    workspaceResourceId: logAnalytics!.outputs.resourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: [
      {
        categoryGroup: 'allLogs'
      }
    ]
    metricCategories: [
      {
        category: 'AllMetrics'
      }
    ]
  }
] : []

// Length-constrained resources use pre-calculated names (24-char limit enforcement)
var storageName = storageAccountNameFinal
var kvName = keyVaultNameFinal

// Safe naming values
var namingGlobal = namingConfiguration.?global ?? {}
var ncWorkload = namingGlobal.?workload ?? ''
var ncEnvironment = namingGlobal.?environment ?? ''
var ncInstance = namingGlobal.?instance ?? ''

// Private Endpoint subnet names (CAF pattern)
var peSubnetName = 'snet-pe-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
var amplsPeSubnetName = 'snet-pe-ampls-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
var useDedicatedAmplsPeSubnet = deployAmplsPrivateEndpointSubnet && !empty(amplsPrivateEndpointSubnetAddressPrefix)

// ============================================================================
// 1. VIRTUAL NETWORK
// ============================================================================

// Base subnets (always deployed)
var baseSubnets = [
  {
    name: 'snet-agent-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.agentSubnet
    // AI Foundry CapabilityHost requires subnet delegation to Microsoft.App/environments
    // This enables serverless compute for AI agents within the virtual network
    delegation: 'Microsoft.App/environments'
  }
  {
    name: peSubnetName
    addressPrefix: subnetAddressPrefixes.privateEndpointSubnet
    // HSPE compatibility: when high scale private endpoints are enabled on the VNet,
    // this must be Enabled or RouteTableEnabled (Disabled is rejected by ARM).
    privateEndpointNetworkPolicies: 'RouteTableEnabled'
  }
  {
    name: 'AzureBastionSubnet' // System-defined name - CANNOT be changed per Microsoft requirements
    addressPrefix: subnetAddressPrefixes.bastionSubnet
  }
  {
    name: 'AzureFirewallSubnet' // System-defined name - CANNOT be changed per Microsoft requirements
    addressPrefix: subnetAddressPrefixes.firewallSubnet
  }
  {
    name: 'snet-appgw-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.appGatewaySubnet
  }
  {
    name: 'snet-apim-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.apimSubnet
  }
  {
    name: 'snet-jumpbox-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.jumpboxSubnet
  }
  {
    name: 'snet-aca-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.acaEnvironmentSubnet
    // Container Apps Environment subnet requires delegation to Microsoft.App/environments.
    // NOTE: VNet module subnet schema uses `delegation` (string), not the ARM `delegations` array.
    delegation: 'Microsoft.App/environments'
  }
  {
    name: 'snet-devops-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.devopsAgentsSubnet
  }
  {
    name: 'snet-fabric-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.fabricIntegrationSubnet
  }
]

// Optional dedicated subnet for Azure Monitor Private Link Scope (AMPLS) private endpoint.
// This avoids concentrating all private endpoints (including AMPLS) into the shared PE subnet.
var amplsPrivateEndpointSubnet = [
  {
    name: amplsPeSubnetName
    addressPrefix: amplsPrivateEndpointSubnetAddressPrefix
    privateEndpointNetworkPolicies: 'RouteTableEnabled'
  }
]

// Windows 365 subnet (conditional based on toggle)
var windows365Subnet = [
  {
    name: 'snet-w365-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.windows365Subnet
  }
]

// PenTest subnet — no route table so JIT can inject NSG rules directly.
// VMs in this subnet are compatible with Microsoft Defender for Cloud JIT VM Access.
// Azure Firewall Policy (Firewall Manager) mode blocks JIT DNAT injection (InvalidFirewallResource);
// omitting the route table forces JIT to use NSG-rule injection instead, which is fully supported.
var penTestSubnet = [
  {
    name: 'snet-pentest-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}'
    addressPrefix: subnetAddressPrefixes.?penTestSubnet ?? '10.203.160.0/20'
  }
]

// Combine subnets based on deployment toggles
var allSubnets = concat(
  baseSubnets,
  useDedicatedAmplsPeSubnet ? amplsPrivateEndpointSubnet : [],
  (deployToggles.windows365 ?? false) ? windows365Subnet : [],
  (deployToggles.?penTest ?? false) ? penTestSubnet : []
)

module vnet './wrappers/avm.res.network.virtual-network.bicep' = if (deployVirtualNetwork) {
  name: 'vnet-deployment'
  params: {
    vnet: {
      name: vnetName
      location: location
      tags: tags
      addressPrefixes: [primaryVNetAddressSpace]
      subnets: allSubnets
      diagnosticSettings: vnetDiagnosticSettings
    }
  }
}

// If the VNet is NOT being redeployed (phased workflow FULL run), ensure the optional AMPLS subnet exists.
module amplsPrivateEndpointSubnetDeployment './helpers/deploy-subnets-to-vnet/main.bicep' = if (useDedicatedAmplsPeSubnet && deployToggles.virtualNetwork && !deployVirtualNetwork) {
  name: 'ampls-pe-subnet'
  params: {
    existingVNetName: vnetName
    preserveExisting: false
    subnets: amplsPrivateEndpointSubnet
  }
}

// If the VNet is NOT being redeployed and the penTest toggle is enabled, ensure penTestSubnet exists.
// This handles the re-run scenario where the VNet already exists but penTestSubnet was not yet created
// (e.g., penTest toggle was added after Phase 4 had already associated route tables on other subnets).
module penTestSubnetDeployment './helpers/deploy-subnets-to-vnet/main.bicep' = if ((deployToggles.?penTest ?? false) && !deployVirtualNetwork) {
  name: 'pentest-subnet'
  params: {
    existingVNetName: vnetName
    preserveExisting: false
    subnets: penTestSubnet
  }
}

// ============================================================================
// 2. LOG ANALYTICS WORKSPACE
// ============================================================================

module logAnalytics 'br/public:avm/res/operational-insights/workspace:0.9.1' = if (deployToggles.logAnalytics) {
  name: 'law-deployment'
  params: {
    name: lawName
    location: location
    tags: tags
  }
}

// ============================================================================
// 2a. APPLICATION INSIGHTS (FRONTEND + BACKEND)
// ============================================================================

module appInsights './wrappers/avm.res.insights.component.bicep' = [
  for appInsight in appInsightsConfigList: if (deployAppInsights && appInsight.deploy) {
    name: 'appinsights-${appInsight.key}'
    params: {
      appInsights: {
        name: !empty(appInsight.nameOverride)
          ? appInsight.nameOverride
          : format('{0}-{1}', appInsightsBaseName, appInsight.key)
        workspaceResourceId: logAnalytics!.outputs.resourceId
        location: location
        applicationType: appInsight.applicationType
        retentionInDays: appInsight.retentionInDays
        samplingPercentage: appInsight.samplingPercentage
        disableIpMasking: appInsight.disableIpMasking
        disableLocalAuth: appInsight.disableLocalAuth
        tags: union(tags, appInsight.tags, {
          'app-insights-type': appInsight.key
        })
      }
    }
  }
]

// ============================================================================
// 2b. AZURE MONITOR PRIVATE LINK SCOPE (AMPLS)
// ============================================================================
// Enforces private ingestion/query for resources within the scope.
// This is the phased equivalent of the Terraform baseline (AMPLS + PE + privatelink.monitor.azure.com).

// Build list of keys from original config list to find correct module array index
var appInsightsConfigKeyList = [for appInsight in appInsightsConfigList: appInsight.key]

// Track which instances are actually deployed (for output maps)
var appInsightsDeployedSource = filter(appInsightsConfigList, appInsight => deployAppInsights && appInsight.deploy)
var appInsightsDeployedKeyList = [for appInsight in appInsightsDeployedSource: appInsight.key]

// Find index in ORIGINAL config list (matches module array index) for backend
// Use indexOf on appInsightsConfigKeyList to get the correct module array position
var appInsightsBackendOriginalIndex = indexOf(appInsightsConfigKeyList, 'backend')
var appInsightsBackendDeployed = contains(appInsightsDeployedKeyList, 'backend')

// Use max(0, index) to prevent ARM template validation error from appInsights[-1] reference
// The conditional checks both: 1) index exists in config, 2) that instance is actually deployed
var appInsightsBackendResourceId = deployAppInsights && appInsightsBackendDeployed && appInsightsBackendOriginalIndex >= 0
  ? appInsights[max(0, appInsightsBackendOriginalIndex)]!.outputs.resourceId
  : ''

// Find index in ORIGINAL config list (matches module array index) for frontend
var appInsightsFrontendOriginalIndex = indexOf(appInsightsConfigKeyList, 'frontend')
var appInsightsFrontendDeployed = contains(appInsightsDeployedKeyList, 'frontend')

// Use max(0, index) to prevent ARM template validation error from appInsights[-1] reference
// The conditional checks both: 1) index exists in config, 2) that instance is actually deployed
var appInsightsFrontendResourceId = deployAppInsights && appInsightsFrontendDeployed && appInsightsFrontendOriginalIndex >= 0
  ? appInsights[max(0, appInsightsFrontendOriginalIndex)]!.outputs.resourceId
  : ''

// AMPLS: split into two modules to avoid conditional dependsOn array items (not supported by all Bicep versions).
module azureMonitorPrivateLinkScopeDedicated './wrappers/avm.res.insights.private-link-scope.bicep' = if (deployAzureMonitorPrivateLinkScope && useDedicatedAmplsPeSubnet) {
  name: 'ampls-deployment-dedicated'
  dependsOn: [
    amplsPrivateEndpointSubnetDeployment
  ]
  params: {
    privateLinkScope: {
      name: azureMonitorPrivateLinkScopeName
      location: 'global'
      tags: tags
      scopedResources: concat(
        [
          {
            name: 'logAnalytics'
            linkedResourceId: logAnalytics!.outputs.resourceId
          }
        ],
        !empty(appInsightsBackendResourceId)
          ? [
              {
                name: 'appInsights-backend'
                linkedResourceId: appInsightsBackendResourceId
              }
            ]
          : [],
        !empty(appInsightsFrontendResourceId)
          ? [
              {
                name: 'appInsights-frontend'
                linkedResourceId: appInsightsFrontendResourceId
              }
            ]
          : []
      )
      privateEndpoints: [
        {
          name: 'pe-${azureMonitorPrivateLinkScopeName}'
          service: 'azuremonitor'
          subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, amplsPeSubnetName)
          privateDnsZoneGroup: {
            name: 'monitorDnsZoneGroup'
            privateDnsZoneGroupConfigs: [
              {
                name: 'monitorARecord'
                privateDnsZoneResourceId: privateDnsZoneAppInsights!.outputs.resourceId
              }
            ]
          }
        }
      ]
      enableTelemetry: false
    }
  }
}

module azureMonitorPrivateLinkScopeDefault './wrappers/avm.res.insights.private-link-scope.bicep' = if (deployAzureMonitorPrivateLinkScope && !useDedicatedAmplsPeSubnet) {
  name: 'ampls-deployment'
  params: {
    privateLinkScope: {
      name: azureMonitorPrivateLinkScopeName
      location: 'global'
      tags: tags
      scopedResources: concat(
        [
          {
            name: 'logAnalytics'
            linkedResourceId: logAnalytics!.outputs.resourceId
          }
        ],
        !empty(appInsightsBackendResourceId)
          ? [
              {
                name: 'appInsights-backend'
                linkedResourceId: appInsightsBackendResourceId
              }
            ]
          : [],
        !empty(appInsightsFrontendResourceId)
          ? [
              {
                name: 'appInsights-frontend'
                linkedResourceId: appInsightsFrontendResourceId
              }
            ]
          : []
      )
      privateEndpoints: [
        {
          name: 'pe-${azureMonitorPrivateLinkScopeName}'
          service: 'azuremonitor'
          subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
          privateDnsZoneGroup: {
            name: 'monitorDnsZoneGroup'
            privateDnsZoneGroupConfigs: [
              {
                name: 'monitorARecord'
                privateDnsZoneResourceId: privateDnsZoneAppInsights!.outputs.resourceId
              }
            ]
          }
        }
      ]
      enableTelemetry: false
    }
  }
}

// ============================================================================
// 2c. NETWORK SECURITY PERIMETER (NSP)
// ============================================================================

var deployNetworkSecurityPerimeter = (deployToggles.?networkSecurityPerimeter ?? true) && deployToggles.logAnalytics && networkSecurityPerimeterConfig != null

// NSP resource - provides granular public network access control for Log Analytics
resource networkSecurityPerimeter 'Microsoft.Network/networkSecurityPerimeters@2023-08-01-preview' = if (deployNetworkSecurityPerimeter) {
  name: 'nsp-law-${randomSuffix}'
  location: location
  tags: union(tags, networkSecurityPerimeterConfig!.?tags ?? {})
}

// NSP Profile - defines access rules and mode
resource networkSecurityPerimeterProfile 'Microsoft.Network/networkSecurityPerimeters/profiles@2023-08-01-preview' = if (deployNetworkSecurityPerimeter) {
  name: 'default'
  parent: networkSecurityPerimeter
  properties: {}
}

// Inbound Access Rules - allow traffic from specific sources
resource networkSecurityPerimeterInboundRules 'Microsoft.Network/networkSecurityPerimeters/profiles/accessRules@2023-08-01-preview' = [for (rule, index) in (networkSecurityPerimeterConfig!.?inboundAccessRules ?? []): if (deployNetworkSecurityPerimeter) {
  name: rule.name
  parent: networkSecurityPerimeterProfile
  properties: {
    direction: rule.?direction ?? 'Inbound'
    addressPrefixes: rule.?addressPrefixes ?? []
    subscriptions: rule.?subscriptions ?? []
  }
}]

// Outbound Access Rules - allow traffic to specific destinations
resource networkSecurityPerimeterOutboundRules 'Microsoft.Network/networkSecurityPerimeters/profiles/accessRules@2023-08-01-preview' = [for (rule, index) in (networkSecurityPerimeterConfig!.?outboundAccessRules ?? []): if (deployNetworkSecurityPerimeter) {
  name: rule.name
  parent: networkSecurityPerimeterProfile
  properties: {
    direction: rule.?direction ?? 'Outbound'
    fullyQualifiedDomainNames: !empty(rule.?fqdn ?? '') ? [rule.?fqdn ?? ''] : []
  }
}]

// NSP Association - links Log Analytics Workspace to NSP
resource networkSecurityPerimeterAssociation 'Microsoft.Network/networkSecurityPerimeters/resourceAssociations@2023-08-01-preview' = if (deployNetworkSecurityPerimeter) {
  name: 'law-association'
  parent: networkSecurityPerimeter
  properties: {
    privateLinkResource: {
      id: logAnalytics!.outputs.resourceId
    }
    profile: {
      id: networkSecurityPerimeterProfile.id
    }
    accessMode: 'Learning'
  }
  dependsOn: [
    networkSecurityPerimeterInboundRules
    networkSecurityPerimeterOutboundRules
  ]
}

// NSP Diagnostic Settings - capture access logs for analysis
// Gated by BOTH deployToggles.diagnosticSettings (global toggle) AND networkSecurityPerimeterConfig.enableDiagnosticLogs
// Setting deployToggles.diagnosticSettings: false suppresses these diagnostic settings to avoid Conflict
// errors when Azure Policy has already configured diagnostics on the NSP resource.
resource networkSecurityPerimeterDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (deployNetworkSecurityPerimeter && (deployToggles.?diagnosticSettings ?? true) && (networkSecurityPerimeterConfig!.?enableDiagnosticLogs ?? true)) {
  name: 'nsp-diagnostics'
  scope: networkSecurityPerimeter
  properties: {
    workspaceId: logAnalytics!.outputs.resourceId
    logs: [
      {
        category: 'NspPublicInboundPerimeterRulesAllowed'
        enabled: true
      }
      {
        category: 'NspPublicInboundPerimeterRulesDenied'
        enabled: true
      }
      {
        category: 'NspPublicOutboundPerimeterRulesAllowed'
        enabled: true
      }
    ]
  }
  dependsOn: [
    networkSecurityPerimeterAssociation
  ]
}

// ============================================================================
// 3. KEY VAULT
// ============================================================================

module keyVault 'br/public:avm/res/key-vault/vault:0.11.0' = if (deployToggles.keyVault) {
  name: 'kv-deployment'
  params: {
    name: kvName
    location: location
    tags: tags
    sku: 'standard'
    publicNetworkAccess: 'Disabled'
    enableRbacAuthorization: true
    diagnosticSettings: keyVaultDiagnosticSettings
  }
}

// Key Vault RBAC - Grant Security Groups access
module keyVaultRbac './modules/key-vault-rbac.bicep' = if (deployToggles.keyVault && !empty(securityGroupObjectIds)) {
  name: 'kv-rbac-deployment'
  params: {
    keyVaultResourceId: keyVault!.outputs.resourceId
    securityGroupObjectIds: securityGroupObjectIds
  }
}

// ============================================================================
// 4. STORAGE ACCOUNT
// ============================================================================

module storage 'br/public:avm/res/storage/storage-account:0.15.0' = if (deployToggles.storageAccount) {
  name: 'storage-deployment'
  params: {
    name: storageName
    location: location
    tags: tags
    skuName: performanceConfiguration.?storageAccount.?skuName ?? 'Standard_ZRS'
    kind: 'StorageV2'
    publicNetworkAccess: 'Disabled'
    managedIdentities: {
      systemAssigned: true
    }
    diagnosticSettings: storageDiagnosticSettings
  }
}

// Storage Account RBAC - Grant Security Groups access
module storageAccountRbac './modules/storage-account-rbac.bicep' = if (deployToggles.storageAccount && !empty(securityGroupObjectIds)) {
  name: 'storage-rbac-deployment'
  params: {
    storageAccountResourceId: storage!.outputs.resourceId
    securityGroupObjectIds: securityGroupObjectIds
  }
}

// ============================================================================
// 5. AI SEARCH
// ============================================================================

module aiSearch './wrappers/avm.res.search.search-service.bicep' = if (deployToggles.searchService) {
  name: 'search-deployment'
  params: {
    aiSearch: {
      name: searchName
      location: location
      tags: tags
      sku: performanceConfiguration.?aiSearch.?sku ?? 'standard'
      replicaCount: performanceConfiguration.?aiSearch.?replicaCount ?? 3
      partitionCount: performanceConfiguration.?aiSearch.?partitionCount ?? 1
      semanticSearch: performanceConfiguration.?aiSearch.?semanticSearch ?? 'standard'
      hostingMode: performanceConfiguration.?aiSearch.?hostingMode ?? 'default'
      publicNetworkAccess: 'Disabled'
      managedIdentities: {
        systemAssigned: true
      }
      networkRuleSet: {
        bypass: 'None' // SECURITY: Disable trusted services bypass - enforce private endpoint-only access
      }
      diagnosticSettings: aiSearchDiagnosticSettings
    }
  }
}

// ============================================================================
// 6. PRIVATE DNS ZONES (Critical for Private Endpoint DNS Resolution)
// ============================================================================
// These DNS zones are REQUIRED for private endpoint functionality across ALL phases
// Without these zones, private endpoints cannot resolve correctly, breaking:
// - Phase 1: Key Vault, Storage Account, AI Search
// - Phase 2: Cosmos DB, Container Apps, Container Registry, App Insights, App Config
// - Phase 3: (Management services - no private endpoints)
// - Phase 4+: Any future services requiring private connectivity

var vnetResourceId = deployToggles.virtualNetwork ? resourceId('Microsoft.Network/virtualNetworks', vnetName) : ''

// Private DNS Zone naming pattern for VNet links
var dnsZoneLinkPrefix = 'vnet-link-${workloadShort}-${envShort}'

// 6.1 Key Vault Private DNS Zone
module privateDnsZoneKeyVault 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-keyvault-deployment'
  params: {
    name: 'privatelink.vaultcore.azure.net'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-kv'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.2 Blob Storage Private DNS Zone
module privateDnsZoneBlob 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-blob-deployment'
  params: {
    name: 'privatelink.blob.${environment().suffixes.storage}'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-blob'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.3 Data Lake Storage Gen2 (DFS) Private DNS Zone
module privateDnsZoneDfs 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-dfs-deployment'
  params: {
    name: 'privatelink.dfs.${environment().suffixes.storage}'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-dfs'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.4 Table Storage Private DNS Zone
module privateDnsZoneTable 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-table-deployment'
  params: {
    name: 'privatelink.table.${environment().suffixes.storage}'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-table'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.5 Queue Storage Private DNS Zone
module privateDnsZoneQueue 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-queue-deployment'
  params: {
    name: 'privatelink.queue.${environment().suffixes.storage}'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-queue'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.6 File Storage Private DNS Zone
module privateDnsZoneFile 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-file-deployment'
  params: {
    name: 'privatelink.file.${environment().suffixes.storage}'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-file'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.7 Azure AI Search Private DNS Zone
module privateDnsZoneSearch 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-search-deployment'
  params: {
    name: 'privatelink.search.windows.net'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-search'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.8 Cosmos DB Private DNS Zone (for Phase 2+)
module privateDnsZoneCosmos 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-cosmos-deployment'
  params: {
    name: 'privatelink.documents.azure.com'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-cosmos'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.9 Container Registry Private DNS Zone (for Phase 2+)
module privateDnsZoneAcr 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-acr-deployment'
  params: {
    name: 'privatelink.azurecr.io'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-acr'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.10 Container Apps Private DNS Zone (for Phase 2+)
module privateDnsZoneContainerApps 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-containerapps-deployment'
  params: {
    name: 'privatelink.${location}.azurecontainerapps.io'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-aca'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.11 Application Insights Private DNS Zone (for Phase 2+)
module privateDnsZoneAppInsights 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-appinsights-deployment'
  params: {
    name: 'privatelink.monitor.azure.com'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-ai'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.12 App Configuration Private DNS Zone (for Phase 2+)
module privateDnsZoneAppConfig 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-appconfig-deployment'
  params: {
    name: 'privatelink.azconfig.io'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-appconfig'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.13 Cognitive Services Private DNS Zone (for AI Foundry)
module privateDnsZoneCognitiveServices 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-cogservices-deployment'
  params: {
    name: 'privatelink.cognitiveservices.azure.com'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-cogsvcs'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.14 OpenAI Private DNS Zone (for AI Foundry)
module privateDnsZoneOpenAI 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-openai-deployment'
  params: {
    name: 'privatelink.openai.azure.com'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-openai'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.15 AI Services Private DNS Zone (for AI Foundry)
module privateDnsZoneAIServices 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-aiservices-deployment'
  params: {
    name: 'privatelink.services.ai.azure.com'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-aisvcs'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// 6.16 API Management Private DNS Zone (for Phase 6+)
module privateDnsZoneAPIM 'br/public:avm/res/network/private-dns-zone:0.6.0' = if (deployToggles.privateDnsZones) {
  name: 'pdns-apim-deployment'
  params: {
    name: 'privatelink.azure-api.net'
    location: 'global'
    tags: tags
    virtualNetworkLinks: deployToggles.createDnsVnetLinks && !empty(vnetResourceId)
      ? [
          {
            name: '${dnsZoneLinkPrefix}-apim'
            virtualNetworkResourceId: vnetResourceId
            registrationEnabled: false
          }
        ]
      : []
  }
}

// ============================================================================
// 7. PRIVATE ENDPOINTS (For Phase 1 Services)
// ============================================================================
// Private endpoints secure network connectivity to Azure resources
// They use the Private DNS Zones deployed in Section 6 for DNS resolution

// 7.1 Key Vault Private Endpoint
module privateEndpointKeyVault 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployPrivateEndpoints && deployToggles.keyVault && deployToggles.privateDnsZones && deployToggles.virtualNetwork) {
  name: 'pe-kv-deployment'
  params: {
    name: 'pe-${kvName}'
    location: location
    tags: tags
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
    privateLinkServiceConnections: [
      {
        name: 'kvConnection'
        properties: {
          privateLinkServiceId: keyVault!.outputs.resourceId
          groupIds: ['vault']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'kvDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'kvARecord'
          privateDnsZoneResourceId: privateDnsZoneKeyVault!.outputs.resourceId
        }
      ]
    }
  }
}

// 7.2 Storage Account - Blob Private Endpoint
module privateEndpointStorageBlob 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployPrivateEndpoints && deployToggles.storageAccount && deployToggles.privateDnsZones && deployToggles.virtualNetwork) {
  name: 'pe-blob-deployment'
  params: {
    name: 'pe-${storageName}-blob'
    location: location
    tags: tags
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
    privateLinkServiceConnections: [
      {
        name: 'blobConnection'
        properties: {
          privateLinkServiceId: storage!.outputs.resourceId
          groupIds: ['blob']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'blobDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'blobARecord'
          privateDnsZoneResourceId: privateDnsZoneBlob!.outputs.resourceId
        }
      ]
    }
  }
}

// 7.3 Storage Account - DFS/Data Lake Gen2 Private Endpoint
module privateEndpointStorageDfs 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployPrivateEndpoints && deployToggles.storageAccount && deployToggles.privateDnsZones && deployToggles.virtualNetwork) {
  name: 'pe-dfs-deployment'
  params: {
    name: 'pe-${storageName}-dfs'
    location: location
    tags: tags
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
    privateLinkServiceConnections: [
      {
        name: 'dfsConnection'
        properties: {
          privateLinkServiceId: storage!.outputs.resourceId
          groupIds: ['dfs']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'dfsDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'dfsARecord'
          privateDnsZoneResourceId: privateDnsZoneDfs!.outputs.resourceId
        }
      ]
    }
  }
}

// 7.4 Storage Account - Table Private Endpoint
module privateEndpointStorageTable 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployPrivateEndpoints && deployToggles.storageAccount && deployToggles.privateDnsZones && deployToggles.virtualNetwork) {
  name: 'pe-table-deployment'
  params: {
    name: 'pe-${storageName}-table'
    location: location
    tags: tags
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
    privateLinkServiceConnections: [
      {
        name: 'tableConnection'
        properties: {
          privateLinkServiceId: storage!.outputs.resourceId
          groupIds: ['table']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'tableDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'tableARecord'
          privateDnsZoneResourceId: privateDnsZoneTable!.outputs.resourceId
        }
      ]
    }
  }
}

// 7.5 Storage Account - Queue Private Endpoint
module privateEndpointStorageQueue 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployPrivateEndpoints && deployToggles.storageAccount && deployToggles.privateDnsZones && deployToggles.virtualNetwork) {
  name: 'pe-queue-deployment'
  params: {
    name: 'pe-${storageName}-queue'
    location: location
    tags: tags
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
    privateLinkServiceConnections: [
      {
        name: 'queueConnection'
        properties: {
          privateLinkServiceId: storage!.outputs.resourceId
          groupIds: ['queue']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'queueDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'queueARecord'
          privateDnsZoneResourceId: privateDnsZoneQueue!.outputs.resourceId
        }
      ]
    }
  }
}

// 7.6 Storage Account - File Private Endpoint
module privateEndpointStorageFile 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployPrivateEndpoints && deployToggles.storageAccount && deployToggles.privateDnsZones && deployToggles.virtualNetwork) {
  name: 'pe-file-deployment'
  params: {
    name: 'pe-${storageName}-file'
    location: location
    tags: tags
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
    privateLinkServiceConnections: [
      {
        name: 'fileConnection'
        properties: {
          privateLinkServiceId: storage!.outputs.resourceId
          groupIds: ['file']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'fileDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'fileARecord'
          privateDnsZoneResourceId: privateDnsZoneFile!.outputs.resourceId
        }
      ]
    }
  }
}

// 7.7 Azure AI Search Private Endpoint
module privateEndpointSearch 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployPrivateEndpoints && deployToggles.searchService && deployToggles.privateDnsZones && deployToggles.virtualNetwork) {
  name: 'pe-search-deployment'
  params: {
    name: 'pe-${searchName}'
    location: location
    tags: tags
    subnetResourceId: resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, peSubnetName)
    privateLinkServiceConnections: [
      {
        name: 'searchConnection'
        properties: {
          privateLinkServiceId: aiSearch!.outputs.resourceId
          groupIds: ['searchService']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'searchDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'searchARecord'
          privateDnsZoneResourceId: privateDnsZoneSearch!.outputs.resourceId
        }
      ]
    }
  }
}

// ============================================================================
// APP INSIGHTS OUTPUT HELPERS
// ============================================================================
// Use ORIGINAL config list index (appInsightsConfigKeyList) to match module array position
// First try frontend, then fallback to first deployed instance
var defaultAppInsightsOriginalIndex = appInsightsFrontendDeployed
  ? appInsightsFrontendOriginalIndex
  : (length(appInsightsDeployedKeyList) > 0 && indexOf(appInsightsConfigKeyList, appInsightsDeployedKeyList[0]) >= 0
      ? indexOf(appInsightsConfigKeyList, appInsightsDeployedKeyList[0])
      : -1)
var defaultAppInsightsDeployed = length(appInsightsDeployedKeyList) > 0

// ============================================================================
// OUTPUTS
// ============================================================================

output vnetId string = deployToggles.virtualNetwork ? vnetResourceId : ''
output vnetName string = deployToggles.virtualNetwork ? vnetName : ''

// Alias for workflow compatibility (phases expect this name)
output virtualNetworkResourceId string = deployToggles.virtualNetwork ? vnetResourceId : ''

// Subnet Resource IDs (for Phase 3+ consumption)
output bastionSubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'AzureBastionSubnet')
  : ''
output jumpboxSubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-jumpbox-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''
output firewallSubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'AzureFirewallSubnet')
  : ''
output appGatewaySubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-appgw-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''

// Additional subnet outputs for Phase 4 route table associations
output agentSubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-agent-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''
output acaSubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-aca-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''
output devopsSubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-devops-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''
output fabricSubnetResourceId string = deployToggles.virtualNetwork
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-fabric-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''
output windows365SubnetResourceId string = (deployToggles.virtualNetwork && (deployToggles.windows365 ?? false))
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-w365-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''
output penTestSubnetResourceId string = (deployToggles.virtualNetwork && (deployToggles.?penTest ?? false))
  ? resourceId('Microsoft.Network/virtualNetworks/subnets', vnetName, 'snet-pentest-${ncWorkload}-${ncEnvironment}-${location}-${ncInstance}')
  : ''

output searchId string = deployToggles.searchService && aiSearch != null ? aiSearch!.outputs.resourceId : ''
output searchName string = deployToggles.searchService && aiSearch != null ? aiSearch!.outputs.name : ''
output searchPrincipalId string = deployToggles.searchService && aiSearch != null
  ? aiSearch!.outputs.systemAssignedMIPrincipalId
  : ''

output storageId string = deployToggles.storageAccount && storage != null ? storage!.outputs.resourceId : ''
output storageName string = deployToggles.storageAccount && storage != null ? storage!.outputs.name : ''

output keyVaultId string = deployToggles.keyVault && keyVault != null ? keyVault!.outputs.resourceId : ''
output keyVaultName string = deployToggles.keyVault && keyVault != null ? keyVault!.outputs.name : ''

output logAnalyticsId string = deployToggles.logAnalytics && logAnalytics != null ? logAnalytics!.outputs.resourceId : ''
output logAnalyticsName string = deployToggles.logAnalytics && logAnalytics != null ? logAnalytics!.outputs.name : ''

// Application Insights outputs (frontend/backend) for downstream phases
// Use original config index with max(0, index) to prevent ARM validation errors
output appInsightsResourceId string = deployAppInsights && defaultAppInsightsDeployed && defaultAppInsightsOriginalIndex >= 0
  ? appInsights[max(0, defaultAppInsightsOriginalIndex)]!.outputs.resourceId
  : ''

// Helper variables to find correct module array indices for output maps
// For each deployed key, find its position in the ORIGINAL config list (which matches module array)
var firstDeployedKey = length(appInsightsDeployedKeyList) > 0 ? appInsightsDeployedKeyList[0] : ''
var secondDeployedKey = length(appInsightsDeployedKeyList) > 1 ? appInsightsDeployedKeyList[1] : ''
var firstDeployedOriginalIndex = !empty(firstDeployedKey) ? indexOf(appInsightsConfigKeyList, firstDeployedKey) : -1
var secondDeployedOriginalIndex = !empty(secondDeployedKey) ? indexOf(appInsightsConfigKeyList, secondDeployedKey) : -1

// Map each configured App Insights key to its outputs; empty object when disabled
// Use correct original config indices to access module array
output appInsightsResourceIds object = deployAppInsights && length(appInsightsDeployedKeyList) > 0
  ? union(
      length(appInsightsDeployedKeyList) > 0 && firstDeployedOriginalIndex >= 0
        ? {
            '${firstDeployedKey}': appInsights[max(0, firstDeployedOriginalIndex)]!.outputs.resourceId
          }
        : {},
      length(appInsightsDeployedKeyList) > 1 && secondDeployedOriginalIndex >= 0
        ? {
            '${secondDeployedKey}': appInsights[max(0, secondDeployedOriginalIndex)]!.outputs.resourceId
          }
        : {}
    )
  : {}
output appInsightsInstrumentationKeys object = deployAppInsights && length(appInsightsDeployedKeyList) > 0
  ? union(
      length(appInsightsDeployedKeyList) > 0 && firstDeployedOriginalIndex >= 0
        ? {
            '${firstDeployedKey}': appInsights[max(0, firstDeployedOriginalIndex)]!.outputs.instrumentationKey
          }
        : {},
      length(appInsightsDeployedKeyList) > 1 && secondDeployedOriginalIndex >= 0
        ? {
            '${secondDeployedKey}': appInsights[max(0, secondDeployedOriginalIndex)]!.outputs.instrumentationKey
          }
        : {}
    )
  : {}
output appInsightsApplicationIds object = deployAppInsights && length(appInsightsDeployedKeyList) > 0
  ? union(
      length(appInsightsDeployedKeyList) > 0 && firstDeployedOriginalIndex >= 0
        ? {
            '${firstDeployedKey}': appInsights[max(0, firstDeployedOriginalIndex)]!.outputs.applicationId
          }
        : {},
      length(appInsightsDeployedKeyList) > 1 && secondDeployedOriginalIndex >= 0
        ? {
            '${secondDeployedKey}': appInsights[max(0, secondDeployedOriginalIndex)]!.outputs.applicationId
          }
        : {}
    )
  : {}


// Private DNS Zone Outputs (for Phase 2+ consumption)
output privateDnsZoneKeyVaultId string = deployToggles.privateDnsZones && privateDnsZoneKeyVault != null
  ? privateDnsZoneKeyVault!.outputs.resourceId
  : ''
output privateDnsZoneBlobId string = deployToggles.privateDnsZones && privateDnsZoneBlob != null
  ? privateDnsZoneBlob!.outputs.resourceId
  : ''
output privateDnsZoneDfsId string = deployToggles.privateDnsZones && privateDnsZoneDfs != null
  ? privateDnsZoneDfs!.outputs.resourceId
  : ''
output privateDnsZoneTableId string = deployToggles.privateDnsZones && privateDnsZoneTable != null
  ? privateDnsZoneTable!.outputs.resourceId
  : ''
output privateDnsZoneQueueId string = deployToggles.privateDnsZones && privateDnsZoneQueue != null
  ? privateDnsZoneQueue!.outputs.resourceId
  : ''
output privateDnsZoneFileId string = deployToggles.privateDnsZones && privateDnsZoneFile != null
  ? privateDnsZoneFile!.outputs.resourceId
  : ''
output privateDnsZoneSearchId string = deployToggles.privateDnsZones && privateDnsZoneSearch != null
  ? privateDnsZoneSearch!.outputs.resourceId
  : ''
output privateDnsZoneCosmosId string = deployToggles.privateDnsZones && privateDnsZoneCosmos != null
  ? privateDnsZoneCosmos!.outputs.resourceId
  : ''
output privateDnsZoneAcrId string = deployToggles.privateDnsZones && privateDnsZoneAcr != null
  ? privateDnsZoneAcr!.outputs.resourceId
  : ''
output privateDnsZoneContainerAppsId string = deployToggles.privateDnsZones && privateDnsZoneContainerApps != null
  ? privateDnsZoneContainerApps!.outputs.resourceId
  : ''
output privateDnsZoneAppInsightsId string = deployToggles.privateDnsZones && privateDnsZoneAppInsights != null
  ? privateDnsZoneAppInsights!.outputs.resourceId
  : ''
output privateDnsZoneAppConfigId string = deployToggles.privateDnsZones && privateDnsZoneAppConfig != null
  ? privateDnsZoneAppConfig!.outputs.resourceId
  : ''
output privateDnsZoneCognitiveServicesId string = deployToggles.privateDnsZones && privateDnsZoneCognitiveServices != null
  ? privateDnsZoneCognitiveServices!.outputs.resourceId
  : ''
output privateDnsZoneOpenAIId string = deployToggles.privateDnsZones && privateDnsZoneOpenAI != null
  ? privateDnsZoneOpenAI!.outputs.resourceId
  : ''
output privateDnsZoneAIServicesId string = deployToggles.privateDnsZones && privateDnsZoneAIServices != null
  ? privateDnsZoneAIServices!.outputs.resourceId
  : ''
output privateDnsZoneAPIMId string = deployToggles.privateDnsZones && privateDnsZoneAPIM != null
  ? privateDnsZoneAPIM!.outputs.resourceId
  : ''

// Microsoft Defender for Cloud outputs
output defenderForAIEnabled bool = enableDefenderForAI && defenderModule != null
  ? defenderModule!.outputs.defenderForAIEnabled
  : false
output defenderForStorageEnabled bool = enableDefenderForAI && defenderModule != null
  ? defenderModule!.outputs.defenderForStorageEnabled
  : false
output defenderForContainersEnabled bool = enableDefenderForAI && defenderModule != null
  ? defenderModule!.outputs.defenderForContainersEnabled
  : false
output defenderForKeyVaultEnabled bool = enableDefenderForAI && defenderModule != null
  ? defenderModule!.outputs.defenderForKeyVaultEnabled
  : false
