// AI Foundry RBAC Role Assignments Module
// This module deploys RBAC role assignments for the Azure AI Foundry system-assigned managed identities
//
// IMPORTANT: The AVM module (br/public:avm/ptn/ai-ml/ai-foundry) ALREADY creates these project-level
// role assignments when you pass aiSearchConfiguration, storageAccountConfiguration, and cosmosDbConfiguration.
// This module now uses IDENTICAL GUID generation patterns to the AVM, making deployments idempotent.
// If the AVM has already created the role assignment, this module will safely skip it.
//
// GUID PATTERN (matching AVM): guid(principalId, roleDefinitionId, resourceId)
// This ensures role assignments are idempotent across AVM and custom module deployments.
//
// ROLE DISTRIBUTION (per Phase 2 requirements):
// Account Level (aiFoundryPrincipalId) - 2 roles:
//   - Key Vault Secrets Officer - write secrets to Key Vault (data plane, required for Tracing)
//   - Key Vault Contributor - manage Key Vault access policies (management plane, required for App Insights connection)
//
// Project Level (aiFoundryProjectPrincipalId) - 5 roles:
//   - Key Vault Secrets Officer - required for Tracing configuration (App Insights connection)
//   - Search Index Data Reader - read access to AI Search indexes
//   - Search Service Contributor - manage AI Search service configuration
//   - Storage Blob Data Contributor - access blob storage for file operations
//   - Cosmos DB Operator - control plane operations on Cosmos DB
//
// NOTE: Search Index Data Contributor is NOT needed - Reader is sufficient
// NOTE: Storage Blob Data Contributor IS assigned here because the AVM pattern module
//   (br/public:avm/ptn/ai-ml/ai-foundry) only assigns this role to the ACCOUNT identity,
//   not the PROJECT identity. Additionally, when using existingResourceId, the AVM
//   skips role assignments entirely. The project identity needs this role for file access.
//
// Deployed at resource group scope (AI Landing Zone resource group).

targetScope = 'resourceGroup'

@description('Required. AI Foundry system-assigned managed identity principal ID (account-level identity).')
param aiFoundryPrincipalId string

@description('Optional. AI Foundry project system-assigned managed identity principal ID. Required for agent creation in the Foundry portal.')
param aiFoundryProjectPrincipalId string = ''

@description('Required. Phase 1 Azure AI Search resource ID.')
param aiSearchResourceId string

@description('Required. Phase 1 main storage account resource ID for Storage Blob Data Contributor role assignment.')
param storageAccountResourceId string

@description('Required. Key Vault resource ID for AI Foundry account identity Key Vault Contributor role.')
param keyVaultResourceId string

@description('Optional. Main Cosmos DB account resource ID. When provided, assigns data plane roles to project identity.')
param cosmosDbResourceId string = ''

@description('Optional. Flag to control RBAC deployment. Default is true.')
param deployRbac bool = true

// ============================================================================
// ROLE DEFINITION REFERENCES (for idempotent GUID generation matching AVM pattern)
// ============================================================================
// Reference built-in role definitions to use their resource IDs in GUID generation.
// This matches the AVM pattern: guid(principalId, roleDefinition.id, targetResource.id)

resource keyVaultSecretsOfficerRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7' // Key Vault Secrets Officer
  scope: subscription()
}

// Search Index Data Contributor role REMOVED - not needed, Reader is sufficient

resource searchServiceContributorRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: '7ca78c08-252a-4471-8644-bb5ff32d4ba0' // Search Service Contributor
  scope: subscription()
}

resource searchIndexDataReaderRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: '1407120a-92aa-4202-b7e9-c0e197c71c8f' // Search Index Data Reader
  scope: subscription()
}

resource storageBlobDataContributorRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe' // Storage Blob Data Contributor
  scope: subscription()
}

resource cosmosDbOperatorRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: '230815da-be43-4aae-9cb4-875f7bd000aa' // Cosmos DB Operator
  scope: subscription()
}

resource keyVaultContributorRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: 'f25e0fa2-a7c8-4377-a976-54943a77a395' // Key Vault Contributor
  scope: subscription()
}

// ============================================================================
// EXISTING RESOURCES
// ============================================================================

resource aiSearch 'Microsoft.Search/searchServices@2023-11-01' existing = {
  name: last(split(aiSearchResourceId, '/'))
}

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: last(split(keyVaultResourceId, '/'))
}

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: last(split(storageAccountResourceId, '/'))
}

