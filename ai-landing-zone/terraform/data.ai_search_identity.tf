# Wait for AI Search identity propagation
resource "time_sleep" "ai_search_provisioning" {
  count = local.ks_ai_search_system_identity_enabled ? 1 : 0

  depends_on = [module.search_service]

  # AI Search system-assigned identity needs time for:
  # 1. Identity creation
  # 2. Azure AD replication (120-300s in high-load scenarios)
  # 3. RBAC backend consistency
  # Extended duration is configurable to handle Azure AD replication delays during high-load periods
  create_duration = format("%ds", var.ai_search_identity_wait_seconds)
}
