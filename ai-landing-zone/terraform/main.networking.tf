module "ai_lz_vnet" {
  source = "./modules/avm_res_network_virtualnetwork"

  address_space       = [var.vnet_definition.address_space]
  location            = local.primary_vnet_location
  resource_group_name = azurerm_resource_group.this.name
  ddos_protection_plan = var.vnet_definition.ddos_protection_plan_resource_id != null ? {
    id     = var.vnet_definition.ddos_protection_plan_resource_id
    enable = true
  } : null
  # Diagnostics emitted via explicit azurerm_monitor_diagnostic_setting resources
  diagnostic_settings = {}
  dns_servers = {
    dns_servers = var.vnet_definition.dns_servers
  }
  retry            = null
  enable_telemetry = var.enable_telemetry
  name             = local.vnet_name
  subnets          = local.deployed_subnets_sanitized
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.virtualNetwork, {})
  )
}

module "ai_lz_secondary_vnet" {
  source = "./modules/avm_res_network_virtualnetwork"
  count  = var.deploy_secondary_virtual_network ? 1 : 0

  address_space       = [local.secondary_vnet_address_space]
  location            = local.secondary_vnet_location
  resource_group_name = azurerm_resource_group.this.name
  ddos_protection_plan = local.secondary_vnet_ddos_plan_resource_id != null ? {
    id     = local.secondary_vnet_ddos_plan_resource_id
    enable = true
  } : null
  diagnostic_settings = {}
  dns_servers = {
    dns_servers = local.secondary_vnet_dns_servers
  }
  retry            = null
  enable_telemetry = var.enable_telemetry
  name             = local.secondary_vnet_name
  subnets          = local.secondary_deployed_subnets_sanitized
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.virtualNetwork, {})
  )
}

resource "azurerm_subnet_network_security_group_association" "primary" {
  for_each = { for subnet_name in local.primary_subnet_nsg_keys : subnet_name => subnet_name }

  subnet_id = local.primary_vnet_subnet_resource_map[each.key].resource_id
  network_security_group_id = coalesce(
    try(var.vnet_definition.subnets[each.key].network_security_group.id, null),
    module.nsgs.resource_id
  )

  depends_on = [module.nsgs, module.ai_lz_vnet]
}

resource "azurerm_subnet_network_security_group_association" "secondary" {
  for_each = var.deploy_secondary_virtual_network ? { for subnet_name in local.secondary_subnet_nsg_keys : subnet_name => subnet_name } : {}

  subnet_id = local.secondary_vnet_subnet_resource_map[each.key].resource_id
  network_security_group_id = coalesce(
    try(var.secondary_vnet_definition.subnets[each.key].network_security_group.id, null),
    local.secondary_nsg_resource_id,
    module.nsgs.resource_id
  )

  depends_on = [module.nsgs, module.secondary_nsgs, module.ai_lz_secondary_vnet]
}

resource "azurerm_subnet_route_table_association" "primary" {
  for_each = (var.flag_platform_landing_zone && var.firewall_definition.deploy && length(module.firewall_route_table) > 0) ? { for subnet_name in local.primary_subnet_route_table_keys : subnet_name => subnet_name } : {}

  subnet_id      = local.primary_vnet_subnet_resource_map[each.key].resource_id
  route_table_id = module.firewall_route_table[0].resource_id

  depends_on = [module.firewall_route_table, module.ai_lz_vnet]
}

