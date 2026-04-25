module "avm_res_keyvault_vault" {
  source = "./modules/avm_res_keyvault_vault"

  location                        = local.primary_vnet_location
  name                            = local.genai_key_vault_name
  resource_group_name             = azurerm_resource_group.this.name
  tenant_id                       = var.genai_key_vault_definition.tenant_id != null ? var.genai_key_vault_definition.tenant_id : data.azurerm_client_config.current.tenant_id
  diagnostic_settings             = {}
  legacy_access_policies_enabled  = false # Disable legacy access policies to enable RBAC for Entra ID authentication (Azure AD)
  enabled_for_deployment          = true
  enabled_for_disk_encryption     = true
  enabled_for_template_deployment = true
  network_acls                    = var.genai_key_vault_definition.network_acls
  private_endpoints = {
    primary = {
      private_dns_zone_resource_ids = var.flag_platform_landing_zone ? [module.private_dns_zones.key_vault_zone.resource_id] : [local.private_dns_zones_existing.key_vault_zone.resource_id]
      subnet_resource_id            = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id
    }
  }
  public_network_access_enabled = var.genai_key_vault_definition.public_network_access_enabled
  role_assignments              = local.genai_key_vault_role_assignments
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.keyVault, {}),
    coalesce(var.genai_key_vault_definition.tags, {})
  )
  wait_for_rbac_before_key_operations = {
    create = "60s"
  }
  wait_for_rbac_before_secret_operations = {
    create = "60s"
  }

  depends_on = [module.private_dns_zones, module.hub_vnet_peering]
}

#moving this outside of the KV AVM module so I can set an implicit dependency from the jump vm module to order deletion properly.
#TODO: Review if this permission is too permissive.  Can this be Secrets User instead?
resource "azurerm_role_assignment" "deployment_user_kv_admin" {
  principal_id         = data.azurerm_client_config.current.object_id
  scope                = module.avm_res_keyvault_vault.resource_id
  role_definition_name = "Key Vault Administrator"
}

#TODO:
# validate the defaults for the cosmosdb module
# create private endpoint config
module "cosmosdb" {
  source  = "Azure/avm-res-documentdb-databaseaccount/azurerm"
  version = "~> 0.10"
  count   = var.genai_cosmosdb_definition.deploy ? 1 : 0

  location                   = local.primary_vnet_location
  name                       = local.genai_cosmosdb_name
  resource_group_name        = azurerm_resource_group.this.name
  analytical_storage_config  = var.genai_cosmosdb_definition.analytical_storage_config
  analytical_storage_enabled = var.genai_cosmosdb_definition.analytical_storage_enabled
  automatic_failover_enabled = var.genai_cosmosdb_definition.automatic_failover_enabled
  capacity = {
    total_throughput_limit = var.genai_cosmosdb_definition.capacity.total_throughput_limit
  }
  consistency_policy = {
    consistency_level       = var.genai_cosmosdb_definition.consistency_policy.consistency_level
    max_interval_in_seconds = var.genai_cosmosdb_definition.consistency_policy.max_interval_in_seconds
    max_staleness_prefix    = var.genai_cosmosdb_definition.consistency_policy.max_staleness_prefix
  }
  cors_rule           = var.genai_cosmosdb_definition.cors_rule
  diagnostic_settings = {}
  enable_telemetry    = var.enable_telemetry
  geo_locations       = local.genai_cosmosdb_secondary_regions
  ip_range_filter = [
    "168.125.123.255",
    "170.0.0.0/24",                                                                 #TODO: check 0.0.0.0 for validity
    "0.0.0.0",                                                                      #Accept connections from within public Azure datacenters. https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-configure-firewall#allow-requests-from-the-azure-portal
    "104.42.195.92", "40.76.54.131", "52.176.6.30", "52.169.50.45", "52.187.184.26" #Allow access from the Azure portal. https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-configure-firewall#allow-requests-from-global-azure-datacenters-or-other-sources-within-azure
  ]
  local_authentication_disabled         = var.genai_cosmosdb_definition.local_authentication_disabled
  multiple_write_locations_enabled      = var.genai_cosmosdb_definition.multiple_write_locations_enabled
  network_acl_bypass_for_azure_services = false # SECURITY: Disable trusted services bypass - enforce private endpoint-only access
  partition_merge_enabled               = var.genai_cosmosdb_definition.partition_merge_enabled
  private_endpoints = {
    "sql" = {
      subnet_resource_id            = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id
      subresource_name              = "sql"
      private_dns_zone_resource_ids = var.flag_platform_landing_zone ? [module.private_dns_zones.cosmos_sql_zone.resource_id] : [local.private_dns_zones_existing.cosmos_sql_zone.resource_id]
    }
  }
  public_network_access_enabled = var.genai_cosmosdb_definition.public_network_access_enabled

