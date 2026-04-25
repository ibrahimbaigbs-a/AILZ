// Storage Account module with Azure Data Lake Storage Gen2 support
// Creates a storage account with blob containers for agent data

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Storage account name (3-24 characters, lowercase alphanumeric only)')
@minLength(3)
@maxLength(24)
param storageAccountName string

@description('Azure region for resource deployment')
param location string

@description('Tags to apply to resources')
param tags object

@description('Storage SKU')
@allowed([
  'Standard_LRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_ZRS'
])
param sku string = 'Standard_LRS'

@description('Storage account access tier')
@allowed([
  'Hot'
  'Cool'
])
param accessTier string = 'Hot'

@description('Names of blob containers to create')
param containers array

@description('Minimum TLS version')
@allowed([
  'TLS1_2'
  'TLS1_3'
])
param minimumTlsVersion string = 'TLS1_2'

@description('Enable private endpoints for this storage account')
param enablePrivateEndpoints bool = false

@description('Subnet resource ID for private endpoints')
param privateEndpointSubnetId string = ''

@description('Private DNS Zone resource IDs')
param privateDnsZoneIds object = {}

@description('Network ACLs default action (Allow for public, Deny for private-only)')
@allowed(['Allow', 'Deny'])
param networkAclsDefaultAction string = 'Allow'

@description('Public network access setting')
@allowed(['Enabled', 'Disabled'])
param publicNetworkAccess string = 'Enabled'

// ====================
// Resources
// ====================

// Storage Account with ADLS Gen2 enabled
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: sku
  }
  kind: 'StorageV2'
  properties: {
    accessTier: accessTier
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: minimumTlsVersion
    isHnsEnabled: true // Enable Hierarchical Namespace for ADLS Gen2
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false // Force RBAC-only authentication
    publicNetworkAccess: publicNetworkAccess
    networkAcls: {
      defaultAction: networkAclsDefaultAction
      bypass: 'AzureServices'
    }
    encryption: {
      services: {
        blob: {
          enabled: true
          keyType: 'Account'
        }
        file: {
          enabled: true
          keyType: 'Account'
        }
      }
      keySource: 'Microsoft.Storage'
    }
  }

  // Blob service configuration
  resource blobService 'blobServices@2023-01-01' = {
    name: 'default'
    properties: {
      deleteRetentionPolicy: {
        enabled: true
        days: 7
      }
      containerDeleteRetentionPolicy: {
        enabled: true
        days: 7
      }
    }

    // Create blob containers
    resource blobContainers 'containers@2023-01-01' = [
      for containerName in containers: {
        name: containerName
        properties: {
          publicAccess: 'None'
          metadata: {
            createdBy: 'Bicep'
            purpose: 'Agent data storage'
          }
        }
      }
    ]
  }
}

// Deploy private endpoints when enabled
module privateEndpoints 'storage-private-endpoints.bicep' = if (enablePrivateEndpoints && !empty(privateEndpointSubnetId)) {
  name: 'storage-private-endpoints'
  params: {
    storageAccountName: storageAccount.name
    storageAccountId: storageAccount.id
    location: location
    tags: tags
    subnetId: privateEndpointSubnetId
    privateDnsZoneIds: privateDnsZoneIds
  }
}

// ====================
// Outputs
// ====================

@description('Storage Account name')
output storageAccountName string = storageAccount.name

@description('Storage Account ID')
output storageAccountId string = storageAccount.id

@description('Storage Account primary blob endpoint')
output blobEndpoint string = storageAccount.properties.primaryEndpoints.blob

@description('Storage Account primary DFS endpoint (ADLS Gen2)')
output dfsEndpoint string = storageAccount.properties.primaryEndpoints.dfs

@description('Created container names')
output containerNames array = [
  for (containerName, i) in containers: storageAccount::blobService::blobContainers[i].name
]

@description('Private endpoints deployed')
output privateEndpointsDeployed bool = enablePrivateEndpoints && !empty(privateEndpointSubnetId)

@description('Private endpoint resource IDs')
output privateEndpointIds array = enablePrivateEndpoints && !empty(privateEndpointSubnetId)
  ? privateEndpoints!.outputs.privateEndpointIds
  : []
