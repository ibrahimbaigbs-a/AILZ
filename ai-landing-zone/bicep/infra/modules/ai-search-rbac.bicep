// AI Search RBAC Role Assignments Module
// This module deploys RBAC role assignments for Azure AI Search managed identity
// to enable authentication against Azure Storage and AI Foundry Cognitive Services.
//
// Deployed at resource group scope (AI Foundry resource group).

targetScope = 'resourceGroup'

@description('Required. Azure AI Search system-assigned managed identity principal ID.')
param aiSearchPrincipalId string

@description('Required. Phase 1 main storage account resource ID for AI Search to read user data/documents.')
param mainStorageAccountResourceId string

@description('Required. AI Foundry cognitive services account name.')
param aiFoundryAiServicesName string

@description('Optional. Flag to control RBAC deployment. Default is true.')
param deployRbac bool = true

// Reference existing Phase 1 main storage account (where user data/documents are stored)
resource mainStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: last(split(mainStorageAccountResourceId, '/'))
}

// Reference existing AI Foundry cognitive services account
resource aiFoundryAiServices 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = {
  name: aiFoundryAiServicesName
}

// Role Assignment 1: Storage Blob Data Reader
// Allows AI Search to read blobs from Phase 1 main Storage Account for indexing user data/documents
resource aiSearchToStorageReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiSearchPrincipalId)) {
  name: guid(aiSearchPrincipalId, 'Storage Blob Data Reader', mainStorageAccount.id)
  scope: mainStorageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'
    ) // Storage Blob Data Reader
    principalId: aiSearchPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Search read access to Phase 1 main Storage Account blobs (user data/documents) for indexing and enrichment scenarios.'
  }
}

// Role Assignment 2: Cognitive Services OpenAI Contributor
// Allows AI Search to invoke AI Foundry embedding models for vectorization
resource aiSearchToFoundryOpenAI 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiSearchPrincipalId)) {
  name: guid(aiSearchPrincipalId, 'Cognitive Services OpenAI Contributor', aiFoundryAiServices.id)
  scope: aiFoundryAiServices
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'a001fd3d-188f-4b5d-821b-7da978bf7442'
    ) // Cognitive Services OpenAI Contributor
    principalId: aiSearchPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Search access to AI Foundry OpenAI services for embedding generation and vectorization.'
  }
}

// Role Assignment 3: Cognitive Services Contributor
// Allows AI Search to access AI Foundry cognitive services for enrichment pipelines
resource aiSearchToFoundryCognitive 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbac && !empty(aiSearchPrincipalId)) {
  name: guid(aiSearchPrincipalId, 'Cognitive Services Contributor', aiFoundryAiServices.id)
  scope: aiFoundryAiServices
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '25fbc0a9-bd7c-42a3-aa1a-3b75d497ee68'
    ) // Cognitive Services Contributor
    principalId: aiSearchPrincipalId
    principalType: 'ServicePrincipal'
    description: 'Grants AI Search contributor access to AI Foundry cognitive services for enrichment pipelines and skillsets.'
  }
}

// Outputs
@description('Storage Blob Data Reader role assignment ID.')
output storageReaderRoleAssignmentId string = deployRbac && !empty(aiSearchPrincipalId)
  ? aiSearchToStorageReader.id
  : ''

@description('Cognitive Services OpenAI Contributor role assignment ID.')
output openAIContributorRoleAssignmentId string = deployRbac && !empty(aiSearchPrincipalId)
  ? aiSearchToFoundryOpenAI.id
  : ''

@description('Cognitive Services Contributor role assignment ID.')
output cognitiveContributorRoleAssignmentId string = deployRbac && !empty(aiSearchPrincipalId)
  ? aiSearchToFoundryCognitive.id
  : ''
