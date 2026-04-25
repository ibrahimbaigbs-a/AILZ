metadata name = 'AI/ML Landing Zone - Phase 2 (AI/Data Platform)'
metadata description = 'Phase 2: Azure AI Foundry (core), Bing Grounding, Cosmos DB, Container Apps, Container Registry, App Insights, NSGs. Depends on Phase 1 (VNet, Log Analytics, Key Vault, Storage, AI Search).'

targetScope = 'resourceGroup'

// ============================================================================
// TYPE IMPORTS
// ============================================================================

import {
  cafNamingConfigurationType
  tagsType
  aiFoundryDefinitionType
  kSGroundingWithBingDefinitionType
} from './common/types.bicep'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Required. Per-service deployment toggles.')
param deployToggles object = {
  aiFoundry: true // Azure AI Foundry - CORE service (always deployed in Phase 2)
  aiFoundryRbac: true // Deploy RBAC for AI Foundry <-> AI Search integration
  // When true, enables AI Foundry Agent Service by provisioning capability hosts.
  // This is gated at runtime to the "standard agent setup" (Search + Storage + Cosmos connections).
  aiFoundryAgentService: false
  bingGrounding: false // Bing Search grounding - Optional knowledge source for AI Foundry
  cosmosDb: true
  containerEnv: true
  containerRegistry: true
  appInsights: false // DISABLED by default - App Insights created in Phase 1 with Log Analytics
  peNsg: true
  agentNsg: true
  acaEnvironmentNsg: true
  appConfig: false // Optional
  privateEndpoints: true // Deploy private endpoints for Phase 2 services
  diagnosticSettings: true
  // GitHub Runner Job - Serverless self-hosted runner using Container Apps Jobs
  // Scales to zero when idle, pay-per-execution billing, eliminates VM quota constraints
  githubRunnerJob: false
}

// Normalize deploy toggles so missing properties in user-supplied objects fall back to defaults
var deployTogglesDefaults = {
  aiFoundry: true
  aiFoundryRbac: true
  aiFoundryAgentService: false
  bingGrounding: false
  cosmosDb: true
  containerEnv: true
  containerRegistry: true
  appInsights: false // DISABLED by default - App Insights created in Phase 1 with Log Analytics
  peNsg: true
  agentNsg: true
  acaEnvironmentNsg: true
  appConfig: false
  privateEndpoints: true
  githubRunnerJob: false // Serverless GitHub runner via Container Apps Jobs
}

var deployTogglesEffective = union(deployTogglesDefaults, deployToggles ?? {})

@description('Optional. Azure region for Phase 2 resources. Defaults to the resource group location.')
param location string = resourceGroup().location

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

@description('Optional. Soft-delete suffix version for resources with soft-delete. Change only when encountering soft-delete conflicts.')
param softDeleteSuffixVersion string = 'v11'

@description('Optional. Base name for resource naming, derived from subscription, resource group, and location. Used for CAF naming patterns.')
param baseName string = substring(
  uniqueString(subscription().id, resourceGroup().name, location, softDeleteSuffixVersion),
  0,
  12
)

