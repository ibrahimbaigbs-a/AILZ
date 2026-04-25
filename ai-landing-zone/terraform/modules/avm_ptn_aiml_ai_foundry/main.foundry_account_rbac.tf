# AI Foundry Account-Level RBAC Assignments
# This file manages role assignments for the AI Foundry account (hub) system-assigned managed identity
#
# ROLE DISTRIBUTION (per Phase 2 requirements):
# Account Level (AI Foundry account/hub identity):
#   - Key Vault Contributor (ONLY) - manages Key Vault resources and configurations
#
# Project Level roles are managed in modules/ai-foundry-project/dependent-resource-rbac.tf

# Key Vault Contributor role assignment for AI Foundry account identity
resource "azurerm_role_assignment" "ai_foundry_account_key_vault_contributor" {
  count = var.key_vault_id != null ? 1 : 0

  principal_id         = azapi_resource.ai_foundry.output.identity.principalId
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Contributor"

  depends_on = [
    azapi_resource.ai_foundry,
    azurerm_private_endpoint.ai_foundry
  ]
}
