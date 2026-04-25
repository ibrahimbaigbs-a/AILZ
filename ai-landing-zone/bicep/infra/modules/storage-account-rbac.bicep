// Storage Account RBAC Role Assignments Module
// This module deploys RBAC role assignments to grant Security Groups access to Azure Storage Account.
//
// Deployed at Storage Account resource scope.

targetScope = 'resourceGroup'

@description('Required. Azure Storage Account resource ID.')
param storageAccountResourceId string

@description('Optional. Security Group Object IDs to grant Storage Blob Data Contributor role.')
param securityGroupObjectIds string[] = []

// Reference existing Storage Account
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' existing = {
  name: last(split(storageAccountResourceId, '/'))
}

// Role Assignment: Storage Blob Data Contributor for Security Groups
// Allows specified Security Groups to read, write, and delete blobs in Storage Account
// REQUIRED: This role is necessary for Azure AI Foundry File search functionality
// See: https://learn.microsoft.com/en-us/azure/ai-foundry/agents/how-to/tools/file-search
resource securityGroupsToStorageAccount 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (objectId, index) in securityGroupObjectIds: if (!empty(objectId)) {
    name: guid(objectId, 'Storage Blob Data Contributor', storageAccount.id, string(index))
    scope: storageAccount
    properties: {
      roleDefinitionId: subscriptionResourceId(
        'Microsoft.Authorization/roleDefinitions',
        'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
      ) // Storage Blob Data Contributor
      principalId: objectId
      principalType: 'Group'
      description: 'Grants Security Group read, write, and delete access to blob containers and data. Required for AI Foundry File search.'
    }
  }
]

// Outputs
@description('Security Groups Storage Blob Data Contributor role assignment IDs.')
output securityGroupRoleAssignmentIds array = [
  for (objectId, index) in securityGroupObjectIds: !empty(objectId)
    ? securityGroupsToStorageAccount[index].id
    : ''
]
