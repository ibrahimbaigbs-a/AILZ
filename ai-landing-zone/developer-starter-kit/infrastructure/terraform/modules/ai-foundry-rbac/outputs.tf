# Output Values for AI Foundry RBAC Assignment Module

output "rbac_deployed" {
  description = "Indicates whether RBAC role assignments were deployed"
  value       = var.deploy_rbac
}

output "principal_id" {
  description = "Principal ID of the AI Foundry managed identity"
  value       = data.azurerm_cognitive_account.ai_foundry.identity[0].principal_id
}

output "ai_foundry_account_id" {
  description = "AI Foundry Cognitive Services account ID"
  value       = data.azurerm_cognitive_account.ai_foundry.id
}

output "ai_search_service_id" {
  description = "Azure AI Search service ID"
  value       = data.azurerm_search_service.ai_search.id
}

output "search_index_contributor_role_id" {
  description = "Role assignment ID for Search Index Data Contributor (empty if not deployed)"
  value       = var.deploy_rbac && length(azurerm_role_assignment.search_index_contributor) > 0 ? azurerm_role_assignment.search_index_contributor[0].id : ""
}

output "search_service_contributor_role_id" {
  description = "Role assignment ID for Search Service Contributor (empty if not deployed)"
  value       = var.deploy_rbac && length(azurerm_role_assignment.search_service_contributor) > 0 ? azurerm_role_assignment.search_service_contributor[0].id : ""
}

output "deployment_status" {
  description = "Deployment status message"
  value       = var.deploy_rbac ? "RBAC role assignments deployed successfully" : "RBAC deployment skipped (deploy_rbac=false)"
}
