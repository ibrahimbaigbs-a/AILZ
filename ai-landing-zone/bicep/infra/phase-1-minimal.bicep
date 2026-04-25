metadata name = 'AI/ML Landing Zone - Phase 1 (Minimal)'
metadata description = 'Phase 1: Core Infrastructure - VNet, AI Search, Storage, Key Vault, Log Analytics'

// Phase 1 Minimal Deployment
// Only includes the 6 core services needed for initial infrastructure setup
// This avoids the 174 MB template size issue by excluding all other resources

targetScope = 'resourceGroup'

@description('Primary Azure region for deployment')
param location string = resourceGroup().location

@description('Enable/disable individual resource deployments')
param deployToggles object = {
  virtualNetwork: true
  searchService: true
  aiFoundryRbac: true
  storageAccount: true
  keyVault: true
  logAnalytics: true
}

// Import common types (minimal subset)
// (no imports required)

// ============================================================================
// VARIABLES
// ============================================================================

var baseName = 'ailz-phase1'
var vnetName = '${baseName}-vnet'
var searchName = '${baseName}-search'
var storageName = replace('${baseName}st', '-', '')
var kvName = '${baseName}-kv'
var lawName = '${baseName}-law'

// ============================================================================
// 1. VIRTUAL NETWORK
// ============================================================================

module vnet 'br/public:avm/res/network/virtual-network:0.5.2' = if (deployToggles.virtualNetwork) {
  name: 'vnet-deployment'
  params: {
    name: vnetName
    location: location
    addressPrefixes: ['10.0.0.0/16']
    subnets: [
      {
        name: 'default'
        addressPrefix: '10.0.1.0/24'
      }
    ]
  }
}

// ============================================================================
// 2. LOG ANALYTICS WORKSPACE
// ============================================================================

module logAnalytics 'br/public:avm/res/operational-insights/workspace:0.9.1' = if (deployToggles.logAnalytics) {
  name: 'law-deployment'
  params: {
    name: lawName
    location: location
  }
}

// ============================================================================
// 3. KEY VAULT
// ============================================================================

module keyVault 'br/public:avm/res/key-vault/vault:0.11.0' = if (deployToggles.keyVault) {
  name: 'kv-deployment'
  params: {
    name: kvName
    location: location
    sku: 'standard'
    publicNetworkAccess: 'Disabled'
    enableRbacAuthorization: true
  }
}

// ============================================================================
// 4. STORAGE ACCOUNT
// ============================================================================

module storage 'br/public:avm/res/storage/storage-account:0.15.0' = if (deployToggles.storageAccount) {
  name: 'storage-deployment'
  params: {
    name: storageName
    location: location
    skuName: 'Standard_LRS'
    kind: 'StorageV2'
    publicNetworkAccess: 'Disabled'
    managedIdentities: {
      systemAssigned: true
    }
  }
}

// ============================================================================
// 5. AI SEARCH
// ============================================================================

module aiSearch 'br/public:avm/res/search/search-service:0.9.0' = if (deployToggles.searchService) {
  name: 'search-deployment'
  params: {
    name: searchName
    location: location
    sku: 'standard'
    publicNetworkAccess: 'Disabled'
    managedIdentities: {
      systemAssigned: true
    }
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

output vnetId string = deployToggles.virtualNetwork ? vnet!.outputs.resourceId : ''
output searchId string = deployToggles.searchService ? aiSearch!.outputs.resourceId : ''
output storageId string = deployToggles.storageAccount ? storage!.outputs.resourceId : ''
output keyVaultId string = deployToggles.keyVault ? keyVault!.outputs.resourceId : ''
output logAnalyticsId string = deployToggles.logAnalytics ? logAnalytics!.outputs.resourceId : ''
