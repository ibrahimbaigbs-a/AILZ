locals {
  fabric_capacity_existing_name = try(regex("[^/]+$", var.fabric_capacity_definition.existing_resource_id), null)
}

output "fabric_capacity_resource_id" {
  description = "Microsoft Fabric capacity resource ID (newly created or existing)."
  value = try(
    module.fabric_capacity[0].resource_id,
    try(var.fabric_capacity_definition.existing_resource_id, "")
  )
}

output "fabric_capacity_name" {
  description = "Microsoft Fabric capacity name (newly created or existing)."
  value = try(
    module.fabric_capacity[0].name,
    try(var.fabric_capacity_definition.name, try(local.fabric_capacity_existing_name, "")),
    try(local.fabric_capacity_existing_name, "")
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# AI Foundry Outputs
# ---------------------------------------------------------------------------------------------------------------------

output "ai_foundry_id" {
  description = "The resource ID of the AI Foundry hub."
  value       = try(module.foundry_ptn.resource_id, null)
}

output "ai_foundry_name" {
  description = "The name of the AI Foundry hub."
  value       = try(module.foundry_ptn.ai_foundry_name, null)
}

output "ai_foundry_principal_id" {
  description = "The principal ID of the AI Foundry hub's system-assigned managed identity."
  value       = local.ai_foundry_principal_id
}

output "ai_foundry_embedding_model_status" {
  description = "Status of the text-embedding-3-large model deployment. Indicates if the model was deployed or skipped due to region incompatibility."
  value = local.embedding_model_enabled ? (
    local.embedding_model_region_supported ?
    "Deployed: text-embedding-3-large is deployed in ${local.primary_vnet_location}" :
    "Skipped: Region ${local.primary_vnet_location} does not support text-embedding-3-large. Model deployment was automatically skipped. Supported regions: ${join(", ", local.embedding_model_supported_regions)}"
  ) : "Not Configured: No embedding model deployment found in ai_model_deployments"
}

output "ai_foundry_gpt52_model_status" {
  description = "Status of the gpt-5.2 model deployment. Indicates if the model was deployed or skipped due to region incompatibility."
  value = local.gpt52_model_enabled ? (
    local.gpt52_model_region_supported ?
    "Deployed: gpt-5.2 is deployed in ${local.primary_vnet_location}" :
    "Skipped: Region ${local.primary_vnet_location} does not support gpt-5.2. Model deployment was automatically skipped. Supported regions: ${join(", ", local.gpt52_model_supported_regions)}"
  ) : "Not Configured: No gpt-5.2 model deployment found in ai_model_deployments"
}

output "ai_foundry_deployed_models" {
  description = "List of AI models deployed to the AI Foundry hub after region filtering."
  value       = keys(local.ai_model_deployments_filtered)
}