@description('Optional. CAF naming configuration with global settings and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType

@description('Optional. Tags to apply to all deployed resources.')
param tags tagsType = {}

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

@description('Required. Resource ID of the Log Analytics Workspace created in Phase 1.')
param logAnalyticsWorkspaceResourceId string

@description('Optional. Resource ID of the Application Insights (frontend) instance created in Phase 1. Used to create a Foundry project connection so it appears under "Connected resources".')
param appInsightsResourceId string = ''

@description('Optional. Resource ID of the Key Vault instance created in Phase 1. Used to create a Foundry project connection so it appears under "Connected resources".')
param keyVaultResourceId string = ''

// Enable Azure Monitor Diagnostic Settings (resource logs/metrics) for supported resources.
var enableDiagnosticSettings = deployToggles.?diagnosticSettings ?? true

var cosmosDbDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${cosmosDbName}'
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

var acrDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${containerRegistryName}'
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

// Generic diagnostic settings template for NSG/App Configuration (allLogs + AllMetrics)
// NOTE: This shape matches AVM `diagnosticSettings` input (logCategoriesAndGroups/metricCategories).
var peNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${peNsgName}'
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

var agentNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${agentNsgName}'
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

var acaNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${acaNsgName}'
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

var appConfigDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${appConfigName}'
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

@description('Required. Virtual Network Resource ID from Phase 1 for private endpoint subnet reference.')
param vnetResourceId string

@description('Required. Private DNS Zone Resource ID for Cosmos DB from Phase 1.')
param privateDnsZoneCosmosId string

@description('Required. Private DNS Zone Resource ID for Container Registry from Phase 1.')
param privateDnsZoneAcrId string

@description('Required. Private DNS Zone Resource ID for Container Apps from Phase 1.')
param privateDnsZoneContainerAppsId string

@description('Required. Private DNS Zone Resource ID for Application Insights from Phase 1.')
param privateDnsZoneAppInsightsId string

@description('Required. Private DNS Zone Resource ID for App Configuration from Phase 1.')
param privateDnsZoneAppConfigId string

@description('Required. Private DNS Zone Resource ID for Cognitive Services from Phase 1 (for AI Foundry).')
param privateDnsZoneCognitiveServicesId string

@description('Required. Private DNS Zone Resource ID for OpenAI from Phase 1 (for AI Foundry).')
param privateDnsZoneOpenAiId string

@description('Required. Private DNS Zone Resource ID for AI Services from Phase 1 (for AI Foundry).')
param privateDnsZoneAiServicesId string

@description('Required. Resource ID of the Storage Account from Phase 1 (for AI Foundry).')
param storageAccountResourceId string

@description('Required. Resource ID of the AI Search service from Phase 1 (for AI Foundry).')
param searchServiceResourceId string

@description('Required. System-assigned managed identity principal ID for the AI Search service from Phase 1 (for AI Foundry RBAC).')
param searchServicePrincipalId string

@description('Optional. Existing Cosmos DB resource ID to reuse for AI Foundry integration. When provided, RBAC assignments will be configured for this existing Cosmos DB instead of a newly deployed one.')
param existingCosmosDbResourceId string = ''

@description('Optional. Skip account capability host creation if Azure auto-created one. When Azure provisions AI Foundry with Agent Service enabled, it may auto-create an account capability host named <accountName>@aml_aiagentservice. Set to true to skip duplicate creation and avoid conflicts.')
param skipAccountCapabilityHost bool = false

@description('Optional. Name of the existing account capability host to reference when skipAccountCapabilityHost is true. Default: the Azure-generated name pattern is <accountName>@aml_aiagentservice.')
param existingAccountCapabilityHostName string = ''

@description('Optional. Skip project capability host creation when it already exists. Capability hosts are immutable and cannot be updated once deployed. Set to true on re-runs to avoid deployment failures.')
param skipProjectCapabilityHost bool = false

@description('Optional. Name of the existing project capability host to reference when skipProjectCapabilityHost is true. Default: caphostproj.')
param existingProjectCapabilityHostName string = 'caphostproj'

@description('Optional. Enable the delay script between capability host deployments. Requires storage account shared key access. Set to false when Azure Policy blocks shared key access.')
param enableCapabilityHostDelayScript bool = true

@description('Optional. AI Foundry project configuration (account/project, networking, associated resources, and deployments).')
param aiFoundryDefinition aiFoundryDefinitionType = {}

// Compute effective Cosmos DB resource ID for AI Foundry integration (existing OR newly deployed)
// PRIORITY: Use existing Cosmos DB if provided, otherwise use newly deployed Cosmos DB from Phase 2
var effectiveCosmosDbResourceId = !empty(existingCosmosDbResourceId)
  ? existingCosmosDbResourceId
  : (deployTogglesEffective.cosmosDb ? cosmosDb!.outputs.resourceId : '')

// ==============================================================================
// Resource Name Extraction from Resource IDs
// ==============================================================================
// The AVM uses resource names (not custom names) as connection names.
// Extract the last segment of each resource ID to get the resource name.
// Format: /subscriptions/{sub}/resourceGroups/{rg}/providers/{provider}/{type}/{name}

// Extract Storage Account name from resource ID (last segment after final '/')
var storageAccountName = !empty(storageAccountResourceId)
  ? last(split(storageAccountResourceId, '/'))!
  : ''

// Extract AI Search service name from resource ID (last segment after final '/')
var searchServiceName = !empty(searchServiceResourceId)
  ? last(split(searchServiceResourceId, '/'))!
  : ''

// Extract Cosmos DB account name from resource ID (last segment after final '/')
// Uses effectiveCosmosDbResourceId which includes existing OR newly deployed Cosmos DB
var cosmosDbAccountName = !empty(effectiveCosmosDbResourceId)
  ? last(split(effectiveCosmosDbResourceId, '/'))!
  : ''

@description('Conditional. Grounding with Bing configuration. Required if deployToggles.bingGrounding is true.')
param groundingWithBingDefinition kSGroundingWithBingDefinitionType?

@description('Optional. Security Group Object IDs to grant App Configuration access. When specified, these groups receive App Configuration Data Reader and Data Owner roles.')
param securityGroupObjectIds array = []

@description('Optional. Performance configuration for Azure services. Enables high-performance defaults for Cosmos DB and Container Apps.')
param performanceConfiguration object = {
  cosmosDb: {
    defaultConsistencyLevel: 'Session' // Optimal balance of consistency and performance
    enableVectorSearch: true        // Enable vector search capability for AI scenarios
  }
  containerApps: {
    workloadProfileType: 'D4'       // Dedicated compute for production workloads
    minimumCount: 1                 // Minimum replicas for availability
    maximumCount: 5                 // Maximum replicas for scaling
    enableKedaScaling: true         // Enable KEDA-based autoscaling
    kedaScaleRules: {
      http: { minReplicas: 1, maxReplicas: 5, concurrentRequests: 100 }
      cpu: { minReplicas: 1, maxReplicas: 5, targetUtilization: 70 }
      memory: { minReplicas: 1, maxReplicas: 5, targetUtilization: 70 }
    }
  }
}

// ============================================================================
// GITHUB RUNNER JOB CONFIGURATION (Serverless Alternative to VMSS)
// ============================================================================
// Event-driven Container Apps Job for GitHub Actions self-hosted runners.
// Scales to zero when idle, pay-per-execution billing, eliminates VM quota constraints.
// Reference: https://learn.microsoft.com/en-us/azure/container-apps/tutorial-ci-cd-runners-jobs

@description('Optional. GitHub Runner Job configuration. Enables serverless self-hosted GitHub Actions runners via Container Apps Jobs.')
param githubRunnerJobConfig object = {
  // GitHub repository configuration (format: "owner/repo" or "org" for org-level runners)
  githubOwner: ''       // Required if enabled: GitHub org/user (e.g., "mcaps-microsoft")
  githubRepo: ''        // Required if enabled: Repository name (e.g., "ai-first-migrate-ailz")
  runnerScope: 'repo'   // 'repo' for repository-level, 'org' for organization-level
  // Container image (must exist in ACR before deployment)
  containerImage: 'github-actions-runner:latest'
  // Scaling configuration
  maxExecutions: 10     // Maximum concurrent job executions (1-50)
  minExecutions: 0      // Minimum executions (0 = scale-to-zero when idle)
  pollingInterval: 30   // Seconds between GitHub queue polling (15-300)
  // Resource allocation per runner
  cpu: '2.0'            // CPU cores per execution (0.25-4.0)
  memory: '4Gi'         // Memory per execution (0.5Gi-16Gi)
  replicaTimeout: 1800  // Max job execution time in seconds (default: 30 min)
  // Runner identity
  runnerLabels: 'self-hosted,linux,x64,azure,container-apps,ai-landing-zone'
  runnerGroup: 'Default'
}

// ============================================================================
// GITHUB RUNNER AUTHENTICATION (Hybrid: PAT for KEDA + GitHub App for Container)
// ============================================================================
// KEDA Scaler: Uses PAT (kedaAuthToken) for queue polling - only needs repo READ access
// Container: Uses GitHub App for runner registration - generates fresh tokens at runtime

@description('Conditional. PAT for KEDA scaler to poll GitHub Actions queue. Only needs repo READ access (not admin). Required if deployToggles.githubRunnerJob is true.')
@secure()
param kedaAuthToken string = ''

@description('Conditional. GitHub App ID for container runner registration. Required if deployToggles.githubRunnerJob is true.')
param githubAppId string = ''

@description('Conditional. GitHub App private key (PEM format) for container runner registration. Required if deployToggles.githubRunnerJob is true.')
@secure()
param githubAppPrivateKey string = ''

// ============================================================================
// CAF NAMING MODULE
// ============================================================================

// Compute short baseName for resources with strict naming (e.g., ACR, Storage Account)
var baseNameShortLength = length(baseName) >= 6 ? 6 : length(baseName)
var baseNameShort = substring(baseName, 0, baseNameShortLength)

// Sanitized CAF segments for strict-naming resources (no hyphens, constrained length)
var envCode = replace(namingConfiguration.?global.?environment ?? '', '-', '')
var versionCode = replace(namingConfiguration.?global.?version ?? '', '-', '')
var instanceCode = replace(namingConfiguration.?global.?instance ?? '', '-', '')
var locationCodeRaw = namingConfiguration.?global.?locationCode ?? (length(location) >= 3
  ? substring(location, 0, 3)
  : location)
var locationCode = replace(toLower(locationCodeRaw), '-', '')

// Define Phase 2 resource descriptors for CAF naming
var phase2NamingDescriptors = [
  { alias: 'aiFoundry', prefix: '', abbreviation: 'aifoundry', component: '', fallback: 'aifoundry-${location}-phase2' }
  { alias: 'bingGrounding', prefix: '', abbreviation: 'bing', component: '', fallback: 'bing-${location}-phase2' }
  { alias: 'cosmosDb', prefix: '', abbreviation: 'cosmos', component: '', fallback: 'cosmos-${location}-phase2' }
  { alias: 'containerEnv', prefix: '', abbreviation: 'cae', component: '', fallback: 'cae-${location}-phase2' }
  {
    alias: 'containerRegistry'
    abbreviation: 'acr'
    separator: ''
    workload: baseNameShort
    fallback: 'acrfallback'
  }
  {
    alias: 'appInsights'
    prefix: ''
    abbreviation: 'appi'
    component: ''
    fallback: 'appi-${location}-phase2'
  }
  { alias: 'peNsg', prefix: '', abbreviation: 'nsg', component: 'pe', fallback: 'nsg-pe-${location}' }
  {
    alias: 'agentNsg'
    prefix: ''
    abbreviation: 'nsg'
    component: 'agent'
    fallback: 'nsg-agent-${location}'
  }
  { alias: 'acaNsg', prefix: '', abbreviation: 'nsg', component: 'aca', fallback: 'nsg-aca-${location}' }
  {
    alias: 'appConfig'
    prefix: ''
    abbreviation: 'appcs'
    component: ''
    fallback: 'appcs-${location}-phase2'
  }
]

module cafNaming './helpers/caf-naming/main.bicep' = {
  name: 'cafNaming-phase2-deployment'
  params: {
    baseName: baseName
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: {}
    defaultTags: tags
    resourceDescriptors: phase2NamingDescriptors
  }
}

// ============================================================================
// VARIABLES
// ============================================================================

// Extract CAF-generated names from the naming helper module
var networkAliasList = cafNaming.outputs.resourceAliases
var networkNameList = cafNaming.outputs.resourceNames

// Create index mapping for name lookups
var networkAliasIndex = {
  aiFoundry: indexOf(networkAliasList, 'aiFoundry')
  bingGrounding: indexOf(networkAliasList, 'bingGrounding')
  cosmosDb: indexOf(networkAliasList, 'cosmosDb')
  containerEnv: indexOf(networkAliasList, 'containerEnv')
  containerRegistry: indexOf(networkAliasList, 'containerRegistry')
  appInsights: indexOf(networkAliasList, 'appInsights')
  peNsg: indexOf(networkAliasList, 'peNsg')
  agentNsg: indexOf(networkAliasList, 'agentNsg')
  acaNsg: indexOf(networkAliasList, 'acaNsg')
  appConfig: indexOf(networkAliasList, 'appConfig')
}

// CAF-generated resource names
// AI Foundry AVM has two naming requirements:
// 1. baseName parameter: <= 12 chars (used internally by AVM for resource naming)
// 2. accountName: The actual Cognitive Services resource name (CAF-compliant, globally unique)
//
// Strategy:
// - baseName: Short identifier for AVM internal use (e.g., "aifalzint")
// - accountName: Full CAF-compliant name (e.g., "aif-ailz-int-eus2-001") - globally unique subdomain

// Check if user wants random suffix for AI Foundry subdomain (prevents soft-delete conflicts)
var aiFoundryUseRandomSuffix = namingConfiguration.?resources.?aiFoundry.?useRandomSuffix ?? false
var aiFoundryRandomSuffix = substring(uniqueString(subscription().id, resourceGroup().name, softDeleteSuffixVersion), 0, 5)

// Unique suffix for resources with soft-delete (App Configuration, Key Vault, Cosmos DB, APIM)
// These resources have globally unique names AND soft-delete, so they need unique suffixes
// to avoid conflicts when redeploying after deletion
var softDeleteUniqueSuffix = substring(uniqueString(subscription().id, resourceGroup().name, location, softDeleteSuffixVersion), 0, 5)

// Short baseName for AVM (max 12 chars): "aif" + workload + env + optional version/suffix
var aiFoundryWorkloadShort = !empty(baseNameShort) ? substring(toLower(baseNameShort), 0, min(length(baseNameShort), aiFoundryUseRandomSuffix ? 2 : 4)) : 'wl'
var aiFoundryEnvShort = !empty(envCode) ? substring(toLower(envCode), 0, min(length(envCode), aiFoundryUseRandomSuffix ? 2 : 3)) : 'env'
var aiFoundryVersionShort = !empty(versionCode) ? substring(versionCode, 0, min(length(versionCode), 2)) : ''
var aiFoundryBaseNameCaf = aiFoundryUseRandomSuffix 
  ? 'aif${aiFoundryWorkloadShort}${aiFoundryEnvShort}${aiFoundryRandomSuffix}' 
  : 'aif${aiFoundryWorkloadShort}${aiFoundryEnvShort}${aiFoundryVersionShort}'
// Ensure final baseName is <= 12 chars (AVM requirement)
var aiFoundryBaseName = substring(aiFoundryBaseNameCaf, 0, min(length(aiFoundryBaseNameCaf), 12))

// Full CAF-compliant accountName: aif-{workload}-{env}-{location}-{instance}[-{suffix}]
// This is the actual Azure resource name (Cognitive Services account)
// Format: aif-ailz-int-eus2-001 or aif-ailz-int-eus2-001-x7y2z (with soft-delete suffix)
var aiFoundryWorkload = namingConfiguration.?global.?workload ?? 'ailz'
var aiFoundryEnv = namingConfiguration.?global.?environment ?? 'dev'
var aiFoundryInstance = namingConfiguration.?global.?instance ?? '001'
// Use CAF location code from namingConfiguration, or derive from cafLocationCodeMap
var cafLocationCodeMap = {
  australiacentral: 'auc'
  australiaeast: 'aue'
  brazilsouth: 'brs'
  canadacentral: 'cac'
  canadaeast: 'cae'
  centralindia: 'inc'
  centralus: 'cus'
  eastasia: 'eas'
  eastus: 'eus'
  eastus2: 'eus2'
  francecentral: 'frc'
  germanywestcentral: 'gwc'
  japaneast: 'jpe'
  japanwest: 'jpw'
  koreacentral: 'krc'
  northeurope: 'neu'
  northcentralus: 'ncus'
  southcentralus: 'scus'
  southeastasia: 'sea'
  swedencentral: 'sec'
  switzerlandnorth: 'swn'
  uksouth: 'uks'
  ukwest: 'ukw'
  westcentralus: 'wcus'
  westeurope: 'weu'
  westus: 'wus'
  westus2: 'wus2'
  westus3: 'wus3'
}
var locationLower = toLower(location)
var aiFoundryLocationCodeOverride = namingConfiguration.?global.?locationCode ?? ''
var aiFoundryLocationCode = !empty(aiFoundryLocationCodeOverride)
  ? aiFoundryLocationCodeOverride
#disable-next-line use-safe-access
  : (contains(cafLocationCodeMap, locationLower) ? cafLocationCodeMap[locationLower] : substring(locationLower, 0, min(length(locationLower), 4)))
var aiFoundryAccountNameBase = 'aif-${aiFoundryWorkload}-${aiFoundryEnv}-${aiFoundryLocationCode}-${aiFoundryInstance}'
// Add unique suffix if configured (for soft-delete conflict avoidance)
var aiFoundryAccountName = aiFoundryUseRandomSuffix 
  ? '${aiFoundryAccountNameBase}-${aiFoundryRandomSuffix}'
  : aiFoundryAccountNameBase
var bingGroundingName = networkAliasIndex.bingGrounding >= 0
  ? networkNameList[networkAliasIndex.bingGrounding]
  : 'bing-${location}-fallback'
var cosmosDbName = networkAliasIndex.cosmosDb >= 0
  ? networkNameList[networkAliasIndex.cosmosDb]
  : 'cosmos-${location}-fallback'
var containerEnvName = networkAliasIndex.containerEnv >= 0
  ? networkNameList[networkAliasIndex.containerEnv]
  : 'cae-${location}-fallback'
// ACR requires 5-50 chars, alphanumeric only (no hyphens). Build a compliant name.
var containerRegistryNameRaw = replace(
  'acr${baseNameShort}${envCode}${versionCode}${locationCode}${instanceCode}',
  '-',
  ''
)
var containerRegistryNamePre = substring(containerRegistryNameRaw, 0, min(length(containerRegistryNameRaw), 50))
var containerRegistryName = length(containerRegistryNamePre) >= 5
  ? containerRegistryNamePre
  : toLower(format('acr{0}{1}xx', !empty(baseNameShort) ? baseNameShort : 'base', locationCode))
var appInsightsBaseName = !empty(baseName) ? format('appi-{0}', baseName) : format('appi-{0}-fallback', location)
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

// Normalize App Insights definitions with defaults applied and flatten for iteration
var appInsightsConfigList = [
  for appInsight in items(appInsightsDefinitions): {
    key: appInsight.key
    deploy: bool((union(appInsightsDefaults, appInsight.value ?? {})).deploy)
    nameOverride: (union(appInsightsDefaults, appInsight.value ?? {})).name ?? ''
    // Ensure a concrete name exists to satisfy ARM property access even when nameOverride is empty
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

var peNsgName = networkAliasIndex.peNsg >= 0 ? networkNameList[networkAliasIndex.peNsg] : 'nsg-pe-${location}-fallback'
var agentNsgName = networkAliasIndex.agentNsg >= 0
  ? networkNameList[networkAliasIndex.agentNsg]
  : 'nsg-agent-${location}-fallback'
var acaNsgName = networkAliasIndex.acaNsg >= 0
  ? networkNameList[networkAliasIndex.acaNsg]
  : 'nsg-aca-${location}-fallback'

// App Configuration name with unique suffix to avoid soft-delete conflicts
// App Configuration has globally unique names AND soft-delete with purge protection
var appConfigBaseName = networkAliasIndex.appConfig >= 0
  ? networkNameList[networkAliasIndex.appConfig]
  : 'appcs-${location}-fallback'
var appConfigName = '${appConfigBaseName}-${softDeleteUniqueSuffix}'

// Private Endpoint Subnet Resource ID (from Phase 1 VNet)
var peSubnetName = 'snet-pe-${namingConfiguration.?global.?workload ?? 'ailz'}-${namingConfiguration.?global.?environment ?? 'dev'}-${location}-${namingConfiguration.?global.?instance ?? '001'}'
var peSubnetId = !empty(vnetResourceId) ? '${vnetResourceId}/subnets/${peSubnetName}' : ''

// Agent Subnet Resource ID (from Phase 1 VNet) - Required for AI Foundry capability hosts
var agentSubnetName = 'snet-agent-${namingConfiguration.?global.?workload ?? 'ailz'}-${namingConfiguration.?global.?environment ?? 'dev'}-${location}-${namingConfiguration.?global.?instance ?? '001'}'
var agentSubnetId = !empty(vnetResourceId) ? '${vnetResourceId}/subnets/${agentSubnetName}' : ''

// AI Foundry configuration variables
var aiFoundryDefinitionWithTags = union(aiFoundryDefinition, {
  baseName: aiFoundryBaseName
  tags: union(tags, aiFoundryDefinition.?tags ?? {})
})

// Boolean flag indicating whether capability hosts should be created for AI Foundry
var aiFoundryConfigObj = !empty(aiFoundryDefinition.?aiFoundryConfiguration)
  ? aiFoundryDefinition.aiFoundryConfiguration!
  : {}

var aiFoundryAgentServiceRequested = contains(aiFoundryConfigObj, 'createCapabilityHosts')
  ? bool(aiFoundryConfigObj.createCapabilityHosts!)
  : (contains(deployTogglesEffective, 'aiFoundryAgentService')
      ? bool(deployTogglesEffective.aiFoundryAgentService)
      : false)

// Standard agent setup requires BYO Search + Storage + Cosmos connections.
// Only enable capability hosts when all prerequisite resource IDs are available.
var aiFoundryStandardAgentSetupEnabled = aiFoundryAgentServiceRequested && !empty(searchServiceResourceId) && !empty(storageAccountResourceId) && !empty(effectiveCosmosDbResourceId)

// Static condition for capability hosts module (uses parameters only, no module outputs)
// This enables the if-condition to be evaluated at deployment start
var capabilityHostsCanBeDeployed = aiFoundryAgentServiceRequested && !empty(searchServiceResourceId) && !empty(storageAccountResourceId) && (!empty(existingCosmosDbResourceId) || deployTogglesEffective.cosmosDb)

var aiFoundryProjectEnabled = contains(aiFoundryConfigObj, 'allowProjectManagement')
  ? aiFoundryConfigObj.allowProjectManagement!
  : true

var aiFoundryDefaultProjectName = '${aiFoundryAccountName}-default-project'

// ============================================================================
// 1. AZURE AI FOUNDRY (CORE SERVICE)
// ============================================================================

// AI Foundry is the CORE service of Phase 2 (AI/Data Platform)
// Deployed with default models: gpt-4.1 (2025-04-14), text-embedding-3-large (v1)
// Connects to Phase 1: Storage, Key Vault, VNet, AI Search, Log Analytics

module aiFoundry 'wrappers/avm.ptn.ai-ml.ai-foundry.bicep' = if (deployTogglesEffective.aiFoundry) {
  name: 'aiFoundryDeployment-phase2'
  params: {
    aiFoundry: union(
      {
        // Required
        baseName: aiFoundryBaseName

        // Optionals with defaults
        // CRITICAL: Default false to prevent AI Foundry from creating duplicate Key Vault/Storage/Cosmos.
        // When Agent Service is enabled, this must be true so account-level capability hosts can be created.
        includeAssociatedResources: aiFoundryStandardAgentSetupEnabled
        location: location
        tags: tags

        privateEndpointSubnetResourceId: peSubnetId

        aiFoundryConfiguration: {
          accountName: aiFoundryAccountName // CAF-compliant: aif-{workload}-{env}-{location}-{instance}
          allowProjectManagement: aiFoundryProjectEnabled
          // CRITICAL FIX: Disable AVM capability host creation - use custom module instead
          // The AVM has a race condition when using network injection (agent subnet):
          // it expects Azure to auto-create the account capability host, but this doesn't happen.
          // Our custom module (ai-foundry-capability-hosts.bicep) creates capability hosts explicitly.
          // Reference: https://github.com/Azure/AI-Landing-Zones/blob/main/bicep/CHANGELOG.md#0115
          createCapabilityHosts: false
          disableLocalAuth: true // SECURITY: Match Terraform - Entra ID authentication only (no API keys)
          // SECURITY: Enforce deny-by-default network ACLs with no Azure services bypass.
          // Preserve any user-provided ACLs but force secure defaults.
          networkAcls: union(aiFoundryConfigObj.?networkAcls ?? {}, {
            defaultAction: 'Deny'
            bypass: 'None'
          })
          location: location

          // IMPORTANT: Only include the agent service subnet when capability hosts are enabled.
          // Passing it when disabled can trigger unnecessary backend validation/updates and slow deployments.
          networking: union(
            {
              aiServicesPrivateDnsZoneResourceId: privateDnsZoneAiServicesId
              openAiPrivateDnsZoneResourceId: privateDnsZoneOpenAiId
              cognitiveServicesPrivateDnsZoneResourceId: privateDnsZoneCognitiveServicesId
            },
            aiFoundryStandardAgentSetupEnabled ? { agentServiceSubnetResourceId: agentSubnetId } : {}
          )
          
          // SECURITY: Explicitly disable trusted services bypass for AI Foundry
          // Private endpoints and shared private links provide secure connectivity
          networkAclBypass: 'None'

          project: aiFoundryProjectEnabled
            ? {
                name: aiFoundryDefaultProjectName
                displayName: 'Default AI Foundry Project'
                description: 'Default project for AI Foundry in Phase 2 deployment.'
              }
            : null
        }

        aiModelDeployments: contains(aiFoundryDefinition, 'aiModelDeployments')
          ? aiFoundryDefinition.aiModelDeployments!
          : [
              {
                model: {
                  format: 'OpenAI'
                  name: 'gpt-4.1'
                  version: '2025-04-14'
                }
                name: 'gpt-4.1'
                sku: {
                  name: 'GlobalStandard'
                  capacity: 500
                }
              }
              {
                model: {
                  format: 'OpenAI'
                  name: 'gpt-5.2'
                  version: '2025-10-01'
                }
                name: 'gpt-5.2'
                sku: {
                  name: 'GlobalStandard'
                  capacity: 500
                }
              }
              {
                model: {
                  format: 'OpenAI'
                  name: 'text-embedding-3-large'
                  version: '1'
                }
                name: 'text-embedding-3-large'
                sku: {
                  name: 'GlobalStandard'
                  capacity: 300
                }
              }
            ]

        // Phase 1/2 resource references (used to create Foundry "Connected resources" connections)
        aiSearchConfiguration: {
          existingResourceId: searchServiceResourceId
        }
        keyVaultConfiguration: {
          existingResourceId: keyVaultResourceId
        }
        storageAccountConfiguration: {
          existingResourceId: storageAccountResourceId // AI Foundry uses Phase 1 main storage (where user data/documents are stored)
        }
        // Only connect Cosmos DB when an existing/new resource ID is available.
        // This supports the Agent Service "standard agent setup" gating.
      },
      !empty(effectiveCosmosDbResourceId)
        ? {
            cosmosDbConfiguration: {
              existingResourceId: effectiveCosmosDbResourceId
            }
          }
        : {},
      aiFoundryDefinitionWithTags,
      // Enforce includeAssociatedResources when Agent Service is enabled (required for capability hosts).
      (aiFoundryStandardAgentSetupEnabled ? { includeAssociatedResources: true } : {})
    )
    enableTelemetry: false
    appInsightsResourceId: appInsightsResourceId
    keyVaultResourceId: keyVaultResourceId
  }
}

// AI Foundry (Cognitive Services account) system-assigned identity principalId
// NOTE: Uses runtime reference() which requires the resource to exist at deployment time.
// The cosmosDb module has dependsOn: [aiFoundry] to ensure proper ordering.
var aiFoundryAiServicesResourceId = resourceId('Microsoft.CognitiveServices/accounts', aiFoundryAccountName)
var aiFoundryAiServicesRef = deployTogglesEffective.aiFoundry ? any(reference(aiFoundryAiServicesResourceId, '2023-05-01', 'Full')) : {}
var aiFoundryPrincipalId = (deployTogglesEffective.aiFoundry && contains(aiFoundryAiServicesRef, 'identity') && contains(any(aiFoundryAiServicesRef).identity, 'principalId'))
  ? string(any(any(aiFoundryAiServicesRef).identity).principalId)
  : ''

// AI Foundry Project system-assigned identity principalId
// CRITICAL: The project identity is DIFFERENT from the account identity and is required for:
// - Creating agents in the AI Foundry portal
// - Agent operations that access Cosmos DB
// Without this identity having Cosmos DB access, users get:
// "Access to Cosmos DB is denied due to missing role-based access control (RBAC) permissions"
//
// UPDATED: Use wrapper module output instead of reference() for better reliability during redeployments
// The wrapper module's aiProjectPrincipalId output is more reliable than runtime reference() calls,
// especially during identity polling delays or redeployment scenarios.
var aiFoundryProjectPrincipalId = (deployTogglesEffective.aiFoundry && aiFoundryProjectEnabled)
  ? aiFoundry!.outputs.aiProjectPrincipalId
  : ''

// RBAC assignments for AI Foundry managed identity (AI Search + Storage + Table + Cosmos DB)
// Assigns roles to BOTH account identity AND project identity for Cosmos DB access
module aiFoundryRbacAssignments 'modules/ai-foundry-rbac.bicep' = if (deployTogglesEffective.aiFoundry && deployTogglesEffective.aiFoundryRbac) {
  name: 'aiFoundryRbac-phase2'
  params: {
    aiFoundryPrincipalId: aiFoundryPrincipalId
    aiFoundryProjectPrincipalId: aiFoundryProjectPrincipalId // Project identity for Cosmos DB access
    aiSearchResourceId: searchServiceResourceId
    storageAccountResourceId: storageAccountResourceId
    cosmosDbResourceId: effectiveCosmosDbResourceId // Use existing OR newly deployed Cosmos DB
    keyVaultResourceId: keyVaultResourceId // Required for account-level Key Vault Contributor role
    deployRbac: deployTogglesEffective.aiFoundryRbac
  }
}

// RBAC assignments for AI Foundry <-> AI Search integration
// AI Search needs access to Phase 1 main storage (user data) and AI Foundry cognitive services (embeddings)
module aiSearchRbacAssignments 'modules/ai-search-rbac.bicep' = if (deployTogglesEffective.aiFoundry && deployTogglesEffective.aiFoundryRbac) {
  name: 'aiSearchRbac-phase2'
  params: {
    aiSearchPrincipalId: searchServicePrincipalId
    mainStorageAccountResourceId: storageAccountResourceId // Phase 1 main storage where user data/documents are stored
    aiFoundryAiServicesName: aiFoundry!.outputs.aiServicesName
    deployRbac: deployTogglesEffective.aiFoundryRbac
  }
}

// RBAC assignments for Security Groups -> AI Foundry (Cognitive Services OpenAI User)
// Grants security group members access to AI Foundry Agents portal and inference APIs
module aiFoundryUserRbac 'modules/ai-foundry-user-rbac.bicep' = if (deployTogglesEffective.aiFoundry && deployTogglesEffective.aiFoundryRbac && !empty(securityGroupObjectIds)) {
  name: 'aiFoundryUserRbac-phase2'
  params: {
    securityGroupObjectIds: securityGroupObjectIds
    aiFoundryResourceId: resourceId('Microsoft.CognitiveServices/accounts', aiFoundry!.outputs.aiServicesName)
    deployRbac: deployTogglesEffective.aiFoundryRbac
  }
}

// ============================================================================
// AI FOUNDRY CAPABILITY HOSTS (CUSTOM MODULE)
// ============================================================================
// The AVM pattern (br/public:avm/ptn/ai-ml/ai-foundry) has a race condition when using
// network injection (agent subnet) - it expects Azure to auto-create the account
// capability host, but this doesn't happen.
//
// This custom module explicitly creates both account and project capability hosts
// with proper ordering and a wait script to handle the race condition.
//
// IMPORTANT: The wait script requires the storage account to have shared key access
// temporarily enabled. The deploy-phase-2.sh workflow handles this by:
//   1. Enabling shared key access before deployment
//   2. Running the deployment (wait script uses the storage account)
//   3. Disabling shared key access after deployment completes
//
// Reference: https://github.com/Azure/AI-Landing-Zones/blob/main/bicep/CHANGELOG.md#0115
//
// Prerequisites:
//   - AI Foundry account and project must exist (from AVM deployment above)
//   - RBAC assignments must be complete (Cosmos DB, Storage, AI Search access)
//   - Project connections must be created by AVM (using resource names as connection names)

module aiFoundryCapabilityHosts 'modules/ai-foundry-capability-hosts.bicep' = if (deployTogglesEffective.aiFoundry && capabilityHostsCanBeDeployed) {
  name: 'aiFoundryCapabilityHosts-phase2'
  dependsOn: [
    // Note: aiFoundry dependency is implicit via aiFoundry!.outputs.aiServicesName
    aiFoundryRbacAssignments     // Wait for RBAC assignments to complete
    aiSearchRbacAssignments      // Wait for AI Search RBAC to complete
  ]
  params: {
    // AI Foundry identifiers
    accountName: aiFoundry!.outputs.aiServicesName
    projectName: aiFoundry!.outputs.aiProjectName
    location: location

    // Connection names = resource names (as per AVM pattern)
    // The AVM creates connections using the resource name as the connection name
    cosmosDbConnectionName: cosmosDbAccountName
    storageConnectionName: storageAccountName
    aiSearchConnectionName: searchServiceName

    // Agent subnet for VNet injection - enables access to private Cosmos DB, Storage, AI Search
    // When specified, capability hosts will use this subnet for network connectivity
    agentSubnetResourceId: agentSubnetId

    // Skip account capability host if Azure already auto-created one
    // Azure may create one named <accountName>@aml_aiagentservice when Agent Service is enabled
    skipAccountCapabilityHost: skipAccountCapabilityHost
    accountCapabilityHostName: !empty(existingAccountCapabilityHostName) ? existingAccountCapabilityHostName : 'caphostacc'

    // Skip project capability host if it already exists from a prior deployment
    // Capability hosts are IMMUTABLE - ARM rejects PUT on existing hosts
    skipProjectCapabilityHost: skipProjectCapabilityHost
    existingProjectCapabilityHostName: existingProjectCapabilityHostName

    // Wait configuration (5 minutes = 300 seconds)
    // Uses managed identity + existing storage account for enterprise policy compliance.
    // The workflow temporarily enables shared key access on the storage account.
    capabilityHostWaitSeconds: 300
    enableCapabilityHostDelayScript: enableCapabilityHostDelayScript
    storageAccountName: storageAccountName
  }
}

// ============================================================================
// 2. BING GROUNDING (OPTIONAL)
// ============================================================================

// Bing Search grounding provides optional knowledge source for AI Foundry
// Only deployed when bingGrounding toggle is enabled

module bingSearch 'components/bing-search/main.bicep' = if (deployTogglesEffective.bingGrounding && deployTogglesEffective.aiFoundry) {
  name: 'bingSearchDeployment-phase2'
  params: {
    // AI Foundry context from the AVM/Foundry module outputs
    accountName: aiFoundry!.outputs.aiServicesName
    projectName: aiFoundry!.outputs.aiProjectName

    // Bing Search account name
    bingSearchName: bingGroundingName

    // Reuse existing Bing resource if provided
    existingResourceId: groundingWithBingDefinition != null ? (string(any(groundingWithBingDefinition).?resourceId ?? '')) : ''
  }
}

// ============================================================================
// 3. NETWORK SECURITY GROUPS
// ============================================================================

module peNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployTogglesEffective.peNsg) {
  name: 'pe-nsg-deployment'
  params: {
    name: peNsgName
    location: location
    tags: tags
    diagnosticSettings: peNsgDiagnosticSettings
  }
}

module agentNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployTogglesEffective.agentNsg) {
  name: 'agent-nsg-deployment'
  params: {
    name: agentNsgName
    location: location
    tags: tags
    diagnosticSettings: agentNsgDiagnosticSettings
  }
}

module acaNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployTogglesEffective.acaEnvironmentNsg) {
  name: 'aca-nsg-deployment'
  params: {
    name: acaNsgName
    location: location
    tags: tags
    diagnosticSettings: acaNsgDiagnosticSettings
  }
}

