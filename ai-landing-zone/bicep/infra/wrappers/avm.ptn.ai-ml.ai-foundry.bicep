import { aiFoundryDefinitionType } from '../common/types.bicep'

@description('Required. AI Foundry deployment configuration object. This object contains all the settings for the AI Foundry account, project, and associated resources.')
param aiFoundry aiFoundryDefinitionType

@description('Optional. Enable telemetry collection for the module.')
param enableTelemetry bool = true

@description('Optional. Resource ID of an Application Insights instance to connect to the default AI Foundry project (for UI-visible "Connected resources").')
param appInsightsResourceId string = ''

@description('Optional. Resource ID of a Key Vault instance to connect to the default AI Foundry project (for UI-visible "Connected resources").')
param keyVaultResourceId string = ''

var moduleNameSeed = !empty(aiFoundry.?baseName ?? '') ? replace(aiFoundry.baseName!, '_', '-') : 'default'
var moduleNameSuffix = substring(moduleNameSeed, 0, min(length(moduleNameSeed), 24))

// Create the AI Foundry deployment using the AVM pattern module
module inner 'br/public:avm/ptn/ai-ml/ai-foundry:0.6.0' = {
  name: 'aif-avm-${moduleNameSuffix}'
  params: {
    // Required
    baseName: aiFoundry.baseName!

    // Optional (guarded)
    baseUniqueName: aiFoundry.?baseUniqueName
    enableTelemetry: enableTelemetry
    includeAssociatedResources: aiFoundry.?includeAssociatedResources
    location: aiFoundry.?location
    lock: aiFoundry.?lock
    tags: aiFoundry.?tags
    privateEndpointSubnetResourceId: aiFoundry.?privateEndpointSubnetResourceId
    aiFoundryConfiguration: aiFoundry.?aiFoundryConfiguration
    aiModelDeployments: aiFoundry.?aiModelDeployments
    aiSearchConfiguration: aiFoundry.?aiSearchConfiguration
    cosmosDbConfiguration: aiFoundry.?cosmosDbConfiguration
    keyVaultConfiguration: aiFoundry.?keyVaultConfiguration
    storageAccountConfiguration: aiFoundry.?storageAccountConfiguration
  }
}

// -----------------------------------------------------------------------------
// Foundry "Connected resources" (Project connections)
// -----------------------------------------------------------------------------

var aiFoundryAccountName = !empty(aiFoundry.?aiFoundryConfiguration.?accountName ?? '')
  ? aiFoundry.aiFoundryConfiguration!.accountName!
  : aiFoundry.baseName!

// The AVM generates the full project name using the pattern: {accountName}-{projectName}
// We must construct this deterministically to avoid using module outputs in resource names
// (which causes "reference() not expected at this location" errors).
var aiFoundryProjectNameFromConfig = aiFoundry.?aiFoundryConfiguration.?project.?name ?? ''

var aiSearchResourceId = !empty(aiFoundry.?aiSearchConfiguration.?existingResourceId ?? '')
  ? aiFoundry.aiSearchConfiguration!.existingResourceId!
  : (!empty(aiFoundry.?aiSearchConfiguration.?name ?? '')
      ? resourceId('Microsoft.Search/searchServices', aiFoundry.aiSearchConfiguration!.name!)
      : '')

var storageAccountResourceId = !empty(aiFoundry.?storageAccountConfiguration.?existingResourceId ?? '')
  ? aiFoundry.storageAccountConfiguration!.existingResourceId!
  : (!empty(aiFoundry.?storageAccountConfiguration.?name ?? '')
      ? resourceId('Microsoft.Storage/storageAccounts', aiFoundry.storageAccountConfiguration!.name!)
      : '')

var cosmosAccountResourceId = !empty(aiFoundry.?cosmosDbConfiguration.?existingResourceId ?? '')
  ? aiFoundry.cosmosDbConfiguration!.existingResourceId!
  : (!empty(aiFoundry.?cosmosDbConfiguration.?name ?? '')
      ? resourceId('Microsoft.DocumentDB/databaseAccounts', aiFoundry.cosmosDbConfiguration!.name!)
      : '')

