module "foundry_ptn" {
  source = "./modules/avm_ptn_aiml_ai_foundry"

  #configure the base resource
  base_name                  = coalesce(var.name_prefix, "foundry")
  location                   = local.primary_vnet_location
  resource_group_resource_id = azurerm_resource_group.this.id
  #pass through the resource definitions
  ai_foundry                          = local.foundry_ai_foundry
  ai_model_deployments                = local.ai_model_deployments_filtered # Use filtered deployments based on region support
  ai_projects                         = local.ai_foundry_effective_ai_projects
  ai_search_definition                = local.foundry_ai_search_definition
  cosmosdb_definition                 = local.foundry_cosmosdb_definition
  create_byor                         = var.ai_foundry_definition.create_byor
  create_private_endpoints            = true
  enable_telemetry                    = var.enable_telemetry
  key_vault_definition                = local.foundry_key_vault_definition
  law_definition                      = var.ai_foundry_definition.law_definition
  private_endpoint_subnet_resource_id = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id
  storage_account_definition          = local.foundry_storage_account_definition
  private_endpoint_wait_seconds       = var.ai_foundry_identity_wait_seconds
  app_insights_frontend_id            = local.app_insights_frontend_id
  key_vault_id                        = module.avm_res_keyvault_vault.resource_id

  depends_on = [
    azapi_resource_action.purge_ai_foundry,
    time_sleep.ai_search_deployment_complete
  ]
}

module "fabric_capacity" {
  source = "./modules/avm_res_fabric_capacity"
  count  = local.fabric_capacity_should_deploy ? 1 : 0

  name              = local.fabric_capacity_name
  location          = local.fabric_capacity_location
  resource_group_id = azurerm_resource_group.this.id
  sku = {
    name = local.fabric_capacity_sku.name
    tier = coalesce(local.fabric_capacity_sku.tier, "Fabric")
  }
  administration_members = local.fabric_capacity_administration_members
  tags                   = local.fabric_capacity_tags
  enable_telemetry       = var.enable_telemetry
  user_agent             = var.enable_telemetry ? local.avm_azapi_header : null
}

resource "azapi_resource_action" "purge_ai_foundry" {
  count = var.ai_foundry_definition.purge_on_destroy ? 1 : 0

  method      = "DELETE"
  resource_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.CognitiveServices/locations/${azurerm_resource_group.this.location}/resourceGroups/${azurerm_resource_group.this.name}/deletedAccounts/${local.ai_foundry_name}"
  type        = "Microsoft.Resources/resourceGroups/deletedAccounts@2021-04-30"
  when        = "destroy"

  depends_on = [time_sleep.purge_ai_foundry_cooldown]
}

resource "time_sleep" "purge_ai_foundry_cooldown" {
  count = var.ai_foundry_definition.purge_on_destroy ? 1 : 0

  destroy_duration = "900s" # 10m

  depends_on = [module.ai_lz_vnet]
}
