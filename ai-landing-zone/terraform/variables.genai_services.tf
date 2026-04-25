variable "genai_app_configuration_definition" {
  #TODO: add functionality to the data plane proxy
  type = object({
    data_plane_proxy = optional(object({
      authentication_mode     = string
      private_link_delegation = string
    }), null)
    deploy                        = optional(bool, true)
    name                          = optional(string)
    local_auth_enabled            = optional(bool, false)
    purge_protection_enabled      = optional(bool, true)
    sku                           = optional(string, "standard")
    soft_delete_retention_in_days = optional(number, 7)
    tags                          = optional(map(string), {})
    role_assignments = optional(map(object({
      role_definition_id_or_name             = string
      principal_id                           = string
      description                            = optional(string, null)
      skip_service_principal_aad_check       = optional(bool, false)
      condition                              = optional(string, null)
      condition_version                      = optional(string, null)
      delegated_managed_identity_resource_id = optional(string, null)
      principal_type                         = optional(string, null)
    })), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Azure App Configuration service to be created for GenAI services.

- `data_plane_proxy` - (Optional) Data plane proxy configuration for private endpoints.
  - `authentication_mode` - The authentication mode for the data plane proxy.
  - `private_link_delegation` - The private link delegation setting.
- `deploy` - (Optional) Whether to deploy the App Configuration store. Default is true.
- `name` - (Optional) The name of the App Configuration store. If not provided, a name will be generated.
- `local_auth_enabled` - (Optional) Whether local authentication is enabled. Default is false.
- `purge_protection_enabled` - (Optional) Whether purge protection is enabled. Default is true.
- `sku` - (Optional) The SKU of the App Configuration store. Default is "standard".
- `soft_delete_retention_in_days` - (Optional) The retention period in days for soft delete. Default is 7.
- `tags` - (Optional) Map of tags to assign to the App Configuration store.
- `role_assignments` - (Optional) Map of role assignments to create on the App Configuration store. The map key is deliberately arbitrary to avoid issues where map keys may be unknown at plan time.
  - `role_definition_id_or_name` - The role definition ID or name to assign.
  - `principal_id` - The principal ID to assign the role to.
  - `description` - (Optional) Description of the role assignment.
  - `skip_service_principal_aad_check` - (Optional) Whether to skip AAD check for service principal.
  - `condition` - (Optional) Condition for the role assignment.
  - `condition_version` - (Optional) Version of the condition.
  - `delegated_managed_identity_resource_id` - (Optional) Resource ID of the delegated managed identity.
  - `principal_type` - (Optional) Type of the principal (User, Group, ServicePrincipal).
DESCRIPTION
}

#TODO:
# Add georeplication support for Container Registry?
variable "genai_container_registry_definition" {
  type = object({
    deploy                        = optional(bool, true)
    name                          = optional(string)
    sku                           = optional(string, "Premium")
    zone_redundancy_enabled       = optional(bool, true)
    public_network_access_enabled = optional(bool, false)
    retention_policy_in_days      = optional(number, 30)
    enable_diagnostic_settings    = optional(bool, true)
    tags                          = optional(map(string), {})
    role_assignments = optional(map(object({
      role_definition_id_or_name             = string
      principal_id                           = string
      description                            = optional(string, null)
      skip_service_principal_aad_check       = optional(bool, false)
      condition                              = optional(string, null)
      condition_version                      = optional(string, null)
      delegated_managed_identity_resource_id = optional(string, null)
      principal_type                         = optional(string, null)
    })), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Azure Container Registry to be created for GenAI services.

- `deploy` - (Optional) Whether to deploy the Container Registry. Default is true.
- `name` - (Optional) The name of the Container Registry. If not provided, a name will be generated.
- `sku` - (Optional) The SKU of the Container Registry. Default is "Premium".
- `zone_redundancy_enabled` - (Optional) Whether zone redundancy is enabled. Default is true.
- `public_network_access_enabled` - (Optional) Whether public network access is enabled. Default is false.
- `retention_policy_in_days` - (Optional) Untagged manifest retention policy in days (Premium SKU only). Set to `null` to disable. Default is 30.
- `tags` - (Optional) Map of tags to assign to the Container Registry.
- `role_assignments` - (Optional) Map of role assignments to create on the Container Registry. The map key is deliberately arbitrary to avoid issues where map keys may be unknown at plan time.
  - `role_definition_id_or_name` - The role definition ID or name to assign.
  - `principal_id` - The principal ID to assign the role to.
  - `description` - (Optional) Description of the role assignment.
  - `skip_service_principal_aad_check` - (Optional) Whether to skip AAD check for service principal.
  - `condition` - (Optional) Condition for the role assignment.
  - `condition_version` - (Optional) Version of the condition.
  - `delegated_managed_identity_resource_id` - (Optional) Resource ID of the delegated managed identity.
  - `principal_type` - (Optional) Type of the principal (User, Group, ServicePrincipal).
DESCRIPTION

  validation {
    condition     = var.genai_container_registry_definition.retention_policy_in_days == null || var.genai_container_registry_definition.sku == "Premium"
    error_message = "Azure Container Registry untagged manifest retention policy is supported on Premium registries only. Either set genai_container_registry_definition.sku = \"Premium\" or set genai_container_registry_definition.retention_policy_in_days = null to disable retention."
  }
}

variable "logic_app_standard_plan_definition" {
  type = object({
    deploy               = optional(bool, false)
    existing_resource_id = optional(string)
    name                 = optional(string)
    location             = optional(string)
    tags                 = optional(map(string), {})
    sku = optional(object({
      name     = optional(string, "WS1")
      capacity = optional(number, 1)
    }), {})
    kind                                = optional(string, "elastic")
    reserved                            = optional(bool, true)
    app_service_environment_resource_id = optional(string)
    worker_tier_name                    = optional(string)
    per_site_scaling                    = optional(bool)
    elastic_scale_enabled               = optional(bool)
    maximum_elastic_worker_count        = optional(number)
    target_worker_count                 = optional(number)
    target_worker_size                  = optional(number)
    zone_redundant                      = optional(bool)
    enable_telemetry                    = optional(bool)
    enable_diagnostic_settings          = optional(bool, true)
    diagnostic_settings                 = optional(list(map(any)), [])
    role_assignments = optional(map(object({
      role_definition_id_or_name             = string
      principal_id                           = string
      description                            = optional(string, null)
      skip_service_principal_aad_check       = optional(bool, false)
      condition                              = optional(string, null)
      condition_version                      = optional(string, null)
      delegated_managed_identity_resource_id = optional(string, null)
      principal_type                         = optional(string, null)
    })), {})
    lock = optional(object({
      kind  = optional(string)
      name  = optional(string)
      notes = optional(string)
    }), null)
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Azure Logic Apps Standard hosting plan.

- `deploy` - (Optional) When true and `existing_resource_id` is not provided, a new plan is created. Default is false.
- `existing_resource_id` - (Optional) Resource ID of an existing App Service plan to reuse. When supplied, creation is skipped.
- `name` - (Optional) Explicit plan name. Defaults to the CAF-derived alias when omitted.
- `location` - (Optional) Azure region for the plan. Inherits the primary deployment location when not set.
- `tags` - (Optional) Tags merged with CAF global and per-resource overrides.
- `sku` - (Optional) SKU configuration for the plan. Defaults to Logic Apps Standard `WS1` with a single worker.
  - `name` - (Optional) SKU name such as `WS1`, `WS2`, or `WS3`.
  - `capacity` - (Optional) Number of workers. Defaults to 1.
- `kind` - (Optional) App Service plan kind. Defaults to `elastic` for Logic Apps Standard workloads.
- `reserved` - (Optional) Whether the plan uses Linux workers. Defaults to true.
- `app_service_environment_resource_id` - (Optional) App Service Environment resource ID when hosting inside an ASE.
- `worker_tier_name` - (Optional) Worker tier override for specialized hosting tiers.
- `per_site_scaling` - (Optional) Enable per-site scaling so individual Logic Apps can scale independently.
- `elastic_scale_enabled` - (Optional) Enable elastic scale for supported SKUs.
- `maximum_elastic_worker_count` - (Optional) Upper bound for elastic workers when `elastic_scale_enabled` is true.
- `target_worker_count` - (Optional) Desired number of workers to provision.
- `target_worker_size` - (Optional) Worker size identifier (0 = Small, 1 = Medium, 2 = Large).
- `zone_redundant` - (Optional) Enable zone redundancy for supported SKUs.
- `enable_telemetry` - (Optional) Override for the telemetry flag passed to the AVM module. Defaults to the global `enable_telemetry` variable.
- `enable_diagnostic_settings` - (Optional) Toggle diagnostic settings creation for the plan. Defaults to true when a Log Analytics workspace is available.
- `diagnostic_settings` - (Optional) List of diagnostic settings objects to forward to the plan.
- `role_assignments` - (Optional) Map of role assignments to apply to the plan. Keys are arbitrary to support plan-time unknown values.
- `lock` - (Optional) Management lock configuration applied to the plan.
DESCRIPTION
}

variable "bot_service_definition" {
  type = object({
    deploy               = optional(bool, false)
    existing_resource_id = optional(string)
    name                 = optional(string)
    location             = optional(string)
    tags                 = optional(map(string), {})
    kind                 = optional(string, "azurebot")
    sku = optional(object({
      name = optional(string, "F0")
    }), {})
    display_name                          = optional(string)
    description                           = optional(string)
    icon_url                              = optional(string)
    endpoint                              = optional(string)
    msa_app_id                            = optional(string)
    msa_app_type                          = optional(string, "MultiTenant")
    msa_app_tenant_id                     = optional(string)
    msa_app_msi_resource_id               = optional(string)
    disable_local_auth                    = optional(bool, true)
    public_network_access                 = optional(string, "Enabled")
    is_streaming_supported                = optional(bool, false)
    app_password_hint                     = optional(string)
    cmek_key_vault_url                    = optional(string)
    is_cmek_enabled                       = optional(bool)
    developer_app_insight_key             = optional(string)
    developer_app_insights_application_id = optional(string)
    channels = optional(list(object({
      name       = string
      properties = optional(map(any), {})
    })), [])
    additional_properties = optional(map(any), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for Azure Bot Service registration.

- `deploy` - (Optional) Whether to deploy a new Bot Service registration. Default is false.
- `existing_resource_id` - (Optional) Resource ID of an existing Bot Service to reuse. When supplied, creation is skipped.
- `name` - (Optional) Name of the Bot Service resource. If omitted, a CAF-aligned name is generated.
- `location` - (Optional) Azure region for the bot. Defaults to the deployment location.
- `tags` - (Optional) Map of tags to apply to the resource.
- `kind` - (Optional) Bot resource kind. Default is "azurebot".
- `sku` - (Optional) SKU configuration. Defaults to F0.
- `display_name` - (Optional) Friendly name shown in Azure portals.
- `description` - (Optional) Description for the bot.
- `icon_url` - (Optional) Icon URL for the bot listing.
- `endpoint` - (Required when deploying) Messaging endpoint for the bot.
- `msa_app_id` - (Required when deploying) Microsoft Entra application (client) ID. Must be created manually before deployment.
- `msa_app_type` - (Optional) Microsoft Entra application type. Default is MultiTenant.
- `msa_app_tenant_id` - (Optional) Microsoft Entra tenant ID for single-tenant bots.
- `msa_app_msi_resource_id` - (Optional) Managed identity resource ID when using UserAssignedMSI.
- `disable_local_auth` - (Optional) Whether to disable local authentication. Default is true.
- `public_network_access` - (Optional) Public network access setting. Default is "Enabled".
- `is_streaming_supported` - (Optional) Enable streaming support. Default is false.
- `app_password_hint` - (Optional) Hint describing where the bot secret is stored.
- `cmek_key_vault_url` - (Optional) Customer-managed key vault URL.
- `is_cmek_enabled` - (Optional) Whether CMK encryption is enabled.
- `developer_app_insight_key` - (Optional) Application Insights instrumentation key. Auto-populated from frontend Application Insights instance if null.
- `developer_app_insights_application_id` - (Optional) Application Insights application ID. Auto-populated from frontend Application Insights instance if null.
- `channels` - (Optional) Additional channel registrations. Each entry requires a `name` and optional `properties` map.
- `additional_properties` - (Optional) Raw property bag merged into the resource payload.
DESCRIPTION

  validation {
    condition = !(
      try(var.bot_service_definition.deploy, false) &&
      try(var.bot_service_definition.existing_resource_id, null) == null &&
      try(var.bot_service_definition.endpoint, null) == null
    )
    error_message = "When deploying a new Bot Service, endpoint must be provided."
  }

  validation {
    condition = !(
      try(var.bot_service_definition.deploy, false) &&
      try(var.bot_service_definition.existing_resource_id, null) == null &&
      try(var.bot_service_definition.msa_app_id, null) == null
    )
    error_message = "When deploying a new Bot Service, msa_app_id must be provided. Create the app registration manually in Microsoft Entra ID."
  }
}

variable "genai_cosmosdb_definition" {
  type = object({
    deploy                     = optional(bool, true)
    name                       = optional(string)
    enable_diagnostic_settings = optional(bool, true)
    secondary_regions = optional(list(object({
      location          = string
      zone_redundant    = optional(bool, true)
      failover_priority = optional(number, 0)
    })), [])
    public_network_access_enabled    = optional(bool, false)
    analytical_storage_enabled       = optional(bool, true)
    automatic_failover_enabled       = optional(bool, true)
    local_authentication_disabled    = optional(bool, true)
    partition_merge_enabled          = optional(bool, false)
    multiple_write_locations_enabled = optional(bool, false)
    analytical_storage_config = optional(object({
      schema_type = string
    }), null)
    consistency_policy = optional(object({
      max_interval_in_seconds = optional(number, 300)
      max_staleness_prefix    = optional(number, 100001)
      consistency_level       = optional(string, "Session")
    }), {})
    backup = optional(object({
      retention_in_hours  = optional(number)
      interval_in_minutes = optional(number)
      storage_redundancy  = optional(string)
      type                = optional(string)
      tier                = optional(string)
    }), {})
    capabilities = optional(set(object({
      name = string
    })), [])
    capacity = optional(object({
      total_throughput_limit = optional(number, -1)
    }), {})
    cors_rule = optional(object({
      allowed_headers    = set(string)
      allowed_methods    = set(string)
      allowed_origins    = set(string)
      exposed_headers    = set(string)
      max_age_in_seconds = optional(number, null)
    }), null)
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Azure Cosmos DB account to be created for GenAI services.

- `deploy` - (Optional) Whether to deploy the Cosmos DB account. Default is true.
- `name` - (Optional) The name of the Cosmos DB account. If not provided, a name will be generated.
- `secondary_regions` - (Optional) List of secondary regions for geo-replication.
  - `location` - The Azure region for the secondary location.
  - `zone_redundant` - (Optional) Whether zone redundancy is enabled for the secondary region. Default is true.
  - `failover_priority` - (Optional) The failover priority for the secondary region. Default is 0.
- `public_network_access_enabled` - (Optional) Whether public network access is enabled. Default is false.
- `analytical_storage_enabled` - (Optional) Whether analytical storage is enabled. Default is true.
- `automatic_failover_enabled` - (Optional) Whether automatic failover is enabled. Default is false.
- `local_authentication_disabled` - (Optional) Whether local authentication is disabled. Default is true.
- `partition_merge_enabled` - (Optional) Whether partition merge is enabled. Default is false.
- `multiple_write_locations_enabled` - (Optional) Whether multiple write locations are enabled. Default is false.
- `analytical_storage_config` - (Optional) Analytical storage configuration.
  - `schema_type` - The schema type for analytical storage.
- `consistency_policy` - (Optional) Consistency policy configuration.
  - `max_interval_in_seconds` - (Optional) Maximum staleness interval in seconds. Default is 300.
  - `max_staleness_prefix` - (Optional) Maximum staleness prefix. Default is 100001.
  - `consistency_level` - (Optional) The consistency level. Default is "Session".
- `backup` - (Optional) Backup configuration.
  - `retention_in_hours` - (Optional) Backup retention in hours.
  - `interval_in_minutes` - (Optional) Backup interval in minutes.
  - `storage_redundancy` - (Optional) Storage redundancy for backups.
  - `type` - (Optional) The backup type.
  - `tier` - (Optional) The backup tier.
- `capabilities` - (Optional) Set of capabilities to enable on the Cosmos DB account.
  - `name` - The name of the capability.
- `capacity` - (Optional) Capacity configuration.
  - `total_throughput_limit` - (Optional) Total throughput limit. Default is -1 (unlimited).
- `cors_rule` - (Optional) CORS rule configuration.
  - `allowed_headers` - Set of allowed headers.
  - `allowed_methods` - Set of allowed HTTP methods.
  - `allowed_origins` - Set of allowed origins.
  - `exposed_headers` - Set of exposed headers.
  - `max_age_in_seconds` - (Optional) Maximum age in seconds for CORS.
DESCRIPTION
}

variable "genai_key_vault_definition" {
  type = object({
    name = optional(string)
    network_acls = optional(object({
      bypass                     = optional(string, "AzureServices")
      default_action             = optional(string, "Deny")
      ip_rules                   = optional(list(string), [])
      virtual_network_subnet_ids = optional(list(string), [])
    }), null)
    public_network_access_enabled = optional(bool, false)
    sku                           = optional(string, "standard")
    tenant_id                     = optional(string)
    role_assignments = optional(map(object({
      role_definition_id_or_name             = string
      principal_id                           = string
      description                            = optional(string, null)
      skip_service_principal_aad_check       = optional(bool, false)
      condition                              = optional(string, null)
      condition_version                      = optional(string, null)
      delegated_managed_identity_resource_id = optional(string, null)
      principal_type                         = optional(string, null)
    })), {})
    tags = optional(map(string), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Azure Key Vault to be created for GenAI services.

- `name` - (Optional) The name of the Key Vault. If not provided, a name will be generated.
- `network_acls` - (Optional) Network access control list configuration for the Key Vault.
  - `bypass` - (Optional) Services that can bypass the network ACLs. Default is "AzureServices".
  - `default_action` - (Optional) Default action when no rule matches. Default is "Deny".
  - `ip_rules` - (Optional) List of IP addresses or CIDR blocks to allow access.
  - `virtual_network_subnet_ids` - (Optional) List of subnet resource IDs to allow access.
- `public_network_access_enabled` - (Optional) Whether public network access is enabled. Default is false.
- `sku` - (Optional) The SKU of the Key Vault. Default is "standard".
- `tenant_id` - (Optional) The tenant ID for the Key Vault. If not provided, the current tenant will be used.
- `role_assignments` - (Optional) Map of role assignments to create on the Key Vault. The map key is deliberately arbitrary to avoid issues where map keys may be unknown at plan time.
  - `role_definition_id_or_name` - The role definition ID or name to assign.
  - `principal_id` - The principal ID to assign the role to.
  - `description` - (Optional) Description of the role assignment.
  - `skip_service_principal_aad_check` - (Optional) Whether to skip AAD check for service principal.
  - `condition` - (Optional) Condition for the role assignment.
  - `condition_version` - (Optional) Version of the condition.
  - `delegated_managed_identity_resource_id` - (Optional) Resource ID of the delegated managed identity.
  - `principal_type` - (Optional) Type of the principal (User, Group, ServicePrincipal).
- `tags` - (Optional) Map of tags to assign to the Key Vault.
DESCRIPTION
}

variable "genai_storage_account_definition" {
  type = object({
    deploy                        = optional(bool, true)
    name                          = optional(string)
    enable_diagnostic_settings    = optional(bool, true)
    account_kind                  = optional(string, "StorageV2")
    account_tier                  = optional(string, "Standard")
    account_replication_type      = optional(string, "GRS")
    endpoint_types                = optional(set(string), ["blob"])
    access_tier                   = optional(string, "Hot")
    public_network_access_enabled = optional(bool, false)
    shared_access_key_enabled     = optional(bool, true)
    role_assignments = optional(map(object({
      role_definition_id_or_name             = string
      principal_id                           = string
      description                            = optional(string, null)
      skip_service_principal_aad_check       = optional(bool, false)
      condition                              = optional(string, null)
      condition_version                      = optional(string, null)
      delegated_managed_identity_resource_id = optional(string, null)
      principal_type                         = optional(string, null)
    })), {})
    tags = optional(map(string), {})

    #TODO:
    # Implement subservice passthrough here
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Azure Storage Account to be created for GenAI services.

- `deploy` - (Optional) Whether to deploy the Storage Account. Default is true.
- `name` - (Optional) The name of the Storage Account. If not provided, a name will be generated.
- `account_kind` - (Optional) The kind of storage account. Default is "StorageV2".
- `account_tier` - (Optional) The performance tier of the storage account. Default is "Standard".
- `account_replication_type` - (Optional) The replication type for the storage account. Default is "GRS".
- `endpoint_types` - (Optional) Set of endpoint types to enable. Default is ["blob"].
- `access_tier` - (Optional) The access tier for the storage account. Default is "Hot".
- `public_network_access_enabled` - (Optional) Whether public network access is enabled. Default is false.
- `shared_access_key_enabled` - (Optional) Whether shared access keys are enabled. Default is true.
- `role_assignments` - (Optional) Map of role assignments to create on the Storage Account. The map key is deliberately arbitrary to avoid issues where map keys may be unknown at plan time.
  - `role_definition_id_or_name` - The role definition ID or name to assign.
  - `principal_id` - The principal ID to assign the role to.
  - `description` - (Optional) Description of the role assignment.
  - `skip_service_principal_aad_check` - (Optional) Whether to skip AAD check for service principal.
  - `condition` - (Optional) Condition for the role assignment.
  - `condition_version` - (Optional) Version of the condition.
  - `delegated_managed_identity_resource_id` - (Optional) Resource ID of the delegated managed identity.
  - `principal_type` - (Optional) Type of the principal (User, Group, ServicePrincipal).
- `tags` - (Optional) Map of tags to assign to the Storage Account.
DESCRIPTION
}
