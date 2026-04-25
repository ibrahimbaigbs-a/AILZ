// Cosmos DB module for conversation persistence
// Creates database and container, or adds container to existing account

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Cosmos DB database name')
param databaseName string

@description('Cosmos DB container name')
param containerName string

@description('Name of existing Cosmos DB account (if empty, will look for one in current resource group)')
param existingAccountName string = ''

@description('Resource group containing existing Cosmos DB account')
param existingAccountResourceGroup string = ''

@description('Partition key path')
param partitionKeyPath string = '/conversationId'

@description('Throughput (RU/s) for the container (400-1000000)')
@minValue(400)
@maxValue(1000000)
param throughput int = 400

// ====================
// Variables
// ====================

// Determine if we should use an existing account or look for one
var useExistingAccount = !empty(existingAccountName)
var targetResourceGroup = !empty(existingAccountResourceGroup) ? existingAccountResourceGroup : resourceGroup().name

// ====================
// Existing Resources
// ====================

// Reference existing Cosmos DB account if provided
resource existingAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' existing = if (useExistingAccount) {
  name: existingAccountName
  scope: resourceGroup(targetResourceGroup)
}

// ====================
// Resources
// ====================

// Note: If no existing account is specified, this template expects the account to already exist
// in the current resource group. Cosmos DB accounts are typically shared across multiple projects.
// For a standalone deployment, uncomment the resource below:

/*
resource cosmosAccount 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = if (!useExistingAccount) {
  name: '${databaseName}-account'
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: false
      }
    ]
    enableAutomaticFailover: enableAutomaticFailover
    enableMultipleWriteLocations: false
  }
}
*/

// SQL Database
resource database 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-04-15' = {
  name: '${useExistingAccount ? existingAccount.name : ''}/${databaseName}'
  properties: {
    resource: {
      id: databaseName
    }
    options: {
      // No throughput at database level - set at container level
    }
  }
}

// SQL Container for conversation storage
resource container 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  parent: database
  name: containerName
  properties: {
    resource: {
      id: containerName
      partitionKey: {
        paths: [
          partitionKeyPath
        ]
        kind: 'Hash'
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        automatic: true
        includedPaths: [
          {
            path: '/*'
          }
        ]
        excludedPaths: [
          {
            path: '/_etag/?'
          }
        ]
      }
      defaultTtl: -1 // No automatic expiration
    }
    options: {
      throughput: throughput
    }
  }
}

// ====================
// Outputs
// ====================

@description('Cosmos DB account name')
output accountName string = useExistingAccount ? existingAccount.name : split(database.name, '/')[0]

@description('Cosmos DB account ID')
output accountId string = useExistingAccount
  ? existingAccount.id
  : resourceId('Microsoft.DocumentDB/databaseAccounts', split(database.name, '/')[0])

@description('Cosmos DB account endpoint')
output endpoint string = useExistingAccount
  ? existingAccount.properties.documentEndpoint
  : 'https://${split(database.name, '/')[0]}.documents.azure.com:443/'

@description('Cosmos DB database name')
output databaseName string = databaseName

@description('Cosmos DB container name')
output containerName string = container.name

@description('Partition key path')
output partitionKeyPath string = partitionKeyPath
