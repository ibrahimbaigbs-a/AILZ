// Main Bicep template for Developer Starter Kit sample agent infrastructure
// This template orchestrates the deployment of all required Azure resources

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Name of the project (3-24 characters, lowercase alphanumeric and hyphens only)')
@minLength(3)
@maxLength(24)
param projectName string

@description('Environment name (dev, test, or prod)')
@allowed([
  'dev'
  'test'
  'prod'
])
param environment string

@description('Azure region for resource deployment')
param location string = resourceGroup().location

@description('Object ID of the security group that will be granted access to resources')
param securityGroupObjectId string

@description('Subnet resource ID for private endpoints (from AI Landing Zone VNet)')
param privateEndpointSubnetId string = ''

@description('Enable private endpoints for Storage Account (always enabled for security)')
param enableStoragePrivateEndpoints bool = true

// Enable VNet integration for Container Apps (Phase 2: Active)
// Enables VNet-only access for MCP servers via shared Container Apps Environment from AI Landing Zone
@description('Enable VNet integration for Container Apps (VNet-only mode for MCP servers)')
param enableContainerAppsVNetIntegration bool = true

// Container Apps Environment resource ID from AI Landing Zone (Phase 2: Active)
// Automatically discovered from workflow - used for VNet-only MCP server deployment
@description('Container Apps Environment resource ID from AI Landing Zone (used for VNet-only MCP server deployment)')
param containerAppsEnvironmentId string = ''

@description('Private DNS Zone IDs for private endpoint DNS resolution')
param privateDnsZoneIds object = {
  blob: ''
  dfs: ''
  table: ''
  queue: ''
  file: ''
}

@description('Name of existing Cosmos DB account (optional, will create container in existing account)')
param existingCosmosDbAccountName string = ''

@description('Resource group containing existing Cosmos DB account')
param existingCosmosDbResourceGroup string = ''

@description('Name of existing AI Foundry Cognitive Services account (for LLM model deployment)')
param existingAiFoundryCognitiveServicesAccountName string = ''

@description('Deploy embedding model (text-embedding-3-large) to AI Foundry')
param deployEmbeddingModel bool = false

@description('Deploy chat model to AI Foundry')
param deployChatModel bool = false

@description('Chat model name to deploy (gpt-4o, gpt-4o-mini, gpt-4, o3-mini)')
@allowed([
  'gpt-4o'
  'gpt-4o-mini'
  'gpt-4'
  'o3-mini'
])
param chatModelName string = 'gpt-4o'

@description('Tags to apply to all resources')
param tags object = {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
  CreatedDate: utcNow('yyyy-MM-dd')
}

@description('Deploy Azure Key Vault for secure MCP authentication secret storage')
param deployKeyVault bool = true

@description('Enable private endpoint for Key Vault (recommended for production)')
param enableKeyVaultPrivateEndpoint bool = true

@description('Private DNS Zone resource ID for Key Vault (privatelink.vaultcore.azure.net)')
param privateDnsZoneKeyVault string = ''

@description('Application Insights connection string for Key Vault diagnostic logs')
param applicationInsightsConnectionString string = ''

// ====================
// Variables
// ====================

// Sanitize project name for storage account (remove hyphens, ensure lowercase)
var sanitizedProjectName = replace(toLower(projectName), '-', '')

// Resource naming following Azure best practices
var storageAccountName = '${sanitizedProjectName}${environment}'
var cosmosDbDatabaseName = '${projectName}-db'
var cosmosDbContainerName = '${projectName}-conversations'
var keyVaultName = 'kv-${projectName}-${environment}'

// Storage container names
var storageContainers = [
  'agent-data'
  'uploads'
  'logs'
]

// ====================
// Modules
// ====================

// Deploy Storage Account with Azure Data Lake Storage Gen2
module storage 'modules/storage.bicep' = {
  name: 'storage-deployment'
  params: {
    storageAccountName: storageAccountName
    location: location
    tags: tags
    containers: storageContainers
    enablePrivateEndpoints: enableStoragePrivateEndpoints
    privateEndpointSubnetId: privateEndpointSubnetId
    privateDnsZoneIds: privateDnsZoneIds
    // Disable public access when private endpoints enabled
    networkAclsDefaultAction: enableStoragePrivateEndpoints ? 'Deny' : 'Allow'
    publicNetworkAccess: enableStoragePrivateEndpoints ? 'Disabled' : 'Enabled'
  }
}

// Deploy Cosmos DB container (creates database if needed, uses existing account if provided)
module cosmosDb 'modules/cosmos.bicep' = {
  name: 'cosmosdb-deployment'
  params: {
    databaseName: cosmosDbDatabaseName
    containerName: cosmosDbContainerName
    existingAccountName: existingCosmosDbAccountName
    existingAccountResourceGroup: existingCosmosDbResourceGroup
  }
}

