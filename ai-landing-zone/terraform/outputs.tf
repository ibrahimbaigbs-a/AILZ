locals {
  logic_app_standard_plan_output_resource_id = local.logic_app_standard_plan_should_deploy ? try(module.logic_app_standard_plan[0].resource_id, null) : local.logic_app_standard_plan_existing_resource_id
  logic_app_standard_plan_output_name        = local.logic_app_standard_plan_should_deploy ? try(module.logic_app_standard_plan[0].name, null) : local.logic_app_standard_plan_existing_name
  logic_app_standard_plan_output_location = local.logic_app_standard_plan_should_deploy ? try(module.logic_app_standard_plan[0].resource.location, null) : (
    local.logic_app_standard_plan_existing_resource_id != null ? try(values(data.azurerm_service_plan.logic_app_standard_plan_existing)[0].location, null) : null
  )
  logic_app_standard_plan_output_resource_group_name = local.logic_app_standard_plan_should_deploy ? try(module.logic_app_standard_plan[0].resource.resource_group_name, null) : local.logic_app_standard_plan_existing_resource_group

  power_platform_enterprise_policy_output_resource_id         = local.power_platform_enterprise_policy_should_deploy ? try(module.power_platform_enterprise_policy[0].resource_id, null) : local.power_platform_enterprise_policy_existing_resource_id
  power_platform_enterprise_policy_output_name                = local.power_platform_enterprise_policy_should_deploy ? try(module.power_platform_enterprise_policy[0].name, null) : local.power_platform_enterprise_policy_existing_name
  power_platform_enterprise_policy_output_location            = local.power_platform_enterprise_policy_should_deploy ? try(module.power_platform_enterprise_policy[0].location, null) : null
  power_platform_enterprise_policy_output_resource_group_name = local.power_platform_enterprise_policy_should_deploy ? azurerm_resource_group.this.name : local.power_platform_enterprise_policy_existing_resource_group
  power_platform_enterprise_policy_output_principal_id        = local.power_platform_enterprise_policy_should_deploy ? try(module.power_platform_enterprise_policy[0].principal_id, "") : ""
}

output "logic_app_standard_plan_resource_id" {
  description = "Resource ID for the Logic Apps Standard hosting plan, either newly created or supplied via existing_resource_id."
  value       = local.logic_app_standard_plan_output_resource_id
}

output "logic_app_standard_plan_name" {
  description = "Name of the Logic Apps Standard hosting plan."
  value       = local.logic_app_standard_plan_output_name
}

output "logic_app_standard_plan_location" {
  description = "Azure region for the Logic Apps Standard hosting plan."
  value       = local.logic_app_standard_plan_output_location
}

output "logic_app_standard_plan_resource_group_name" {
  description = "Resource group containing the Logic Apps Standard hosting plan."
  value       = local.logic_app_standard_plan_output_resource_group_name
}

output "power_platform_enterprise_policy_resource_id" {
  description = "Resource ID for the Power Platform enterprise policy, either newly created or supplied via existing_resource_id."
  value       = local.power_platform_enterprise_policy_output_resource_id
}

output "power_platform_enterprise_policy_name" {
  description = "Name of the Power Platform enterprise policy when deployed by this module."
  value       = local.power_platform_enterprise_policy_output_name
}

output "power_platform_enterprise_policy_location" {
  description = "Azure region for the Power Platform enterprise policy (null when referencing an existing resource)."
  value       = local.power_platform_enterprise_policy_output_location
}

output "power_platform_enterprise_policy_resource_group_name" {
  description = "Resource group containing the Power Platform enterprise policy."
  value       = local.power_platform_enterprise_policy_output_resource_group_name
}

output "power_platform_enterprise_policy_principal_id" {
  description = "System-assigned managed identity principal ID for the Power Platform enterprise policy when deployed by this module."
  value       = local.power_platform_enterprise_policy_output_principal_id
}

output "ai_foundry_rbac_status" {
  description = "Status of AI Foundry RBAC role assignments. When disabled, AI Search integration requires manual role configuration."
  value       = var.enable_ai_foundry_rbac_assignments ? "✅ ENABLED - Role assignments applied automatically" : "⚠️  DISABLED - Manual RBAC configuration required for AI Search integration"
}

# Container Apps Environment Outputs
output "container_apps_environment_resource_id" {
  description = "The resource ID of the Container Apps managed environment"
  value       = var.container_app_environment_definition.deploy ? try(module.container_apps_managed_environment[0].resource_id, null) : null
}

output "container_apps_environment_name" {
  description = "The name of the Container Apps managed environment"
  value       = var.container_app_environment_definition.deploy ? try(module.container_apps_managed_environment[0].name, null) : null
}

output "container_apps_private_endpoint_id" {
  description = "The resource ID of the Container Apps Environment private endpoint (only when flag_platform_landing_zone is enabled)"
  value       = var.flag_platform_landing_zone && var.container_app_environment_definition.deploy ? try(azurerm_private_endpoint.container_apps_environment[0].id, null) : null
}

output "container_apps_private_dns_zone_id" {
  description = "The resource ID of the Container Apps private DNS zone (privatelink.<region>.azurecontainerapps.io)"
  value       = var.flag_platform_landing_zone ? try(module.private_dns_zones["container_apps_zone"].resource_id, null) : null
}
