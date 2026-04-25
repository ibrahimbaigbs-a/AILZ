metadata name = 'AI/ML Landing Zone - Phase 6 (Advanced Services)'
metadata description = 'Phase 6: API Management, Bot Service, Power Platform, Logic Apps Workflow Standard. Depends on Phase 1-2 (VNet, App Insights, Storage). NOTE: AI Foundry and Fabric Capacity moved to Phase 2 for dependency management.'

targetScope = 'resourceGroup'

// ============================================================================
// TYPE IMPORTS
// ============================================================================

import {
  cafNamingConfigurationType
  tagsType
  botServiceDefinitionType
} from './common/types.bicep'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Required. Per-service deployment toggles.')
param deployToggles object = {
  apiManagement: false // Optional
  apiManagementNsg: false // Optional
  botService: false // Optional
  fabricCapacity: false // Optional
  logicAppsWorkflowStandard: false // Optional (matches runtime property name)
}

@description('Optional. Azure region for Phase 6 resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Optional. Azure region for Microsoft Fabric Capacity. Defaults to the main location. Fabric Capacity has limited regional availability.')
param fabricCapacityLocation string = location

@description('Optional. CAF naming configuration with global settings and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType

@description('Optional. Tags to apply to all deployed resources.')
param tags tagsType = {}

@description('Optional. Microsoft Entra security group Object IDs used by workflows to derive RBAC role assignments. Included for centralized phased-parameter compatibility; unused in this phase template.')
#disable-next-line no-unused-params
param securityGroupObjectIds array = []

@description('Optional. Resource ID of the Log Analytics workspace created in Phase 1. When provided, Phase 6 will deploy diagnostic settings for supported resources (e.g., API Management) into this workspace.')
param logAnalyticsWorkspaceResourceId string = ''

@description('Optional. Soft-delete suffix version for resources with soft-delete. Change only when encountering soft-delete conflicts.')
param softDeleteSuffixVersion string = 'v11'

@description('Optional. Resource ID of the Virtual Network created in Phase 1.')
param virtualNetworkResourceId string = ''

@description('Optional. Resource ID of the APIM Subnet created in Phase 1.')
param apimSubnetResourceId string = ''

@description('Optional. Resource ID of Application Insights created in Phase 2.')
param appInsightsResourceId string = ''

@description('Optional. Private DNS Zone Resource ID for API Management from Phase 1. Required when privateEndpoints=true and apiManagement=true.')
param privateDnsZoneAPIMId string = ''

@description('Optional. Azure Bot Service configuration. Required if deployToggles.botService is true.')
param botServiceDefinition botServiceDefinitionType?

// ============================================================================
// CAF NAMING MODULE
// ============================================================================

// Define Phase 6 resource descriptors for CAF naming
var phase6NamingDescriptors = [
  {
    alias: 'apiManagement'
    prefix: ''
    abbreviation: 'apim'
    component: ''
    fallback: 'apim-${location}-phase6'
  }
  {
    alias: 'apimNsg'
    prefix: ''
    abbreviation: 'nsg'
    component: 'apim'
    fallback: 'nsg-apim-${location}'
  }
  {
    alias: 'botService'
    prefix: ''
    abbreviation: 'bot'
    component: ''
    fallback: 'bot-${location}-phase6'
  }
  {
    alias: 'fabricCapacity'
    prefix: ''
    abbreviation: 'fabric'
    component: ''
    fallback: 'fabric-${location}-phase6'
  }
  {
    alias: 'logicAppPlan'
    prefix: ''
    abbreviation: 'asp'
    component: 'logic'
    fallback: 'asp-logic-${location}'
  }
]

module cafNaming './helpers/caf-naming/main.bicep' = {
  name: 'cafNaming-phase6-${phase6DeploymentNameSuffix}'
  params: {
    baseName: 'ailz'
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: {}
    defaultTags: tags
    resourceDescriptors: phase6NamingDescriptors
  }
}

// ============================================================================
// VARIABLES
// ============================================================================

// Use optional parameters as part of deployment names (no impact to resource names/IDs)
var phase6DeploymentNameSuffix = substring(uniqueString(softDeleteSuffixVersion, fabricCapacityLocation, apimSubnetResourceId), 0, 6)

var enableDiagnosticSettings = (deployToggles.?diagnosticSettings ?? true) && !empty(logAnalyticsWorkspaceResourceId)

var apimNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${apimNsgName}'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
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

var apimDiagnosticSettings = enableDiagnosticSettings ? [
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
  apiManagement: indexOf(networkAliasList, 'apiManagement')
  apimNsg: indexOf(networkAliasList, 'apimNsg')
  botService: indexOf(networkAliasList, 'botService')
  fabricCapacity: indexOf(networkAliasList, 'fabricCapacity')
  logicAppPlan: indexOf(networkAliasList, 'logicAppPlan')
}

// CAF-generated resource names
var apimName = networkAliasIndex.apiManagement >= 0
  ? networkNameList[networkAliasIndex.apiManagement]
  : 'apim-${location}-fallback'
var apimNsgName = networkAliasIndex.apimNsg >= 0
  ? networkNameList[networkAliasIndex.apimNsg]
  : 'nsg-apim-${location}-fallback'
var botServiceName = networkAliasIndex.botService >= 0
  ? networkNameList[networkAliasIndex.botService]
  : 'bot-${location}-fallback'
var logicAppPlanName = networkAliasIndex.logicAppPlan >= 0
  ? networkNameList[networkAliasIndex.logicAppPlan]
  : 'asp-logic-${location}-fallback'

// Private Endpoint Subnet Resource ID (from Phase 1 VNet)
var workloadName = !empty(namingConfiguration.?global.?workload ?? '') ? (namingConfiguration.?global.?workload ?? 'ailz') : 'ailz'
var environmentName = !empty(namingConfiguration.?global.?environment ?? '') ? (namingConfiguration.?global.?environment ?? 'dev') : 'dev'
var instanceName = !empty(namingConfiguration.?global.?instance ?? '') ? (namingConfiguration.?global.?instance ?? '001') : '001'
var peSubnetName = 'snet-pe-${workloadName}-${environmentName}-${location}-${instanceName}'
var peSubnetId = !empty(virtualNetworkResourceId) ? '${virtualNetworkResourceId}/subnets/${peSubnetName}' : ''

// ============================================================================
// 1. API MANAGEMENT NSG
// ============================================================================

module apimNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployToggles.apiManagementNsg) {
  name: 'apim-nsg-deployment'
  params: {
    name: apimNsgName
    location: location
    tags: tags
    diagnosticSettings: apimNsgDiagnosticSettings
  }
}

