# ---------------------------------------------------------------------------------------------------------------------
# Resource Propagation Delays
# These time_sleep resources ensure Azure backend has sufficient time to complete asynchronous operations
# before dependent resources attempt to read or reference them
# ---------------------------------------------------------------------------------------------------------------------

# AI Foundry deployment delay
# AI Foundry is a complex multi-service deployment that requires additional propagation time
resource "time_sleep" "ai_foundry_deployment_complete" {
  count = try(var.ai_foundry_definition.deploy, true) ? 1 : 0

  depends_on = [
    module.foundry_ptn,
    data.external.ai_foundry_identity
  ]

  # Allow extra time for:
  # - AI Foundry hub final provisioning
  # - All dependent resources (storage, keyvault, etc.)
  # - RBAC propagation across all services
  # - Azure AD global replication for identity
  create_duration = "180s"
}

# AI Search deployment delay
# Ensures AI Search service is fully ready before role assignments
resource "time_sleep" "ai_search_deployment_complete" {
  count = try(var.ks_ai_search_definition.deploy, true) ? 1 : 0

  depends_on = [
    module.search_service,
    time_sleep.ai_search_provisioning
  ]

  # Allow time for:
  # - Search service final provisioning
  # - Index structures to stabilize
  # - Backend consistency
  # - Azure AD global replication for identity
  create_duration = "120s"
}

# Application Insights deployment delay
# Ensures telemetry services are ready before RBAC assignments
resource "time_sleep" "app_insights_deployment_complete" {
  count = anytrue([for k, v in var.app_insights_definitions : try(v.deploy, true)]) ? 1 : 0

  depends_on = [module.application_insights]

  # Allow time for:
  # - App Insights workspace setup
  # - Telemetry backend initialization
  create_duration = "15s"
}
