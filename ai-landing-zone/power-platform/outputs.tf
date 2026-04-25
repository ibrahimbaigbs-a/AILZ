# =====================================================================================================================
# Power Platform Dedicated Network Infrastructure - Outputs
# =====================================================================================================================

output "resource_group_name" {
  description = "Name of the Power Platform resource group"
  value       = azurerm_resource_group.power_platform.name
}

output "resource_group_id" {
  description = "Resource ID of the Power Platform resource group"
  value       = azurerm_resource_group.power_platform.id
}

# ---------------------------------------------------------------------------------------------------------------------
# Virtual Network Outputs
# ---------------------------------------------------------------------------------------------------------------------

output "primary_vnet_id" {
  description = "Resource ID of the primary Power Platform VNet"
  value       = module.primary_vnet.resource_id
}

output "primary_vnet_name" {
  description = "Name of the primary Power Platform VNet"
  value       = module.primary_vnet.name
}

output "primary_power_platform_subnet_id" {
  description = "Resource ID of the primary Power Platform subnet"
  value       = local.primary_power_platform_subnet_id
}

output "secondary_vnet_id" {
  description = "Resource ID of the secondary Power Platform VNet"
  value       = var.deploy_secondary_virtual_network ? module.secondary_vnet[0].resource_id : null
}

output "secondary_vnet_name" {
  description = "Name of the secondary Power Platform VNet"
  value       = var.deploy_secondary_virtual_network ? module.secondary_vnet[0].name : null
}

output "secondary_power_platform_subnet_id" {
  description = "Resource ID of the secondary Power Platform subnet"
  value       = var.deploy_secondary_virtual_network ? local.secondary_power_platform_subnet_id : null
}

# ---------------------------------------------------------------------------------------------------------------------
# Network Security Group Outputs
# ---------------------------------------------------------------------------------------------------------------------

output "primary_nsg_id" {
  description = "Resource ID of the primary NSG"
  value       = var.nsgs_definition.deploy ? module.primary_nsg[0].resource_id : null
}

output "secondary_nsg_id" {
  description = "Resource ID of the secondary NSG"
  value       = var.deploy_secondary_virtual_network && var.nsgs_definition.deploy ? module.secondary_nsg[0].resource_id : null
}

# ---------------------------------------------------------------------------------------------------------------------
# NAT Gateway Outputs
# ---------------------------------------------------------------------------------------------------------------------

output "primary_nat_gateway_id" {
  description = "Resource ID of the primary NAT Gateway"
  value       = var.nat_gateway_definition.deploy ? module.primary_nat_gateway[0].resource_id : null
}

output "primary_nat_gateway_public_ip" {
  description = "Public IP address of the primary NAT Gateway"
  value       = var.nat_gateway_definition.deploy ? azurerm_public_ip.primary_nat_gateway[0].ip_address : null
}

output "secondary_nat_gateway_id" {
  description = "Resource ID of the secondary NAT Gateway"
  value       = var.deploy_secondary_virtual_network && var.secondary_nat_gateway_definition.deploy ? module.secondary_nat_gateway[0].resource_id : null
}

output "secondary_nat_gateway_public_ip" {
  description = "Public IP address of the secondary NAT Gateway"
  value       = var.deploy_secondary_virtual_network && var.secondary_nat_gateway_definition.deploy ? azurerm_public_ip.secondary_nat_gateway[0].ip_address : null
}

# ---------------------------------------------------------------------------------------------------------------------
# Power Platform Outputs
# ---------------------------------------------------------------------------------------------------------------------

output "power_platform_subnet_bindings" {
  description = "List of subnet IDs configured for Power Platform enterprise policy"
  value       = local.power_platform_subnet_bindings
}

output "power_platform_enterprise_policy_id" {
  description = "Resource ID of the Power Platform enterprise policy"
  value       = var.power_platform_enterprise_policy_definition.deploy ? module.power_platform_enterprise_policy[0].resource_id : null
}

output "power_platform_enterprise_policy_name" {
  description = "Name of the Power Platform enterprise policy"
  value       = var.power_platform_enterprise_policy_definition.deploy ? module.power_platform_enterprise_policy[0].name : null
}

output "power_platform_enterprise_policy_principal_id" {
  description = "Principal ID of the Power Platform enterprise policy managed identity"
  value       = var.power_platform_enterprise_policy_definition.deploy ? module.power_platform_enterprise_policy[0].principal_id : null
}

output "deployment_summary" {
  description = "Summary of deployed Power Platform infrastructure"
  value = {
    resource_group             = azurerm_resource_group.power_platform.name
    primary_region             = var.primary_vnet_location
    secondary_region           = var.deploy_secondary_virtual_network ? var.secondary_vnet_location : "Not deployed"
    primary_vnet               = module.primary_vnet.name
    secondary_vnet             = var.deploy_secondary_virtual_network ? module.secondary_vnet[0].name : "Not deployed"
    primary_nat_gateway        = var.nat_gateway_definition.deploy ? local.primary_nat_gateway_name : "Not deployed"
    secondary_nat_gateway      = var.deploy_secondary_virtual_network && var.secondary_nat_gateway_definition.deploy ? local.secondary_nat_gateway_name : "Not deployed"
    nsgs_deployed              = var.nsgs_definition.deploy
    enterprise_policy_deployed = var.power_platform_enterprise_policy_definition.deploy
    caf_workload               = local.caf_naming_descriptor.workload
    caf_environment            = local.caf_naming_descriptor.environment
    caf_version                = local.caf_naming_descriptor.version
  }
}
