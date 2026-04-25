resource "azapi_resource" "ai_foundry_project" {
  location  = var.location
  name      = var.name
  parent_id = var.ai_foundry_id
  type      = "Microsoft.CognitiveServices/accounts/projects@2025-04-01-preview"
  body = {
    sku = {
      name = var.sku
    }
    identity = {
      type = "SystemAssigned"
    }
    properties = {
      displayName = var.display_name
      description = var.description
    }
  }
  response_export_values = [
    "identity.principalId",
    "properties.internalId"
  ]
  schema_validation_enabled = false
  tags                      = var.tags
}

locals {
  # Extract project internal ID and format as GUID for container naming
  project_id_guid = var.create_ai_agent_service ? "${substr(azapi_resource.ai_foundry_project.output.properties.internalId, 0, 8)}-${substr(azapi_resource.ai_foundry_project.output.properties.internalId, 8, 4)}-${substr(azapi_resource.ai_foundry_project.output.properties.internalId, 12, 4)}-${substr(azapi_resource.ai_foundry_project.output.properties.internalId, 16, 4)}-${substr(azapi_resource.ai_foundry_project.output.properties.internalId, 20, 12)}" : ""

  has_storage_connection = var.create_project_connections && var.storage_account_id != null
  has_cosmos_connection  = var.create_project_connections && var.cosmos_db_id != null
  has_search_connection  = var.create_project_connections && var.ai_search_id != null

  standard_agent_setup_enabled = var.create_ai_agent_service && local.has_storage_connection && local.has_cosmos_connection && local.has_search_connection
}

resource "time_sleep" "wait_project_identities" {
  create_duration = "10s"

  depends_on = [azapi_resource.ai_foundry_project]
}

resource "azapi_resource" "connection_storage" {
  count = local.has_storage_connection ? 1 : 0

  name      = basename(var.storage_account_id)
  parent_id = azapi_resource.ai_foundry_project.id
  type      = "Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview"
  body = {
    properties = {
      category = "AzureStorageAccount"
      target   = "https://${basename(var.storage_account_id)}.blob.core.windows.net/"
      authType = "AAD"
      metadata = {
        ApiType    = "Azure"
        ResourceId = var.storage_account_id
        location   = var.location
      }
    }
  }
  response_export_values = [
    "identity.principalId"
  ]
  schema_validation_enabled = false

  depends_on = [azapi_resource.connection_cosmos, azurerm_role_assignment.storage_role_assignments]
}

resource "azapi_resource" "connection_cosmos" {
  count = local.has_cosmos_connection ? 1 : 0

  name      = basename(var.cosmos_db_id)
  parent_id = azapi_resource.ai_foundry_project.id
  type      = "Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview"
  body = {
    properties = {
      category = "CosmosDb"
      target   = "https://${basename(var.cosmos_db_id)}.documents.azure.com:443/"
      authType = "AAD"
      metadata = {
        ApiType    = "Azure"
        ResourceId = var.cosmos_db_id
        location   = var.location
      }
    }
  }
  response_export_values = [
    "identity.principalId"
  ]
  schema_validation_enabled = false

  depends_on = [azurerm_role_assignment.cosmosdb_role_assignments]
}

resource "azapi_resource" "connection_search" {
  count = local.has_search_connection ? 1 : 0

  name      = basename(var.ai_search_id)
  parent_id = azapi_resource.ai_foundry_project.id
  type      = "Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview"
  body = {
    properties = {
      category = "CognitiveSearch"
      target   = "https://${basename(var.ai_search_id)}.search.windows.net"
      authType = "AAD"
      metadata = {
        ApiType    = "Azure"
        ApiVersion = "2024-05-01-preview"
        ResourceId = var.ai_search_id
        location   = var.location
      }
    }
  }
  schema_validation_enabled = false

  depends_on = [
    azurerm_role_assignment.ai_search_role_assignments,
    azapi_resource.connection_cosmos,
    azapi_resource.connection_storage
  ]

  lifecycle {
    ignore_changes = [name]
  }
}

resource "azapi_resource" "connection_app_insights" {
  count = var.create_project_connections && var.app_insights_id != null ? 1 : 0

  name      = basename(var.app_insights_id)
  parent_id = azapi_resource.ai_foundry_project.id
  type      = "Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview"
  body = {
    properties = {
      category = "ApplicationInsights"
      target   = "https://api.applicationinsights.io"
      authType = "AAD"
      metadata = {
        ApiType    = "Azure"
        ResourceId = var.app_insights_id
        location   = var.location
      }
    }
  }
  schema_validation_enabled = false

  depends_on = [azapi_resource.ai_foundry_project]
}

resource "azapi_resource" "connection_key_vault" {
  count = var.create_project_connections && var.key_vault_id != null ? 1 : 0

  name      = basename(var.key_vault_id)
  parent_id = azapi_resource.ai_foundry_project.id
  type      = "Microsoft.CognitiveServices/accounts/projects/connections@2025-04-01-preview"
  body = {
    properties = {
      category = "AzureKeyVault"
      target   = "https://${basename(var.key_vault_id)}.vault.azure.net"
      authType = "AAD"
      metadata = {
        ApiType    = "Azure"
        ResourceId = var.key_vault_id
        location   = var.location
      }
    }
  }
  schema_validation_enabled = false

  depends_on = [azapi_resource.ai_foundry_project]
}

# Capability hosts
#
# Official guidance: if you want Foundry Agent Service to use BYO resources, create a capability host at
# BOTH account and project scope. The project capability host then references project connections.
resource "azapi_resource" "ai_agent_account_capability_host" {
  count = local.standard_agent_setup_enabled ? 1 : 0

  name      = var.ai_agent_host_name
  parent_id = var.ai_foundry_id
  type      = "Microsoft.CognitiveServices/accounts/capabilityHosts@2025-06-01"
  body = {
    properties = {
      capabilityHostKind = "Agents"
    }
  }
  schema_validation_enabled = false

  depends_on = [azapi_resource.ai_foundry_project]
}

resource "azapi_resource" "ai_agent_capability_host" {
  count = local.standard_agent_setup_enabled ? 1 : 0

  name      = var.ai_agent_host_name
  parent_id = azapi_resource.ai_foundry_project.id
  type      = "Microsoft.CognitiveServices/accounts/projects/capabilityHosts@2025-06-01"
  body = {
    properties = {
      capabilityHostKind = "Agents"
      vectorStoreConnections = local.has_search_connection ? [
        azapi_resource.connection_search[0].name
      ] : []
      storageConnections = local.has_storage_connection ? [
        azapi_resource.connection_storage[0].name
      ] : []
      threadStorageConnections = local.has_cosmos_connection ? [
        azapi_resource.connection_cosmos[0].name
      ] : []
    }
  }
  schema_validation_enabled = false

  depends_on = [
    azapi_resource.connection_storage,
    azapi_resource.connection_cosmos,
    azapi_resource.connection_search,
    azapi_resource.ai_agent_account_capability_host,
    time_sleep.wait_rbac_before_capability_host
  ]
}

resource "time_sleep" "wait_rbac_before_capability_host" {
  count = local.standard_agent_setup_enabled ? 1 : 0

  create_duration = "60s"

  depends_on = [
    azapi_resource.ai_foundry_project,
    azapi_resource.connection_storage,
    azapi_resource.connection_cosmos,
    azapi_resource.connection_search,
    azurerm_role_assignment.ai_search_role_assignments,
    azurerm_role_assignment.cosmosdb_role_assignments,
    azurerm_role_assignment.storage_role_assignments,
    time_sleep.wait_project_identities
  ]
}

