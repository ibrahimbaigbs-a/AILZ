output "bot_service_resource_id" {
  description = "Azure Bot Service resource ID (newly created or existing)."
  value       = local.bot_service_existing_resource_id != null ? local.bot_service_existing_resource_id : (local.bot_service_should_deploy ? azapi_resource.bot_service[0].id : "")
}

output "bot_service_name" {
  description = "Azure Bot Service resource name (newly created or existing)."
  value       = local.bot_service_existing_resource_id != null ? element(split(local.bot_service_existing_resource_id, "/"), length(split(local.bot_service_existing_resource_id, "/")) - 1) : (local.bot_service_should_deploy ? azapi_resource.bot_service[0].name : "")
}

output "bot_service_endpoint" {
  description = "Bot messaging endpoint configured for the registration."
  value       = try(var.bot_service_definition.endpoint, "")
}

output "bot_service_msa_app_id" {
  description = "Microsoft Entra application (client) ID linked to the bot."
  value       = try(var.bot_service_definition.msa_app_id, "")
}
