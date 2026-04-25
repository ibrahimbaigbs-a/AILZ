# =====================================================================================================================
# Power Platform Dedicated Network Infrastructure - Main Configuration
# =====================================================================================================================
# This root module deploys DEDICATED primary and secondary virtual networks exclusively for Power Platform
# environments with Network Injection support for Copilot Studio Agents using private endpoints.
#
# IMPORTANT: This infrastructure is completely INDEPENDENT from the main AI Landing Zone deployment.
# =====================================================================================================================

terraform {
  required_version = "~> 1.9"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Resource Group
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_resource_group" "power_platform" {
  name     = var.resource_group_name
  location = var.primary_vnet_location
  tags = merge(
    var.tags,
    local.caf_tagging_global_tags
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# Primary Virtual Network (Power Platform)
# ---------------------------------------------------------------------------------------------------------------------
module "primary_vnet" {
  source = "./modules/avm_res_network_virtualnetwork"

  address_space       = [var.vnet_definition.address_space]
  location            = var.primary_vnet_location
  resource_group_name = azurerm_resource_group.power_platform.name

  ddos_protection_plan = var.vnet_definition.ddos_protection_plan_resource_id != null ? {
    id     = var.vnet_definition.ddos_protection_plan_resource_id
    enable = true
  } : null

  diagnostic_settings = {}
  dns_servers = {
    dns_servers = try(var.vnet_definition.dns_servers, [])
  }

  retry            = null
  enable_telemetry = var.enable_telemetry
  name             = local.primary_vnet_name
  subnets          = local.primary_subnets

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.primaryVirtualNetwork, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# Secondary Virtual Network (Power Platform DR)
# ---------------------------------------------------------------------------------------------------------------------
module "secondary_vnet" {
  source = "./modules/avm_res_network_virtualnetwork"
  count  = var.deploy_secondary_virtual_network ? 1 : 0

  address_space       = [var.secondary_vnet_definition.address_space]
  location            = var.secondary_vnet_location
  resource_group_name = azurerm_resource_group.power_platform.name

  ddos_protection_plan = var.secondary_vnet_definition.ddos_protection_plan_resource_id != null ? {
    id     = var.secondary_vnet_definition.ddos_protection_plan_resource_id
    enable = true
  } : null

  diagnostic_settings = {}
  dns_servers = {
    dns_servers = try(var.secondary_vnet_definition.dns_servers, [])
  }

  retry            = null
  enable_telemetry = var.enable_telemetry
  name             = local.secondary_vnet_name
  subnets          = local.secondary_subnets

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.secondaryVirtualNetwork, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# Network Security Group - Primary Power Platform Subnet
# ---------------------------------------------------------------------------------------------------------------------
module "primary_nsg" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "0.4.0"

  count = var.nsgs_definition.deploy ? 1 : 0

  location            = var.primary_vnet_location
  name                = local.primary_nsg_name
  resource_group_name = azurerm_resource_group.power_platform.name

  security_rules = {
    # Required: Allow Power Platform outbound traffic
    AllowPowerPlatformOutbound = {
      name                       = "AllowPowerPlatformOutbound"
      priority                   = 100
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = ["443", "80"]
      source_address_prefix      = "VirtualNetwork"
      destination_address_prefix = "Internet"
      description                = "Allow Power Platform outbound traffic to Azure services"
    }
    # Allow VNet-to-VNet traffic for private endpoints
    AllowVnetInbound = {
      name                       = "AllowVnetInbound"
      priority                   = 110
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_range     = "*"
      source_address_prefix      = "VirtualNetwork"
      destination_address_prefix = "VirtualNetwork"
      description                = "Allow VNet-to-VNet traffic for private endpoints"
    }
  }

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.powerPlatformNsg, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# Network Security Group - Secondary Power Platform Subnet
# ---------------------------------------------------------------------------------------------------------------------
module "secondary_nsg" {
  source  = "Azure/avm-res-network-networksecuritygroup/azurerm"
  version = "0.4.0"

  count = var.deploy_secondary_virtual_network && var.nsgs_definition.deploy ? 1 : 0

  location            = var.secondary_vnet_location
  name                = local.secondary_nsg_name
  resource_group_name = azurerm_resource_group.power_platform.name

  security_rules = {
    # Required: Allow Power Platform outbound traffic
    AllowPowerPlatformOutbound = {
      name                       = "AllowPowerPlatformOutbound"
      priority                   = 100
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = ["443", "80"]
      source_address_prefix      = "VirtualNetwork"
      destination_address_prefix = "Internet"
      description                = "Allow Power Platform outbound traffic to Azure services"
    }
    # Allow VNet-to-VNet traffic for private endpoints
    AllowVnetInbound = {
      name                       = "AllowVnetInbound"
      priority                   = 110
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_range     = "*"
      source_address_prefix      = "VirtualNetwork"
      destination_address_prefix = "VirtualNetwork"
      description                = "Allow VNet-to-VNet traffic for private endpoints"
    }
  }

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.secondaryPowerPlatformNsg, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# NSG Association - Primary Subnet
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_subnet_network_security_group_association" "primary" {
  count = var.nsgs_definition.deploy ? 1 : 0

  subnet_id                 = local.primary_power_platform_subnet_id
  network_security_group_id = module.primary_nsg[0].resource_id

  depends_on = [module.primary_nsg, module.primary_vnet]
}

# ---------------------------------------------------------------------------------------------------------------------
# NSG Association - Secondary Subnet
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_subnet_network_security_group_association" "secondary" {
  count = var.deploy_secondary_virtual_network && var.nsgs_definition.deploy ? 1 : 0

  subnet_id                 = local.secondary_power_platform_subnet_id
  network_security_group_id = module.secondary_nsg[0].resource_id

  depends_on = [module.secondary_nsg, module.secondary_vnet]
}

# ---------------------------------------------------------------------------------------------------------------------
# Azure NAT Gateway - Primary
# ---------------------------------------------------------------------------------------------------------------------
module "primary_nat_gateway" {
  source  = "Azure/avm-res-network-natgateway/azurerm"
  version = "0.2.1"

  count = var.nat_gateway_definition.deploy ? 1 : 0

  name                    = local.primary_nat_gateway_name
  resource_group_name     = azurerm_resource_group.power_platform.name
  location                = var.primary_vnet_location
  idle_timeout_in_minutes = var.nat_gateway_definition.idle_timeout_in_minutes
  zones                   = var.nat_gateway_definition.zones

  enable_telemetry = var.enable_telemetry

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.natGateway, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# Public IP for Primary NAT Gateway
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_public_ip" "primary_nat_gateway" {
  count = var.nat_gateway_definition.deploy ? 1 : 0

  name                = "${local.primary_nat_gateway_name}-pip"
  resource_group_name = azurerm_resource_group.power_platform.name
  location            = var.primary_vnet_location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.nat_gateway_definition.zones

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.natGatewayPublicIp, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# NAT Gateway Public IP Association - Primary
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_nat_gateway_public_ip_association" "primary" {
  count = var.nat_gateway_definition.deploy ? 1 : 0

  nat_gateway_id       = module.primary_nat_gateway[0].resource_id
  public_ip_address_id = azurerm_public_ip.primary_nat_gateway[0].id
}

# ---------------------------------------------------------------------------------------------------------------------
# Azure NAT Gateway - Secondary
# ---------------------------------------------------------------------------------------------------------------------
module "secondary_nat_gateway" {
  source  = "Azure/avm-res-network-natgateway/azurerm"
  version = "0.2.1"

  count = var.deploy_secondary_virtual_network && var.secondary_nat_gateway_definition.deploy ? 1 : 0

  name                    = local.secondary_nat_gateway_name
  resource_group_name     = azurerm_resource_group.power_platform.name
  location                = var.secondary_vnet_location
  idle_timeout_in_minutes = var.secondary_nat_gateway_definition.idle_timeout_in_minutes
  zones                   = var.secondary_nat_gateway_definition.zones

  enable_telemetry = var.enable_telemetry

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.secondaryNatGateway, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# Public IP for Secondary NAT Gateway
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_public_ip" "secondary_nat_gateway" {
  count = var.deploy_secondary_virtual_network && var.secondary_nat_gateway_definition.deploy ? 1 : 0

  name                = "${local.secondary_nat_gateway_name}-pip"
  resource_group_name = azurerm_resource_group.power_platform.name
  location            = var.secondary_vnet_location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.secondary_nat_gateway_definition.zones

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.secondaryNatGatewayPublicIp, {})
  )
}

# ---------------------------------------------------------------------------------------------------------------------
# NAT Gateway Public IP Association - Secondary
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_nat_gateway_public_ip_association" "secondary" {
  count = var.deploy_secondary_virtual_network && var.secondary_nat_gateway_definition.deploy ? 1 : 0

  nat_gateway_id       = module.secondary_nat_gateway[0].resource_id
  public_ip_address_id = azurerm_public_ip.secondary_nat_gateway[0].id
}