// ============================================================================
// 3a. SUBNET NSG ASSOCIATIONS
// ============================================================================

// ACA subnet name (from Phase 1 VNet) - Required for Container Apps Environment
var acaSubnetName = 'snet-aca-${namingConfiguration.?global.?workload ?? 'ailz'}-${namingConfiguration.?global.?environment ?? 'dev'}-${location}-${namingConfiguration.?global.?instance ?? '001'}'
// Compute full resource ID for Container Apps Environment subnet (used for infrastructureSubnetResourceId)
var acaSubnetId = '${vnetResourceId}/subnets/${acaSubnetName}'

// Associate NSGs with their respective subnets
// This ensures network security policies are enforced at the subnet level
// Note: addressPrefix is REQUIRED when updating existing subnets - Azure ARM rejects updates without it
// IMPORTANT: Do not update the agent subnet in the same deployment as the AI Foundry AVM.
// The AVM may update/validate the agent subnet when configuring Agent Service networking.
// Updating the agent subnet here can cause ARM template validation to detect a circular dependency.
// If you need an NSG on the agent subnet, apply it in a later networking phase once AI Foundry has deployed.
var includeAgentSubnetNsgAssociation = deployTogglesEffective.agentNsg && !deployTogglesEffective.aiFoundry

// IMPORTANT: Do not update the ACA subnet in the same deployment as the Container Apps Environment.
// The Container Apps Environment consumes `infrastructureSubnetResourceId` and may trigger validation/updates
// against the subnet; attempting to update the same subnet here for NSG association can cause ARM circular
// dependency validation failures.
// If you need an NSG on the ACA subnet, apply it in a later networking phase once the environment has deployed.
var includeAcaSubnetNsgAssociation = deployTogglesEffective.acaEnvironmentNsg && !deployTogglesEffective.containerEnv

