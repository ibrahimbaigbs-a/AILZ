# ---------------------------------------------------------------------------------------------------------------------
# AI Search Outputs
# ---------------------------------------------------------------------------------------------------------------------

output "ai_search_id" {
  description = "The resource ID of the AI Search service."
  value       = local.ks_ai_search_resource_id
}

output "ai_search_name" {
  description = "The name of the AI Search service."
  value       = try(module.search_service[0].name, null)
}

output "ai_search_endpoint" {
  description = "The endpoint URL of the AI Search service."
  value       = local.ks_ai_search_endpoint
}

output "ai_search_principal_id" {
  description = "The principal ID of the AI Search service's system-assigned managed identity."
  value       = local.ks_ai_search_principal_id
}

# ---------------------------------------------------------------------------------------------------------------------
# Bing Grounding Outputs
# ---------------------------------------------------------------------------------------------------------------------

output "bing_grounding_id" {
  description = "The resource ID of the Bing Grounding service."
  value       = try(azapi_resource.bing_grounding[0].id, null)
}

output "bing_grounding_name" {
  description = "The name of the Bing Grounding service."
  value       = try(azapi_resource.bing_grounding[0].name, null)
}
