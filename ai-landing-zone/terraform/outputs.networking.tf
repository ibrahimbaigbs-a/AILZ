output "virtual_network_resource_id" {
  description = "Primary virtual network resource ID."
  value       = module.ai_lz_vnet.resource_id
}

output "subnets" {
  description = "A map of the deployed subnets in the AI PTN LZA."
  value       = local.deployed_subnets
}

output "networking_extension_resource_ids" {
  description = "Secondary virtual network and dedicated subnet resource identifiers."
  value = {
    secondary_virtual_network_resource_id           = var.deploy_secondary_virtual_network ? module.ai_lz_secondary_vnet[0].resource_id : ""
    power_platform_subnet_resource_id               = "${module.ai_lz_vnet.resource_id}/subnets/${local.power_platform_subnet_name}"
    fabric_integration_subnet_resource_id           = "${module.ai_lz_vnet.resource_id}/subnets/${local.fabric_integration_subnet_name}"
    secondary_power_platform_subnet_resource_id     = var.deploy_secondary_virtual_network ? "${module.ai_lz_secondary_vnet[0].resource_id}/subnets/${local.secondary_power_platform_subnet_name}" : ""
    secondary_fabric_integration_subnet_resource_id = var.deploy_secondary_virtual_network ? "${module.ai_lz_secondary_vnet[0].resource_id}/subnets/${local.secondary_fabric_integration_subnet_name}" : ""
    secondary_private_endpoint_subnet_resource_id   = var.deploy_secondary_virtual_network ? "${module.ai_lz_secondary_vnet[0].resource_id}/subnets/${local.secondary_private_endpoint_subnet_name}" : ""
  }
}