# ---------------------------------------------------------------------------------------------------------------------
# Subnet NAT Gateway Association - Primary
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_subnet_nat_gateway_association" "primary" {
  count = var.nat_gateway_definition.deploy ? 1 : 0

  subnet_id      = local.primary_power_platform_subnet_id
  nat_gateway_id = module.primary_nat_gateway[0].resource_id

  depends_on = [module.primary_nat_gateway, module.primary_vnet, azurerm_nat_gateway_public_ip_association.primary]
}

# ---------------------------------------------------------------------------------------------------------------------
# Subnet NAT Gateway Association - Secondary
# ---------------------------------------------------------------------------------------------------------------------
resource "azurerm_subnet_nat_gateway_association" "secondary" {
  count = var.deploy_secondary_virtual_network && var.secondary_nat_gateway_definition.deploy ? 1 : 0

  subnet_id      = local.secondary_power_platform_subnet_id
  nat_gateway_id = module.secondary_nat_gateway[0].resource_id

  depends_on = [module.secondary_nat_gateway, module.secondary_vnet, azurerm_nat_gateway_public_ip_association.secondary]
}

# ---------------------------------------------------------------------------------------------------------------------
# Power Platform Enterprise Policy
# ---------------------------------------------------------------------------------------------------------------------
module "power_platform_enterprise_policy" {
  source = "./modules/avm_res_power_platform_enterprise_policy"

  count = var.power_platform_enterprise_policy_definition.deploy ? 1 : 0

  name              = try(var.caf_naming_configuration.resources.powerPlatformEnterprisePolicy.name, "ppep-${local.caf_name_base}")
  location          = var.primary_vnet_location
  resource_group_id = azurerm_resource_group.power_platform.id

  # Network Injection configuration
  virtual_networks = [
    for subnet_id in local.power_platform_subnet_bindings : {
      id          = split("/subnets/", subnet_id)[0]
      subnet_name = split("/subnets/", subnet_id)[1]
    }
  ]

  # Managed Identity
  identity = {
    type = "SystemAssigned"
  }

  enable_telemetry = var.enable_telemetry

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.powerPlatformEnterprisePolicy, {})
  )

  depends_on = [
    module.primary_vnet,
    module.secondary_vnet,
    azurerm_subnet_nat_gateway_association.primary,
    azurerm_subnet_nat_gateway_association.secondary
  ]
}
