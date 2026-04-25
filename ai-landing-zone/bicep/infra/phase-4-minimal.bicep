metadata name = 'AI/ML Landing Zone - Phase 4 (Network Security)'
metadata description = 'Phase 4: Azure Firewall, Firewall Policy, Network Security. Depends on Phase 1 (VNet).'

targetScope = 'resourceGroup'

// ============================================================================
// TYPE IMPORTS
// ============================================================================

import {
  cafNamingConfigurationType
  tagsType
} from './common/types.bicep'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Required. Per-service deployment toggles.')
param deployToggles object = {
  firewall: true
  firewallPolicy: true
  routeTable: true
}

@description('Optional. Resource ID of the Log Analytics workspace created in Phase 1. When provided, Phase 4 will deploy diagnostic settings for supported resources (e.g., Azure Firewall) into this workspace.')
param logAnalyticsWorkspaceResourceId string = ''

@description('Optional. Azure region for Phase 4 resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Optional. CAF naming configuration with global settings and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType

@description('Optional. Tags to apply to all deployed resources.')
param tags tagsType = {}

@description('Optional. Microsoft Entra security group Object IDs used by workflows to derive RBAC role assignments. Included for centralized phased-parameter compatibility; unused in this phase template.')
#disable-next-line no-unused-params
param securityGroupObjectIds array = []

@description('Optional. Subnet address prefixes configuration. Must match Phase 1 VNet configuration.')
param subnetAddressPrefixes object = {
  agentSubnet: '10.203.0.0/27'
  privateEndpointSubnet: '10.203.0.32/27'
  bastionSubnet: '10.203.0.64/26'
  firewallSubnet: '10.203.0.128/26'
  appGatewaySubnet: '10.203.0.192/27'
  apimSubnet: '10.203.0.224/27'
  jumpboxSubnet: '10.203.96.0/20'
  acaEnvironmentSubnet: '10.203.128.0/23'
  devopsAgentsSubnet: '10.203.1.32/27'
  fabricIntegrationSubnet: '10.203.1.96/27'
  windows365Subnet: '10.203.112.0/20'
}

@description('Required. Resource ID of the Virtual Network created in Phase 1.')
param virtualNetworkResourceId string

@description('Optional. Virtual Network definition for Windows 365 firewall rule construction.')
param vNetDefinition object = {}

@description('Optional. Firewall policy definition with optional custom network and application rules.')
param firewallPolicyDefinition object = {}

@description('Optional. Default priority for firewall rule collection groups.')
param defaultFirewallRulePriority int = 400

@description('Optional. Subnet Resource IDs from Phase 1 for route table association.')
param subnetResourceIds object = {
  agentSubnet: ''
  jumpboxSubnet: ''
  acaSubnet: ''
  devopsSubnet: ''
  fabricSubnet: ''
  windows365Subnet: ''
}

@description('Optional. Existing subnet delegations to preserve during subnet updates. Provide the current `properties.delegations` arrays for subnets that have delegations (e.g., agent and ACA).')
param subnetDelegations object = {}

@description('Optional. Resource ID of the agent subnet NSG (typically created in Phase 2). When provided, Phase 4 will associate this NSG to the agent subnet during the route table association update.')
param agentNsgResourceId string = ''

@description('Optional. Resource ID of the Container Apps Environment subnet NSG (typically created in Phase 2). When provided, Phase 4 will associate this NSG to the ACA subnet during the route table association update.')
param acaNsgResourceId string = ''

// ============================================================================
// CAF NAMING MODULE
// ============================================================================

// Define Phase 4 resource descriptors for CAF naming
var phase4NamingDescriptors = [
  { alias: 'firewall', prefix: '', abbreviation: 'afw', component: '', fallback: 'afw-${location}-phase4' }
  {
    alias: 'firewallPolicy'
    prefix: ''
    abbreviation: 'afwp'
    component: ''
    fallback: 'afwp-${location}-phase4'
  }
  {
    alias: 'firewallPublicIp'
    prefix: ''
    abbreviation: 'pip'
    component: 'firewall'
    fallback: 'pip-firewall-${location}'
  }
  {
    alias: 'routeTable'
    prefix: ''
    abbreviation: 'rt'
    component: ''
    fallback: 'rt-${location}-phase4'
  }
]

module cafNaming './helpers/caf-naming/main.bicep' = {
  name: 'cafNaming-phase4-deployment'
  params: {
    baseName: namingConfiguration.?global.?workload ?? 'ailz'
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: {}
    defaultTags: tags
    resourceDescriptors: phase4NamingDescriptors
  }
}

// ============================================================================
// VARIABLES
// ============================================================================

var enableDiagnosticSettings = (deployToggles.?diagnosticSettings ?? true) && !empty(logAnalyticsWorkspaceResourceId)

var firewallPipDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
] : []

var firewallDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
] : []

// Extract CAF-generated names from the naming helper module
var networkAliasList = cafNaming.outputs.resourceAliases
var networkNameList = cafNaming.outputs.resourceNames

// Create index mapping for name lookups
var networkAliasIndex = {
  firewall: indexOf(networkAliasList, 'firewall')
  firewallPolicy: indexOf(networkAliasList, 'firewallPolicy')
  firewallPublicIp: indexOf(networkAliasList, 'firewallPublicIp')
  routeTable: indexOf(networkAliasList, 'routeTable')
}

// CAF-generated resource names
var firewallName = networkAliasIndex.firewall >= 0
  ? networkNameList[networkAliasIndex.firewall]
  : 'afw-${location}-fallback'
var firewallPolicyName = networkAliasIndex.firewallPolicy >= 0
  ? networkNameList[networkAliasIndex.firewallPolicy]
  : 'afwp-${location}-fallback'
var firewallPipName = networkAliasIndex.firewallPublicIp >= 0
  ? networkNameList[networkAliasIndex.firewallPublicIp]
  : 'pip-firewall-${location}-fallback'
var routeTableName = networkAliasIndex.routeTable >= 0
  ? networkNameList[networkAliasIndex.routeTable]
  : 'rt-${location}-fallback'

// ============================================================================
// FIREWALL POLICY RULES CONSTRUCTION
// ============================================================================

// Construct comprehensive firewall rules including Windows 365 support and Bastion-to-JumpBox connectivity
module firewallRules './locals/firewall-policy-rules.bicep' = if (deployToggles.firewallPolicy && !empty(vNetDefinition)) {
  name: 'firewall-rules-construction'
  params: {
    vNetDefinition: vNetDefinition
    firewallPolicyDefinition: firewallPolicyDefinition
    defaultPriority: defaultFirewallRulePriority
    subnetAddressPrefixes: {
      bastionSubnet: subnetAddressPrefixes.bastionSubnet
      jumpboxSubnet: subnetAddressPrefixes.jumpboxSubnet
    }
  }
}

// Merge default Windows 365 rules with user-provided ruleCollectionGroups
var firewallPolicyWithRules = (deployToggles.firewallPolicy && !empty(vNetDefinition))
  ? {
      ruleCollectionGroups: firewallRules!.outputs.ruleCollectionGroups
    }
  : {}

// ============================================================================
// 1. FIREWALL PUBLIC IP
// ============================================================================

module firewallPublicIp 'br/public:avm/res/network/public-ip-address:0.6.0' = if (deployToggles.firewall) {
  name: 'firewall-pip-deployment'
  params: {
    name: firewallPipName
    location: location
    tags: tags
    diagnosticSettings: firewallPipDiagnosticSettings
    skuName: 'Standard'
    publicIPAllocationMethod: 'Static'
    zones: [
      1
      2
      3
    ]
  }
}

// ============================================================================
// 2. FIREWALL POLICY
// ============================================================================

// Merge firewall policy definition with Windows 365 rules
var firewallPolicyConfig = union(
  {
    name: firewallPolicyName
    location: location
    tags: tags
    // DNS proxy is required when using FQDNs in network rules (e.g., Windows 365 activation)
    enableProxy: true
  },
  firewallPolicyDefinition,
  firewallPolicyWithRules
)

module firewallPolicy './wrappers/avm.res.network.firewall-policy.bicep' = if (deployToggles.firewallPolicy) {
  name: 'firewall-policy-deployment'
  params: {
    firewallPolicy: firewallPolicyConfig
    enableTelemetry: true
  }
}

// ============================================================================
// 3. AZURE FIREWALL
// ============================================================================

module firewall 'br/public:avm/res/network/azure-firewall:0.5.0' = if (deployToggles.firewall) {
  name: 'firewall-deployment'
  params: {
    name: firewallName
    location: location
    tags: tags
    azureSkuTier: 'Standard'
    diagnosticSettings: firewallDiagnosticSettings
    virtualNetworkResourceId: virtualNetworkResourceId
    #disable-next-line BCP318
    firewallPolicyId: firewallPolicy.outputs.resourceId
    #disable-next-line BCP318
    publicIPResourceID: firewallPublicIp.outputs.resourceId
    zones: [
      1
      2
      3
    ]
  }
}

// ============================================================================
// 4. ROUTE TABLE
// ============================================================================

