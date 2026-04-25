// Cosmos DB module using Azure Verified Module (AVM)
// Follows AI Landing Zone design pattern with AVM wrappers
// Reference: ai-landing-zone/bicep/infra/wrappers/avm.res.document-db.database-account.bicep

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Cosmos DB account name')
param cosmosDbAccountName string

@description('Cosmos DB database name')
param databaseName string

@description('Cosmos DB container name')
param containerName string

@description('Azure region for deployment')
param location string

@description('Tags to apply to resources')
param tags object = {}

@description('Partition key path')
param partitionKeyPath string = '/conversationId'

@description('Throughput (RU/s) for the container (400-1000000)')
@minValue(400)
@maxValue(1000000)
param throughput int = 400

@description('Enable autoscale throughput')
param enableAutoscale bool = false

// ====================
// Azure Verified Module
// ====================

// Use official AVM for Cosmos DB
// https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/document-db/database-account
module cosmosDb 'br/public:avm/res/document-db/database-account:0.16.0' = {
  name: 'cosmos-avm-${cosmosDbAccountName}'
  params: {
    name: cosmosDbAccountName
    location: location
    tags: tags
    databaseAccountOfferType: 'Standard'
    defaultConsistencyLevel: 'Session'
    disableKeyBasedMetadataWriteAccess: true
    disableLocalAuthentication: false // Enable for RBAC-only when ready
    automaticFailover: false
    enableFreeTier: false
    managedIdentities: {
      systemAssigned: true
    }
    sqlDatabases: [
      {
        name: databaseName
        containers: [
          {
            name: containerName
            paths: [partitionKeyPath]
            kind: 'Hash'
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
            autoscaleSettingsMaxThroughput: enableAutoscale ? throughput : null
            throughput: enableAutoscale ? null : throughput
          }
        ]
      }
    ]
  }
}

// ====================
// Outputs
// ====================

@description('Cosmos DB account name')
output accountName string = cosmosDb.outputs.name

@description('Cosmos DB account ID')
output accountId string = cosmosDb.outputs.resourceId

@description('Cosmos DB account endpoint')
output endpoint string = cosmosDb.outputs.endpoint

@description('Cosmos DB database name')
output databaseName string = databaseName

@description('Cosmos DB container name')
output containerName string = containerName

@description('Partition key path')
output partitionKeyPath string = partitionKeyPath

@description('System-assigned managed identity principal ID')
output principalId string = cosmosDb.outputs.?systemAssignedMIPrincipalId ?? ''
