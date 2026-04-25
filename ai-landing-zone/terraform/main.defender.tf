# =====================================================================================================================
# Microsoft Defender for Cloud - Security Posture Management
# Enables vulnerability scanning, threat detection, and compliance monitoring for AI Landing Zone resources
# NOTE: All pricing resources are chained with depends_on to prevent "Another update operation is in progress"
# conflicts. Azure's Security Center API serializes writes at subscription scope and rejects concurrent updates.
# =====================================================================================================================

# Microsoft Defender for AI
# Provides threat detection and security recommendations for AI services including Azure OpenAI and AI Foundry
resource "azurerm_security_center_subscription_pricing" "defender_for_ai" {
  count = var.enable_defender_for_cloud ? 1 : 0

  tier          = "Standard"
  resource_type = "AI"
}

# Microsoft Defender for Storage Accounts
# Enables malware scanning on upload and sensitive data discovery for Azure Storage
resource "azurerm_security_center_subscription_pricing" "defender_for_storage" {
  count = var.enable_defender_for_cloud ? 1 : 0

  depends_on = [azurerm_security_center_subscription_pricing.defender_for_ai]

  tier          = "Standard"
  resource_type = "StorageAccounts"
  subplan       = "DefenderForStorageV2"

  extension {
    name = "OnUploadMalwareScanning"
    additional_extension_properties = {
      CapGBPerMonthPerStorageAccount = "5000"
    }
  }

  extension {
    name = "SensitiveDataDiscovery"
  }
}

# Microsoft Defender for Key Vault
# Provides threat detection for Key Vault access patterns and anomalies
resource "azurerm_security_center_subscription_pricing" "defender_for_key_vault" {
  count = var.enable_defender_for_cloud && var.enable_defender_for_key_vault ? 1 : 0

  depends_on = [azurerm_security_center_subscription_pricing.defender_for_storage]

  tier          = "Standard"
  resource_type = "KeyVaults"
}

# Microsoft Defender for Containers
# Provides image vulnerability scanning + registry-level security for Azure Container Registry (ACR)
# Enables CVE detection, security findings artifacts, Qualys scanning, and registry-level protections
# NOTE: The deprecated 'ContainerRegistry' plan has been removed - 'Containers' supersedes it entirely
resource "azurerm_security_center_subscription_pricing" "defender_for_containers" {
  count = var.enable_defender_for_cloud && var.enable_defender_for_containers ? 1 : 0

  depends_on = [azurerm_security_center_subscription_pricing.defender_for_key_vault]

  tier          = "Standard"
  resource_type = "Containers"
}
