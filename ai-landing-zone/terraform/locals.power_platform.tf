locals {
  power_platform_enterprise_policy_deploy               = try(var.power_platform_enterprise_policy_definition.deploy, false)
  power_platform_enterprise_policy_existing_resource_id = try(var.power_platform_enterprise_policy_definition.existing_resource_id, null)
  power_platform_enterprise_policy_should_deploy        = local.power_platform_enterprise_policy_deploy && local.power_platform_enterprise_policy_existing_resource_id == null

  power_platform_enterprise_policy_name = coalesce(
    try(var.power_platform_enterprise_policy_definition.name, null),
    lookup(local.caf_resource_names, "powerPlatformEnterprisePolicy", format("ppep-%s", local.caf_unique_seed))
  )

  power_platform_enterprise_policy_location = coalesce(
    var.power_platform_location,
    try(var.power_platform_enterprise_policy_definition.location, null),
    "unitedstates" # Default to unitedstates geography if no location specified
  )

  power_platform_enterprise_policy_tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.powerPlatformEnterprisePolicy, {}),
    coalesce(try(var.power_platform_enterprise_policy_definition.tags, null), {})
  )

  power_platform_enterprise_policy_identity = {
    type = coalesce(
      try(var.power_platform_enterprise_policy_definition.identity.type, null),
      "SystemAssigned"
    )
  }

  power_platform_enterprise_policy_lockbox    = try(var.power_platform_enterprise_policy_definition.lockbox, null)
  power_platform_enterprise_policy_encryption = try(var.power_platform_enterprise_policy_definition.encryption, null)

  power_platform_enterprise_policy_user_virtual_networks = coalesce(
    try(var.power_platform_enterprise_policy_definition.virtual_networks, null),
    []
  )

  power_platform_enterprise_policy_primary_binding = length(local.power_platform_subnet_name) > 0 ? {
    id          = module.ai_lz_vnet.resource_id
    subnet_name = local.power_platform_subnet_name
  } : null

  power_platform_enterprise_policy_secondary_binding = var.deploy_secondary_virtual_network && length(local.secondary_power_platform_subnet_name) > 0 ? {
    id          = module.ai_lz_secondary_vnet[0].resource_id
    subnet_name = local.secondary_power_platform_subnet_name
  } : null

  # Filter out null values for bindings
  power_platform_enterprise_policy_default_bindings = [
    for binding in [
      local.power_platform_enterprise_policy_primary_binding,
      local.power_platform_enterprise_policy_secondary_binding
    ] : binding if binding != null
  ]

  power_platform_enterprise_policy_user_binding_keys = [
    for vn in local.power_platform_enterprise_policy_user_virtual_networks :
    lower(format("%s|%s", trimspace(vn.id), vn.subnet_name))
  ]

  power_platform_enterprise_policy_primary_key = local.power_platform_enterprise_policy_primary_binding == null ? null : lower(format(
    "%s|%s",
    trimspace(local.power_platform_enterprise_policy_primary_binding.id),
    local.power_platform_enterprise_policy_primary_binding.subnet_name
  ))

  power_platform_enterprise_policy_secondary_key = local.power_platform_enterprise_policy_secondary_binding == null ? null : lower(format(
    "%s|%s",
    trimspace(local.power_platform_enterprise_policy_secondary_binding.id),
    local.power_platform_enterprise_policy_secondary_binding.subnet_name
  ))

  power_platform_enterprise_policy_virtual_networks = concat(
    local.power_platform_enterprise_policy_user_virtual_networks,
    local.power_platform_enterprise_policy_primary_binding == null || contains(local.power_platform_enterprise_policy_user_binding_keys, local.power_platform_enterprise_policy_primary_key)
    ? []
    : [local.power_platform_enterprise_policy_primary_binding],
    local.power_platform_enterprise_policy_secondary_binding == null || contains(local.power_platform_enterprise_policy_user_binding_keys, local.power_platform_enterprise_policy_secondary_key)
    ? []
    : [local.power_platform_enterprise_policy_secondary_binding]
  )

  power_platform_enterprise_policy_existing_id_segments = local.power_platform_enterprise_policy_existing_resource_id != null ? split("/", trim(local.power_platform_enterprise_policy_existing_resource_id, "/")) : []

  power_platform_enterprise_policy_existing_name = length(local.power_platform_enterprise_policy_existing_id_segments) > 0 ? element(
    local.power_platform_enterprise_policy_existing_id_segments,
    length(local.power_platform_enterprise_policy_existing_id_segments) - 1
  ) : null

  power_platform_enterprise_policy_existing_resource_group_index = length(local.power_platform_enterprise_policy_existing_id_segments) > 0 ? try(
    index(local.power_platform_enterprise_policy_existing_id_segments, "resourceGroups"),
    -1
  ) : -1

  power_platform_enterprise_policy_existing_resource_group = local.power_platform_enterprise_policy_existing_resource_group_index >= 0 ? try(
    element(
      local.power_platform_enterprise_policy_existing_id_segments,
      local.power_platform_enterprise_policy_existing_resource_group_index + 1
    ),
    null
  ) : null
}
