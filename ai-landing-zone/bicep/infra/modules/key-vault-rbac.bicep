// Key Vault RBAC Role Assignments Module
// This module deploys RBAC role assignments to grant Security Groups access to Azure Key Vault.
//
// Deployed at Key Vault resource scope.

targetScope = 'resourceGroup'

@description('Required. Azure Key Vault resource ID.')
param keyVaultResourceId string

@description('Optional. Security Group Object IDs to grant Key Vault Secrets User role.')
param securityGroupObjectIds string[] = []

// Reference existing Key Vault
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: last(split(keyVaultResourceId, '/'))
}

// Role Assignment: Key Vault Secrets User for Security Groups
// Allows specified Security Groups to read secrets from Key Vault
resource securityGroupsToKeyVault 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (objectId, index) in securityGroupObjectIds: if (!empty(objectId)) {
    name: guid(objectId, 'Key Vault Secrets User', keyVault.id, string(index))
    scope: keyVault
    properties: {
      roleDefinitionId: subscriptionResourceId(
        'Microsoft.Authorization/roleDefinitions',
        '4633458b-17de-408a-b874-0445c86b69e6'
      ) // Key Vault Secrets User
      principalId: objectId
      principalType: 'Group'
      description: 'Grants Security Group read access to Key Vault secrets for secure credential management.'
    }
  }
]

// Outputs
@description('Security Groups Key Vault Secrets User role assignment IDs.')
output securityGroupRoleAssignmentIds array = [
  for (objectId, index) in securityGroupObjectIds: !empty(objectId)
    ? securityGroupsToKeyVault[index].id
    : ''
]