# Application Gateway requires dedicated NSG with specific rules for V2 SKU
# Infrastructure ports 65200-65535 must be allowed from GatewayManager service tag
module "app_gateway_nsg" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "~> 0.5"

  count = var.flag_platform_landing_zone && local.app_gateway_definition.deploy ? 1 : 0

  location            = local.primary_vnet_location
  name                = "${local.app_gateway_subnet_name}-nsg"
  resource_group_name = azurerm_resource_group.this.name
  security_rules = {
    # Required: Allow inbound traffic from GatewayManager for infrastructure management
    AllowGatewayManagerInbound = {
      name                       = "AllowGatewayManagerInbound"
      priority                   = 100
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "65200-65535"
      source_address_prefix      = "GatewayManager"
      destination_address_prefix = "*"
      description                = "Required for Application Gateway V2 infrastructure management"
    }
    # Required: Allow inbound traffic from AzureLoadBalancer for health probes
    AllowAzureLoadBalancerInbound = {
      name                       = "AllowAzureLoadBalancerInbound"
      priority                   = 110
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_range     = "*"
      source_address_prefix      = "AzureLoadBalancer"
      destination_address_prefix = "*"
      description                = "Required for Application Gateway health probes"
    }
    # Allow inbound HTTP traffic from Internet
    AllowHTTPInbound = {
      name                       = "AllowHTTPInbound"
      priority                   = 120
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "80"
      source_address_prefix      = "Internet"
      destination_address_prefix = "*"
      description                = "Allow inbound HTTP traffic"
    }
    # Allow inbound HTTPS traffic from Internet
    AllowHTTPSInbound = {
      name                       = "AllowHTTPSInbound"
      priority                   = 130
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "443"
      source_address_prefix      = "Internet"
      destination_address_prefix = "*"
      description                = "Allow inbound HTTPS traffic"
    }
    # Allow all outbound traffic (Application Gateway needs to reach backends)
    AllowAllOutbound = {
      name                       = "AllowAllOutbound"
      priority                   = 100
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_range     = "*"
      source_address_prefix      = "*"
      destination_address_prefix = "*"
      description                = "Allow outbound traffic to backends"
    }
  }
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.networkSecurityGroup, {}),
    {
      Purpose = "Application Gateway V2 Infrastructure"
    }
  )

  depends_on = [azurerm_resource_group.this]
}

# Associate Application Gateway NSG with its subnet
resource "azurerm_subnet_network_security_group_association" "app_gateway" {
  count = var.flag_platform_landing_zone && local.app_gateway_definition.deploy ? 1 : 0

  subnet_id                 = module.ai_lz_vnet.subnets["AppGatewaySubnet"].resource_id
  network_security_group_id = module.app_gateway_nsg[0].resource_id

  depends_on = [module.app_gateway_nsg, module.ai_lz_vnet]
}

# Associate Bastion NSG with AzureBastionSubnet
resource "azurerm_subnet_network_security_group_association" "bastion" {
  count = var.flag_platform_landing_zone && var.bastion_definition.deploy ? 1 : 0

  subnet_id                 = module.ai_lz_vnet.subnets["AzureBastionSubnet"].resource_id
  network_security_group_id = module.bastion_nsg[0].resource_id

  depends_on = [module.bastion_nsg, module.ai_lz_vnet]
}

# Associate JumpBox NSG with JumpboxSubnet
resource "azurerm_subnet_network_security_group_association" "jumpbox" {
  count = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0

  subnet_id                 = module.ai_lz_vnet.subnets["JumpboxSubnet"].resource_id
  network_security_group_id = module.jumpbox_nsg[0].resource_id

  depends_on = [module.jumpbox_nsg, module.ai_lz_vnet]
}

# Associate PenTest NSG with PenTestSubnet
# This association is managed separately (not via primary_subnet_nsg_keys) to guarantee
# the dedicated pentest_nsg is used and not the shared agent NSG.
resource "azurerm_subnet_network_security_group_association" "pentest" {
  count = try(var.vnet_definition.subnets["PenTestSubnet"].enabled, false) ? 1 : 0

  subnet_id                 = module.ai_lz_vnet.subnets["PenTestSubnet"].resource_id
  network_security_group_id = module.pentest_nsg[0].resource_id

  depends_on = [module.pentest_nsg, module.ai_lz_vnet]
}

module "nsgs" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "~> 0.5"

  location            = local.primary_vnet_location
  name                = local.nsg_name
  resource_group_name = azurerm_resource_group.this.name
  security_rules      = local.nsg_rules
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.networkSecurityGroup, {})
  )
}

module "secondary_nsgs" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "~> 0.5"
  count   = var.deploy_secondary_virtual_network && try(var.secondary_vnet_definition.deploy, true) ? 1 : 0

  location            = local.secondary_vnet_location
  name                = local.secondary_nsg_name
  resource_group_name = azurerm_resource_group.this.name
  security_rules      = local.nsg_rules
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.networkSecurityGroup, {})
  )
}


#TODO: Add the platform landing zone flag as a secondary decision point for the hub vnet peering?
module "hub_vnet_peering" {
  source = "./modules/avm_res_network_virtualnetwork/modules/peering"
  count  = var.vnet_definition.vnet_peering_configuration.peer_vnet_resource_id != null ? 1 : 0

