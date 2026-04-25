# AI Search -> Storage Account: Storage Blob Data Reader
resource "azurerm_role_assignment" "ai_search_to_storage_reader" {
  count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled && local.ai_foundry_has_storage_accounts ? 1 : 0

  scope                = local.ai_foundry_primary_storage_id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = local.ks_ai_search_principal_id
  principal_type       = "ServicePrincipal"

  depends_on = [
    module.search_service,
    module.foundry_ptn,
    time_sleep.ai_search_provisioning,
    time_sleep.ai_search_deployment_complete,
    time_sleep.ai_foundry_deployment_complete
  ]

  lifecycle {
    precondition {
      condition     = local.ai_foundry_primary_storage_id != null
      error_message = "AI Foundry storage scope is unavailable. Verify storage configuration before re-running apply."
    }

    precondition {
      condition     = local.ks_ai_search_principal_id != null
      error_message = "AI Search managed identity is not ready. Re-run apply after identity propagation completes."
    }
  }
}

# AI Search -> AI Foundry: Cognitive Services OpenAI Contributor
resource "azurerm_role_assignment" "ai_search_to_foundry_openai" {
  count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled ? 1 : 0

  scope                = module.foundry_ptn.resource_id
  role_definition_name = "Cognitive Services OpenAI Contributor"
  principal_id         = local.ks_ai_search_principal_id
  principal_type       = "ServicePrincipal"

  depends_on = [
    module.search_service,
    module.foundry_ptn,
    data.external.ai_foundry_identity,
    time_sleep.ai_search_deployment_complete,
    time_sleep.ai_foundry_deployment_complete
  ]

  lifecycle {
    precondition {
      condition     = try(local.ai_foundry_identity_error, "") == ""
      error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
    }
    precondition {
      condition     = local.ks_ai_search_principal_id != null
      error_message = "AI Search managed identity is not ready. Re-run apply after identity propagation completes."
    }
  }
}

