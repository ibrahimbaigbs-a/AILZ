# =====================================================================================================================
# Monitoring Outputs
# =====================================================================================================================

output "log_analytics_workspace_id" {
  description = "The resource ID of the Log Analytics Workspace."
  value       = var.law_definition.resource_id == null ? try(module.log_analytics_workspace[0].resource_id, null) : var.law_definition.resource_id
}

output "log_analytics_workspace_name" {
  description = "The name of the Log Analytics Workspace."
  value       = var.law_definition.resource_id == null ? try(module.log_analytics_workspace[0].name, null) : null
}

output "log_analytics_workspace_workspace_id" {
  description = "The workspace ID (customer ID) of the Log Analytics Workspace for agent configuration."
  value       = var.law_definition.resource_id == null ? try(module.log_analytics_workspace[0].workspace_id, null) : null
  sensitive   = true
}

output "application_insights_ids" {
  description = "Map of Application Insights resource IDs by instance type (frontend, backend)."
  value = {
    for k, v in module.application_insights : k => v.resource_id
  }
}

output "application_insights_names" {
  description = "Map of Application Insights names by instance type (frontend, backend)."
  value = {
    for k, v in module.application_insights : k => v.name
  }
}

output "application_insights_instrumentation_keys" {
  description = "Map of Application Insights instrumentation keys by instance type for SDK configuration."
  value = {
    for k, v in module.application_insights : k => v.instrumentation_key
  }
  sensitive = true
}

output "application_insights_connection_strings" {
  description = "Map of Application Insights connection strings by instance type for SDK configuration."
  value = {
    for k, v in module.application_insights : k => v.connection_string
  }
  sensitive = true
}

output "application_insights_app_ids" {
  description = "Map of Application Insights application IDs by instance type for API access."
  value = {
    for k, v in module.application_insights : k => v.app_id
  }
  sensitive = true
}