  allow_forwarded_traffic      = var.vnet_definition.vnet_peering_configuration.allow_forwarded_traffic
  allow_gateway_transit        = var.vnet_definition.vnet_peering_configuration.allow_gateway_transit
  allow_virtual_network_access = var.vnet_definition.vnet_peering_configuration.allow_virtual_network_access
  create_reverse_peering       = var.vnet_definition.vnet_peering_configuration.create_reverse_peering
  name                         = var.vnet_definition.vnet_peering_configuration.name != null ? var.vnet_definition.vnet_peering_configuration.name : "${local.vnet_name}-local-to-remote"
  remote_virtual_network = {
    resource_id = var.vnet_definition.vnet_peering_configuration.peer_vnet_resource_id
  }
  reverse_allow_forwarded_traffic      = var.vnet_definition.vnet_peering_configuration.reverse_allow_forwarded_traffic
  reverse_allow_gateway_transit        = var.vnet_definition.vnet_peering_configuration.reverse_allow_gateway_transit
  reverse_allow_virtual_network_access = var.vnet_definition.vnet_peering_configuration.reverse_allow_virtual_network_access
  reverse_name                         = var.vnet_definition.vnet_peering_configuration.reverse_name != null ? var.vnet_definition.vnet_peering_configuration.reverse_name : "${local.vnet_name}-remote-to-local"
  reverse_use_remote_gateways          = var.vnet_definition.vnet_peering_configuration.reverse_use_remote_gateways
  use_remote_gateways                  = var.vnet_definition.vnet_peering_configuration.use_remote_gateways
  virtual_network = {
    resource_id = module.ai_lz_vnet.resource_id
  }
}

#TODO: Add the platform landing zone flag as a secondary decision point for the vwan connection?
#peer_vwan_hub_resource_id
resource "azurerm_virtual_hub_connection" "this" {
  count = var.vnet_definition.vwan_hub_peering_configuration.peer_vwan_hub_resource_id != null ? 1 : 0

  name                      = "${local.vnet_name}-to-${basename(var.vnet_definition.vwan_hub_peering_configuration.peer_vwan_hub_resource_id)}"
  remote_virtual_network_id = module.ai_lz_vnet.resource_id
  virtual_hub_id            = var.vnet_definition.vwan_hub_peering_configuration.peer_vwan_hub_resource_id
}


module "firewall_route_table" {
  source  = "Azure/avm-res-network-routetable/azurerm"
  version = "~> 0.4"
  count   = var.flag_platform_landing_zone && var.firewall_definition.deploy ? 1 : 0

  location                      = local.primary_vnet_location
  name                          = local.route_table_name
  resource_group_name           = azurerm_resource_group.this.name
  bgp_route_propagation_enabled = true
  routes = {
    azure_firewall = {
      name                   = "default-to-firewall"
      address_prefix         = "0.0.0.0/0"
      next_hop_type          = "VirtualAppliance"
      next_hop_in_ip_address = module.firewall[0].resource.ip_configuration[0].private_ip_address
    }
  }
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.routeTable, {}),
    coalesce(var.firewall_definition.tags, {})
  )
}

module "fw_pip" {
  source  = "Azure/avm-res-network-publicipaddress/azurerm"
  version = "~> 0.2"
  count   = var.flag_platform_landing_zone ? 1 : 0

  location            = local.primary_vnet_location
  name                = "${local.firewall_name}-pip"
  resource_group_name = azurerm_resource_group.this.name
  enable_telemetry    = var.enable_telemetry
  zones               = var.firewall_definition.zones
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.publicIpAddress, {}),
    coalesce(var.firewall_definition.tags, {})
  )
}

module "firewall" {
  source  = "Azure/avm-res-network-azurefirewall/azurerm"
  version = "~> 0.4"
  count   = var.flag_platform_landing_zone && var.firewall_definition.deploy ? 1 : 0

