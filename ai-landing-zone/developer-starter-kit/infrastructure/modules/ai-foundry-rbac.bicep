// Module for assigning RBAC roles to AI Foundry managed identity for AI Search integration
// This module is optional and can be skipped if identity polling encounters transient issues

targetScope = 'resourceGroup'

@description('Name of the existing AI Foundry Cognitive Services account (hub)')
param aiFoundryCognitiveServicesAccountName string

@description('Name of the existing AI Search service')
param aiSearchServiceName string

@description('Deploy RBAC assignments (set to false to skip during identity polling issues)')
param deployRbacAssignments bool = true

// Reference existing AI Foundry Cognitive Services account (hub) - must be in same resource group
resource aiFoundryAccount 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = {
  name: aiFoundryCognitiveServicesAccountName
}

// Reference existing AI Search service - must be in same resource group
resource aiSearchService 'Microsoft.Search/searchServices@2024-06-01-preview' existing = {
  name: aiSearchServiceName
}

// Search Index Data Contributor role definition
resource searchIndexDataContributorRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: '8ebe5a00-799e-43f5-93ac-243d3dce84a7'
  scope: subscription()
}

// Search Service Contributor role definition
resource searchServiceContributorRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: '7ca78c08-252a-4471-8644-bb5ff32d4ba0'
  scope: subscription()
}

// Assign Search Index Data Contributor to AI Foundry managed identity
resource searchIndexDataContributorAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbacAssignments) {
  name: guid(aiFoundryAccount.id, searchIndexDataContributorRole.id, aiSearchService.id, 'search-index-contributor')
  scope: aiSearchService
  properties: {
    roleDefinitionId: searchIndexDataContributorRole.id
    principalId: aiFoundryAccount.identity.principalId
    principalType: 'ServicePrincipal'
    description: 'Allows AI Foundry to read and write search indexes for RAG scenarios'
  }
}

// Assign Search Service Contributor to AI Foundry managed identity
resource searchServiceContributorAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployRbacAssignments) {
  name: guid(aiFoundryAccount.id, searchServiceContributorRole.id, aiSearchService.id, 'search-service-contributor')
  scope: aiSearchService
  properties: {
    roleDefinitionId: searchServiceContributorRole.id
    principalId: aiFoundryAccount.identity.principalId
    principalType: 'ServicePrincipal'
    description: 'Allows AI Foundry to manage AI Search service configuration'
  }
  dependsOn: [
    searchIndexDataContributorAssignment // Sequential assignment to avoid throttling
  ]
}

// ====================
// Outputs
// ====================

@description('AI Foundry managed identity principal ID')
output aiFoundryPrincipalId string = aiFoundryAccount.identity.principalId

@description('AI Search service resource ID')
output aiSearchServiceId string = aiSearchService.id

@description('Search Index Data Contributor role assignment ID (if deployed)')
output searchIndexRoleAssignmentId string = deployRbacAssignments ? searchIndexDataContributorAssignment.id : ''

@description('Search Service Contributor role assignment ID (if deployed)')
output searchServiceRoleAssignmentId string = deployRbacAssignments ? searchServiceContributorAssignment.id : ''

@description('RBAC deployment status')
output rbacDeployed bool = deployRbacAssignments
