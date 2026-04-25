#TODO: Come up with a standard set of NSG rules for the AI ALZ. This is a starting point.
locals {
  base_nsg_rules = {
    "rule01" = {
      name                         = "Allow-RFC-1918-Any"
      access                       = "Allow"
      destination_address_prefixes = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
      destination_port_range       = "*"
      direction                    = "Outbound"
      priority                     = 100
      protocol                     = "*"
      source_address_prefixes      = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
      source_port_range            = "*"
    }
    # FIX #3: NSG rules for Entra ID authentication (AAD Login extension)
    # Required for JumpBox VMs to join Entra ID domain
    # Prevents AAD Join failures with status code -2145648526
    "aad_outbound" = {
      name                       = "Allow-EntraID-Outbound"
      access                     = "Allow"
      destination_address_prefix = "AzureActiveDirectory"
      destination_port_range     = "443"
      direction                  = "Outbound"
      priority                   = 150
      protocol                   = "Tcp"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
      description                = "Required for AAD Login extension to join VMs to Entra ID (login.microsoftonline.com, graph.microsoft.com)"
    }
    "azure_cloud_outbound" = {
      name                       = "Allow-AzureCloud-Outbound"
      access                     = "Allow"
      destination_address_prefix = "AzureCloud"
      destination_port_range     = "443"
      direction                  = "Outbound"
      priority                   = 160
      protocol                   = "Tcp"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
      description                = "Required for Azure platform services, VM extensions, and Windows Update"
    }
    "internet_outbound" = {
      name                       = "Allow-Internet-Outbound"
      access                     = "Allow"
      destination_address_prefix = "Internet"
      destination_port_ranges    = ["80", "443"]
      direction                  = "Outbound"
      priority                   = 170
      protocol                   = "Tcp"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
      description                = "Required for Windows Update, NTP, and certificate revocation checks (CRL/OCSP)"
    }
    "dns_outbound" = {
      name                       = "Allow-AzureDNS-Outbound"
      access                     = "Allow"
      destination_address_prefix = "168.63.129.16"
      destination_port_range     = "53"
      direction                  = "Outbound"
      priority                   = 140
      protocol                   = "Udp"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
      description                = "Required for DNS resolution of Entra ID endpoints via Azure DNS resolver"
    }
    "ntp_outbound" = {
      name                       = "Allow-NTP-Outbound"
      access                     = "Allow"
      destination_address_prefix = "Internet"
      destination_port_range     = "123"
      direction                  = "Outbound"
      priority                   = 180
      protocol                   = "Udp"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
      description                = "Required for Windows time synchronization for Kerberos authentication (time.windows.com)"
    }
    "appgw_rule01" = {
      name                         = "Allow-AppGW_Management"
      access                       = "Allow"
      destination_address_prefixes = try(var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 5)]
      destination_port_range       = "65200-65535"
      direction                    = "Inbound"
      priority                     = 110
      protocol                     = "*"
      source_address_prefix        = "Internet"
      source_port_range            = "*"
    }
    "appgw_rule02" = {
      name                         = "Allow-AppGW_Web"
      access                       = "Allow"
      destination_address_prefixes = try(var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 5)]
      destination_port_ranges      = ["80", "443"]
      direction                    = "Inbound"
      priority                     = 120
      protocol                     = "Tcp"
      source_address_prefix        = "*"
      source_port_range            = "*"
    }
    "appgw_rule03" = {
      name                         = "Allow-AppGW_LoadBalancer"
      access                       = "Allow"
      destination_address_prefixes = try(var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix, null) != null ? [var.vnet_definition.subnets["AppGatewaySubnet"].address_prefix] : [cidrsubnet(var.vnet_definition.address_space, 4, 5)]
      destination_port_range       = "*"
      direction                    = "Inbound"
      priority                     = 4000
      protocol                     = "*"
      source_address_prefix        = "AzureLoadBalancer"
      source_port_range            = "*"
    }

  }
  nsg_name = coalesce(
    try(var.nsgs_definition.name, null),
    lookup(local.caf_resource_names, "agentNsg", format("nsg-%s", local.caf_unique_seed))
  )
  secondary_nsg_name = coalesce(
    lookup(local.caf_resource_names, "secondaryAgentNsg", null),
    format("%s-dr", local.nsg_name)
  )

  # Merge base NSG rules with user-defined rules
  nsg_rules = merge(
    local.base_nsg_rules,
    try(var.nsgs_definition.security_rules, {})
  )
}