  depends_on = [module.private_dns_zones, module.hub_vnet_peering]
}


#TODO:
# Implement subservice passthrough in variables and here
# removing for testing PE DNS zone strategy when platform flag is false

module "storage_account" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "~> 0.6"
  count   = var.genai_storage_account_definition.deploy ? 1 : 0

  location                            = local.primary_vnet_location
  name                                = local.genai_storage_account_name
  resource_group_name                 = azurerm_resource_group.this.name
  access_tier                         = var.genai_storage_account_definition.access_tier
  account_kind                        = var.genai_storage_account_definition.account_kind
  account_replication_type            = var.genai_storage_account_definition.account_replication_type
  account_tier                        = var.genai_storage_account_definition.account_tier
  diagnostic_settings_storage_account = {}
  enable_telemetry                    = var.enable_telemetry
  private_endpoints = {
    for endpoint in var.genai_storage_account_definition.endpoint_types :
    endpoint => {
      name                          = "${local.genai_storage_account_name}-${endpoint}-pe"
      private_dns_zone_resource_ids = var.flag_platform_landing_zone ? [module.private_dns_zones["storage_${lower(endpoint)}_zone"].resource_id] : [local.private_dns_zones_existing["storage_${lower(endpoint)}_zone"].resource_id]
      subnet_resource_id            = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id
      subresource_name              = endpoint
    }
  }
  public_network_access_enabled = var.genai_storage_account_definition.public_network_access_enabled
  role_assignments              = local.genai_storage_account_role_assignments
  shared_access_key_enabled     = var.genai_storage_account_definition.shared_access_key_enabled
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.storageAccount, {}),
    coalesce(var.genai_storage_account_definition.tags, {})
  )

  depends_on = [module.private_dns_zones, module.hub_vnet_peering]
}


module "containerregistry" {
  source  = "Azure/avm-res-containerregistry-registry/azurerm"
  version = "~> 0.5"
  count   = var.genai_container_registry_definition.deploy ? 1 : 0

  location            = local.primary_vnet_location
  name                = local.genai_container_registry_name
  resource_group_name = azurerm_resource_group.this.name
  diagnostic_settings = {}
  enable_telemetry    = var.enable_telemetry
  private_endpoints = {
    container_registry = {
      private_dns_zone_resource_ids = var.flag_platform_landing_zone ? [module.private_dns_zones.container_registry_zone.resource_id] : [local.private_dns_zones_existing.container_registry_zone.resource_id]
      subnet_resource_id            = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id
    }
  }
  public_network_access_enabled = var.genai_container_registry_definition.public_network_access_enabled
  sku                           = var.genai_container_registry_definition.sku
  retention_policy_in_days      = var.genai_container_registry_definition.retention_policy_in_days
  role_assignments              = local.genai_container_registry_role_assignments
  zone_redundancy_enabled       = length(local.region_zones) > 1 ? var.genai_container_registry_definition.zone_redundancy_enabled : false
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.containerRegistry, {}),
    coalesce(var.genai_container_registry_definition.tags, {})
  )

  depends_on = [module.private_dns_zones, module.hub_vnet_peering]
}


module "app_configuration" {
  source  = "Azure/avm-res-appconfiguration-configurationstore/azure"
  version = "~> 0.5"
  count   = var.genai_app_configuration_definition.deploy ? 1 : 0

  location                        = local.primary_vnet_location
  name                            = local.genai_app_configuration_name
  resource_group_resource_id      = azurerm_resource_group.this.id
  azapi_schema_validation_enabled = false
  enable_telemetry                = var.enable_telemetry
  local_auth_enabled              = var.genai_app_configuration_definition.local_auth_enabled
  private_endpoints = {
    app_configuration = {
      private_dns_zone_resource_ids = var.flag_platform_landing_zone ? [module.private_dns_zones.app_configuration_zone.resource_id] : [local.private_dns_zones_existing.app_configuration_zone.resource_id]
      subnet_resource_id            = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id
    }
  }
  role_assignments           = local.genai_app_configuration_role_assignments
  sku                        = var.genai_app_configuration_definition.sku
  soft_delete_retention_days = var.genai_app_configuration_definition.soft_delete_retention_in_days
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.appConfiguration, {}),
    coalesce(var.genai_app_configuration_definition.tags, {})
  )
}

