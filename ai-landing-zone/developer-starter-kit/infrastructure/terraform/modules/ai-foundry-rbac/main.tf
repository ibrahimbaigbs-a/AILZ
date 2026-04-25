# AI Foundry RBAC Assignment Module
# Assigns Azure AI Search roles to AI Foundry managed identity

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85"
    }
  }
}

# Data source to reference existing Cognitive Services account (AI Foundry)
data "azurerm_cognitive_account" "ai_foundry" {
  name                = var.cognitive_services_account_name
  resource_group_name = var.cognitive_services_resource_group
}

# Data source to reference existing Azure AI Search service
data "azurerm_search_service" "ai_search" {
  name                = var.ai_search_service_name
  resource_group_name = var.ai_search_resource_group
}

# Assign "Search Index Data Contributor" role to AI Foundry managed identity
resource "azurerm_role_assignment" "search_index_contributor" {
  count = var.deploy_rbac ? 1 : 0

  scope                = data.azurerm_search_service.ai_search.id
  role_definition_name = "Search Index Data Contributor"
  principal_id         = data.azurerm_cognitive_account.ai_foundry.identity[0].principal_id
  principal_type       = "ServicePrincipal"

  skip_service_principal_aad_check = true
}

# Assign "Search Service Contributor" role to AI Foundry managed identity
resource "azurerm_role_assignment" "search_service_contributor" {
  count = var.deploy_rbac ? 1 : 0

  scope                = data.azurerm_search_service.ai_search.id
  role_definition_name = "Search Service Contributor"
  principal_id         = data.azurerm_cognitive_account.ai_foundry.identity[0].principal_id
  principal_type       = "ServicePrincipal"

  skip_service_principal_aad_check = true
}
