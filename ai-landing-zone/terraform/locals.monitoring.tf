locals {
  log_analytics_workspace_name = coalesce(
    try(var.law_definition.name, null),
    lookup(local.caf_resource_names, "logAnalyticsWorkspace", format("law-%s", local.caf_unique_seed))
  )

  # Base name for Application Insights instances (will be suffixed with -frontend, -backend, etc.)
  application_insights_name_base = lookup(local.caf_resource_names, "applicationInsights", format("appi-%s", local.caf_unique_seed))

  effective_log_analytics_workspace_resource_id = coalesce(
    try(var.law_definition.resource_id, null),
    try(module.log_analytics_workspace[0].resource_id, null)
  )

  # Application Insights instance IDs for telemetry routing
  app_insights_frontend_id = try(module.application_insights["frontend"].resource_id, null)
  app_insights_backend_id  = try(module.application_insights["backend"].resource_id, null)

  # Application Insights frontend instance details for Bot Service integration
  app_insights_frontend_instrumentation_key = try(module.application_insights["frontend"].instrumentation_key, null)
  app_insights_frontend_app_id              = try(module.application_insights["frontend"].app_id, null)
  app_insights_frontend_connection_string   = try(module.application_insights["frontend"].connection_string, null)
}