module subnetNsgAssociations './helpers/deploy-subnets-to-vnet/main.bicep' = if (!empty(vnetResourceId) && (includeAgentSubnetNsgAssociation || includeAcaSubnetNsgAssociation)) {
  name: 'subnet-nsg-associations'
  params: {
    existingVNetName: vnetResourceId
    subnets: concat(
      // NOTE: Private Endpoint subnet intentionally EXCLUDED to avoid circular dependency
      // Private endpoints reference peSubnetId, and updating the subnet here would create a cycle.
      // Private endpoint subnets don't require NSGs for basic functionality - private endpoints
      // handle network isolation themselves. NSG can be added separately if needed for compliance.

      includeAgentSubnetNsgAssociation ? [
        // Agent subnet (AI Foundry workloads)
        {
          name: agentSubnetName
          addressPrefix: subnetAddressPrefixes.agentSubnet
          // Delegation already configured in Phase 1 (Microsoft.App/environments for AI Foundry capability hosts)
          networkSecurityGroupResourceId: agentNsg!.outputs.resourceId
        }
      ] : [],
      includeAcaSubnetNsgAssociation ? [
        // Container Apps Environment subnet
        {
          name: acaSubnetName
          addressPrefix: subnetAddressPrefixes.acaEnvironmentSubnet
          // Delegation already configured in Phase 1 (Microsoft.App/environments for Container Apps Environment)
          networkSecurityGroupResourceId: acaNsg!.outputs.resourceId
        }
      ] : []
    )
  }
}

