locals {
  ks_ai_search_name = coalesce(
    try(var.ks_ai_search_definition.name, null),
    lookup(local.caf_resource_names, "aiSearch", format("ks-ai-search-%s", local.caf_unique_seed))
  )
  ks_bing_grounding_name = coalesce(
    try(var.ks_bing_grounding_definition.name, null),
    lookup(local.caf_resource_names, "bingGrounding", format("ks-bing-grounding-%s", local.caf_unique_seed))
  )
  ks_ai_search_enabled = try(var.ks_ai_search_definition.deploy, true)
  ks_ai_search_managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = toset(try(var.ks_ai_search_definition.managed_identities.user_assigned_resource_ids, []))
  }
  ks_ai_search_system_identity_enabled = local.ks_ai_search_enabled
  ks_ai_search_resource_id             = local.ks_ai_search_enabled ? try(module.search_service[0].resource_id, null) : null
  ks_ai_search_endpoint                = local.ks_ai_search_enabled ? try(module.search_service[0].resource.properties.searchServiceUri, null) : null
  ks_ai_search_principal_id            = local.ks_ai_search_system_identity_enabled ? try(module.search_service[0].resource.identity[0].principal_id, null) : null
}