var aiSearchName = !empty(aiSearchResourceId) ? last(split(aiSearchResourceId, '/')) : ''
var storageAccountName = !empty(storageAccountResourceId) ? last(split(storageAccountResourceId, '/')) : ''
var cosmosAccountName = !empty(cosmosAccountResourceId) ? last(split(cosmosAccountResourceId, '/')) : ''
var appInsightsName = !empty(appInsightsResourceId) ? last(split(appInsightsResourceId, '/')) : ''
var keyVaultName = !empty(keyVaultResourceId) ? last(split(keyVaultResourceId, '/')) : ''

// hasProject is true if the user requested a project in the config
var hasProject = !empty(aiFoundryProjectNameFromConfig)

var hasAiSearch = !empty(aiSearchResourceId) && !empty(aiSearchName)
var hasStorage = !empty(storageAccountResourceId) && !empty(storageAccountName)
var hasCosmos = !empty(cosmosAccountResourceId) && !empty(cosmosAccountName)
var hasAppInsights = !empty(appInsightsResourceId) && !empty(appInsightsName)
var hasKeyVault = !empty(keyVaultResourceId) && !empty(keyVaultName)

var connectionLocation = aiFoundry.?location ?? resourceGroup().location

// Reference existing Application Insights to retrieve InstrumentationKey
// needed for the AppInsights connection (ARM requires authType: 'ApiKey' for this category).
resource existingAppInsights 'Microsoft.Insights/components@2020-02-02' existing = if (hasAppInsights) {
  name: appInsightsName
}

// Keep Key Vault target URI explicit for compatibility with connection APIs, but avoid hardcoding cloud hosts.
var keyVaultDnsSuffix = replace(environment().suffixes.keyvaultDns, '/', '')
var keyVaultHost = startsWith(keyVaultDnsSuffix, '.')
  ? '${keyVaultName}${keyVaultDnsSuffix}'
  : '${keyVaultName}.${keyVaultDnsSuffix}'
var keyVaultUri = 'https://${keyVaultHost}/'

// Get the actual deployed project name by constructing it deterministically.
// The config provides the full project name (e.g., "aif-ailz-int-eus2-001-xv74u-default-project")
// which is already in the format {accountName}-{projectSuffix} as expected by the AVM.
// NOTE: We cannot use inner.outputs.aiProjectName here because module outputs are runtime references
// and cannot be used in resource name properties (causes "reference() not expected" error).
var aiFoundryDeployedProjectName = hasProject ? aiFoundryProjectNameFromConfig : ''

resource aiFoundryAccount 'Microsoft.CognitiveServices/accounts@2025-06-01' existing = {
  name: aiFoundryAccountName
}

// Reference the deployed project using the actual AVM-generated name
resource aiFoundryProject 'Microsoft.CognitiveServices/accounts/projects@2025-04-01-preview' existing = if (hasProject) {
  parent: aiFoundryAccount
  name: aiFoundryDeployedProjectName
}

resource aiFoundryProjectConnectionStorage 'Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview' = if (hasProject && hasStorage) {
  parent: aiFoundryProject
  name: storageAccountName
  properties: {
    category: 'AzureStorageAccount'
    target: 'https://${storageAccountName}.blob.${environment().suffixes.storage}/'
    authType: 'AAD'
    metadata: {
      ApiType: 'Azure'
      ResourceId: storageAccountResourceId
      location: connectionLocation
    }
  }
  dependsOn: [
    inner // Wait for AI Foundry account & project to be created
  ]
}

resource aiFoundryProjectConnectionCosmos 'Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview' = if (hasProject && hasCosmos) {
  parent: aiFoundryProject
  name: cosmosAccountName
  properties: {
    category: 'CosmosDb'
    target: 'https://${cosmosAccountName}.documents.azure.com:443/'
    authType: 'AAD'
    metadata: {
      ApiType: 'Azure'
      ResourceId: cosmosAccountResourceId
      location: connectionLocation
    }
  }
  dependsOn: [
    inner // Wait for AI Foundry account & project to be created
  ]
}