// ============================================================================
// 2. API MANAGEMENT
// ============================================================================

module apiManagement 'br/public:avm/res/api-management/service:0.6.0' = if (deployToggles.apiManagement) {
  name: 'apim-deployment'
  params: {
    name: apimName
    location: location
    tags: tags
    diagnosticSettings: apimDiagnosticSettings
    sku: 'Developer'
    publisherEmail: 'admin@contoso.com'
    publisherName: 'Contoso'
  }
}

// ============================================================================
// 3. AZURE BOT SERVICE
// ============================================================================

// Bot Service configuration with Application Insights integration
var isBotEnabled = deployToggles.botService
var botServiceRequiredDefaults = {
  name: botServiceName
  // Bot Service is constrained to global; force to 'global' to avoid empty/invalid locations
  location: 'global'
  tags: tags
}

// Reference the existing Application Insights resource for telemetry configuration
// This avoids using reference() in variable context which causes ARM validation errors
resource existingAppInsights 'Microsoft.Insights/components@2020-02-02' existing = if (!empty(appInsightsResourceId)) {
  name: last(split(appInsightsResourceId, '/'))
}

// Get App Insights values from existing resource or from botServiceDefinition
// The null-forgiving operator (!) is safe here because we check !empty(appInsightsResourceId) first
var developerAppInsightKey = !empty(botServiceDefinition.?developerAppInsightKey ?? '')
  ? (botServiceDefinition.?developerAppInsightKey ?? '')
  : (!empty(appInsightsResourceId) ? (existingAppInsights!.properties.?InstrumentationKey ?? '') : '')