  firewall_sku_name   = var.firewall_definition.sku
  firewall_sku_tier   = var.firewall_definition.tier
  location            = local.primary_vnet_location
  name                = local.firewall_name
  resource_group_name = azurerm_resource_group.this.name
  diagnostic_settings = {}
  enable_telemetry    = var.enable_telemetry
  firewall_ip_configuration = [
    {
      name                 = "${local.firewall_name}-ipconfig1"
      subnet_id            = module.ai_lz_vnet.subnets["AzureFirewallSubnet"].resource_id
      public_ip_address_id = module.fw_pip[0].resource_id
    }
  ]
  firewall_policy_id = try(module.firewall_policy[0].resource_id, null)
  firewall_zones     = var.firewall_definition.zones
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.azureFirewall, {}),
    coalesce(var.firewall_definition.tags, {})
  )

  # Ensure firewall is created after Public IP and destroyed before it
  # PIP replacement is handled by pre-remediation script (firewall detachment before apply)
  # Pre-remediation detects PIP replacement in terraform plan and detaches firewall before apply
  depends_on = [module.fw_pip]
}

module "firewall_policy" {
  source  = "Azure/avm-res-network-firewallpolicy/azurerm"
  version = "~> 0.3"
  count   = var.flag_platform_landing_zone && try(var.firewall_policy_definition.deploy, true) ? 1 : 0

  location            = local.primary_vnet_location
  name                = "${local.firewall_name}-policy"
  resource_group_name = azurerm_resource_group.this.name
  enable_telemetry    = var.enable_telemetry
  firewall_policy_dns = {
    proxy_enabled = try(var.firewall_policy_definition.dns_proxy_enabled, true)
  }
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.firewallPolicy, {}),
    coalesce(var.firewall_definition.tags, {})
  )
}

#TODO: add application rule collection support
module "firewall_network_rule_collection_group" {
  source  = "Azure/avm-res-network-firewallpolicy/azurerm//modules/rule_collection_groups"
  version = "~> 0.3"
  count   = var.flag_platform_landing_zone ? 1 : 0

  firewall_policy_rule_collection_group_firewall_policy_id          = module.firewall_policy[0].resource_id
  firewall_policy_rule_collection_group_name                        = local.firewall_policy_rule_collection_group_name
  firewall_policy_rule_collection_group_network_rule_collection     = local.firewall_policy_rule_collection_group_network_rule_collection
  firewall_policy_rule_collection_group_application_rule_collection = local.firewall_policy_rule_collection_group_application_rule_collection
  firewall_policy_rule_collection_group_priority                    = local.firewall_policy_rule_collection_group_priority
}


# Azure Bastion NSG with required security rules per Microsoft documentation
# https://learn.microsoft.com/en-us/azure/bastion/bastion-nsg
module "bastion_nsg" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "~> 0.5"

  count = var.flag_platform_landing_zone && var.bastion_definition.deploy ? 1 : 0

  location            = local.primary_vnet_location
  name                = "${local.bastion_name}-nsg"
  resource_group_name = azurerm_resource_group.this.name
  security_rules = {
    # INBOUND RULES - Required for Azure Bastion functionality
    AllowGatewayManagerInbound = {
      name                       = "Allow-GatewayManager-Inbound"
      priority                   = 100
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "443"
      source_address_prefix      = "GatewayManager"
      destination_address_prefix = "*"
      description                = "Allow Azure Bastion control plane traffic"
    }
    AllowInternetHTTPSInbound = {
      name                       = "Allow-Internet-HTTPS-Inbound"
      priority                   = 110
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "443"
      source_address_prefix      = "Internet"
      destination_address_prefix = "*"
      description                = "Allow HTTPS traffic from Internet for user sessions"
    }
    AllowInternetHTTPSAltInbound = {
      name                       = "Allow-Internet-HTTPS-Alt-Inbound"
      priority                   = 120
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "4443"
      source_address_prefix      = "Internet"
      destination_address_prefix = "*"
      description                = "Allow alternate HTTPS traffic from Internet"
    }
    AllowBastionHostCommunicationInbound = {
      name                       = "Allow-BastionHost-Communication-Inbound"
      priority                   = 130
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = ["8080", "5701"]
      source_address_prefix      = "VirtualNetwork"
      destination_address_prefix = "VirtualNetwork"
      description                = "Allow Bastion host-to-host communication"
    }
    AllowAzureLoadBalancerInbound = {
      name                       = "Allow-AzureLoadBalancer-Inbound"
      priority                   = 140
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "443"
      source_address_prefix      = "AzureLoadBalancer"
      destination_address_prefix = "*"
      description                = "Allow Azure Load Balancer health probes"
    }
    # OUTBOUND RULES - Required for Azure Bastion functionality
    AllowSSHRDPOutbound = {
      name                       = "Allow-SSH-RDP-Outbound"
      priority                   = 100
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_ranges    = ["22", "3389"]
      source_address_prefix      = "*"
      destination_address_prefix = "VirtualNetwork"
      description                = "Allow SSH and RDP to target VMs"
    }
    AllowAzureCloudOutbound = {
      name                       = "Allow-AzureCloud-Outbound"
      priority                   = 110
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "443"
      source_address_prefix      = "*"
      destination_address_prefix = "AzureCloud"
      description                = "Allow Azure Cloud communication"
    }
    AllowBastionHostCommunicationOutbound = {
      name                       = "Allow-BastionHost-Communication-Outbound"
      priority                   = 120
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = ["8080", "5701"]
      source_address_prefix      = "VirtualNetwork"
      destination_address_prefix = "VirtualNetwork"
      description                = "Allow Bastion host-to-host communication"
    }
    AllowGetSessionInformationOutbound = {
      name                       = "Allow-GetSessionInformation-Outbound"
      priority                   = 130
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_range     = "80"
      source_address_prefix      = "*"
      destination_address_prefix = "Internet"
      description                = "Allow session and certificate validation"
    }
  }
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.bastionNsg, {}),
    coalesce(var.bastion_definition.tags, {})
  )
}