// Deploy route table with default route to firewall for all egress traffic
// This enables hub-spoke network topology with centralized egress through firewall
module routeTable './wrappers/avm.res.network.route-table.bicep' = if (deployToggles.routeTable && deployToggles.firewall) {
  name: 'route-table-deployment'
  params: {
    name: routeTableName
    location: location
    tags: tags
    disableBgpRoutePropagation: true
    routes: [
      {
        name: 'default-to-firewall'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          #disable-next-line BCP318
          nextHopIpAddress: firewall.outputs.privateIp
        }
      }
      // Bypass firewall for Bastion subnet traffic - required for Bastion to connect to VMs
      // Without this, RDP/SSH traffic from Bastion goes through firewall causing connectivity failures
      {
        name: 'BastionSubnetDirect'
        properties: {
          addressPrefix: subnetAddressPrefixes.bastionSubnet
          nextHopType: 'VnetLocal'
        }
      }
    ]
  }
}

// ============================================================================
// 5. SUBNET ROUTE TABLE ASSOCIATIONS
// ============================================================================

// Base subnets that always get route table association
// Note: addressPrefix is REQUIRED when updating existing subnets - Azure ARM rejects updates without it
var baseSubnetsForRouteTable = [
  // Agent subnet - AI Foundry workloads
  union(
    {
      name: last(split(subnetResourceIds.agentSubnet, '/'))
      addressPrefix: subnetAddressPrefixes.agentSubnet
      #disable-next-line BCP318
      routeTableResourceId: routeTable.outputs.resourceId
    },
    contains(subnetDelegations, 'agentSubnet') ? {
      delegations: subnetDelegations.agentSubnet
    } : {},
    !empty(agentNsgResourceId) ? {
      networkSecurityGroupResourceId: agentNsgResourceId
    } : {}
  )
  // Jumpbox subnet - developer access
  {
    name: last(split(subnetResourceIds.jumpboxSubnet, '/'))
    addressPrefix: subnetAddressPrefixes.jumpboxSubnet
    #disable-next-line BCP318
    routeTableResourceId: routeTable.outputs.resourceId
  }
  // ACA subnet - container apps
  union(
    {
      name: last(split(subnetResourceIds.acaSubnet, '/'))
      addressPrefix: subnetAddressPrefixes.acaEnvironmentSubnet
      #disable-next-line BCP318
      routeTableResourceId: routeTable.outputs.resourceId
    },
    contains(subnetDelegations, 'acaSubnet') ? {
      delegations: subnetDelegations.acaSubnet
    } : {},
    !empty(acaNsgResourceId) ? {
      networkSecurityGroupResourceId: acaNsgResourceId
    } : {}
  )
  // DevOps subnet - build agents
  {
    name: last(split(subnetResourceIds.devopsSubnet, '/'))
    addressPrefix: subnetAddressPrefixes.devopsAgentsSubnet
    #disable-next-line BCP318
    routeTableResourceId: routeTable.outputs.resourceId
  }
  // Fabric subnet - data integration
  {
    name: last(split(subnetResourceIds.fabricSubnet, '/'))
    addressPrefix: subnetAddressPrefixes.fabricIntegrationSubnet
    #disable-next-line BCP318
    routeTableResourceId: routeTable.outputs.resourceId
  }
]

// Windows 365 subnet (conditional - only when deployed)
var windows365SubnetForRouteTable = !empty(subnetResourceIds.windows365Subnet) ? [
  {
    name: last(split(subnetResourceIds.windows365Subnet, '/'))
    addressPrefix: subnetAddressPrefixes.windows365Subnet
    #disable-next-line BCP318
    routeTableResourceId: routeTable.outputs.resourceId
  }
] : []

// Combine all subnets for route table association
var allSubnetsForRouteTable = concat(baseSubnetsForRouteTable, windows365SubnetForRouteTable)

// Associate route table with workload subnets for centralized egress through firewall
// Note: Bastion, Firewall, and App Gateway subnets should NOT have route tables per Microsoft guidance
module subnetRouteTableAssociations './helpers/deploy-subnets-to-vnet/main.bicep' = if (deployToggles.routeTable && deployToggles.firewall && !empty(subnetResourceIds.agentSubnet)) {
  name: 'subnet-route-table-associations'
  params: {
    existingVNetName: virtualNetworkResourceId
    subnets: allSubnetsForRouteTable
    // Avoid ARM circular dependencies: do not reference the subnet being updated.
    // Any required properties (e.g., delegations) must be provided explicitly via parameters.
    preserveExisting: false
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

#disable-next-line BCP318
output firewallResourceId string = deployToggles.firewall ? firewall.outputs.resourceId : ''
#disable-next-line BCP318
output firewallPolicyResourceId string = deployToggles.firewallPolicy ? firewallPolicy.outputs.resourceId : ''
#disable-next-line BCP318
output firewallPublicIpResourceId string = deployToggles.firewall ? firewallPublicIp.outputs.resourceId : ''
#disable-next-line BCP318
output firewallPrivateIp string = deployToggles.firewall ? firewall.outputs.privateIp : ''
#disable-next-line BCP318
output routeTableResourceId string = deployToggles.routeTable && deployToggles.firewall ? routeTable.outputs.resourceId : ''