// Deploy Azure Key Vault for secure MCP authentication secret storage
module keyVault 'modules/key-vault.bicep' = if (deployKeyVault) {
  name: 'keyvault-deployment'
  params: {
    keyVaultName: keyVaultName
    location: location
    tags: tags
    sku: environment == 'prod' ? 'premium' : 'standard'
    enablePurgeProtection: environment == 'prod' ? true : false
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enableRbacAuthorization: true
    enablePrivateEndpoints: enableKeyVaultPrivateEndpoint
    privateEndpointSubnetId: privateEndpointSubnetId
    privateDnsZoneId: privateDnsZoneKeyVault
    // Disable public access when private endpoints enabled
    networkAclsDefaultAction: enableKeyVaultPrivateEndpoint ? 'Deny' : 'Allow'
    publicNetworkAccess: enableKeyVaultPrivateEndpoint ? 'Disabled' : 'Enabled'
    applicationInsightsConnectionString: applicationInsightsConnectionString
    // Grant Key Vault Secrets Officer role to security group for admin access
    principalIdForSecretsOfficer: securityGroupObjectId
    // principalIdForSecretsUser will be set by workflow after agent managed identity is created
    principalIdForSecretsUser: ''
  }
}

// Deploy LLM models to AI Foundry (optional, requires existing Cognitive Services account)
module llmModels 'modules/ai-foundry-models.bicep' = if (!empty(existingAiFoundryCognitiveServicesAccountName) && (deployEmbeddingModel || deployChatModel)) {
  name: 'llm-models-deployment'
  params: {
    cognitiveServicesAccountName: existingAiFoundryCognitiveServicesAccountName
    embeddingModel: {
      deploy: deployEmbeddingModel
      name: 'text-embedding-3-large'
      deploymentName: 'text-embedding-3-large'
      version: '1'
      skuName: 'GlobalStandard'
      capacity: 300
    }
    chatModel: {
      deploy: deployChatModel
      name: chatModelName
      deploymentName: chatModelName
      version: chatModelName == 'gpt-4o'
        ? '2024-08-06'
        : chatModelName == 'gpt-4o-mini' ? '2024-07-18' : chatModelName == 'gpt-4' ? 'turbo-2024-04-09' : '2025-01-31'
      skuName: chatModelName == 'gpt-4' ? 'Standard' : 'GlobalStandard'
      capacity: 10
    }
    tags: tags
  }
}

// ====================
// RBAC Role Assignments
// ====================

// Assign Storage Blob Data Contributor role to security group
resource storageBlobContributorRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, securityGroupObjectId, 'StorageBlobDataContributor', storageAccountName)
  scope: resourceGroup()
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
    ) // Storage Blob Data Contributor
    principalId: securityGroupObjectId
    principalType: 'Group'
  }
  dependsOn: [
    storage
  ]
}

// Assign Cosmos DB Built-in Data Contributor role to security group (if new account created)
resource cosmosDbContributorRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (empty(existingCosmosDbAccountName)) {
  name: guid(resourceGroup().id, securityGroupObjectId, 'CosmosDBDataContributor', cosmosDbDatabaseName)
  scope: resourceGroup()
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '00000000-0000-0000-0000-000000000002'
    ) // Cosmos DB Built-in Data Contributor
    principalId: securityGroupObjectId
    principalType: 'Group'
  }
  dependsOn: [
    cosmosDb
  ]
}

// ====================
// Outputs
// ====================

@description('Resource Group name')
output resourceGroupName string = resourceGroup().name

@description('Storage Account name')
output storageAccountName string = storage.outputs.storageAccountName

@description('Storage Account ID')
output storageAccountId string = storage.outputs.storageAccountId

@description('Storage Account blob endpoint')
output storageBlobEndpoint string = storage.outputs.blobEndpoint

@description('Cosmos DB account name')
output cosmosDbAccountName string = cosmosDb.outputs.accountName

@description('Cosmos DB database name')
output cosmosDbDatabaseName string = cosmosDb.outputs.databaseName

@description('Cosmos DB container name')
output cosmosDbContainerName string = cosmosDb.outputs.containerName

@description('Cosmos DB endpoint')
output cosmosDbEndpoint string = cosmosDb.outputs.endpoint

@description('Deployed storage containers')
output storageContainers array = storageContainers

@description('Environment')
output environment string = environment

@description('Location')
output location string = location

@description('Key Vault name (if deployed)')
output keyVaultName string = deployKeyVault ? keyVault.outputs.keyVaultName : ''

@description('Key Vault URI (if deployed)')
output keyVaultUri string = deployKeyVault ? keyVault.outputs.keyVaultUri : ''

@description('Key Vault resource ID (if deployed)')
output keyVaultId string = deployKeyVault ? keyVault.outputs.keyVaultId : ''