# JumpBox NSG with defense-in-depth security rule
module "jumpbox_nsg" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "~> 0.5"

  count = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0

  location            = local.primary_vnet_location
  name                = "${local.jumpbox_subnet_name}-nsg"
  resource_group_name = azurerm_resource_group.this.name
  security_rules = {
    # Defense-in-depth: Restrict RDP access to Bastion subnet only
    AllowBastionRDPInbound = {
      name                       = "Allow-Bastion-RDP-Inbound"
      priority                   = 100
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = "3389"
      source_address_prefix      = try(var.vnet_definition.subnets["AzureBastionSubnet"].address_prefix, null) != null ? var.vnet_definition.subnets["AzureBastionSubnet"].address_prefix : cidrsubnet(var.vnet_definition.address_space, 3, 5)
      destination_address_prefix = "*"
      description                = "Allow RDP from Azure Bastion subnet only (defense-in-depth)"
    }
  }
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.jumpboxNsg, {}),
    coalesce(var.jumpvm_definition.tags, {})
  )
}

# PenTest NSG: JIT-compatible — no Firewall UDR on this subnet so JIT injects temporary
# Allow rules directly into this NSG instead of attempting Firewall DNAT rule injection.
# The DenyAllInbound rule forms the closed baseline; JIT carves time-limited opens per request.
# This resolves: JIT access request failed with reason: InvalidFirewallResource
# Reference: https://learn.microsoft.com/en-us/azure/defender-for-cloud/just-in-time-access-usage
module "pentest_nsg" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "~> 0.5"

  count = try(var.vnet_definition.subnets["PenTestSubnet"].enabled, false) ? 1 : 0

  location            = local.primary_vnet_location
  name                = coalesce(lookup(local.caf_resource_names, "penTestNsg", null), "${local.pentest_subnet_name}-nsg")
  resource_group_name = azurerm_resource_group.this.name
  security_rules = {
    # Deny all inbound traffic by default — JIT will insert time-limited Allow rules above this
    DenyAllInbound = {
      name                       = "Deny-All-Inbound"
      priority                   = 4096
      direction                  = "Inbound"
      access                     = "Deny"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_range     = "*"
      source_address_prefix      = "*"
      destination_address_prefix = "*"
      description                = "Baseline deny-all; JIT temporarily overrides per approved access request"
    }
    # Allow RFC-1918 internal traffic for pen-test tool communication within the landing zone
    AllowVNetInbound = {
      name                         = "Allow-VNet-Inbound"
      priority                     = 1000
      direction                    = "Inbound"
      access                       = "Allow"
      protocol                     = "*"
      source_port_range            = "*"
      destination_port_range       = "*"
      source_address_prefix        = "VirtualNetwork"
      destination_address_prefix   = "VirtualNetwork"
      description                  = "Allow lateral communication within the landing zone VNet for pen-test workflows"
    }
  }
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.penTestNsg, {}),
    {
      Purpose = "Pen-Test VMs — JIT-compatible NSG (no Firewall UDR)"
    }
  )
}

