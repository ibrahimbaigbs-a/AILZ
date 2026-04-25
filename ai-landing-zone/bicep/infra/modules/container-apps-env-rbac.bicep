// Container Apps Environment RBAC Role Assignments Module
// This module deploys RBAC role assignments to grant Security Groups access to Azure Container Apps Environment.
//
// Deployed at Container Apps Managed Environment resource scope.

targetScope = 'resourceGroup'

@description('Required. Azure Container Apps Managed Environment resource ID.')
param containerAppsEnvironmentResourceId string

@description('Optional. Security Group Object IDs to grant Container Apps Contributor role.')
param securityGroupObjectIds string[] = []

// Reference existing Container Apps Managed Environment
resource containerAppsEnvironment 'Microsoft.App/managedEnvironments@2024-03-01' existing = {
  name: last(split(containerAppsEnvironmentResourceId, '/'))
}

// Role Assignment: Container Apps Contributor for Security Groups
// Allows specified Security Groups to manage Container Apps within the environment
resource securityGroupsToContainerAppsEnv 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (objectId, index) in securityGroupObjectIds: if (!empty(objectId)) {
    name: guid(objectId, 'Container Apps Contributor', containerAppsEnvironment.id, string(index))
    scope: containerAppsEnvironment
    properties: {
      roleDefinitionId: subscriptionResourceId(
        'Microsoft.Authorization/roleDefinitions',
        '358470bc-b998-42bd-ab17-a7e34c199c0f'
      ) // Container Apps Contributor
      principalId: objectId
      principalType: 'Group'
      description: 'Grants Security Group full management of Container Apps, including creation, deletion, and updates.'
    }
  }
]

// Outputs
@description('Security Groups Container Apps Contributor role assignment IDs.')
output securityGroupRoleAssignmentIds array = [
  for (objectId, index) in securityGroupObjectIds: !empty(objectId)
    ? securityGroupsToContainerAppsEnv[index].id
    : ''
]
