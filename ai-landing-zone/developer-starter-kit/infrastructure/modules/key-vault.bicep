// Key Vault module for secure MCP authentication secret storage
// Creates a Key Vault with RBAC, private endpoints, and diagnostic settings

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Key Vault name (3-24 characters, alphanumeric and hyphens only)')
@minLength(3)
@maxLength(24)
param keyVaultName string

@description('Azure region for resource deployment')
param location string

@description('Tags to apply to resources')
param tags object

@description('SKU for Key Vault')
@allowed([
  'standard'
  'premium'
])
param sku string = 'standard'

@description('Enable purge protection (cannot be disabled once enabled)')
param enablePurgeProtection bool = true

@description('Enable soft delete (90-day retention)')
param enableSoftDelete bool = true

@description('Soft delete retention in days')
@minValue(7)
@maxValue(90)
param softDeleteRetentionInDays int = 90

@description('Enable RBAC authorization (recommended over access policies)')
param enableRbacAuthorization bool = true

@description('Enable private endpoints for this Key Vault')
param enablePrivateEndpoints bool = false

@description('Subnet resource ID for private endpoints')
param privateEndpointSubnetId string = ''

@description('Private DNS Zone resource ID for Key Vault')
param privateDnsZoneId string = ''

@description('Network ACLs default action (Allow for public, Deny for private-only)')
@allowed(['Allow', 'Deny'])
param networkAclsDefaultAction string = 'Allow'

@description('Public network access setting')
@allowed(['Enabled', 'Disabled'])
param publicNetworkAccess string = 'Enabled'

@description('Application Insights connection string for diagnostic logs')
param applicationInsightsConnectionString string = ''

@description('Principal ID (Object ID) to grant Key Vault Secrets User role (e.g., agent managed identity)')
param principalIdForSecretsUser string = ''

@description('Principal ID (Object ID) to grant Key Vault Secrets Officer role (e.g., security group for admin access)')
param principalIdForSecretsOfficer string = ''

// ====================
// Variables
// ====================

var keyVaultSecretsUserRoleId = '4633458b-17de-408a-b874-0445c86b69e6' // Key Vault Secrets User
var keyVaultSecretsOfficerRoleId = 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7' // Key Vault Secrets Officer

// ====================
// Resources
// ====================

// Key Vault with RBAC and private endpoint support
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    sku: {
      family: 'A'
      name: sku
    }
    tenantId: subscription().tenantId
    enableRbacAuthorization: enableRbacAuthorization
    enableSoftDelete: enableSoftDelete
    softDeleteRetentionInDays: softDeleteRetentionInDays
    enablePurgeProtection: enablePurgeProtection
    publicNetworkAccess: publicNetworkAccess
    networkAcls: {
      defaultAction: networkAclsDefaultAction
      bypass: 'AzureServices'
      ipRules: []
      virtualNetworkRules: []
    }
  }
}

// RBAC: Grant Key Vault Secrets User role to agent managed identity
resource secretsUserRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(principalIdForSecretsUser)) {
  name: guid(keyVault.id, principalIdForSecretsUser, keyVaultSecretsUserRoleId)
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', keyVaultSecretsUserRoleId)
    principalId: principalIdForSecretsUser
    principalType: 'ServicePrincipal'
  }
}

// RBAC: Grant Key Vault Secrets Officer role to security group for admin access
resource secretsOfficerRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(principalIdForSecretsOfficer)) {
  name: guid(keyVault.id, principalIdForSecretsOfficer, keyVaultSecretsOfficerRoleId)
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', keyVaultSecretsOfficerRoleId)
    principalId: principalIdForSecretsOfficer
    principalType: 'Group'
  }
}

// Private Endpoint for Key Vault (vault subresource)
resource keyVaultPrivateEndpoint 'Microsoft.Network/privateEndpoints@2023-09-01' = if (enablePrivateEndpoints && !empty(privateEndpointSubnetId)) {
  name: '${keyVaultName}-pe'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: privateEndpointSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: '${keyVaultName}-plsc'
        properties: {
          privateLinkServiceId: keyVault.id
          groupIds: [
            'vault'
          ]
        }
      }
    ]
  }
}

// Private DNS Zone Group for Key Vault private endpoint
resource keyVaultPrivateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-09-01' = if (enablePrivateEndpoints && !empty(privateDnsZoneId)) {
  name: 'default'
  parent: keyVaultPrivateEndpoint
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'privatelink-vaultcore-azure-net'
        properties: {
          privateDnsZoneId: privateDnsZoneId
        }
      }
    ]
  }
}

// Diagnostic Settings for Key Vault (send to Application Insights)
resource keyVaultDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (!empty(applicationInsightsConnectionString)) {
  name: 'send-to-app-insights'
  scope: keyVault
  properties: {
    workspaceId: null
    logs: [
      {
        category: 'AuditEvent'
        enabled: true
        retentionPolicy: {
          enabled: false
          days: 0
        }
      }
      {
        category: 'AzurePolicyEvaluationDetails'
        enabled: true
        retentionPolicy: {
          enabled: false
          days: 0
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: false
          days: 0
        }
      }
    ]
  }
}

// ====================
// Outputs
// ====================

@description('Key Vault resource ID')
output keyVaultId string = keyVault.id

@description('Key Vault name')
output keyVaultName string = keyVault.name

@description('Key Vault URI')
output keyVaultUri string = keyVault.properties.vaultUri

@description('Private endpoint resource ID (if created)')
output privateEndpointId string = enablePrivateEndpoints && !empty(privateEndpointSubnetId)
  ? keyVaultPrivateEndpoint.id
  : ''

@description('Private endpoint IP address (if created)')
output privateEndpointIpAddress string = enablePrivateEndpoints && !empty(privateEndpointSubnetId)
  ? keyVaultPrivateEndpoint.properties.customDnsConfigs[0].ipAddresses[0]
  : ''
