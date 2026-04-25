locals {
  app_gateway_default_definition = {
    authentication_certificate  = null
    autoscale_configuration     = {}
    backend_address_pools       = {}
    backend_http_settings       = {}
    deploy                      = false
    frontend_ports              = {}
    http2_enable                = true
    http_listeners              = {}
    name                        = null
    probe_configurations        = null
    redirect_configuration      = null
    request_routing_rules       = {}
    rewrite_rule_set            = null
    role_assignments            = {}
    sku                         = {}
    ssl_certificates            = null
    ssl_policy                  = null
    ssl_profile                 = null
    tags                        = {}
    trusted_client_certificate  = null
    trusted_root_certificate    = null
    url_path_map_configurations = null
  }

  app_gateway_definition = var.app_gateway_definition != null ? merge(local.app_gateway_default_definition, var.app_gateway_definition) : local.app_gateway_default_definition
}

locals {
  vnet_name = coalesce(
    try(var.vnet_definition.name, null),
    lookup(local.caf_resource_names, "virtualNetwork", null)
  )

  primary_vnet_location = coalesce(var.primary_vnet_location, var.location)

  secondary_vnet_name = coalesce(
    try(var.secondary_vnet_definition.name, null),
    lookup(local.caf_resource_names, "secondaryVirtualNetwork", null)
  )

  secondary_vnet_location              = coalesce(var.secondary_vnet_location, local.paired_region, var.location)
  secondary_vnet_address_space         = coalesce(try(var.secondary_vnet_definition.address_space, null), "192.172.0.0/22")
  secondary_vnet_dns_servers           = try(var.secondary_vnet_definition.dns_servers, [])
  secondary_vnet_ddos_plan_resource_id = try(var.secondary_vnet_definition.ddos_protection_plan_resource_id, null)

  nsg_resource_id           = module.nsgs.resource_id
  secondary_nsg_resource_id = var.deploy_secondary_virtual_network && length(module.secondary_nsgs) > 0 ? module.secondary_nsgs[0].resource_id : null
  firewall_route_table_id   = var.flag_platform_landing_zone && var.firewall_definition.deploy ? module.firewall_route_table[0].resource_id : null

  application_gateway_name = coalesce(
    try(local.app_gateway_definition.name, null),
    lookup(local.caf_resource_names, "applicationGateway", null)
  )

  application_gateway_role_assignments = merge(
    {},
    try(local.app_gateway_definition.role_assignments, {})
  )

  bastion_name = coalesce(
    try(var.bastion_definition.name, null),
    lookup(local.caf_resource_names, "azureBastion", lookup(local.caf_resource_names, "bastionHost", null))
  )

  firewall_name = coalesce(
    try(var.firewall_definition.name, null),
    lookup(local.caf_resource_names, "azureFirewall", null)
  )

  web_application_firewall_policy_name = coalesce(
    try(var.waf_policy_definition.name, null),
    lookup(local.caf_resource_names, "wafPolicy", null)
  )

  route_table_name = "${local.vnet_name}-firewall-route-table"

  private_endpoint_subnet_name = coalesce(
    try(var.vnet_definition.subnets["PrivateEndpointSubnet"].name, null),
    lookup(local.caf_resource_names, "privateEndpointSubnet", null)
  )

  # Azure Bastion and Firewall subnet names are SYSTEM-DEFINED and cannot be customized
  # per Microsoft requirements: https://learn.microsoft.com/en-us/azure/bastion/configuration-settings#subnet
  # Azure Bastion MUST use: AzureBastionSubnet
  # Azure Firewall MUST use: AzureFirewallSubnet
  azure_bastion_subnet_name  = "AzureBastionSubnet"
  azure_firewall_subnet_name = "AzureFirewallSubnet"

  jumpbox_subnet_name = coalesce(
    try(var.vnet_definition.subnets["JumpboxSubnet"].name, null),
    lookup(local.caf_resource_names, "jumpboxSubnet", null)
  )

  app_gateway_subnet_name = coalesce(
    try(var.vnet_definition.subnets["AppGatewaySubnet"].name, null),
    lookup(local.caf_resource_names, "applicationGatewaySubnet", null)
  )

  apim_subnet_name = coalesce(
    try(var.vnet_definition.subnets["APIMSubnet"].name, null),
    lookup(local.caf_resource_names, "apiManagementSubnet", null)
  )

  aca_environment_subnet_name = coalesce(
    try(var.vnet_definition.subnets["ContainerAppEnvironmentSubnet"].name, null),
    lookup(local.caf_resource_names, "acaEnvironmentSubnet", null)
  )

  devops_agents_subnet_name = coalesce(
    try(var.vnet_definition.subnets["DevOpsBuildSubnet"].name, null),
    lookup(local.caf_resource_names, "devopsAgentsSubnet", null)
  )

  ai_foundry_subnet_name = coalesce(
    try(var.vnet_definition.subnets["AIFoundrySubnet"].name, null),
    lookup(local.caf_resource_names, "aiFoundrySubnet", null)
  )

  power_platform_subnet_name = coalesce(
    try(var.vnet_definition.subnets["PowerPlatformSubnet"].name, null),
    lookup(local.caf_resource_names, "powerPlatformSubnet", null)
  )

  fabric_integration_subnet_name = coalesce(
    try(var.vnet_definition.subnets["FabricIntegrationSubnet"].name, null),
    lookup(local.caf_resource_names, "fabricIntegrationSubnet", null)
  )

  windows365_subnet_name = coalesce(
    try(var.vnet_definition.subnets["Windows365Subnet"].name, null),
    lookup(local.caf_resource_names, "windows365Subnet", null)
  )

  pentest_subnet_name = coalesce(
    try(var.vnet_definition.subnets["PenTestSubnet"].name, null),
    lookup(local.caf_resource_names, "penTestSubnet", null)
  )

  power_platform_subnet_cidr = try(var.vnet_definition.subnets["PowerPlatformSubnet"].address_prefix, null) != null ? var.vnet_definition.subnets["PowerPlatformSubnet"].address_prefix : cidrsubnet(var.vnet_definition.address_space, 4, 7)

  fabric_integration_subnet_cidr = try(var.vnet_definition.subnets["FabricIntegrationSubnet"].address_prefix, null) != null ? var.vnet_definition.subnets["FabricIntegrationSubnet"].address_prefix : cidrsubnet(var.vnet_definition.address_space, 4, 8)

  windows365_subnet_cidr = try(var.vnet_definition.subnets["Windows365Subnet"].address_prefix, null) != null ? var.vnet_definition.subnets["Windows365Subnet"].address_prefix : cidrsubnet(var.vnet_definition.address_space, 4, 9)

  pentest_subnet_cidr = try(var.vnet_definition.subnets["PenTestSubnet"].address_prefix, null) != null ? var.vnet_definition.subnets["PenTestSubnet"].address_prefix : cidrsubnet(var.vnet_definition.address_space, 4, 10)

  secondary_private_endpoint_subnet_name = coalesce(
    try(var.secondary_vnet_definition.subnets["SecondaryPrivateEndpointSubnet"].name, null),
    lookup(local.caf_resource_names, "secondaryPrivateEndpointSubnet", null)
  )

  secondary_power_platform_subnet_name = coalesce(
    try(var.secondary_vnet_definition.subnets["SecondaryPowerPlatformSubnet"].name, null),
    lookup(local.caf_resource_names, "secondaryPowerPlatformSubnet", null)
  )

  secondary_fabric_integration_subnet_name = coalesce(
    try(var.secondary_vnet_definition.subnets["SecondaryFabricIntegrationSubnet"].name, null),
    lookup(local.caf_resource_names, "secondaryFabricIntegrationSubnet", null)
  )

  secondary_private_endpoint_subnet_cidr = try(var.secondary_vnet_definition.subnets["SecondaryPrivateEndpointSubnet"].address_prefix, null) != null ? var.secondary_vnet_definition.subnets["SecondaryPrivateEndpointSubnet"].address_prefix : cidrsubnet(local.secondary_vnet_address_space, 4, 0)

  secondary_power_platform_subnet_cidr = try(var.secondary_vnet_definition.subnets["SecondaryPowerPlatformSubnet"].address_prefix, null) != null ? var.secondary_vnet_definition.subnets["SecondaryPowerPlatformSubnet"].address_prefix : cidrsubnet(local.secondary_vnet_address_space, 4, 7)

  secondary_fabric_integration_subnet_cidr = try(var.secondary_vnet_definition.subnets["SecondaryFabricIntegrationSubnet"].address_prefix, null) != null ? var.secondary_vnet_definition.subnets["SecondaryFabricIntegrationSubnet"].address_prefix : cidrsubnet(local.secondary_vnet_address_space, 4, 8)

  default_virtual_network_link = {
    alz_vnet_link = {
      vnetlinkname      = "${local.vnet_name}-link"
      vnetid            = module.ai_lz_vnet.resource_id
      autoregistration  = false
      resolution_policy = var.private_dns_zones.allow_internet_resolution_fallback == false ? "Default" : "NxDomainRedirect"
    }
  }

  subnets = {
    AzureBastionSubnet = {
      enabled          = var.flag_platform_landing_zone == true ? try(var.vnet_definition.subnets["AzureBastionSubnet"].enabled, true) : try(var.vnet_definition.subnets["AzureBastionSubnet"].enabled, false)
      name             = local.azure_bastion_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["AzureBastionSubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["AzureBastionSubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 3, 5)]
      route_table      = null
    }
    AzureFirewallSubnet = {
      enabled          = var.flag_platform_landing_zone == true ? try(var.vnet_definition.subnets["AzureFirewallSubnet"].enabled, true) : try(var.vnet_definition.subnets["AzureFirewallSubnet"].enabled, false)
      name             = local.azure_firewall_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["AzureFirewallSubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["AzureFirewallSubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 3, 4)]
      route_table      = null
    }
    JumpboxSubnet = {
      enabled          = try(var.vnet_definition.subnets["JumpboxSubnet"].enabled, true)
      name             = local.jumpbox_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["JumpboxSubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["JumpboxSubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 6)]
      route_table = local.firewall_route_table_id != null ? {
        id = local.firewall_route_table_id
      } : null
      network_security_group = {
        id = local.nsg_resource_id
      }
    }
    AppGatewaySubnet = {
      enabled          = true
      name             = local.app_gateway_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 5)]
      # Application Gateway V2 SKU cannot have user-defined routes (0.0.0.0/0)
      # Azure manages routing for AppGW V2 infrastructure communication
      route_table = null
      # Application Gateway V2 SKU requires specific NSG rules (ports 65200-65535)
      # Using dedicated NSG with proper rules instead of shared NSG
      network_security_group = null
      delegation = [{
        name = "AppGatewaySubnetDelegation"
        service_delegation = {
          name = "Microsoft.Network/applicationGateways"
        }
      }]
    }
    APIMSubnet = {
      enabled          = true
      name             = local.apim_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["APIMSubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["APIMSubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 4)]
      route_table = local.firewall_route_table_id != null ? {
        id = local.firewall_route_table_id
      } : null
      network_security_group = {
        id = local.nsg_resource_id
      }
    }
    AIFoundrySubnet = {
      enabled          = true
      name             = local.ai_foundry_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["AIFoundrySubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["AIFoundrySubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 3)]
      route_table = local.firewall_route_table_id != null ? {
        id = local.firewall_route_table_id
      } : null
      network_security_group = {
        id = local.nsg_resource_id
      }
      delegation = [{
        name = "AgentServiceDelegation"
        service_delegation = {
          name    = "Microsoft.App/environments"
          actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
        }
      }]
    }
    DevOpsBuildSubnet = {
      enabled          = true
      name             = local.devops_agents_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["DevOpsBuildSubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["DevOpsBuildSubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 2)]
      route_table = local.firewall_route_table_id != null ? {
        id = local.firewall_route_table_id
      } : null
      network_security_group = {
        id = local.nsg_resource_id
      }
    }
    ContainerAppEnvironmentSubnet = {
      delegation = [{
        name = "ContainerAppEnvironmentSubnetDelegation"
        service_delegation = {
          name = "Microsoft.App/environments"
        }
      }]
      enabled          = true
      name             = local.aca_environment_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["ContainerAppEnvironmentSubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["ContainerAppEnvironmentSubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 1)]
      route_table = local.firewall_route_table_id != null ? {
        id = local.firewall_route_table_id
      } : null
    }
    PrivateEndpointSubnet = {
      enabled          = try(var.vnet_definition.subnets["PrivateEndpointSubnet"].enabled, true)
      name             = local.private_endpoint_subnet_name
      address_prefixes = try(var.vnet_definition.subnets["PrivateEndpointSubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["PrivateEndpointSubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 0)]
      route_table      = null
      network_security_group = {
        id = local.nsg_resource_id
      }
    }
    PowerPlatformSubnet = {
      enabled          = try(var.vnet_definition.subnets["PowerPlatformSubnet"].enabled, true)
      name             = local.power_platform_subnet_name
      address_prefixes = [local.power_platform_subnet_cidr]
      route_table      = null
      network_security_group = {
        id = local.nsg_resource_id
      }
      delegation = [{
        name = "PowerPlatformDelegation"
        service_delegation = {
          name = "Microsoft.PowerPlatform/enterprisePolicies"
        }
      }]
    }
    FabricIntegrationSubnet = {
      enabled          = try(var.vnet_definition.subnets["FabricIntegrationSubnet"].enabled, true)
      name             = local.fabric_integration_subnet_name
      address_prefixes = [local.fabric_integration_subnet_cidr]
      route_table = local.firewall_route_table_id != null ? {
        id = local.firewall_route_table_id
      } : null
      network_security_group = {
        id = local.nsg_resource_id
      }
    }
    Windows365Subnet = {
      enabled          = try(var.vnet_definition.subnets["Windows365Subnet"].enabled, false)
      name             = local.windows365_subnet_name
      address_prefixes = [local.windows365_subnet_cidr]
      route_table = local.firewall_route_table_id != null ? {
        id = local.firewall_route_table_id
      } : null
      network_security_group = {
        id = local.nsg_resource_id
      }
      service_endpoints = [
        "Microsoft.Storage",
        "Microsoft.KeyVault"
      ]
    }
    # PenTestSubnet: deliberately has NO route_table attached.
    # Azure Firewall with Firewall Policy (Azure Firewall Manager) is UNSUPPORTED by JIT VM access.
    # JIT requires either (a) NSG-only mode or (b) a standalone Firewall without a Firewall Policy.
    # By omitting the UDR, JIT operates purely via NSG rule injection on this subnet's dedicated NSG,
    # resolving the "InvalidFirewallResource" error for VMs placed in this subnet.
    # Reference: https://learn.microsoft.com/en-us/azure/defender-for-cloud/just-in-time-access-usage#prerequisites
    PenTestSubnet = {
      enabled          = try(var.vnet_definition.subnets["PenTestSubnet"].enabled, false)
      name             = local.pentest_subnet_name
      address_prefixes = [local.pentest_subnet_cidr]
      # NO route_table: intentionally excluded so JIT can inject rules via NSG (not Firewall DNAT)
      route_table = null
      network_security_group = {
        id = local.nsg_resource_id
      }
    }
  }

  secondary_subnets = {
    SecondaryPrivateEndpointSubnet = {
      enabled          = try(var.secondary_vnet_definition.subnets["SecondaryPrivateEndpointSubnet"].enabled, true)
      name             = local.secondary_private_endpoint_subnet_name
      address_prefixes = [local.secondary_private_endpoint_subnet_cidr]
      route_table      = null
      network_security_group = local.secondary_nsg_resource_id != null ? {
        id = local.secondary_nsg_resource_id
      } : null
    }
    SecondaryPowerPlatformSubnet = {
      enabled          = try(var.secondary_vnet_definition.subnets["SecondaryPowerPlatformSubnet"].enabled, true)
      name             = local.secondary_power_platform_subnet_name
      address_prefixes = [local.secondary_power_platform_subnet_cidr]
      route_table      = null
      network_security_group = local.secondary_nsg_resource_id != null ? {
        id = local.secondary_nsg_resource_id
      } : null
      delegation = [{
        name = "PowerPlatformDelegation"
        service_delegation = {
          name = "Microsoft.PowerPlatform/enterprisePolicies"
        }
      }]
    }
    SecondaryFabricIntegrationSubnet = {
      enabled          = try(var.secondary_vnet_definition.subnets["SecondaryFabricIntegrationSubnet"].enabled, true)
      name             = local.secondary_fabric_integration_subnet_name
      address_prefixes = [local.secondary_fabric_integration_subnet_cidr]
      route_table      = null
      network_security_group = local.secondary_nsg_resource_id != null ? {
        id = local.secondary_nsg_resource_id
      } : null
    }
  }

  deployed_subnets = { for subnet_name, subnet in local.subnets : subnet_name => subnet if subnet.enabled }
  secondary_deployed_subnets = {
    for subnet_name, subnet in local.secondary_subnets :
    subnet_name => subnet
    if var.deploy_secondary_virtual_network && subnet.enabled
  }

  deployed_subnets_sanitized = {
    for subnet_name, subnet in local.deployed_subnets :
    subnet_name => merge(subnet, {
      route_table            = null,
      network_security_group = null,
      retry                  = null
    })
  }

  secondary_deployed_subnets_sanitized = {
    for subnet_name, subnet in local.secondary_deployed_subnets :
    subnet_name => merge(subnet, {
      route_table            = null,
      network_security_group = null,
      retry                  = null
    })
  }

  # Application Gateway subnet requires dedicated NSG and no route table (handled separately)
  # Exclude AppGatewaySubnet from general route table associations
  primary_subnet_route_table_keys = [
    for subnet_name, subnet in local.deployed_subnets :
    subnet_name
    if try(length(subnet.route_table), 0) > 0 && subnet_name != "AppGatewaySubnet"
  ]

  # Application Gateway, Bastion, and JumpBox subnets use dedicated NSG associations with specific rules
  # Exclude these from general NSG associations to prevent duplicate association conflicts
  # - AppGatewaySubnet: Uses dedicated NSG with V2 SKU-specific rules (ports 65200-65535)
  # - AzureBastionSubnet: Uses dedicated NSG with Bastion-specific rules
  # - JumpboxSubnet: Uses dedicated NSG for secure VM access
  primary_subnet_nsg_keys = [
    for subnet_name, subnet in local.deployed_subnets :
    subnet_name
    # PenTestSubnet uses its own dedicated NSG association (azurerm_subnet_network_security_group_association.pentest)
    # to prevent JIT InvalidFirewallResource errors. Exclude here to avoid duplicate association conflicts.
    if try(length(subnet.network_security_group), 0) > 0 && !contains(["AppGatewaySubnet", "AzureBastionSubnet", "JumpboxSubnet", "PenTestSubnet"], subnet_name)
  ]

  secondary_subnet_nsg_keys = [
    for subnet_name, subnet in local.secondary_deployed_subnets :
    subnet_name
    if try(length(subnet.network_security_group), 0) > 0
  ]

  primary_vnet_subnet_resource_map   = module.ai_lz_vnet.subnets
  secondary_vnet_subnet_resource_map = try(module.ai_lz_secondary_vnet[0].subnets, tomap({}))

  private_dns_zone_map = {
    key_vault_zone = {
      name = "privatelink.vaultcore.azure.net"
    }
    apim_zone = {
      name = "privatelink.azure-api.net"
    }
    cosmos_sql_zone = {
      name = "privatelink.documents.azure.com"
    }
    cosmos_mongo_zone = {
      name = "privatelink.mongo.cosmos.azure.com"
    }
    cosmos_cassandra_zone = {
      name = "privatelink.cassandra.cosmos.azure.com"
    }
    cosmos_gremlin_zone = {
      name = "privatelink.gremlin.cosmos.azure.com"
    }
    cosmos_table_zone = {
      name = "privatelink.table.cosmos.azure.com"
    }
    cosmos_analytical_zone = {
      name = "privatelink.analytics.cosmos.azure.com"
    }
    cosmos_postgres_zone = {
      name = "privatelink.postgres.cosmos.azure.com"
    }
    storage_blob_zone = {
      name = "privatelink.blob.core.windows.net"
    }
    storage_queue_zone = {
      name = "privatelink.queue.core.windows.net"
    }
    storage_table_zone = {
      name = "privatelink.table.core.windows.net"
    }
    storage_file_zone = {
      name = "privatelink.file.core.windows.net"
    }
    storage_dlfs_zone = {
      name = "privatelink.dfs.core.windows.net"
    }
    storage_web_zone = {
      name = "privatelink.web.core.windows.net"
    }
    ai_search_zone = {
      name = "privatelink.search.windows.net"
    }
    container_registry_zone = {
      name = "privatelink.azurecr.io"
    }
    app_configuration_zone = {
      name = "privatelink.azconfig.io"
    }
    ai_foundry_openai_zone = {
      name = "privatelink.openai.azure.com"
    }
    ai_foundry_ai_services_zone = {
      name = "privatelink.services.ai.azure.com"
    }
    ai_foundry_cognitive_services_zone = {
      name = "privatelink.cognitiveservices.azure.com"
    }

    # Azure Monitor Private Link Scope (AMPLS) / Application Insights private ingestion
    monitor_zone = {
      name = "privatelink.monitor.azure.com"
    }
    # Container Apps Environment
    container_apps_zone = {
      name = "privatelink.${local.primary_vnet_location}.azurecontainerapps.io"
    }
  }
  private_dns_existing_rg_resource_id_raw = try(var.private_dns_zones.existing_zones_resource_group_resource_id, null)
  private_dns_existing_rg_resource_id = (
    local.private_dns_existing_rg_resource_id_raw != null && trimspace(local.private_dns_existing_rg_resource_id_raw) != ""
    ? trimsuffix(trimspace(local.private_dns_existing_rg_resource_id_raw), "/")
    : null
  )
  private_dns_zones = var.flag_platform_landing_zone == true ? local.private_dns_zone_map : {}
  private_dns_zones_existing = (!var.flag_platform_landing_zone && local.private_dns_existing_rg_resource_id != null) ? {
    for key, value in local.private_dns_zone_map : key => {
      name        = value.name
      resource_id = "${local.private_dns_existing_rg_resource_id}/providers/Microsoft.Network/privateDnsZones/${value.name}"
    }
  } : {}

  virtual_network_links = merge(local.default_virtual_network_link, coalesce(try(var.private_dns_zones.network_links, null), {}))
}