module "azure_bastion" {
  source  = "Azure/avm-res-network-bastionhost/azurerm"
  version = "~> 0.9"
  count   = var.flag_platform_landing_zone && var.bastion_definition.deploy ? 1 : 0

  location         = local.primary_vnet_location
  name             = local.bastion_name
  parent_id        = azurerm_resource_group.this.id
  enable_telemetry = var.enable_telemetry
  ip_configuration = {
    subnet_id = module.ai_lz_vnet.subnets["AzureBastionSubnet"].resource_id
  }
  sku = var.bastion_definition.sku
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.azureBastion, {}),
    try(local.caf_tagging_resource_overrides.bastionHost, {}),
    coalesce(var.bastion_definition.tags, {})
  )
  zones = var.bastion_definition.zones

  depends_on = [module.bastion_nsg]
}

module "private_dns_zones" {
  source   = "Azure/avm-res-network-privatednszone/azurerm"
  version  = "~> 0.4"
  for_each = var.flag_platform_landing_zone ? local.private_dns_zones : {}

  domain_name           = each.value.name
  parent_id             = azurerm_resource_group.this.id
  enable_telemetry      = var.enable_telemetry
  virtual_network_links = local.virtual_network_links

  depends_on = [module.hub_vnet_peering]
}

module "app_gateway_waf_policy" {
  source  = "Azure/avm-res-network-applicationgatewaywebapplicationfirewallpolicy/azurerm"
  version = "~> 0.2"
  count   = var.waf_policy_definition.deploy ? 1 : 0

  location            = local.primary_vnet_location
  managed_rules       = var.waf_policy_definition.managed_rules #local.web_application_firewall_managed_rules
  name                = local.web_application_firewall_policy_name
  resource_group_name = azurerm_resource_group.this.name
  enable_telemetry    = var.enable_telemetry
  policy_settings     = var.waf_policy_definition.policy_settings
}


module "application_gateway" {
  source  = "Azure/avm-res-network-applicationgateway/azurerm"
  version = "~> 0.4"
  count   = local.app_gateway_definition.deploy ? 1 : 0

  backend_address_pools = local.app_gateway_definition.backend_address_pools
  backend_http_settings = local.app_gateway_definition.backend_http_settings
  frontend_ports        = local.app_gateway_definition.frontend_ports
  gateway_ip_configuration = {
    subnet_id = module.ai_lz_vnet.subnets["AppGatewaySubnet"].resource_id
  }
  http_listeners                     = local.app_gateway_definition.http_listeners
  location                           = local.primary_vnet_location
  name                               = local.application_gateway_name
  request_routing_rules              = local.app_gateway_definition.request_routing_rules
  resource_group_name                = azurerm_resource_group.this.name
  app_gateway_waf_policy_resource_id = var.waf_policy_definition.deploy ? module.app_gateway_waf_policy[0].resource_id : null
  authentication_certificate         = local.app_gateway_definition.authentication_certificate
  autoscale_configuration            = local.app_gateway_definition.autoscale_configuration
  diagnostic_settings                = {}
  enable_telemetry                   = var.enable_telemetry
  http2_enable                       = local.app_gateway_definition.http2_enable
  probe_configurations               = local.app_gateway_definition.probe_configurations
  public_ip_name                     = "${local.application_gateway_name}-pip"
  redirect_configuration             = local.app_gateway_definition.redirect_configuration
  rewrite_rule_set                   = local.app_gateway_definition.rewrite_rule_set
  role_assignments                   = local.application_gateway_role_assignments
  sku                                = local.app_gateway_definition.sku
  ssl_certificates                   = local.app_gateway_definition.ssl_certificates
  ssl_policy                         = local.app_gateway_definition.ssl_policy
  ssl_profile                        = local.app_gateway_definition.ssl_profile
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.applicationGateway, {}),
    coalesce(local.app_gateway_definition.tags, {})
  )
  trusted_client_certificate  = local.app_gateway_definition.trusted_client_certificate
  trusted_root_certificate    = local.app_gateway_definition.trusted_root_certificate
  url_path_map_configurations = local.app_gateway_definition.url_path_map_configurations
  zones                       = local.region_zones
}