// ============================================================================
// 4. APPLICATION INSIGHTS (FRONTEND + BACKEND) - DISABLED BY DEFAULT
// ============================================================================
// IMPORTANT: App Insights should be created in Phase 1 alongside Log Analytics workspace.
// Phase 2 inherits App Insights from Phase 1 - do NOT create duplicates here.
// This module is retained for backward compatibility but defaults to disabled (appInsights: false).
// If you need to create App Insights separately in Phase 2, set appInsights: true in deployToggles.

module appInsights './wrappers/avm.res.insights.component.bicep' = [
  for appInsight in appInsightsConfigList: if (deployTogglesEffective.appInsights && appInsight.deploy) {
    name: 'appinsights-${appInsight.key}'
    params: {
      appInsights: {
        name: !empty(appInsight.nameOverride)
          ? appInsight.nameOverride
          : format('{0}-{1}', appInsightsBaseName, appInsight.key)
        workspaceResourceId: logAnalyticsWorkspaceResourceId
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
// 5. COSMOS DB
// ============================================================================

module cosmosDb 'br/public:avm/res/document-db/database-account:0.11.0' = if (deployTogglesEffective.cosmosDb) {
  name: 'cosmosdb-deployment'
  // NOTE: sqlRoleAssignmentsPrincipalIds moved to a separate resource (cosmosDbSqlRoleAssignment)
  // to avoid circular dependency: cosmosDb -> aiFoundry -> effectiveCosmosDbResourceId -> cosmosDb
  params: {
    name: cosmosDbName
    location: location
    tags: tags
    diagnosticSettings: cosmosDbDiagnosticSettings
    managedIdentities: {
      systemAssigned: true
    }
    // PERFORMANCE: Consistency level - Session offers optimal balance of performance and consistency
    // - Session: Best for most AI workloads (read-your-writes guarantee, low latency)
    // - Eventual: Highest performance but may read stale data
    // - Strong: Highest consistency but highest latency (not recommended for AI workloads)
    defaultConsistencyLevel: performanceConfiguration.?cosmosDb.?defaultConsistencyLevel ?? 'Session'
    // PERFORMANCE: Enable vector search capability for AI scenarios (RAG, embeddings)
    // Required for semantic search over document vectors in AI Foundry Agent applications
    capabilitiesToAdd: performanceConfiguration.?cosmosDb.?enableVectorSearch ?? true ? ['EnableNoSQLVectorSearch'] : []
    // NOTE: Autoscale throughput is configured at the database/container level (not account level)
    // AI Foundry Agent Service creates its own databases/containers with autoscale settings
    // Developer projects should configure throughput in their container definitions
    // NOTE: sqlRoleAssignmentsPrincipalIds is assigned via a separate module (cosmosDbSqlRoleAssignment)
    // to break the circular dependency: cosmosDb -> aiFoundry -> effectiveCosmosDbResourceId -> cosmosDb
    // The SQL role assignment for AI Foundry identity happens AFTER both modules complete.
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: false
      }
    ]
    // Network configuration for AI Foundry Agent Service integration
    // SECURITY: Trusted services bypass disabled - all access via private endpoints and managed identities
    // AI Foundry accesses Cosmos DB through private endpoint with RBAC authentication
    networkRestrictions: {
      publicNetworkAccess: 'Disabled'
      networkAclBypass: 'None' // SECURITY: Enforce private endpoint-only access (no trusted services bypass)
      ipRules: []
      virtualNetworkRules: []
    }
  }
}

// ============================================================================
// 5b. COSMOS DB SQL ROLE ASSIGNMENT (AI Foundry Account Identity)
// ============================================================================
// Assigns Cosmos DB Built-in Data Contributor role to AI Foundry ACCOUNT managed identity.
// This is deployed AFTER both cosmosDb and aiFoundry modules to break the circular dependency.
// Uses the wrapper module output (systemAssignedMIPrincipalId) for the principal ID.

module cosmosDbSqlRoleAssignment 'modules/cosmos-sql-role-assignment.bicep' = if (deployTogglesEffective.cosmosDb && deployTogglesEffective.aiFoundry && deployTogglesEffective.aiFoundryRbac) {
  name: 'cosmosdb-sql-role-assignment'
  // Explicit dependsOn required to ensure AI Foundry account exists before querying its principal ID
  // Linter incorrectly marks these as unnecessary because it doesn't understand the reference() timing
  #disable-next-line no-unnecessary-dependson
  dependsOn: [
    cosmosDb
    aiFoundry
  ]
  params: {
    cosmosDbAccountName: cosmosDbName
    principalId: aiFoundry!.outputs.systemAssignedMIPrincipalId
    deployRoleAssignment: true
  }
}

// ============================================================================
// 5c. COSMOS DB SQL ROLE ASSIGNMENT (AI Foundry Project Identity)
// ============================================================================
// CRITICAL FIX: Assigns Cosmos DB Built-in Data Contributor SQL role to AI Foundry
// PROJECT managed identity. This is distinct from the account identity assignment above.
//
// Without this, the Foundry portal fails when creating agents with:
//   "cosmos_missing_rbac: Access to Cosmos DB is denied due to missing role-based
//    access control (RBAC) permissions. Please ensure the project identity is assigned
//    the Cosmos DB Built-in Data Contributor role."
//
// The project identity (aiProjectPrincipalId) is DIFFERENT from the account identity
// (systemAssignedMIPrincipalId). Both need the Cosmos DB Built-in Data Contributor
// SQL role (data plane) to read/write agent state in Cosmos DB.
//
// NOTE: The Cosmos DB Operator (ARM RBAC/control plane) role assigned in ai-foundry-rbac.bicep
// is NOT sufficient — the data plane SQL role is also required.

module cosmosDbSqlRoleAssignmentProject 'modules/cosmos-sql-role-assignment.bicep' = if (deployTogglesEffective.cosmosDb && deployTogglesEffective.aiFoundry && deployTogglesEffective.aiFoundryRbac) {
  name: 'cosmosdb-sql-role-assignment-project'
  // Wait for both Cosmos DB and AI Foundry project to exist before assigning the role
  #disable-next-line no-unnecessary-dependson
  dependsOn: [
    cosmosDb
    aiFoundry
    cosmosDbSqlRoleAssignment // Sequence after account assignment for clarity
  ]
  params: {
    cosmosDbAccountName: cosmosDbName
    principalId: aiFoundryProjectPrincipalId
    deployRoleAssignment: true
  }
}

// ============================================================================
// 6. CONTAINER APPS ENVIRONMENT
// ============================================================================

module containerEnv 'wrappers/avm.res.app.managed-environment.bicep' = if (deployTogglesEffective.containerEnv) {
  name: 'container-env-deployment'
  params: {
    containerAppEnv: {
      name: containerEnvName
      location: location
      tags: tags
      managedIdentities: {
        systemAssigned: true
      }
      appLogsConfiguration: {
        destination: 'log-analytics'
        logAnalyticsConfiguration: {
          customerId: reference(logAnalyticsWorkspaceResourceId, '2022-10-01').customerId
          sharedKey: listKeys(logAnalyticsWorkspaceResourceId, '2022-10-01').primarySharedKey
        }
      }
      // Application Insights telemetry integration for Container Apps
      // Retrieves connection string from Phase 1 frontend App Insights instance
      // This enables automatic telemetry collection for all Container Apps in this environment
      appInsightsConnectionString: !empty(appInsightsResourceId) 
        ? reference(appInsightsResourceId, '2020-02-02').ConnectionString 
        : ''
      zoneRedundant: false // Zone redundancy requires infrastructureSubnetId - disable when VNet not provided
      // PERFORMANCE: Configurable workload profile for production workloads
      // D4 = 4 vCPU, 16GB RAM; D8 = 8 vCPU, 32GB RAM; E4 = 4 vCPU, 32GB RAM (memory-optimized)
      workloadProfiles: [
        {
          name: 'default'
          workloadProfileType: performanceConfiguration.?containerApps.?workloadProfileType ?? 'D4'
          minimumCount: performanceConfiguration.?containerApps.?minimumCount ?? 1
          maximumCount: performanceConfiguration.?containerApps.?maximumCount ?? 5
        }
      ]
      // PRIVATE ENDPOINT CONFIGURATION (matches main.bicep security settings)
      // Internal VIP - all Container Apps are internal-only (no external ingress)
      internal: true // Internal VIP type - Container Apps accessible only within VNet or via private endpoint
      publicNetworkAccess: 'Disabled' // REQUIRED for private endpoint support - blocks all public access to environment
      infrastructureSubnetResourceId: acaSubnetId // VNet integration - delegates subnet to Microsoft.App/environments
    }
  }
}

// Container Apps Environment RBAC - Grant Security Groups access
module containerAppsEnvRbac './modules/container-apps-env-rbac.bicep' = if (deployTogglesEffective.containerEnv && !empty(securityGroupObjectIds)) {
  name: 'container-apps-env-rbac-deployment'
  params: {
    containerAppsEnvironmentResourceId: containerEnv.outputs.resourceId
    securityGroupObjectIds: securityGroupObjectIds
  }
}

// ============================================================================
// 7. CONTAINER REGISTRY
// ============================================================================

module containerRegistry 'br/public:avm/res/container-registry/registry:0.7.0' = if (deployTogglesEffective.containerRegistry) {
  name: 'acr-deployment'
  params: {
    name: containerRegistryName
    location: location
    tags: tags
    diagnosticSettings: acrDiagnosticSettings
    acrSku: 'Premium' // REQUIRED: Premium SKU needed for private endpoint support. Basic/Standard SKUs do not support private endpoints.
    managedIdentities: {
      systemAssigned: true
    }
    // GOVERNANCE: Retain untagged manifests for 30 days (configurable in main.bicep)
    retentionPolicyDays: 30
    retentionPolicyStatus: 'enabled'
    // SECURITY: Export policy requires public network access to be disabled first
    // To prevent error "DisableExport_PublicNetworkAccessMustBeDisabled", we set both together
    publicNetworkAccess: 'Disabled' // Disable public access for private endpoint-only communication
    exportPolicyStatus: 'disabled' // Disable exports when public network is disabled (required by Azure)
    // IMPORTANT: Zone redundancy cannot be changed after ACR creation - must match existing resource state
    // AVM module defaults to 'Enabled', but existing ACR may have been created with 'Disabled'
    zoneRedundancy: 'Disabled'
  }
}

// ============================================================================
// 8. APP CONFIGURATION (OPTIONAL)
// ============================================================================

module appConfig 'br/public:avm/res/app-configuration/configuration-store:0.7.0' = if (deployTogglesEffective.appConfig) {
  name: 'appconfig-deployment'
  params: {
    name: appConfigName
    location: location
    tags: tags
    sku: 'Standard'
    managedIdentities: {
      systemAssigned: true
    }
    disableLocalAuth: true // SECURITY: Entra ID authentication only (match Terraform local_auth_enabled: false)
    diagnosticSettings: appConfigDiagnosticSettings
  }
}

// App Configuration RBAC - Grant Security Groups access
module appConfigRbac './modules/app-config-rbac.bicep' = if (deployTogglesEffective.appConfig && !empty(securityGroupObjectIds)) {
  name: 'appconfig-rbac-deployment'
  params: {
    appConfigResourceId: appConfig!.outputs.resourceId
    securityGroupObjectIds: securityGroupObjectIds
  }
}

// ============================================================================
// 8b. GITHUB RUNNER JOB (Serverless Self-Hosted GitHub Actions)
// ============================================================================
// Event-driven Container Apps Job for GitHub Actions self-hosted runners.
// Replaces VMSS-based runners to eliminate VM quota constraints and reduce costs.
// PREREQUISITES:
//   1. Container Apps Environment deployed (containerEnv toggle)
//   2. Container Registry deployed (containerRegistry toggle)
//   3. GitHub runner image pushed to ACR (see scripts/github-runner/build-runner-image.sh)
//   4. GitHub PAT with appropriate scopes (repo or admin:org)

// Compute GitHub Runner Job name using CAF pattern
var githubRunnerJobNameRaw = 'job-ghrunner-${namingConfiguration.?global.?workload ?? 'ailz'}-${namingConfiguration.?global.?environment ?? 'dev'}'
var githubRunnerJobName = length(githubRunnerJobNameRaw) > 32 
  ? substring(githubRunnerJobNameRaw, 0, 32) 
  : githubRunnerJobNameRaw

// Validate GitHub Runner configuration is complete when toggle is enabled
// Requires: githubOwner, githubRepo, kedaAuthToken (for KEDA), githubAppId + githubAppPrivateKey (for container)
var githubRunnerConfigValid = !empty(githubRunnerJobConfig.?githubOwner) && !empty(githubRunnerJobConfig.?githubRepo) && !empty(kedaAuthToken) && !empty(githubAppId) && !empty(githubAppPrivateKey)

module githubRunnerJob 'modules/container-apps-github-runner-job.bicep' = if (deployTogglesEffective.githubRunnerJob && deployTogglesEffective.containerEnv && deployTogglesEffective.containerRegistry && githubRunnerConfigValid) {
  name: 'github-runner-job-deployment'
  dependsOn: [
    containerEnv
    containerRegistry
  ]
  params: {
    name: githubRunnerJobName
    location: location
    tags: union(tags, {
      'ailz-component': 'github-runner'
      'ailz-type': 'container-apps-job'
    })
    containerAppsEnvironmentId: containerEnv!.outputs.resourceId
    containerRegistryLoginServer: '${containerRegistryName}.azurecr.io'
    containerImage: githubRunnerJobConfig.?containerImage ?? 'github-actions-runner:latest'
    githubOwner: githubRunnerJobConfig.githubOwner!
    githubRepo: githubRunnerJobConfig.githubRepo!
    kedaAuthToken: kedaAuthToken
    githubAppId: githubAppId
    githubAppPrivateKey: githubAppPrivateKey
    runnerScope: githubRunnerJobConfig.?runnerScope ?? 'repo'
    maxExecutions: githubRunnerJobConfig.?maxExecutions ?? 10
    minExecutions: githubRunnerJobConfig.?minExecutions ?? 0
    pollingInterval: githubRunnerJobConfig.?pollingInterval ?? 30
    replicaTimeout: githubRunnerJobConfig.?replicaTimeout ?? 1800
    cpu: githubRunnerJobConfig.?cpu ?? '2.0'
    memory: githubRunnerJobConfig.?memory ?? '4Gi'
    runnerLabels: githubRunnerJobConfig.?runnerLabels ?? 'self-hosted,linux,x64,azure,container-apps,ai-landing-zone'
    runnerGroup: githubRunnerJobConfig.?runnerGroup ?? 'Default'
    // Use system-assigned identity from Container Apps Environment for ACR pull
    userAssignedIdentityId: ''
  }
}

// ============================================================================
// 8a. AI FOUNDRY DIAGNOSTIC SETTINGS
// ============================================================================

// The AI Foundry AVM deploys an AI Services (Cognitive Services) account. Configure diagnostic settings
// explicitly here to match Terraform (Audit/RequestResponse/Trace + AllMetrics).
#disable-next-line BCP081
resource aiFoundryAiServices 'Microsoft.CognitiveServices/accounts@2023-05-01' existing = if (deployTogglesEffective.aiFoundry) {
  name: aiFoundryAccountName
}

resource aiFoundryDiagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (deployTogglesEffective.aiFoundry && enableDiagnosticSettings) {
  name: 'sendToLogAnalytics-aiFoundry'
  scope: aiFoundryAiServices
  dependsOn: [
    aiFoundry // Ensure AI Foundry module completes before referencing the account
  ]
  properties: {
    workspaceId: logAnalyticsWorkspaceResourceId
    logs: [
      for category in [
        'Audit'
        'RequestResponse'
        'Trace'
      ]: {
        category: category
        enabled: true
        retentionPolicy: {
          enabled: false
          days: 0
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: false
          days: 0
        }
      }
    ]
  }
}

// ============================================================================
// 9. PRIVATE ENDPOINTS
// ============================================================================

// 9.1 Cosmos DB Private Endpoint
module privateEndpointCosmos 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployTogglesEffective.privateEndpoints && deployTogglesEffective.cosmosDb && !empty(peSubnetId) && !empty(privateDnsZoneCosmosId)) {
  name: 'pe-cosmos-deployment'
  params: {
    name: 'pe-${cosmosDbName}'
    location: location
    tags: tags
    subnetResourceId: peSubnetId
    privateLinkServiceConnections: [
      {
        name: 'cosmosConnection'
        properties: {
          privateLinkServiceId: cosmosDb!.outputs.resourceId
          groupIds: ['Sql']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'cosmosDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'cosmosARecord'
          privateDnsZoneResourceId: privateDnsZoneCosmosId
        }
      ]
    }
  }
}

// 9.2 Container Registry Private Endpoint
module privateEndpointAcr 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployTogglesEffective.privateEndpoints && deployTogglesEffective.containerRegistry && !empty(peSubnetId) && !empty(privateDnsZoneAcrId)) {
  name: 'pe-acr-deployment'
  params: {
    name: 'pe-${containerRegistryName}'
    location: location
    tags: tags
    subnetResourceId: peSubnetId
    privateLinkServiceConnections: [
      {
        name: 'acrConnection'
        properties: {
          privateLinkServiceId: containerRegistry!.outputs.resourceId
          groupIds: ['registry']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'acrDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'acrARecord'
          privateDnsZoneResourceId: privateDnsZoneAcrId
        }
      ]
    }
  }
}

