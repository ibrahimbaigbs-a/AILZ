locals {
  genai_app_configuration_default_role_assignments = {}

  # Security Group role assignments for App Configuration (Data Reader and Data Owner)
  genai_app_configuration_security_group_role_assignments = merge(
    # Reader role assignments
    {
      for idx, object_id in var.security_group_object_ids :
      "security_group_${idx}_data_reader" => {
        role_definition_id_or_name = "App Configuration Data Reader" # 516239f1-63e1-4d78-a4de-a74fb236a071
        principal_id               = object_id
        description                = "Grants Security Group ${idx} read access to App Configuration data"
        principal_type             = "Group"
      }
    },
    # Owner role assignments
    {
      for idx, object_id in var.security_group_object_ids :
      "security_group_${idx}_data_owner" => {
        role_definition_id_or_name = "App Configuration Data Owner" # 5ae67dd6-50cb-40e7-96ff-dc2bfa4b606b
        principal_id               = object_id
        description                = "Grants Security Group ${idx} owner access to App Configuration data"
        principal_type             = "Group"
      }
    }
  )

  # Hybrid naming: Allow explicit override (for migration from v2) or use random suffix (production-ready)
  # Default format: appcs-appcfg-<workload>-<env>-<location>-<random6>
  # Example: appcs-appcfg-ailz-dev-eus2-a8k2m9
  genai_app_configuration_name = coalesce(
    try(var.genai_app_configuration_definition.name, null),                                                                       # Explicit override (e.g., for v2 migration)
    try(lookup(local.caf_resource_names, "appConfiguration", "") != "" ? local.caf_resource_names.appConfiguration : null, null), # CAF override (skip if empty)
    format("appcs-appcfg-%s-%s", local.caf_unique_seed, random_string.soft_delete_suffix.result)                                  # Default: random suffix
  )
  genai_app_configuration_role_assignments = merge(
    local.genai_app_configuration_default_role_assignments,
    local.genai_app_configuration_security_group_role_assignments,
    var.genai_app_configuration_definition.role_assignments
  )
  genai_container_registry_default_role_assignments = {}
  genai_container_registry_name_source = coalesce(
    try(var.genai_container_registry_definition.name, null),
    lookup(local.caf_resource_names, "containerRegistry", format("genaicr%s", local.caf_unique_seed))
  )
  genai_container_registry_name_sanitized = join("", regexall("[0-9a-z]", lower(local.genai_container_registry_name_source)))
  genai_container_registry_name_base = substr(
    local.genai_container_registry_name_sanitized,
    0,
    min(50, length(local.genai_container_registry_name_sanitized))
  )
  genai_container_registry_name = length(local.genai_container_registry_name_base) >= 5 ? local.genai_container_registry_name_base : format(
    "%s%s",
    local.genai_container_registry_name_base,
    substr("${local.caf_unique_seed}00000", 0, 5 - length(local.genai_container_registry_name_base))
  )
  genai_container_registry_role_assignments = merge(
    local.genai_container_registry_default_role_assignments,
    var.genai_container_registry_definition.role_assignments
  )
  # Hybrid naming: Allow explicit override (for migration from v2) or use random suffix (production-ready)
  # Default format: cos-<workload>-<env>-<location>-<random6>
  # Example: cos-ailz-dev-eus2-a8k2m9 (prevents soft-delete conflicts with 30-day continuous backup retention)
  genai_cosmosdb_name = coalesce(
    try(var.genai_cosmosdb_definition.name, null),                                                                # Explicit override (e.g., for v2 migration)
    try(lookup(local.caf_resource_names, "cosmosDb", "") != "" ? local.caf_resource_names.cosmosDb : null, null), # CAF override (skip if empty)
    format("cos-%s-%s", local.caf_unique_seed, random_string.soft_delete_suffix.result)                           # Default: random suffix for soft-delete protection
  )
  # Handle secondary regions logic:
  # - If null, set to empty list
  # - If empty list, set to paired region details(default?)
  # - Otherwise, use the provided list
  genai_cosmosdb_secondary_regions = var.genai_cosmosdb_definition.secondary_regions == null ? [] : (
    try(length(var.genai_cosmosdb_definition.secondary_regions) == 0, false) ? [
      {
        location          = local.paired_region
        zone_redundant    = false #length(local.paired_region_zones) > 1 ? true : false TODO: set this back to dynamic based on region zone availability after testing. Our subs don't have quota for zonal deployments.
        failover_priority = 1
      },
      {
        location          = azurerm_resource_group.this.location
        zone_redundant    = false #length(local.region_zones) > 1 ? true : false
        failover_priority = 0
      }
    ] : var.genai_cosmosdb_definition.secondary_regions
  )
  genai_key_vault_default_role_assignments = {
    # Grant Key Vault Secrets Officer role to the deploying service principal for secret management
    deployment_sp_secrets_officer = {
      role_definition_id_or_name       = "Key Vault Secrets Officer"
      principal_id                     = data.azurerm_client_config.current.object_id
      description                      = "Allow deployment service principal to manage Key Vault secrets"
      skip_service_principal_aad_check = false
      principal_type                   = "ServicePrincipal"
    }
  }

  # Security Group role assignments for Key Vault (Key Vault Secrets User)
  genai_key_vault_security_group_role_assignments = {
    for idx, object_id in var.security_group_object_ids : "security_group_${idx}_secrets_user" => {
      role_definition_id_or_name       = "Key Vault Secrets User"
      principal_id                     = object_id
      description                      = "Grants Security Group read access to Key Vault secrets for secure credential management"
      skip_service_principal_aad_check = false
      principal_type                   = "Group"
    }
  }

  # Hybrid naming: Allow explicit override (for migration from v2) or use random suffix (production-ready)
  # Default format: kv-<workload>-<env>-<random6>
  # Example: kv-ailz-dev-a8k2m9 (24 char limit for Key Vault)
  genai_key_vault_name = coalesce(
    try(var.genai_key_vault_definition.name, null),                                                               # Explicit override (e.g., for v2 migration)
    try(lookup(local.caf_resource_names, "keyVault", "") != "" ? local.caf_resource_names.keyVault : null, null), # CAF override (skip if empty)
    format("kv-%s-%s", local.caf_unique_seed, random_string.soft_delete_suffix.result)                            # Default: random suffix
  )
  genai_key_vault_role_assignments = merge(
    local.genai_key_vault_default_role_assignments,
    local.genai_key_vault_security_group_role_assignments,
    var.genai_key_vault_definition.role_assignments
  )
  # Ensure the deployment service principal can use Azure AD auth across all storage services
  genai_storage_account_default_role_assignments = {
    deployment_sp_blob_data_contributor = {
      role_definition_id_or_name = "Storage Blob Data Contributor"
      principal_id               = data.azurerm_client_config.current.object_id
      principal_type             = "ServicePrincipal"
      description                = "Allow Terraform service principal to manage blob data plane"
    }
    deployment_sp_queue_data_contributor = {
      role_definition_id_or_name = "Storage Queue Data Contributor"
      principal_id               = data.azurerm_client_config.current.object_id
      principal_type             = "ServicePrincipal"
      description                = "Allow Terraform service principal to manage queue data plane"
    }
    deployment_sp_table_data_contributor = {
      role_definition_id_or_name = "Storage Table Data Contributor"
      principal_id               = data.azurerm_client_config.current.object_id
      principal_type             = "ServicePrincipal"
      description                = "Allow Terraform service principal to manage table data plane"
    }
    deployment_sp_files_data_contributor = {
      role_definition_id_or_name = "Storage File Data SMB Share Contributor"
      principal_id               = data.azurerm_client_config.current.object_id
      principal_type             = "ServicePrincipal"
      description                = "Allow Terraform service principal to manage file share data plane"
    }
  }

  # Security Group role assignments for Storage Account (Storage Blob Data Contributor)
  # REQUIRED: This role is necessary for Azure AI Foundry File search functionality
  # See: https://learn.microsoft.com/en-us/azure/ai-foundry/agents/how-to/tools/file-search
  genai_storage_account_security_group_role_assignments = {
    for idx, object_id in var.security_group_object_ids : "security_group_${idx}_blob_data_contributor" => {
      role_definition_id_or_name = "Storage Blob Data Contributor"
      principal_id               = object_id
      description                = "Grants Security Group read, write, and delete access to blob containers and data. Required for AI Foundry File search."
      principal_type             = "Group"
    }
  }
  genai_storage_account_name_source = coalesce(
    try(var.genai_storage_account_definition.name, null),
    lookup(local.caf_resource_names, "storageAccount", format("genaisa%s", local.caf_unique_seed))
  )
  genai_storage_account_name_sanitized = join("", regexall("[0-9a-z]", lower(local.genai_storage_account_name_source)))
  genai_storage_account_name_base = substr(
    local.genai_storage_account_name_sanitized,
    0,
    min(24, length(local.genai_storage_account_name_sanitized))
  )
  genai_storage_account_name = length(local.genai_storage_account_name_base) >= 3 ? local.genai_storage_account_name_base : format(
    "%s%s",
    local.genai_storage_account_name_base,
    substr("${local.caf_unique_seed}aaa", 0, 3 - length(local.genai_storage_account_name_base))
  )
  genai_storage_account_role_assignments = merge(
    local.genai_storage_account_default_role_assignments,
    local.genai_storage_account_security_group_role_assignments,
    var.genai_storage_account_definition.role_assignments
  )
  logic_app_standard_plan_deploy               = try(var.logic_app_standard_plan_definition.deploy, false)
  logic_app_standard_plan_existing_resource_id = try(var.logic_app_standard_plan_definition.existing_resource_id, null)
  logic_app_standard_plan_should_deploy        = local.logic_app_standard_plan_deploy && local.logic_app_standard_plan_existing_resource_id == null
  logic_app_standard_plan_name = coalesce(
    try(var.logic_app_standard_plan_definition.name, null),
    lookup(local.caf_resource_names, "logicAppStandardPlan", format("logicapp-plan-%s", local.caf_unique_seed))
  )
  logic_app_standard_plan_location = coalesce(
    try(var.logic_app_standard_plan_definition.location, null),
    var.location
  )
  logic_app_standard_plan_tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.logicAppStandardPlan, {}),
    coalesce(try(var.logic_app_standard_plan_definition.tags, null), {})
  )
  logic_app_standard_plan_sku = merge(
    {
      name     = "WS1"
      capacity = 1
    },
    try(var.logic_app_standard_plan_definition.sku, {})
  )
  logic_app_standard_plan_kind = coalesce(
    try(var.logic_app_standard_plan_definition.kind, null),
    "elastic"
  )
  logic_app_standard_plan_reserved = coalesce(
    try(var.logic_app_standard_plan_definition.reserved, null),
    true
  )
  logic_app_standard_plan_enable_telemetry = coalesce(
    try(var.logic_app_standard_plan_definition.enable_telemetry, null),
    var.enable_telemetry
  )
  logic_app_standard_plan_enable_diagnostic_settings = coalesce(
    try(var.logic_app_standard_plan_definition.enable_diagnostic_settings, null),
    true
  )
  logic_app_standard_plan_role_assignments = coalesce(
    try(var.logic_app_standard_plan_definition.role_assignments, null),
    {}
  )
  logic_app_standard_plan_lock_kind = try(var.logic_app_standard_plan_definition.lock.kind, null)
  logic_app_standard_plan_lock = (
    local.logic_app_standard_plan_lock_kind != null &&
    lower(local.logic_app_standard_plan_lock_kind) != "none"
    ) ? {
    kind = local.logic_app_standard_plan_lock_kind
    name = try(var.logic_app_standard_plan_definition.lock.name, null)
  } : null
  logic_app_standard_plan_os_type = local.logic_app_standard_plan_reserved ? "Linux" : "Windows"
  logic_app_standard_plan_worker_count = coalesce(
    try(local.logic_app_standard_plan_sku.capacity, null),
    1
  )
  logic_app_standard_plan_zone_balancing_enabled = coalesce(
    try(var.logic_app_standard_plan_definition.zone_redundant, null),
    true
  )
  logic_app_standard_plan_per_site_scaling = coalesce(
    try(var.logic_app_standard_plan_definition.per_site_scaling, null),
    false
  )
  logic_app_standard_plan_premium_plan_auto_scale_enabled = coalesce(
    try(var.logic_app_standard_plan_definition.elastic_scale_enabled, null),
    false
  )
  logic_app_standard_plan_app_service_environment_id   = try(var.logic_app_standard_plan_definition.app_service_environment_resource_id, null)
  logic_app_standard_plan_maximum_elastic_worker_count = try(var.logic_app_standard_plan_definition.maximum_elastic_worker_count, null)
  logic_app_standard_plan_existing_id_segments         = local.logic_app_standard_plan_existing_resource_id != null ? split("/", trim(local.logic_app_standard_plan_existing_resource_id, "/")) : []
  logic_app_standard_plan_existing_name                = length(local.logic_app_standard_plan_existing_id_segments) > 0 ? element(local.logic_app_standard_plan_existing_id_segments, length(local.logic_app_standard_plan_existing_id_segments) - 1) : null
  logic_app_standard_plan_existing_resource_group_index = length(local.logic_app_standard_plan_existing_id_segments) > 0 ? try(
    index(local.logic_app_standard_plan_existing_id_segments, "resourceGroups"),
    -1
  ) : -1
  logic_app_standard_plan_existing_resource_group = local.logic_app_standard_plan_existing_resource_group_index >= 0 ? try(
    element(
      local.logic_app_standard_plan_existing_id_segments,
      local.logic_app_standard_plan_existing_resource_group_index + 1
    ),
    null
  ) : null
  logic_app_standard_plan_explicit_diagnostic_settings = try(var.logic_app_standard_plan_definition.diagnostic_settings, [])
  logic_app_standard_plan_default_diagnostic_setting = {
    log_analytics_destination_type = "Dedicated"
    metrics = [
      {
        category = "AllMetrics"
      }
    ]
    name                  = format("sendToLogAnalytics-%s", local.logic_app_standard_plan_name)
    workspace_resource_id = var.law_definition.resource_id != null ? var.law_definition.resource_id : module.log_analytics_workspace[0].resource_id
  }
  logic_app_standard_plan_effective_diagnostic_settings = !local.logic_app_standard_plan_enable_diagnostic_settings ? [] : (
    length(local.logic_app_standard_plan_explicit_diagnostic_settings) > 0 ?
    local.logic_app_standard_plan_explicit_diagnostic_settings :
    [local.logic_app_standard_plan_default_diagnostic_setting]
  )
  bot_service_deploy               = try(var.bot_service_definition.deploy, false)
  bot_service_existing_resource_id = try(var.bot_service_definition.existing_resource_id, null)
  bot_service_should_deploy        = local.bot_service_deploy && local.bot_service_existing_resource_id == null
  bot_service_name = coalesce(
    try(var.bot_service_definition.name, null),
    lookup(local.caf_resource_names, "botService", format("bot-%s", local.caf_unique_seed))
  )
  bot_service_display_name = coalesce(
    try(var.bot_service_definition.display_name, null),
    local.bot_service_name
  )
  bot_service_location = coalesce(
    try(var.bot_service_definition.location, null),
    var.location
  )
  bot_service_kind = coalesce(
    try(var.bot_service_definition.kind, null),
    "azurebot"
  )
  bot_service_sku_name = coalesce(
    try(var.bot_service_definition.sku.name, null),
    "F0"
  )
  bot_service_tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.botService, {}),
    coalesce(try(var.bot_service_definition.tags, null), {})
  )
  bot_service_channels = length(try(var.bot_service_definition.channels, [])) > 0 ? [
    for channel in var.bot_service_definition.channels : {
      name       = channel.name
      properties = coalesce(try(channel.properties, null), {})
    }
    ] : [
    {
      name       = "MsTeamsChannel"
      properties = { isEnabled = true }
    },
    {
      name       = "M365Extensions"
      properties = {}
    }
  ]
}
