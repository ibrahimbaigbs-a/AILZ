# =====================================================================================================================
# Microsoft Defender for Cloud - Outputs
# =====================================================================================================================

output "defender_for_ai_enabled" {
  description = "Whether Microsoft Defender for AI is enabled for threat detection on Azure OpenAI and AI Foundry services"
  value       = var.enable_defender_for_cloud
}

output "defender_for_storage_enabled" {
  description = "Whether Microsoft Defender for Storage is enabled with malware scanning and sensitive data discovery"
  value       = var.enable_defender_for_cloud
}

output "defender_for_containers_enabled" {
  description = "Whether Microsoft Defender for Containers is enabled for ACR image vulnerability scanning + registry-level security (supersedes deprecated ContainerRegistry plan)"
  value       = var.enable_defender_for_cloud && var.enable_defender_for_containers
}

output "defender_for_key_vault_enabled" {
  description = "Whether Microsoft Defender for Key Vault is enabled for threat detection on Key Vault operations"
  value       = var.enable_defender_for_cloud && var.enable_defender_for_key_vault
}