// Cosmos DB may be deployed/reused; keep this optional.
var cosmosDbName = !empty(cosmosDbResourceId) ? last(split(cosmosDbResourceId, '/')) : ''

resource cosmosDb 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = if (!empty(cosmosDbName)) {
  name: cosmosDbName
}

// ============================================================================
// AI Foundry Account -> Key Vault Secrets Officer
// ============================================================================
// SECURITY REQUIREMENT: AI Foundry account identity needs Key Vault Secrets Officer
// to write secrets to Key Vault (data plane access). This is required for Tracing
// configuration in the portal where the account stores the App Insights connection string.

resource aiFoundryAccountToKeyVaultSecretsOfficer 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiFoundryPrincipalId) && !empty(keyVaultResourceId)) {
  name: guid(aiFoundryPrincipalId, keyVaultSecretsOfficerRole.id, keyVault.id)
  scope: keyVault
  properties: {
    roleDefinitionId: keyVaultSecretsOfficerRole.id
    principalId: aiFoundryPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Foundry account identity permissions to write secrets to Key Vault (required for Tracing configuration).'
  }
}

// ============================================================================
// AI Foundry Account -> Key Vault Contributor (management plane)
// ============================================================================
// SECURITY REQUIREMENT: AI Foundry account identity needs Key Vault Contributor
// for management plane operations (Microsoft.KeyVault/vaults/accessPolicies/write).
// The Cognitive Services RP requires this when creating App Insights connections
// with authType 'ApiKey' — the RP must add an access policy to Key Vault as part
// of storing the instrumentation key. Without this role, deployment fails with:
//   "does not have authorization to perform action
//    'Microsoft.KeyVault/vaults/accessPolicies/write'"
// Note: In RBAC-mode Key Vaults, access policies are added but IGNORED for data
// plane auth — the RP still needs the permission to satisfy the management plane call.

resource aiFoundryAccountToKeyVaultContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiFoundryPrincipalId) && !empty(keyVaultResourceId)) {
  name: guid(aiFoundryPrincipalId, keyVaultContributorRole.id, keyVault.id)
  scope: keyVault
  properties: {
    roleDefinitionId: keyVaultContributorRole.id
    principalId: aiFoundryPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Foundry account identity Key Vault Contributor for management plane access (accessPolicies/write required by Cognitive Services RP for App Insights connection).'
  }
}

// ============================================================================
// AI Foundry PROJECT -> Key Vault Secrets Officer
// ============================================================================
// REQUIREMENT: AI Foundry project identity needs Key Vault Secrets Officer
// to store secrets when configuring Tracing (Application Insights connection) in the portal.
// Per Microsoft docs: https://learn.microsoft.com/en-us/azure/ai-foundry/how-to/set-up-key-vault-connection

resource aiFoundryProjectToKeyVaultSecretsOfficer 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(keyVaultResourceId)) {
  name: guid(aiFoundryProjectPrincipalId, keyVaultSecretsOfficerRole.id, keyVault.id)
  scope: keyVault
  properties: {
    roleDefinitionId: keyVaultSecretsOfficerRole.id
    principalId: aiFoundryProjectPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Foundry project identity permissions to store secrets in Key Vault (required for Tracing/App Insights configuration).'
  }
}

// ============================================================================
// AI Foundry PROJECT -> AI Search
// ============================================================================
// NOTE: These roles are ALSO created by the AVM module when aiSearchConfiguration.existingResourceId is provided.
// Using identical GUID pattern (principalId, roleDefinitionId, resourceId) makes this idempotent.
// If AVM already created the assignment, Azure will return success (assignment already exists with same GUID).
//
// IMPORTANT: Search Index Data Contributor is NOT assigned - only Reader is needed.
// The AVM may create Contributor, but this module explicitly uses only Reader.

resource aiFoundryProjectToSearchServiceContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(aiSearch.id)) {
  name: guid(aiFoundryProjectPrincipalId, searchServiceContributorRole.id, aiSearch.id)
  scope: aiSearch
  properties: {
    roleDefinitionId: searchServiceContributorRole.id
    principalId: aiFoundryProjectPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Foundry project identity permissions to administer the Azure AI Search service configuration.'
  }
}

resource aiFoundryProjectToSearchIndexDataReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(aiSearch.id)) {
  name: guid(aiFoundryProjectPrincipalId, searchIndexDataReaderRole.id, aiSearch.id)
  scope: aiSearch
  properties: {
    roleDefinitionId: searchIndexDataReaderRole.id
    principalId: aiFoundryProjectPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Foundry project identity read access to search indexes and index data in Azure AI Search.'
  }
}

