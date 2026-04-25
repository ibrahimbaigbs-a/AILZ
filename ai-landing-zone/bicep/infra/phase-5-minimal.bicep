metadata name = 'AI/ML Landing Zone - Phase 5 (Application Gateway & WAF)'
metadata description = 'Phase 5: WAF Policy, App Gateway NSG. Application Gateway deployment requires custom configuration. Depends on Phase 1 (VNet).'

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
  wafPolicy: true
  applicationGatewayNsg: true
  applicationGateway: false // Requires custom configuration - deploy separately
}

@description('Optional. Azure region for Phase 5 resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Optional. CAF naming configuration with global settings and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType

@description('Optional. Tags to apply to all deployed resources.')
param tags tagsType = {}

@description('Optional. Microsoft Entra security group Object IDs used by workflows to derive RBAC role assignments. Included for centralized phased-parameter compatibility; unused in this phase template.')
#disable-next-line no-unused-params
param securityGroupObjectIds array = []

@description('Optional. Resource ID of the Log Analytics workspace created in Phase 1. When provided, Phase 5 will deploy diagnostic settings for supported resources (e.g., App Gateway Public IP) into this workspace.')
param logAnalyticsWorkspaceResourceId string = ''

@description('Optional. Soft-delete suffix version for resources with soft-delete. Change only when encountering soft-delete conflicts.')
#disable-next-line no-unused-params
param softDeleteSuffixVersion string = 'v11'

@description('Required. Resource ID of the Virtual Network created in Phase 1.')
#disable-next-line no-unused-params
param virtualNetworkResourceId string

@description('Required. Resource ID of the App Gateway Subnet created in Phase 1.')
#disable-next-line no-unused-params
param appGatewaySubnetResourceId string

// ============================================================================
// CAF NAMING MODULE
// ============================================================================

// Define Phase 5 resource descriptors for CAF naming
var phase5NamingDescriptors = [
  { alias: 'appGateway', prefix: '', abbreviation: 'agw', component: '', fallback: 'agw-${location}-phase5' }
  { alias: 'wafPolicy', prefix: '', abbreviation: 'waf', component: '', fallback: 'waf-${location}-phase5' }
  {
    alias: 'appGatewayPublicIp'
    prefix: ''
    abbreviation: 'pip'
    component: 'agw'
    fallback: 'pip-agw-${location}'
  }
  { alias: 'appGatewayNsg', prefix: '', abbreviation: 'nsg', component: 'agw', fallback: 'nsg-agw-${location}' }
]

module cafNaming './helpers/caf-naming/main.bicep' = {
  name: 'cafNaming-phase5-deployment'
  params: {
    baseName: namingConfiguration.?global.?workload ?? 'ailz'
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: {}
    defaultTags: tags
    resourceDescriptors: phase5NamingDescriptors
  }
}

// ============================================================================
// VARIABLES
// ============================================================================

var enableDiagnosticSettings = (deployToggles.?diagnosticSettings ?? true) && !empty(logAnalyticsWorkspaceResourceId)

var appGatewayPipDiagnosticSettings = enableDiagnosticSettings ? [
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

// Extract CAF-generated names from the naming helper module
var networkAliasList = cafNaming.outputs.resourceAliases
var networkNameList = cafNaming.outputs.resourceNames

// Create index mapping for name lookups
var networkAliasIndex = {
  appGateway: indexOf(networkAliasList, 'appGateway')
  wafPolicy: indexOf(networkAliasList, 'wafPolicy')
  appGatewayPublicIp: indexOf(networkAliasList, 'appGatewayPublicIp')
  appGatewayNsg: indexOf(networkAliasList, 'appGatewayNsg')
}

// CAF-generated resource names
#disable-next-line no-unused-vars
var appGatewayName = networkAliasIndex.appGateway >= 0
  ? networkNameList[networkAliasIndex.appGateway]
  : 'agw-${location}-fallback'
var wafPolicyName = networkAliasIndex.wafPolicy >= 0
  ? networkNameList[networkAliasIndex.wafPolicy]
  : 'waf-${location}-fallback'
var appGatewayPipName = networkAliasIndex.appGatewayPublicIp >= 0
  ? networkNameList[networkAliasIndex.appGatewayPublicIp]
  : 'pip-agw-${location}-fallback'
var appGatewayNsgName = networkAliasIndex.appGatewayNsg >= 0
  ? networkNameList[networkAliasIndex.appGatewayNsg]
  : 'nsg-agw-${location}-fallback'

// ============================================================================
// 1. APPLICATION GATEWAY NSG
// ============================================================================

module appGatewayNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployToggles.applicationGatewayNsg) {
  name: 'appgateway-nsg-deployment'
  params: {
    name: appGatewayNsgName
    location: location
    tags: tags
  }
}

// ============================================================================
// 2. APPLICATION GATEWAY PUBLIC IP
// ============================================================================

module appGatewayPublicIp 'br/public:avm/res/network/public-ip-address:0.6.0' = if (deployToggles.applicationGateway) {
  name: 'appgateway-pip-deployment'
  params: {
    name: appGatewayPipName
    location: location
    tags: tags
    diagnosticSettings: appGatewayPipDiagnosticSettings
    skuName: 'Standard'
    publicIPAllocationMethod: 'Static'
  }
}

// ============================================================================
// 3. WAF POLICY
// ============================================================================

module wafPolicy 'br/public:avm/res/network/application-gateway-web-application-firewall-policy:0.2.0' = if (deployToggles.wafPolicy) {
  name: 'waf-policy-deployment'
  params: {
    name: wafPolicyName
    location: location
    tags: tags
    managedRules: {
      managedRuleSets: [
        {
          ruleSetType: 'OWASP'
          ruleSetVersion: '3.2'
        }
      ]
    }
  }
}

// ============================================================================
// 4. APPLICATION GATEWAY
// ============================================================================

// NOTE: Application Gateway requires complex configuration not available in standard AVM modules
// Deploy Application Gateway separately using main.bicep or custom configuration
// This placeholder ensures the phase structure is complete

// ============================================================================
// OUTPUTS
// ============================================================================

output wafPolicyResourceId string = deployToggles.wafPolicy ? wafPolicy!.outputs.resourceId : ''
output appGatewayPublicIpResourceId string = deployToggles.applicationGateway
  ? appGatewayPublicIp!.outputs.resourceId
  : ''
output appGatewayNsgResourceId string = deployToggles.applicationGatewayNsg ? appGatewayNsg!.outputs.resourceId : ''
output appGatewayResourceId string = '' // Placeholder - deploy Application Gateway separately