// 9.3 Container Apps Environment Private Endpoint
module privateEndpointContainerApps 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployTogglesEffective.privateEndpoints && deployTogglesEffective.containerEnv && !empty(peSubnetId) && !empty(privateDnsZoneContainerAppsId)) {
  name: 'pe-container-apps-deployment'
  params: {
    name: 'pe-${containerEnvName}'
    location: location
    tags: tags
    subnetResourceId: peSubnetId
    privateLinkServiceConnections: [
      {
        name: 'containerAppsConnection'
        properties: {
          privateLinkServiceId: containerEnv!.outputs.resourceId
          groupIds: ['managedEnvironments']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'containerAppsDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'containerAppsARecord'
          privateDnsZoneResourceId: privateDnsZoneContainerAppsId
        }
      ]
    }
  }
}

// 9.4 Application Insights Private Endpoints
module privateEndpointAppInsights 'br/public:avm/res/network/private-endpoint:0.10.0' = [
  for (appInsight, idx) in appInsightsConfigList: if (deployTogglesEffective.privateEndpoints && deployTogglesEffective.appInsights && appInsight.deploy && !empty(peSubnetId) && !empty(privateDnsZoneAppInsightsId)) {
    name: format('pe-appinsights-{0}', appInsight.key)
    params: {
      name: format(
        'pe-{0}',
        !empty(appInsight.nameOverride)
          ? appInsight.nameOverride
          : format('{0}-{1}', appInsightsBaseName, appInsight.key)
      )
      location: location
      tags: tags
      subnetResourceId: peSubnetId
      privateLinkServiceConnections: [
        {
          name: 'appInsightsConnection'
          properties: {
            privateLinkServiceId: appInsights[idx]!.outputs.resourceId
            groupIds: ['azuremonitor']
          }
        }
      ]
      privateDnsZoneGroup: {
        name: 'appInsightsDnsZoneGroup'
        privateDnsZoneGroupConfigs: [
          {
            name: 'appInsightsARecord'
            privateDnsZoneResourceId: privateDnsZoneAppInsightsId
          }
        ]
      }
    }
  }
]

