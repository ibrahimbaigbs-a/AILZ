// App Configuration RBAC Role Assignments Module
// This module deploys RBAC role assignments to grant Security Groups access to Azure App Configuration.
//
// Deployed at App Configuration resource scope.

targetScope = 'resourceGroup'

@description('Required. Azure App Configuration resource ID.')
param appConfigResourceId string

@description('Optional. Security Group Object IDs to grant App Configuration access.')
param securityGroupObjectIds string[] = []

// Reference existing App Configuration
resource appConfig 'Microsoft.AppConfiguration/configurationStores@2024-06-01' existing = {
  name: last(split(appConfigResourceId, '/'))
}

// Role Assignment 1: App Configuration Data Reader for Security Groups
// Allows specified Security Groups to read configuration data
resource securityGroupsToAppConfigReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (objectId, index) in securityGroupObjectIds: if (!empty(objectId)) {
    name: guid(objectId, 'App Configuration Data Reader', appConfig.id, string(index))
    scope: appConfig
    properties: {
      roleDefinitionId: subscriptionResourceId(
        'Microsoft.Authorization/roleDefinitions',
        '516239f1-63e1-4d78-a4de-a74fb236a071'
      ) // App Configuration Data Reader
      principalId: objectId
      principalType: 'Group'
      description: 'Grants Security Group read access to App Configuration data for configuration management.'
    }
  }
]

// Role Assignment 2: App Configuration Data Owner for Security Groups
// Allows specified Security Groups to manage configuration data
resource securityGroupsToAppConfigOwner 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (objectId, index) in securityGroupObjectIds: if (!empty(objectId)) {
    name: guid(objectId, 'App Configuration Data Owner', appConfig.id, string(index), 'owner')
    scope: appConfig
    properties: {
      roleDefinitionId: subscriptionResourceId(
        'Microsoft.Authorization/roleDefinitions',
        '5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b'
      ) // App Configuration Data Owner
      principalId: objectId
      principalType: 'Group'
      description: 'Grants Security Group full access to App Configuration data for configuration management.'
    }
  }
]

// Outputs
@description('Security Groups App Configuration Data Reader role assignment IDs.')
output securityGroupReaderRoleAssignmentIds array = [
  for (objectId, index) in securityGroupObjectIds: !empty(objectId)
    ? securityGroupsToAppConfigReader[index].id
    : ''
]

@description('Security Groups App Configuration Data Owner role assignment IDs.')
output securityGroupOwnerRoleAssignmentIds array = [
  for (objectId, index) in securityGroupObjectIds: !empty(objectId)
    ? securityGroupsToAppConfigOwner[index].id
    : ''
]
