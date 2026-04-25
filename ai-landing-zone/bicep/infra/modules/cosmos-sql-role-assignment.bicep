// Cosmos DB SQL Role Assignment Module
// This module assigns the Cosmos DB Built-in Data Contributor role to a principal
// 
// USAGE: This module breaks the circular dependency in phase-2-minimal.bicep where:
//   cosmosDb -> aiFoundry -> effectiveCosmosDbResourceId -> cosmosDb
// By deploying this AFTER both cosmosDb and aiFoundry modules complete,
// we avoid the cycle while still assigning the required SQL role.

targetScope = 'resourceGroup'

@description('Required. Name of the Cosmos DB account.')
param cosmosDbAccountName string

@description('Required. Principal ID to assign the SQL role to.')
param principalId string

@description('Optional. Flag to control deployment. Default is true.')
param deployRoleAssignment bool = true

// Cosmos DB Built-in Data Contributor role definition ID
// This is a Cosmos DB-specific role (not Azure RBAC) that grants data plane access
var dataContributorRoleDefinitionId = '00000000-0000-0000-0000-000000000002'

resource cosmosDbAccount 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = {
  name: cosmosDbAccountName
}

// Cosmos DB SQL Role Assignment (data plane access)
// Assigns the built-in Data Contributor role to the specified principal
resource sqlRoleAssignment 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = if (deployRoleAssignment && !empty(principalId)) {
  name: guid(cosmosDbAccount.id, principalId, dataContributorRoleDefinitionId)
  parent: cosmosDbAccount
  properties: {
    roleDefinitionId: '${cosmosDbAccount.id}/sqlRoleDefinitions/${dataContributorRoleDefinitionId}'
    principalId: principalId
    scope: cosmosDbAccount.id
  }
}

@description('SQL Role Assignment ID if deployed.')
output sqlRoleAssignmentId string = deployRoleAssignment && !empty(principalId) ? sqlRoleAssignment.id : ''