resource aiFoundryProjectConnectionSearch 'Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview' = if (hasProject && hasAiSearch) {
  parent: aiFoundryProject
  name: aiSearchName
  properties: {
    category: 'CognitiveSearch'
    target: 'https://${aiSearchName}.search.windows.net'
    authType: 'AAD'
    metadata: {
      ApiType: 'Azure'
      ApiVersion: '2024-05-01-preview'
      ResourceId: aiSearchResourceId
      location: connectionLocation
    }
  }
  dependsOn: [
    inner // Wait for AI Foundry account & project to be created
  ]
}

// FIX 11b: Use 'AppInsights' category with 'ApiKey' auth and resource ID as target.
// Verified by manually creating connection in Foundry portal - this is the working configuration.
// Target must be the App Insights resource ID, NOT the API URL.
#disable-next-line BCP081
resource aiFoundryProjectConnectionAppInsights 'Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview' = if (hasProject && hasAppInsights) {
  parent: aiFoundryProject
  name: appInsightsName
  dependsOn: [
    inner // Wait for AI Foundry account & project to be created
  ]
  properties: {
    category: 'AppInsights'
    target: appInsightsResourceId
    authType: 'ApiKey'
    credentials: {
      key: existingAppInsights.properties.ConnectionString
    }
    metadata: {
      ApiType: 'Azure'
      ResourceId: appInsightsResourceId
      location: connectionLocation
    }
  }
}

// NOTE: Azure Key Vault connections are only supported at the *hub/account* level (not inside project workspaces).
// Create the connection under the AI Services account and share it to all projects.
#disable-next-line BCP081
resource aiFoundryAccountConnectionKeyVault 'Microsoft.CognitiveServices/accounts/connections@2025-06-01' = if (hasKeyVault) {
  name: keyVaultName
  parent: aiFoundryAccount
  properties: {
    category: 'AzureKeyVault'
    target: keyVaultUri
    // NOTE: AzureKeyVault connections require one of:
    // AccountManagedIdentity, AgentUserImpersonation, AgenticIdentityToken, AgenticUser
    // Cast to `any()` because the published Bicep type definition can lag the service API.
    authType: any('AccountManagedIdentity')
    isSharedToAll: true
    metadata: {
      ApiType: 'Azure'
      ResourceId: keyVaultResourceId
      location: connectionLocation
    }
  }
  dependsOn: [
    inner
  ]
}



// Outputs
@description('AI Foundry resource group name.')
output resourceGroupName string = inner.outputs.resourceGroupName

@description('AI Foundry project name.')
output aiProjectName string = inner.outputs.aiProjectName

@description('AI Foundry AI Search service name.')
output aiSearchName string = inner.outputs.aiSearchName

@description('AI Foundry AI Services name.')
output aiServicesName string = inner.outputs.aiServicesName

@description('AI Foundry Cosmos DB account name.')
output cosmosAccountName string = inner.outputs.cosmosAccountName

@description('AI Foundry Key Vault name.')
output keyVaultName string = inner.outputs.keyVaultName

@description('AI Foundry Storage Account name.')
output storageAccountName string = inner.outputs.storageAccountName

@description('AI Foundry AI Services resource ID constructed from the deployed account name.')
output resourceId string = resourceId('Microsoft.CognitiveServices/accounts', inner.outputs.aiServicesName)

@description('AI Foundry AI Services endpoint constructed from the deployed account name.')
output endpoint string = 'https://${inner.outputs.aiServicesName}.cognitiveservices.azure.com/'

@description('AI Foundry system-assigned managed identity principal ID.')
output systemAssignedMIPrincipalId string = any(inner.outputs).?systemAssignedMIPrincipalId ?? ''

@description('AI Foundry project principal ID (system-assigned managed identity). Returns empty string if project identity is not available.')
output aiProjectPrincipalId string = hasProject ? aiFoundryProject!.identity.principalId : ''
