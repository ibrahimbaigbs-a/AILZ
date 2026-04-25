targetScope = 'subscription'

@description('Optional. Enable Microsoft Defender for AI.')
param enableDefenderForAI bool = true

@description('Optional. Enable Defender for Key Vault.')
param enableDefenderForKeyVault bool = true

// Deploy Microsoft Defender for AI at subscription level
// NOTE: All Microsoft.Security/pricings resources are chained with dependsOn to prevent
// "Another update operation is in progress" conflicts. Azure's Security Center API
// serializes writes at subscription scope and rejects concurrent pricing updates.
resource defenderForAI 'Microsoft.Security/pricings@2024-01-01' = if (enableDefenderForAI) {
  name: 'AI'
  properties: {
    pricingTier: 'Standard'
  }
}

// Enable Defender for Storage (recommended for AI workloads)
resource defenderForStorage 'Microsoft.Security/pricings@2024-01-01' = if (enableDefenderForAI) {
  name: 'StorageAccounts'
  dependsOn: [defenderForAI]
  properties: {
    pricingTier: 'Standard'
    subPlan: 'DefenderForStorageV2'
    extensions: [
      {
        name: 'OnUploadMalwareScanning'
        isEnabled: 'True'
        additionalExtensionProperties: {
          CapGBPerMonthPerStorageAccount: '5000'
        }
      }
      {
        name: 'SensitiveDataDiscovery'
        isEnabled: 'True'
      }
    ]
  }
}

// Enable Defender for Key Vault
resource defenderForKeyVault 'Microsoft.Security/pricings@2024-01-01' = if (enableDefenderForAI && enableDefenderForKeyVault) {
  name: 'KeyVaults'
  dependsOn: [defenderForStorage]
  properties: {
    pricingTier: 'Standard'
  }
}

// Enable Defender for Containers (image vulnerability scanning + registry-level security for ACR)
// Provides CVE detection, security findings artifacts, Qualys scanning, and registry-level protections
// NOTE: The deprecated 'ContainerRegistry' plan has been removed - 'Containers' supersedes it entirely
resource defenderForContainers 'Microsoft.Security/pricings@2024-01-01' = if (enableDefenderForAI) {
  name: 'Containers'
  dependsOn: [defenderForKeyVault]
  properties: {
    pricingTier: 'Standard'
  }
}

@description('Defender for AI enabled.')
output defenderForAIEnabled bool = enableDefenderForAI

@description('Defender for Storage enabled.')
output defenderForStorageEnabled bool = enableDefenderForAI

@description('Defender for Key Vault enabled.')
output defenderForKeyVaultEnabled bool = enableDefenderForAI && enableDefenderForKeyVault

@description('Defender for Containers enabled (image vulnerability scanning + registry-level security). Supersedes deprecated ContainerRegistry plan.')
output defenderForContainersEnabled bool = enableDefenderForAI
