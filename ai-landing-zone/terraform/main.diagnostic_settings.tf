locals {
  diagnostic_settings_retention_policy = {
    enabled = false
    days    = 0
  }

  diagnostic_settings_targets = {
    primary_vnet = {
      enabled                        = true
      resource_id                    = try(module.ai_lz_vnet.resource_id, null)
      name                           = "sendToLogAnalytics-${local.vnet_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = "Dedicated"
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    secondary_vnet = {
      enabled                        = var.deploy_secondary_virtual_network
      resource_id                    = try(module.ai_lz_secondary_vnet[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.secondary_vnet_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = "Dedicated"
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    firewall = {
      enabled                        = var.flag_platform_landing_zone && var.firewall_definition.deploy
      resource_id                    = try(module.firewall[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.firewall_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = "Dedicated"
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    application_gateway = {
      enabled                        = local.app_gateway_definition.deploy
      resource_id                    = try(module.application_gateway[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.application_gateway_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = "Dedicated"
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    container_apps_environment = {
      enabled                        = var.container_app_environment_definition.deploy && var.container_app_environment_definition.enable_diagnostic_settings
      resource_id                    = try(module.container_apps_managed_environment[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.container_app_environment_name}"
      log_analytics_destination_type = "AzureDiagnostics"
      workspace_resource_id          = local.cae_log_analytics_workspace_resource_id
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    key_vault = {
      enabled                        = true
      resource_id                    = try(module.avm_res_keyvault_vault.resource_id, null)
      name                           = "sendToLogAnalytics-${local.genai_key_vault_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    cosmosdb = {
      enabled                        = var.genai_cosmosdb_definition.deploy && var.genai_cosmosdb_definition.enable_diagnostic_settings
      resource_id                    = try(module.cosmosdb[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.genai_cosmosdb_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    storage_account = {
      enabled                        = var.genai_storage_account_definition.deploy && var.genai_storage_account_definition.enable_diagnostic_settings
      resource_id                    = try(module.storage_account[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.genai_storage_account_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs                           = null
      metrics = [{
        category        = "Transaction"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    container_registry = {
      enabled                        = var.genai_container_registry_definition.deploy && var.genai_container_registry_definition.enable_diagnostic_settings
      resource_id                    = try(module.containerregistry[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.genai_container_registry_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    search_service = {
      enabled                        = var.ks_ai_search_definition.deploy && var.ks_ai_search_definition.enable_diagnostic_settings
      resource_id                    = try(module.search_service[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.ks_ai_search_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    apim = {
      enabled                        = var.apim_definition.deploy
      resource_id                    = try(module.apim[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.apim_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }

    # Azure App Configuration (GenAI services)
    app_configuration = {
      enabled                        = try(var.genai_app_configuration_definition.deploy, true)
      resource_id                    = try(module.app_configuration[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.genai_app_configuration_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }

    # Azure Bastion Host
    azure_bastion = {
      enabled                        = var.flag_platform_landing_zone && try(var.bastion_definition.deploy, true)
      resource_id                    = try(module.azure_bastion[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.bastion_name}"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }

    # Networking NSGs
    bastion_nsg = {
      enabled                        = var.flag_platform_landing_zone && try(var.bastion_definition.deploy, true)
      resource_id                    = try(module.bastion_nsg[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.bastion_name}-nsg"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    jumpbox_nsg = {
      enabled                        = var.flag_platform_landing_zone && try(var.jumpvm_definition.deploy, true)
      resource_id                    = try(module.jumpbox_nsg[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.jumpbox_subnet_name}-nsg"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
    pentest_nsg = {
      enabled                        = try(var.vnet_definition.subnets["PenTestSubnet"].enabled, false) && length(module.pentest_nsg) > 0
      resource_id                    = try(module.pentest_nsg[0].resource_id, null)
      name                           = "sendToLogAnalytics-${local.pentest_subnet_name}-nsg"
      workspace_resource_id          = local.effective_log_analytics_workspace_resource_id
      log_analytics_destination_type = null
      logs = [{
        categoryGroup   = "allLogs"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
      metrics = [{
        category        = "AllMetrics"
        enabled         = true
        retentionPolicy = local.diagnostic_settings_retention_policy
      }]
    }
  }

  # Filter to only enabled targets, respecting the global diagnostic settings toggle
  # When var.enable_diagnostic_settings is false, no diagnostic settings will be created
  # (useful when Azure Policy auto-enables diagnostic settings)
  enabled_diagnostic_settings_targets = var.enable_diagnostic_settings ? {
    for key, target in local.diagnostic_settings_targets :
    key => target
    if target.enabled
  } : {}
}

resource "azapi_resource" "diagnostic_settings" {
  for_each = local.enabled_diagnostic_settings_targets

  name      = each.value.name
  parent_id = each.value.resource_id
  type      = "Microsoft.Insights/diagnosticSettings@2021-05-01-preview"

  body = {
    properties = {
      workspaceId = each.value.workspace_resource_id

      logAnalyticsDestinationType = each.value.log_analytics_destination_type

      logs = each.value.logs

      metrics = each.value.metrics
    }
  }

  response_export_values = ["properties"]
}
