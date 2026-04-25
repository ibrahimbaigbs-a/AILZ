# =====================================================================================================================
# Power Platform - Local Variables
# =====================================================================================================================

locals {
  # ---------------------------------------------------------------------------------------------------------------------
  # CAF Naming - Import from main AI LZ terraform directory
  # We'll symlink or reference the CAF naming logic
  # ---------------------------------------------------------------------------------------------------------------------

  # CAF Naming Configuration
  caf_naming_descriptor = {
    prefix         = try(var.caf_naming_configuration.global.prefix, "")
    workload       = try(var.caf_naming_configuration.global.workload, "pp")
    environment    = try(var.caf_naming_configuration.global.environment, "dev")
    version        = try(var.caf_naming_configuration.global.version, "")
    location       = try(var.caf_naming_configuration.global.location, var.primary_vnet_location)
    locationCode   = try(var.caf_naming_configuration.global.locationCode, "")
    instance       = try(var.caf_naming_configuration.global.instance, "001")
    suffix         = try(var.caf_naming_configuration.global.suffix, "")
    separator      = try(var.caf_naming_configuration.global.separator, "-")
    forceLowercase = try(var.caf_naming_configuration.global.forceLowercase, true)
  }

  # Location codes mapping (simplified - extend as needed)
  location_codes = {
    westus        = "wus"
    westus2       = "wus2"
    eastus        = "eus"
    eastus2       = "eus2"
    centralus     = "cus"
    northeurope   = "neu"
    westeurope    = "weu"
    southeastasia = "sea"
    eastasia      = "ea"
  }

  # Derive location codes
  primary_location_code   = try(local.caf_naming_descriptor.locationCode, local.location_codes[var.primary_vnet_location], "wus")
  secondary_location_code = try(local.caf_naming_descriptor.locationCode, local.location_codes[var.secondary_vnet_location], "eus")

  # CAF name construction helper
  caf_name_segments = compact([
    local.caf_naming_descriptor.prefix,
    local.caf_naming_descriptor.workload,
    local.caf_naming_descriptor.environment,
    local.caf_naming_descriptor.version,
    local.primary_location_code,
    local.caf_naming_descriptor.instance
  ])

  caf_name_base = local.caf_naming_descriptor.forceLowercase ? lower(join(local.caf_naming_descriptor.separator, local.caf_name_segments)) : join(local.caf_naming_descriptor.separator, local.caf_name_segments)

  # Resource names using CAF naming
  primary_vnet_name = try(
    var.caf_naming_configuration.resources.primaryVirtualNetwork.name,
    "vnet-${local.caf_name_base}"
  )

  secondary_vnet_name = try(
    var.caf_naming_configuration.resources.secondaryVirtualNetwork.name,
    "vnet-${replace(local.caf_name_base, local.primary_location_code, local.secondary_location_code)}"
  )

  primary_nsg_name = try(
    var.caf_naming_configuration.resources.powerPlatformNsg.name,
    "nsg-pp-${local.caf_name_base}"
  )

  secondary_nsg_name = try(
    var.caf_naming_configuration.resources.secondaryPowerPlatformNsg.name,
    "nsg-pp-${replace(local.caf_name_base, local.primary_location_code, local.secondary_location_code)}"
  )

  primary_nat_gateway_name = try(
    var.caf_naming_configuration.resources.natGateway.name,
    "natgw-${local.caf_name_base}"
  )

  secondary_nat_gateway_name = try(
    var.caf_naming_configuration.resources.secondaryNatGateway.name,
    "natgw-${replace(local.caf_name_base, local.primary_location_code, local.secondary_location_code)}"
  )

  # ---------------------------------------------------------------------------------------------------------------------
  # CAF Tagging
  # ---------------------------------------------------------------------------------------------------------------------

  caf_tagging_global_tags = merge(
    var.tags,
    try(var.caf_tagging_configuration.global, {})
  )

  caf_tagging_resource_overrides = try(var.caf_tagging_configuration.resources, {})

  # ---------------------------------------------------------------------------------------------------------------------
  # Subnet Configuration
  # ---------------------------------------------------------------------------------------------------------------------

  # Primary VNet subnets
  primary_subnets = {
    for subnet_key, subnet_config in var.vnet_definition.subnets : subnet_key => {
      address_prefixes = [subnet_config.address_prefix]
      name             = subnet_key

      # NAT Gateway association
      nat_gateway = var.nat_gateway_definition.deploy && subnet_key == "PowerPlatformSubnet" ? {
        id = try(module.primary_nat_gateway[0].nat_gateway_id, null)
      } : null

      # Network security group (will be associated separately)
      network_security_group = null

      # Delegation (if specified)
      delegation = try(subnet_config.delegations, [])

      # Service endpoints
      service_endpoints = try(subnet_config.service_endpoints, [])

      # Private endpoint policies
      private_endpoint_network_policies     = try(subnet_config.private_endpoint_network_policies, "Enabled")
      private_link_service_network_policies = try(subnet_config.private_link_service_network_policies, "Enabled")
    }
    if subnet_config.enabled
  }

  # Secondary VNet subnets
  secondary_subnets = var.deploy_secondary_virtual_network ? {
    for subnet_key, subnet_config in var.secondary_vnet_definition.subnets : subnet_key => {
      address_prefixes = [subnet_config.address_prefix]
      name             = subnet_key

      # NAT Gateway association
      nat_gateway = var.secondary_nat_gateway_definition.deploy && subnet_key == "SecondaryPowerPlatformSubnet" ? {
        id = try(module.secondary_nat_gateway[0].nat_gateway_id, null)
      } : null

      # Network security group (will be associated separately)
      network_security_group = null

      # Delegation (if specified)
      delegation = try(subnet_config.delegations, [])

      # Service endpoints
      service_endpoints = try(subnet_config.service_endpoints, [])

      # Private endpoint policies
      private_endpoint_network_policies     = try(subnet_config.private_endpoint_network_policies, "Enabled")
      private_link_service_network_policies = try(subnet_config.private_link_service_network_policies, "Enabled")
    }
    if subnet_config.enabled
  } : {}

  # Subnet resource IDs
  primary_power_platform_subnet_id = "${module.primary_vnet.resource_id}/subnets/PowerPlatformSubnet"

  secondary_power_platform_subnet_id = var.deploy_secondary_virtual_network ? "${module.secondary_vnet[0].resource_id}/subnets/SecondaryPowerPlatformSubnet" : ""

  # ---------------------------------------------------------------------------------------------------------------------
  # Power Platform Enterprise Policy
  # ---------------------------------------------------------------------------------------------------------------------

  power_platform_subnet_bindings = var.power_platform_enterprise_policy_definition.deploy ? compact([
    local.primary_power_platform_subnet_id,
    var.deploy_secondary_virtual_network ? local.secondary_power_platform_subnet_id : null
  ]) : []
}
