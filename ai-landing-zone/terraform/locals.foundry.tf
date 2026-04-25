locals {
  ai_foundry_name = coalesce(
    try(var.ai_foundry_definition.name, null),
    lookup(local.caf_resource_names, "aiFoundryAccount", format("ai-foundry-%s", local.caf_unique_seed))
  )

  ai_foundry_default_project_name = lookup(local.caf_resource_names, "aiFoundryProject", format("ai-foundry-project-%s", local.caf_unique_seed))

  ai_foundry_default_project_connections_ready = (
    try(local.ks_ai_search_resource_id, null) != null &&
    try(module.storage_account[0].resource_id, null) != null &&
    try(module.cosmosdb[0].resource_id, null) != null
  )

  ai_foundry_ai_search_connection_resource_id       = try(local.ks_ai_search_resource_id, null)
  ai_foundry_storage_account_connection_resource_id = try(module.storage_account[0].resource_id, null)
  ai_foundry_cosmosdb_connection_resource_id        = try(module.cosmosdb[0].resource_id, null)

  ai_foundry_default_ai_projects = {
    default = {
      name         = local.ai_foundry_default_project_name
      display_name = "Default"
      description  = "Default Azure AI Foundry project (auto-created)."

      # Only enable connection creation when all required resources exist.
      create_project_connections = local.ai_foundry_default_project_connections_ready

      ai_search_connection = {
        existing_resource_id = local.ai_foundry_ai_search_connection_resource_id
      }
      storage_account_connection = {
        existing_resource_id = local.ai_foundry_storage_account_connection_resource_id
      }
      cosmos_db_connection = {
        existing_resource_id = local.ai_foundry_cosmosdb_connection_resource_id
      }
    }
  }

  ai_foundry_effective_ai_projects = (
    try(var.ai_foundry_definition.ai_projects, null) != null && length(var.ai_foundry_definition.ai_projects) > 0
    ? var.ai_foundry_definition.ai_projects
    : local.ai_foundry_default_ai_projects
  )

  # Embedding model configuration and region verification
  # Regions supporting text-embedding-3-large as of Nov 2025
  embedding_model_supported_regions = [
    "eastus", "eastus2", "westus", "westus3", "northcentralus", "southcentralus",
    "westeurope", "northeurope", "uksouth", "francecentral", "germanywestcentral",
    "switzerlandnorth", "norwayeast", "swedencentral",
    "australiaeast", "japaneast", "koreacentral", "southeastasia", "eastasia",
    "canadacentral", "brazilsouth", "southafricanorth", "uaenorth", "qatarcentral"
  ]

  # Regions supporting gpt-5.2 as of Feb 2026
  gpt52_model_supported_regions = [
    "eastus", "eastus2", "westus", "westus3", "northcentralus", "southcentralus",
    "westeurope", "northeurope", "uksouth", "swedencentral",
    "australiaeast", "japaneast", "canadacentral"
  ]

  embedding_model_enabled = try(
    var.ai_foundry_definition.ai_model_deployments != null &&
    length(var.ai_foundry_definition.ai_model_deployments) > 0 &&
    contains(keys(var.ai_foundry_definition.ai_model_deployments), "embedding"),
    false
  )

  embedding_model_region_supported = contains(
    local.embedding_model_supported_regions,
    lower(local.primary_vnet_location)
  )

  gpt52_model_enabled = try(
    var.ai_foundry_definition.ai_model_deployments != null &&
    length(var.ai_foundry_definition.ai_model_deployments) > 0 &&
    contains(keys(var.ai_foundry_definition.ai_model_deployments), "gpt_52"),
    false
  )

  gpt52_model_region_supported = contains(
    local.gpt52_model_supported_regions,
    lower(local.primary_vnet_location)
  )

  # Filter out models if region doesn't support them (embedding and gpt-5.2)
  ai_model_deployments_after_embedding = local.embedding_model_enabled && !local.embedding_model_region_supported ? {
    for k, v in var.ai_foundry_definition.ai_model_deployments : k => v
    if k != "embedding"
  } : try(var.ai_foundry_definition.ai_model_deployments, {})

  ai_model_deployments_filtered = local.gpt52_model_enabled && !local.gpt52_model_region_supported ? {
    for k, v in local.ai_model_deployments_after_embedding : k => v
    if k != "gpt_52"
  } : local.ai_model_deployments_after_embedding

  fabric_capacity_deploy               = try(var.fabric_capacity_definition.deploy, false)
  fabric_capacity_existing_resource_id = try(var.fabric_capacity_definition.existing_resource_id, null)
  fabric_capacity_should_deploy        = local.fabric_capacity_deploy && local.fabric_capacity_existing_resource_id == null
  fabric_capacity_name = coalesce(
    try(var.fabric_capacity_definition.name, null),
    lookup(local.caf_resource_names, "fabricCapacity", format("fabric-capacity-%s", local.caf_unique_seed))
  )
  fabric_capacity_location = coalesce(
    var.fabric_capacity_location,
    try(var.fabric_capacity_definition.location, null),
    var.location
  )
  fabric_capacity_sku = merge(
    {
      name = "F8"
      tier = "Fabric"
    },
    try(var.fabric_capacity_definition.sku, {})
  )
  fabric_capacity_administration_members = try(var.fabric_capacity_definition.administration.members, [])
  fabric_capacity_tags = merge(
    lookup(local.caf_resource_tags, "fabricCapacity", local.caf_tagging_global_tags),
    try(var.fabric_capacity_definition.tags, {})
  )
  foundry_ai_foundry = merge(
    var.ai_foundry_definition.ai_foundry, {
      name = local.ai_foundry_name
      network_injections = [{
        scenario                   = "agent"
        subnetArmId                = module.ai_lz_vnet.subnets["AIFoundrySubnet"].resource_id
        useMicrosoftManagedNetwork = false
      }]
      private_dns_zone_resource_ids = [
        (var.flag_platform_landing_zone ? module.private_dns_zones.ai_foundry_openai_zone.resource_id : local.private_dns_zones_existing.ai_foundry_openai_zone.resource_id),
        (var.flag_platform_landing_zone ? module.private_dns_zones.ai_foundry_ai_services_zone.resource_id : local.private_dns_zones_existing.ai_foundry_ai_services_zone.resource_id),
        (var.flag_platform_landing_zone ? module.private_dns_zones.ai_foundry_cognitive_services_zone.resource_id : local.private_dns_zones_existing.ai_foundry_cognitive_services_zone.resource_id)
      ]
    }
  )
  foundry_ai_search_definition = { for key, value in var.ai_foundry_definition.ai_search_definition : key => merge(
    var.ai_foundry_definition.ai_search_definition[key], {
      private_dns_zone_resource_id = var.flag_platform_landing_zone ? module.private_dns_zones.ai_search_zone.resource_id : local.private_dns_zones_existing.ai_search_zone.resource_id
    }
  ) }
  foundry_cosmosdb_definition = { for key, value in var.ai_foundry_definition.cosmosdb_definition : key => merge(
    var.ai_foundry_definition.cosmosdb_definition[key], {
      private_dns_zone_resource_id = var.flag_platform_landing_zone ? module.private_dns_zones.cosmos_sql_zone.resource_id : local.private_dns_zones_existing.cosmos_sql_zone.resource_id
    }
  ) }
  foundry_key_vault_definition = { for key, value in var.ai_foundry_definition.key_vault_definition : key => merge(
    var.ai_foundry_definition.key_vault_definition[key], {
      private_dns_zone_resource_id = var.flag_platform_landing_zone ? module.private_dns_zones.key_vault_zone.resource_id : local.private_dns_zones_existing.key_vault_zone.resource_id
    }
  ) }
  foundry_storage_account_definition = { for key, value in var.ai_foundry_definition.storage_account_definition : key => merge(
    var.ai_foundry_definition.storage_account_definition[key], {
      endpoints = {
        for ek, ev in value.endpoints :
        ek => {
          private_dns_zone_resource_id = var.flag_platform_landing_zone ? module.private_dns_zones["storage_${lower(ek)}_zone"].resource_id : local.private_dns_zones_existing["storage_${lower(ek)}_zone"].resource_id
          type                         = lower(ek)
        }
      }
    }
  ) }
  ai_foundry_identity_count       = try(length(data.external.ai_foundry_identity), 0)
  ai_foundry_identity_result      = local.ai_foundry_identity_count > 0 ? try(data.external.ai_foundry_identity[0].result, {}) : {}
  ai_foundry_principal_id         = try(local.ai_foundry_identity_result.principal_id, null)
  ai_foundry_identity_error       = try(local.ai_foundry_identity_result.error, null)
  ai_foundry_storage_definitions  = try(var.ai_foundry_definition.storage_account_definition, {})
  ai_foundry_storage_account_keys = keys(local.ai_foundry_storage_definitions)
  ai_foundry_has_storage_accounts = length(local.ai_foundry_storage_account_keys) > 0
  ai_foundry_primary_storage_key  = local.ai_foundry_has_storage_accounts ? local.ai_foundry_storage_account_keys[0] : null
  ai_foundry_primary_storage_id   = local.ai_foundry_primary_storage_key != null ? try(module.foundry_ptn.storage_account_id[local.ai_foundry_primary_storage_key], null) : null
  ai_foundry_should_deploy        = try(var.ai_foundry_definition.deploy, true)
  # RBAC assignment toggle - allows skipping role assignments while deploying infrastructure
  ai_foundry_rbac_enabled = var.enable_ai_foundry_rbac_assignments && local.ai_foundry_should_deploy
}

