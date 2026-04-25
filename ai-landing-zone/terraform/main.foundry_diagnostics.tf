# ---------------------------------------------------------------------------------------------------------------------
# AI Foundry Diagnostic Settings
# Configure AI Foundry to send telemetry to Application Insights via Log Analytics Workspace
# ---------------------------------------------------------------------------------------------------------------------

resource "azapi_resource" "ai_foundry_diagnostic" {
  count = (
    try(var.ai_foundry_definition.deploy, true)
    && anytrue([for k, v in var.app_insights_definitions : try(v.deploy, true)])
  ) ? 1 : 0

  name      = "sendToAppInsights-${local.ai_foundry_name}"
  parent_id = module.foundry_ptn.resource_id
  type      = "Microsoft.Insights/diagnosticSettings@2021-05-01-preview"

  body = {
    properties = {
      workspaceId = var.law_definition.resource_id != null ? var.law_definition.resource_id : module.log_analytics_workspace[0].resource_id
      logs = [
        for log_category in ["Audit", "RequestResponse", "Trace"] : {
          category = log_category
          enabled  = true
          retentionPolicy = {
            enabled = false
            days    = 0
          }
        }
      ]
      metrics = [{
        category = "AllMetrics"
        enabled  = true
        retentionPolicy = {
          enabled = false
          days    = 0
        }
      }]
    }
  }

  response_export_values = ["properties"]

  depends_on = [
    module.foundry_ptn,
    module.application_insights,
    module.log_analytics_workspace,
    time_sleep.ai_foundry_deployment_complete
  ]
}