# AI Search -> AI Foundry: Cognitive Services Contributor
resource "azurerm_role_assignment" "ai_search_to_foundry_cognitive" {
  count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled ? 1 : 0

  scope                = module.foundry_ptn.resource_id
  role_definition_name = "Cognitive Services Contributor"
  principal_id         = local.ks_ai_search_principal_id
  principal_type       = "ServicePrincipal"

  depends_on = [
    module.search_service,
    module.foundry_ptn,
    data.external.ai_foundry_identity,
    time_sleep.ai_search_deployment_complete,
    time_sleep.ai_foundry_deployment_complete
  ]

  lifecycle {
    precondition {
      condition     = try(local.ai_foundry_identity_error, "") == ""
      error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
    }
    precondition {
      condition     = local.ks_ai_search_principal_id != null
      error_message = "AI Search managed identity is not ready. Re-run apply after identity propagation completes."
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# AI Foundry Role Assignments
# Assigns roles from AI Foundry's managed identity to other resources
# ---------------------------------------------------------------------------------------------------------------------

# AI Foundry -> AI Search: Search Index Contributor (DISABLED - Removed per security requirements)
# resource "azurerm_role_assignment" "ai_foundry_to_search_index" {
#   count = local.ai_foundry_rbac_enabled && local.ks_ai_search_enabled ? 1 : 0

#   scope                = local.ks_ai_search_resource_id
#   role_definition_name = "Search Index Data Contributor"
#   principal_id         = local.ai_foundry_principal_id
#   principal_type       = "ServicePrincipal"

#   depends_on = [
#     module.search_service,
#     module.foundry_ptn,
#     data.external.ai_foundry_identity,
#     time_sleep.ai_search_deployment_complete,
#     time_sleep.ai_foundry_deployment_complete
#   ]

#   lifecycle {
#     precondition {
#       condition     = try(local.ai_foundry_identity_error, "") == ""
#       error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
#     }
#     precondition {
#       condition     = local.ai_foundry_principal_id != null
#       error_message = "AI Foundry managed identity is not ready. Re-run apply after the identity is provisioned."
#     }
#   }
# }

# AI Foundry -> AI Search: Search Service Contributor (DISABLED - Removed per security requirements)
# resource "azurerm_role_assignment" "ai_foundry_to_search_service" {
#   count = local.ai_foundry_rbac_enabled && local.ks_ai_search_enabled ? 1 : 0

#   scope                = local.ks_ai_search_resource_id
#   role_definition_name = "Search Service Contributor"
#   principal_id         = local.ai_foundry_principal_id
#   principal_type       = "ServicePrincipal"

#   depends_on = [
#     module.search_service,
#     module.foundry_ptn,
#     data.external.ai_foundry_identity,
#     time_sleep.ai_search_deployment_complete,
#     time_sleep.ai_foundry_deployment_complete
#   ]

#   lifecycle {
#     precondition {
#       condition     = try(local.ai_foundry_identity_error, "") == ""
#       error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
#     }
#     precondition {
#       condition     = local.ai_foundry_principal_id != null
#       error_message = "AI Foundry managed identity is not ready. Re-run apply after the identity is provisioned."
#     }
#   }
# }

# AI Foundry -> Main Storage Account: Storage Blob Data Contributor (DISABLED - Removed per security requirements)
# resource "azurerm_role_assignment" "ai_foundry_to_main_storage_blob_contributor" {
#   count = local.ai_foundry_rbac_enabled && var.genai_storage_account_definition.deploy ? 1 : 0

#   scope                = module.storage_account[0].resource_id
#   role_definition_name = "Storage Blob Data Contributor"
#   principal_id         = local.ai_foundry_principal_id
#   principal_type       = "ServicePrincipal"

#   depends_on = [
#     module.foundry_ptn,
#     module.storage_account,
#     data.external.ai_foundry_identity,
#     time_sleep.ai_foundry_deployment_complete
#   ]

#   lifecycle {
#     precondition {
#       condition     = try(local.ai_foundry_identity_error, "") == ""
#       error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
#     }

#     precondition {
#       condition     = local.ai_foundry_principal_id != null
#       error_message = "AI Foundry managed identity is not ready. Re-run apply after the identity is provisioned."
#     }
#   }
# }

# AI Foundry -> Main Storage Account: Storage Table Data Contributor (DISABLED - Removed per security requirements)
# resource "azurerm_role_assignment" "ai_foundry_to_main_storage_table_contributor" {
#   count = local.ai_foundry_rbac_enabled && var.genai_storage_account_definition.deploy ? 1 : 0

#   scope                = module.storage_account[0].resource_id
#   role_definition_name = "Storage Table Data Contributor"
#   principal_id         = local.ai_foundry_principal_id
#   principal_type       = "ServicePrincipal"

#   depends_on = [
#     module.foundry_ptn,
#     module.storage_account,
#     data.external.ai_foundry_identity,
#     time_sleep.ai_foundry_deployment_complete
#   ]

#   lifecycle {
#     precondition {
#       condition     = try(local.ai_foundry_identity_error, "") == ""
#       error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
#     }

#     precondition {
#       condition     = local.ai_foundry_principal_id != null
#       error_message = "AI Foundry managed identity is not ready. Re-run apply after the identity is provisioned."
#     }
#   }
# }

# AI Foundry -> Main Storage Account: Storage Table Data Reader (DISABLED - Removed per security requirements)
# resource "azurerm_role_assignment" "ai_foundry_to_main_storage_table_reader" {
#   count = local.ai_foundry_rbac_enabled && var.genai_storage_account_definition.deploy ? 1 : 0

#   scope                = module.storage_account[0].resource_id
#   role_definition_name = "Storage Table Data Reader"
#   principal_id         = local.ai_foundry_principal_id
#   principal_type       = "ServicePrincipal"

#   depends_on = [
#     module.foundry_ptn,
#     module.storage_account,
#     data.external.ai_foundry_identity,
#     time_sleep.ai_foundry_deployment_complete
#   ]

#   lifecycle {
#     precondition {
#       condition     = try(local.ai_foundry_identity_error, "") == ""
#       error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
#     }

#     precondition {
#       condition     = local.ai_foundry_principal_id != null
#       error_message = "AI Foundry managed identity is not ready. Re-run apply after the identity is provisioned."
#     }
#   }
# }

# AI Foundry -> Main Cosmos DB Account: Cosmos DB Built-in Data Contributor (Data Plane Role)
resource "azurerm_cosmosdb_sql_role_assignment" "ai_foundry_to_main_cosmosdb_data_contributor" {
  count = local.ai_foundry_rbac_enabled && var.genai_cosmosdb_definition.deploy ? 1 : 0

  account_name        = module.cosmosdb[0].resource.name
  resource_group_name = var.resource_group_name
  role_definition_id  = "${module.cosmosdb[0].resource_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002" # Cosmos DB Built-in Data Contributor
  principal_id        = local.ai_foundry_principal_id
  scope               = module.cosmosdb[0].resource_id

  depends_on = [
    module.foundry_ptn,
    module.cosmosdb,
    data.external.ai_foundry_identity,
    time_sleep.ai_foundry_deployment_complete
  ]

  lifecycle {
    precondition {
      condition     = try(local.ai_foundry_identity_error, "") == ""
      error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
    }

    precondition {
      condition     = local.ai_foundry_principal_id != null
      error_message = "AI Foundry managed identity is not ready. Re-run apply after the identity is provisioned."
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Application Insights Role Assignments
# Assigns Monitoring Metrics Publisher role to services for telemetry ingestion with RBAC authentication
# Required when local_authentication_disabled = true
# ---------------------------------------------------------------------------------------------------------------------

# Note: Bot Service RBAC role assignment removed - Azure Bot Service does not support managed identities
# Bot Service must use instrumentation key authentication for Application Insights telemetry
# See: https://learn.microsoft.com/en-us/azure/bot-service/bot-service-resources-identities-guide
# Error: "Resource type 'Microsoft.BotService/botServices' does not support creation of 'SystemAssigned' resource identity"