// 9.5 App Configuration Private Endpoint (Optional)
module privateEndpointAppConfig 'br/public:avm/res/network/private-endpoint:0.10.0' = if (deployTogglesEffective.privateEndpoints && deployTogglesEffective.appConfig && !empty(peSubnetId) && !empty(privateDnsZoneAppConfigId)) {
  name: 'pe-appconfig-deployment'
  params: {
    name: 'pe-${appConfigName}'
    location: location
    tags: tags
    subnetResourceId: peSubnetId
    privateLinkServiceConnections: [
      {
        name: 'appConfigConnection'
        properties: {
          privateLinkServiceId: appConfig!.outputs.resourceId
          groupIds: ['configurationStores']
        }
      }
    ]
    privateDnsZoneGroup: {
      name: 'appConfigDnsZoneGroup'
      privateDnsZoneGroupConfigs: [
        {
          name: 'appConfigARecord'
          privateDnsZoneResourceId: privateDnsZoneAppConfigId
        }
      ]
    }
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

// App Insights output maps for telemetry routing and downstream integration
var appInsightsDeployedSource = deployTogglesEffective.appInsights ? appInsightsConfigList : []
var appInsightsDeployedKeyList = [for appInsight in appInsightsDeployedSource: appInsight.key]

// Default App Insights key selection (prefer 'frontend', fallback to first deployed)
var defaultAppInsightsKey = contains(appInsightsDeployedKeyList, 'frontend')
  ? 'frontend'
  : (length(appInsightsDeployedKeyList) > 0 ? appInsightsDeployedKeyList[0] : '')

// AI Foundry outputs (for Phase 6 Bot Service dependency)
output aiFoundryResourceId string = deployTogglesEffective.aiFoundry
  ? resourceId('Microsoft.CognitiveServices/accounts', aiFoundry!.outputs.aiServicesName)
  : ''
output aiFoundryAccountName string = deployTogglesEffective.aiFoundry ? aiFoundry!.outputs.aiServicesName : ''
output aiFoundryProjectName string = deployTogglesEffective.aiFoundry ? aiFoundry!.outputs.aiProjectName : ''
output aiFoundryEndpoint string = deployTogglesEffective.aiFoundry
  ? 'https://${aiFoundry!.outputs.aiServicesName}.cognitiveservices.azure.com/'
  : ''

// Observability outputs (used by deployment automation)
@description('Log Analytics workspace resource ID (passed in from Phase 1).')
output logAnalyticsWorkspaceResourceId string = logAnalyticsWorkspaceResourceId

// Bing Grounding outputs
output bingGroundingResourceId string = (deployTogglesEffective.bingGrounding && deployTogglesEffective.aiFoundry)
  ? bingSearch!.outputs.resourceId
  : ''

// Data & Container services outputs
output cosmosDbResourceId string = deployTogglesEffective.cosmosDb ? cosmosDb!.outputs.resourceId : ''
output containerEnvResourceId string = deployTogglesEffective.containerEnv ? containerEnv!.outputs.resourceId : ''
output containerRegistryResourceId string = deployTogglesEffective.containerRegistry
  ? containerRegistry!.outputs.resourceId
  : ''
// Build App Insights maps using simple object construction (Bicep limitations prevent dynamic for-expression patterns in outputs)
// Only reference valid indices from appInsightsDefinitions (frontend=0, backend=1)
output appInsightsResourceIds object = deployTogglesEffective.appInsights
  ? union(
      length(appInsights) > 0 ? { '${appInsightsConfigList[0].?key ?? ''}': appInsights[0]!.outputs.resourceId } : {},
      length(appInsights) > 1 ? { '${appInsightsConfigList[1].?key ?? ''}': appInsights[1]!.outputs.resourceId } : {}
    )
  : {}
output appInsightsInstrumentationKeys object = deployTogglesEffective.appInsights
  ? union(
      length(appInsights) > 0 ? { '${appInsightsConfigList[0].?key ?? ''}': appInsights[0]!.outputs.instrumentationKey } : {},
      length(appInsights) > 1 ? { '${appInsightsConfigList[1].?key ?? ''}': appInsights[1]!.outputs.instrumentationKey } : {}
    )
  : {}
output appInsightsApplicationIds object = deployTogglesEffective.appInsights
  ? union(
      length(appInsights) > 0 ? { '${appInsightsConfigList[0].?key ?? ''}': appInsights[0]!.outputs.applicationId } : {},
      length(appInsights) > 1 ? { '${appInsightsConfigList[1].?key ?? ''}': appInsights[1]!.outputs.applicationId } : {}
    )
  : {}
output appInsightsResourceId string = deployTogglesEffective.appInsights && !empty(defaultAppInsightsKey)
#disable-next-line use-safe-access
  ? (contains(
        union(
          length(appInsights) > 0 ? { '${appInsightsConfigList[0].?key ?? ''}': appInsights[0]!.outputs.resourceId } : {},
          length(appInsights) > 1 ? { '${appInsightsConfigList[1].?key ?? ''}': appInsights[1]!.outputs.resourceId } : {}
        ),
        defaultAppInsightsKey
      )
      ? union(
          length(appInsights) > 0 ? { '${appInsightsConfigList[0].?key ?? ''}': appInsights[0]!.outputs.resourceId } : {},
          length(appInsights) > 1 ? { '${appInsightsConfigList[1].?key ?? ''}': appInsights[1]!.outputs.resourceId } : {}
        )[defaultAppInsightsKey]
      : '')
  : ''
output appConfigResourceId string = deployTogglesEffective.appConfig ? appConfig!.outputs.resourceId : ''

// NSG outputs
output peNsgResourceId string = deployTogglesEffective.peNsg ? peNsg!.outputs.resourceId : ''
output agentNsgResourceId string = deployTogglesEffective.agentNsg ? agentNsg!.outputs.resourceId : ''
output acaNsgResourceId string = deployTogglesEffective.acaEnvironmentNsg ? acaNsg!.outputs.resourceId : ''

// GitHub Runner Job outputs
output githubRunnerJobResourceId string = (deployTogglesEffective.githubRunnerJob && deployTogglesEffective.containerEnv && deployTogglesEffective.containerRegistry && githubRunnerConfigValid)
  ? githubRunnerJob!.outputs.resourceId
  : ''
output githubRunnerJobName string = (deployTogglesEffective.githubRunnerJob && deployTogglesEffective.containerEnv && deployTogglesEffective.containerRegistry && githubRunnerConfigValid)
  ? githubRunnerJob!.outputs.name
  : ''
output githubRunnerLabels string = (deployTogglesEffective.githubRunnerJob && deployTogglesEffective.containerEnv && deployTogglesEffective.containerRegistry && githubRunnerConfigValid)
  ? githubRunnerJob!.outputs.runnerLabels
  : ''