// ============================================================================
// AI Foundry PROJECT -> Storage (Blob)
// ============================================================================
// CRITICAL: Storage Blob Data Contributor must be assigned here because:
// 1. The AVM pattern module (br/public:avm/ptn/ai-ml/ai-foundry:0.6.0) only assigns
//    this role to the ACCOUNT identity, not the PROJECT identity.
// 2. When using existingResourceId for storage, the AVM skips role assignments entirely.
// 3. The project identity needs this role for file operations in AI Foundry.
//
// Source verification: AVM main.bicep line ~246 shows:
//   roleAssignments: [{principalId: foundryAccount.outputs.systemAssignedMIPrincipalId, ...}]
// This is the ACCOUNT identity, not the project identity.

resource aiFoundryProjectToStorageBlobDataContributor 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(storageAccountResourceId)) {
  name: guid(aiFoundryProjectPrincipalId, storageBlobDataContributorRole.id, storageAccount.id)
  scope: storageAccount
  properties: {
    roleDefinitionId: storageBlobDataContributorRole.id
    principalId: aiFoundryProjectPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Foundry project identity blob storage access for file operations.'
  }
}

// Storage Table Data Contributor and Storage Table Data Reader roles REMOVED
// These roles are not required for AI Foundry project operations

// ============================================================================
// AI Foundry PROJECT -> Cosmos DB
// ============================================================================
// NOTE: This module assigns the Cosmos DB Operator (ARM RBAC / control plane) role to the
// project identity for management plane operations.
//
// The Cosmos DB Built-in Data Contributor SQL role (data plane, required for agent creation)
// is assigned separately via cosmos-sql-role-assignment.bicep in phase-2-minimal.bicep
// (module: cosmosDbSqlRoleAssignmentProject). This is because the SQL role uses a
// different API (Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments) that cannot
// be expressed as a standard ARM RBAC role assignment.
//
// Both roles are required: Operator (control plane) + Built-in Data Contributor (data plane).

resource aiFoundryProjectToCosmosDbOperator 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(cosmosDbName)) {
  name: guid(aiFoundryProjectPrincipalId, cosmosDbOperatorRole.id, cosmosDb.id)
  scope: cosmosDb
  properties: {
    roleDefinitionId: cosmosDbOperatorRole.id
    principalId: aiFoundryProjectPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Foundry project identity control plane permissions for Cosmos DB operations.'
  }
}

// NOTE: Cosmos DB Built-in Data Contributor (SQL / data plane) is NOT assigned here.
// It is assigned in phase-2-minimal.bicep via cosmosDbSqlRoleAssignmentProject module
// because it requires the Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments API
// which differs from standard ARM RBAC. Both this Operator role (control plane) AND
// the SQL Built-in Data Contributor role (data plane) are required for agent creation.

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Key Vault Secrets Officer role assignment ID for account identity (if deployed).')
output accountKeyVaultSecretsOfficerRoleAssignmentId string = deployRbac && !empty(aiFoundryPrincipalId) && !empty(keyVaultResourceId)
  ? aiFoundryAccountToKeyVaultSecretsOfficer.id
  : ''

@description('Key Vault Secrets Officer role assignment ID for project identity (if deployed).')
output projectKeyVaultSecretsOfficerRoleAssignmentId string = deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(keyVaultResourceId)
  ? aiFoundryProjectToKeyVaultSecretsOfficer.id
  : ''

// Search Index Data Contributor output REMOVED - role no longer assigned

@description('Search Service Contributor role assignment ID for project identity (if deployed).')
output projectSearchServiceContributorRoleAssignmentId string = deployRbac && !empty(aiFoundryProjectPrincipalId) ? aiFoundryProjectToSearchServiceContributor.id : ''

@description('Search Index Data Reader role assignment ID for project identity (if deployed).')
output projectSearchIndexDataReaderRoleAssignmentId string = deployRbac && !empty(aiFoundryProjectPrincipalId) ? aiFoundryProjectToSearchIndexDataReader.id : ''

@description('Storage Blob Data Contributor role assignment ID for project identity (if deployed).')
output projectStorageBlobDataContributorRoleAssignmentId string = deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(storageAccountResourceId)
  ? aiFoundryProjectToStorageBlobDataContributor.id
  : ''

@description('Cosmos DB Operator role assignment ID for project identity (if deployed).')
output projectCosmosDbOperatorRoleAssignmentId string = deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(cosmosDbName)
  ? aiFoundryProjectToCosmosDbOperator.id
  : ''
