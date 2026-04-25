// Storage Account module using Azure Verified Module (AVM)
// Follows AI Landing Zone design pattern with AVM wrappers
// Reference: ai-landing-zone/bicep/infra/wrappers/avm.res.storage.storage-account.bicep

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
  'Cold'
])
param accessTier string = 'Hot'

@description('Names of blob containers to create')
param containers array

@description('Minimum TLS version')
@allowed([
  'TLS1_2'
])
param minimumTlsVersion string = 'TLS1_2'

// ====================
// Azure Verified Module
// ====================

// Use official AVM for Storage Account
// https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/storage/storage-account
module storageAccount 'br/public:avm/res/storage/storage-account:0.27.0' = {
  name: 'st-avm-${storageAccountName}'
  params: {
    name: storageAccountName
    location: location
    tags: tags
    skuName: sku
    kind: 'StorageV2'
    accessTier: accessTier
    enableHierarchicalNamespace: true // ADLS Gen2
    allowSharedKeyAccess: false // Force RBAC-only authentication
    minimumTlsVersion: minimumTlsVersion
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    networkAcls: {
      defaultAction: 'Allow' // Change to 'Deny' for production with private endpoints
      bypass: 'AzureServices'
    }
    managedIdentities: {
      systemAssigned: true
    }
    blobServices: {
      deleteRetentionPolicyEnabled: true
      deleteRetentionPolicyDays: 7
      containerDeleteRetentionPolicyEnabled: true
      containerDeleteRetentionPolicyDays: 7
      containers: [
        for containerName in containers: {
          name: containerName
          publicAccess: 'None'
          metadata: {
            createdBy: 'Bicep-AVM'
            purpose: 'Agent data storage'
          }
        }
      ]
    }
  }
}

// ====================
// Outputs
// ====================

@description('Storage Account name')
output storageAccountName string = storageAccount.outputs.name

@description('Storage Account ID')
output storageAccountId string = storageAccount.outputs.resourceId

@description('Storage Account primary blob endpoint')
output blobEndpoint string = storageAccount.outputs.primaryBlobEndpoint

@description('Storage Account primary DFS endpoint (ADLS Gen2)')
output dfsEndpoint string = storageAccount.outputs.serviceEndpoints.dfs

@description('System-assigned managed identity principal ID')
output principalId string = storageAccount.outputs.?systemAssignedMIPrincipalId ?? ''

@description('Created container names')
output containerNames array = containers
