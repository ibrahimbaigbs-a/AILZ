// Storage Account Private Endpoints Module
// Deploys 5 private endpoints for Storage Account: blob, dfs (ADLS Gen2), table, queue, file
// Pattern follows AI Landing Zone implementation from main.bicep lines 3034-3195

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Storage Account name')
param storageAccountName string

@description('Storage Account resource ID')
param storageAccountId string

@description('Azure region for private endpoint deployment')
param location string

@description('Tags to apply to private endpoints')
param tags object

@description('Subnet resource ID for private endpoints (pe-subnet from AI Landing Zone VNet)')
param subnetId string

@description('Private DNS Zone resource IDs for DNS integration')
param privateDnsZoneIds object

// ====================
// Variables
// ====================

// Resource naming following Azure best practices
var privateEndpointNamePrefix = 'pe-${storageAccountName}'

// ====================
// Private Endpoints
// ====================

// 1. Blob Private Endpoint (blob.core.windows.net)
resource privateEndpointBlob 'Microsoft.Network/privateEndpoints@2023-11-01' = if (!empty(subnetId)) {
  name: '${privateEndpointNamePrefix}-blob'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'blobConnection'
        properties: {
          privateLinkServiceId: storageAccountId
          groupIds: ['blob']
        }
      }
    ]
  }
}

// Blob Private DNS Zone Group
resource blobDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = if (!empty(subnetId) && !empty(privateDnsZoneIds.?blob)) {
  name: 'blobDnsZoneGroup'
  parent: privateEndpointBlob
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'blobARecord'
        properties: {
          privateDnsZoneId: privateDnsZoneIds.blob
        }
      }
    ]
  }
}

// 2. DFS Private Endpoint (dfs.core.windows.net - ADLS Gen2)
resource privateEndpointDfs 'Microsoft.Network/privateEndpoints@2023-11-01' = if (!empty(subnetId)) {
  name: '${privateEndpointNamePrefix}-dfs'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'dfsConnection'
        properties: {
          privateLinkServiceId: storageAccountId
          groupIds: ['dfs']
        }
      }
    ]
  }
}

// DFS Private DNS Zone Group
resource dfsDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = if (!empty(subnetId) && !empty(privateDnsZoneIds.?dfs)) {
  name: 'dfsDnsZoneGroup'
  parent: privateEndpointDfs
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'dfsARecord'
        properties: {
          privateDnsZoneId: privateDnsZoneIds.dfs
        }
      }
    ]
  }
}

// 3. Table Private Endpoint (table.core.windows.net)
resource privateEndpointTable 'Microsoft.Network/privateEndpoints@2023-11-01' = if (!empty(subnetId)) {
  name: '${privateEndpointNamePrefix}-table'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'tableConnection'
        properties: {
          privateLinkServiceId: storageAccountId
          groupIds: ['table']
        }
      }
    ]
  }
}

// Table Private DNS Zone Group
resource tableDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = if (!empty(subnetId) && !empty(privateDnsZoneIds.?table)) {
  name: 'tableDnsZoneGroup'
  parent: privateEndpointTable
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'tableARecord'
        properties: {
          privateDnsZoneId: privateDnsZoneIds.table
        }
      }
    ]
  }
}

// 4. Queue Private Endpoint (queue.core.windows.net)
resource privateEndpointQueue 'Microsoft.Network/privateEndpoints@2023-11-01' = if (!empty(subnetId)) {
  name: '${privateEndpointNamePrefix}-queue'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'queueConnection'
        properties: {
          privateLinkServiceId: storageAccountId
          groupIds: ['queue']
        }
      }
    ]
  }
}

// Queue Private DNS Zone Group
resource queueDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = if (!empty(subnetId) && !empty(privateDnsZoneIds.?queue)) {
  name: 'queueDnsZoneGroup'
  parent: privateEndpointQueue
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'queueARecord'
        properties: {
          privateDnsZoneId: privateDnsZoneIds.queue
        }
      }
    ]
  }
}

// 5. File Private Endpoint (file.core.windows.net)
resource privateEndpointFile 'Microsoft.Network/privateEndpoints@2023-11-01' = if (!empty(subnetId)) {
  name: '${privateEndpointNamePrefix}-file'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: subnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'fileConnection'
        properties: {
          privateLinkServiceId: storageAccountId
          groupIds: ['file']
        }
      }
    ]
  }
}

// File Private DNS Zone Group
resource fileDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = if (!empty(subnetId) && !empty(privateDnsZoneIds.?file)) {
  name: 'fileDnsZoneGroup'
  parent: privateEndpointFile
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'fileARecord'
        properties: {
          privateDnsZoneId: privateDnsZoneIds.file
        }
      }
    ]
  }
}

// ====================
// Outputs
// ====================

@description('Blob private endpoint resource ID')
output blobPrivateEndpointId string = !empty(subnetId) ? privateEndpointBlob.id : ''

@description('DFS private endpoint resource ID')
output dfsPrivateEndpointId string = !empty(subnetId) ? privateEndpointDfs.id : ''

@description('Table private endpoint resource ID')
output tablePrivateEndpointId string = !empty(subnetId) ? privateEndpointTable.id : ''

@description('Queue private endpoint resource ID')
output queuePrivateEndpointId string = !empty(subnetId) ? privateEndpointQueue.id : ''

@description('File private endpoint resource ID')
output filePrivateEndpointId string = !empty(subnetId) ? privateEndpointFile.id : ''

@description('All private endpoint resource IDs')
output privateEndpointIds array = !empty(subnetId)
  ? [
      privateEndpointBlob.id
      privateEndpointDfs.id
      privateEndpointTable.id
      privateEndpointQueue.id
      privateEndpointFile.id
    ]
  : []