var developerAppInsightsApplicationId = !empty(botServiceDefinition.?developerAppInsightsApplicationId ?? '')
  ? (botServiceDefinition.?developerAppInsightsApplicationId ?? '')
  : (!empty(appInsightsResourceId) ? (existingAppInsights!.properties.?AppId ?? '') : '')

var botServiceTelemetryDefaults = {
  developerAppInsightKey: developerAppInsightKey
  developerAppInsightsApplicationId: developerAppInsightsApplicationId
}
var botServiceConfig = union(union(botServiceDefinition ?? {}, botServiceRequiredDefaults), botServiceTelemetryDefaults)

// Validate required bot inputs when toggle is enabled (assertions removed to avoid experimental feature)
var botConfigValid = !isBotEnabled || (!empty(botServiceDefinition.?endpoint ?? '') && !empty(botServiceDefinition.?msaAppId ?? ''))
var botServiceDeployed = isBotEnabled && botConfigValid

module botService 'wrappers/avm.res.botservice.bot.bicep' = if (botServiceDeployed) {
  name: 'bot-service-deployment'
  params: {
    botService: botServiceConfig
  }
}

// Configure diagnostic settings for Bot Service when deployed.
// Diagnostic settings are deployed as a separate module to avoid circular reference issues.
// The Bot Service module outputs the resource name, which we use for scoping the diagnostic settings.
// This avoids using an 'existing' resource reference with a name that depends on CAF naming outputs,
// which would cause ARM validation errors ("reference() not expected at this location").

module botServiceDiagnosticSettingsModule 'helpers/bot-service-diagnostic-settings.bicep' = if (botServiceDeployed && enableDiagnosticSettings) {
  name: 'bot-service-diagnostic-settings'
  params: {
    botServiceName: botService!.outputs.name
    logAnalyticsWorkspaceResourceId: logAnalyticsWorkspaceResourceId
  }
}

// ============================================================================
// 4. LOGIC APP STANDARD PLAN (OPTIONAL)
// ============================================================================

module logicAppPlan 'br/public:avm/res/web/serverfarm:0.4.0' = if (deployToggles.logicAppsWorkflowStandard) {
  name: 'logic-app-plan-deployment'
  params: {
    name: logicAppPlanName
    location: location
    tags: tags
    skuName: 'WS1'
  }
}

// ============================================================================
// 5. PRIVATE ENDPOINTS
// ============================================================================

// 5.1 API Management Private Endpoint
// Deploy private endpoint when APIM is enabled AND required resources (subnet, DNS zone) are provided
module privateEndpointAPIManagement 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployToggles.apiManagement && !empty(peSubnetId) && !empty(privateDnsZoneAPIMId)) {
  name: 'pe-apim-deployment'
  params: {
    name: 'pe-${apimName}'
    location: location
    tags: tags
    subnetResourceId: peSubnetId
    privateLinkServiceConnections: [
      {
        name: 'apimConnection'
        properties: {
          privateLinkServiceId: apiManagement!.outputs.resourceId
          groupIds: ['Gateway']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'apimDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'apimARecord'
          privateDnsZoneResourceId: privateDnsZoneAPIMId
        }
      ]
    }
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

output apiManagementResourceId string = deployToggles.apiManagement ? apiManagement!.outputs.resourceId : ''
output apimNsgResourceId string = deployToggles.apiManagementNsg ? apimNsg!.outputs.resourceId : ''
output botServiceResourceId string = botServiceDeployed ? botService!.outputs.resourceId : ''
output botServiceName string = botServiceDeployed ? botService!.outputs.name : ''
output botServiceEndpoint string = botServiceDeployed ? botService!.outputs.endpoint : ''
output botServiceMsaAppId string = botServiceDeployed ? botService!.outputs.msaAppId : ''
output logicAppPlanResourceId string = deployToggles.logicAppsWorkflowStandard ? logicAppPlan!.outputs.resourceId : ''

// Note: Fabric Capacity requires additional configuration not available in standard AVM modules
// This should be deployed manually or via custom modules after Phase 6 completes