module "logic_app_standard_plan" {
  source  = "Azure/avm-res-web-serverfarm/azurerm"
  version = "~> 1.0"
  count   = local.logic_app_standard_plan_should_deploy ? 1 : 0

  app_service_environment_id      = local.logic_app_standard_plan_app_service_environment_id
  enable_telemetry                = local.logic_app_standard_plan_enable_telemetry
  location                        = local.logic_app_standard_plan_location
  lock                            = local.logic_app_standard_plan_lock
  maximum_elastic_worker_count    = local.logic_app_standard_plan_maximum_elastic_worker_count
  name                            = local.logic_app_standard_plan_name
  os_type                         = local.logic_app_standard_plan_os_type
  per_site_scaling_enabled        = local.logic_app_standard_plan_per_site_scaling
  premium_plan_auto_scale_enabled = local.logic_app_standard_plan_premium_plan_auto_scale_enabled
  resource_group_name             = azurerm_resource_group.this.name
  role_assignments                = local.logic_app_standard_plan_role_assignments
  sku_name                        = local.logic_app_standard_plan_sku.name
  tags                            = local.logic_app_standard_plan_tags
  worker_count                    = local.logic_app_standard_plan_worker_count
  zone_balancing_enabled          = local.logic_app_standard_plan_zone_balancing_enabled
}

data "azurerm_service_plan" "logic_app_standard_plan_existing" {
  # Retrieve metadata when reusing an existing Logic App Standard plan.
  for_each = local.logic_app_standard_plan_existing_resource_id != null ? {
    existing = {
      name                = local.logic_app_standard_plan_existing_name
      resource_group_name = local.logic_app_standard_plan_existing_resource_group
    }
  } : {}

  name                = each.value.name
  resource_group_name = each.value.resource_group_name
}

resource "azurerm_monitor_diagnostic_setting" "logic_app_standard_plan" {
  for_each = (local.logic_app_standard_plan_should_deploy || local.logic_app_standard_plan_existing_resource_id != null) ? {
    for idx, setting in local.logic_app_standard_plan_effective_diagnostic_settings :
    format("%02d", idx) => setting
  } : {}

  name               = coalesce(try(each.value.name, null), format("sendToLogAnalytics-%s-%s", local.logic_app_standard_plan_name, each.key))
  target_resource_id = local.logic_app_standard_plan_should_deploy ? module.logic_app_standard_plan[0].resource_id : local.logic_app_standard_plan_existing_resource_id

  eventhub_authorization_rule_id = try(each.value.eventhub_authorization_rule_id, null)
  eventhub_name                  = try(each.value.eventhub_name, null)
  log_analytics_destination_type = try(each.value.log_analytics_destination_type, null)
  log_analytics_workspace_id     = try(each.value.workspace_resource_id, null)
  storage_account_id             = try(each.value.storage_account_id, null)

  dynamic "enabled_log" {
    for_each = try([
      for log in each.value.logs : log
      if lookup(log, "enabled", true)
    ], [])
    content {
      category = enabled_log.value.category

      dynamic "retention_policy" {
        for_each = contains(keys(enabled_log.value), "retention_enabled") || contains(keys(enabled_log.value), "retention_days") ? [enabled_log.value] : []
        content {
          enabled = lookup(retention_policy.value, "retention_enabled", false)
          days    = lookup(retention_policy.value, "retention_days", 0)
        }
      }
    }
  }

  dynamic "enabled_metric" {
    for_each = try([
      for metric in each.value.metrics : metric
      if lookup(metric, "enabled", true)
    ], [])
    content {
      category = enabled_metric.value.category
    }
  }

}

