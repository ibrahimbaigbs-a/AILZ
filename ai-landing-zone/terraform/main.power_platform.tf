module "power_platform_enterprise_policy" {
  source = "./modules/avm_res_power_platform_enterprise_policy"
  count  = local.power_platform_enterprise_policy_should_deploy ? 1 : 0

  name              = local.power_platform_enterprise_policy_name
  location          = local.power_platform_enterprise_policy_location
  resource_group_id = azurerm_resource_group.this.id
  tags              = local.power_platform_enterprise_policy_tags

  identity         = local.power_platform_enterprise_policy_identity
  lockbox          = local.power_platform_enterprise_policy_lockbox
  encryption       = local.power_platform_enterprise_policy_encryption
  virtual_networks = local.power_platform_enterprise_policy_virtual_networks

  enable_telemetry = var.enable_telemetry
  user_agent       = local.avm_azapi_header

  # Ensure VNets and subnets are fully created before deploying Power Platform Enterprise Policy
  depends_on = [
    module.ai_lz_vnet,
    module.ai_lz_secondary_vnet
  ]
}