resource "azapi_resource" "bot_service" {
  count = local.bot_service_should_deploy ? 1 : 0

  type      = "Microsoft.BotService/botServices@2022-09-15"
  name      = local.bot_service_name
  parent_id = azurerm_resource_group.this.id
  location  = local.bot_service_location
  body = {
    kind = local.bot_service_kind
    sku = {
      name = local.bot_service_sku_name
    }
    properties = merge(
      {
        displayName          = local.bot_service_display_name
        endpoint             = var.bot_service_definition.endpoint
        msaAppId             = var.bot_service_definition.msa_app_id
        msaAppType           = coalesce(var.bot_service_definition.msa_app_type, "MultiTenant")
        disableLocalAuth     = coalesce(var.bot_service_definition.disable_local_auth, true)
        publicNetworkAccess  = coalesce(var.bot_service_definition.public_network_access, "Enabled")
        isStreamingSupported = coalesce(var.bot_service_definition.is_streaming_supported, false)
      },
      var.bot_service_definition.description == null ? {} : { description = var.bot_service_definition.description },
      var.bot_service_definition.icon_url == null ? {} : { iconUrl = var.bot_service_definition.icon_url },
      var.bot_service_definition.msa_app_tenant_id == null ? {} : { msaAppTenantId = var.bot_service_definition.msa_app_tenant_id },
      var.bot_service_definition.msa_app_msi_resource_id == null ? {} : { msaAppMSIResourceId = var.bot_service_definition.msa_app_msi_resource_id },
      var.bot_service_definition.app_password_hint == null ? {} : { appPasswordHint = var.bot_service_definition.app_password_hint },
      var.bot_service_definition.cmek_key_vault_url == null ? {} : { cmekKeyVaultUrl = var.bot_service_definition.cmek_key_vault_url },
      var.bot_service_definition.is_cmek_enabled == null ? {} : { isCmekEnabled = var.bot_service_definition.is_cmek_enabled },
      # Application Insights Integration - Auto-populate from frontend instance if not provided
      # Uses frontend App Insights for conversational AI telemetry (user interactions, bot messages)
      # IMPORTANT: Bot Service does NOT support managed identity, therefore CANNOT use RBAC authentication
      # Frontend App Insights MUST have local_authentication_disabled = false to allow key-based auth
      # When local_authentication_disabled = true, uses connection string (still key-based, NOT RBAC)
      # When local_authentication_disabled = false, uses instrumentation key (recommended for Bot Service)
      try(var.app_insights_definitions["frontend"].local_authentication_disabled, false) ? (
        # Uses connection string (contains instrumentation key internally)
        coalesce(var.bot_service_definition.developer_app_insight_key, local.app_insights_frontend_connection_string) == null ? {} : {
          developerAppInsightKey = coalesce(var.bot_service_definition.developer_app_insight_key, local.app_insights_frontend_connection_string)
        }
        ) : (
        # Uses instrumentation key directly (preferred for Bot Service)
        coalesce(var.bot_service_definition.developer_app_insight_key, local.app_insights_frontend_instrumentation_key) == null ? {} : {
          developerAppInsightKey = coalesce(var.bot_service_definition.developer_app_insight_key, local.app_insights_frontend_instrumentation_key)
        }
      ),
      coalesce(var.bot_service_definition.developer_app_insights_application_id, local.app_insights_frontend_app_id) == null ? {} : {
        developerAppInsightsApplicationId = coalesce(var.bot_service_definition.developer_app_insights_application_id, local.app_insights_frontend_app_id)
      },
      coalesce(var.bot_service_definition.additional_properties, {})
    )
  }
  tags                      = local.bot_service_tags
  create_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  delete_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  read_headers              = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  update_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  schema_validation_enabled = false

  # Dependency chain: App Insights -> Validation -> Bot Service
  # Ensures Application Insights frontend instance is created before Bot Service deployment
  # when auto-population of telemetry credentials is enabled
  depends_on = [
    module.application_insights,
    terraform_data.bot_app_id_validation
  ]
}

resource "azapi_resource" "bot_service_channel" {
  count = local.bot_service_should_deploy ? length(local.bot_service_channels) : 0

  type      = "Microsoft.BotService/botServices/channels@2022-09-15"
  name      = local.bot_service_channels[count.index].name
  parent_id = azapi_resource.bot_service[0].id
  location  = local.bot_service_location
  body = {
    properties = merge(
      {
        channelName = local.bot_service_channels[count.index].name
      },
      length(local.bot_service_channels[count.index].properties) == 0 ? {} : {
        properties = local.bot_service_channels[count.index].properties
      }
    )
  }
  create_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  delete_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  read_headers              = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  update_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  schema_validation_enabled = false
}

