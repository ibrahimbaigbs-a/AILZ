module "container_apps_managed_environment" {
  source  = "Azure/avm-res-app-managedenvironment/azurerm"
  version = "~> 0.3"
  count   = var.container_app_environment_definition.deploy ? 1 : 0

  location                           = local.primary_vnet_location
  name                               = local.container_app_environment_name
  resource_group_name                = azurerm_resource_group.this.name
  diagnostic_settings                = {}
  enable_telemetry                   = var.enable_telemetry
  infrastructure_resource_group_name = "rg-managed-${azurerm_resource_group.this.name}"
  infrastructure_subnet_id           = module.ai_lz_vnet.subnets["ContainerAppEnvironmentSubnet"].resource_id
  internal_load_balancer_enabled     = var.container_app_environment_definition.internal_load_balancer_enabled
  peer_authentication_enabled        = var.container_app_environment_definition.peer_authentication_enabled
  peer_traffic_encryption_enabled    = var.container_app_environment_definition.peer_traffic_encryption_enabled
  log_analytics_workspace = {
    resource_id = local.cae_log_analytics_workspace_resource_id
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = var.container_app_environment_definition.user_assigned_managed_identity_ids
  }
  role_assignments = local.container_app_environment_role_assignments
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.containerAppEnvironment, {}),
    coalesce(var.container_app_environment_definition.tags, {})
  )
  workload_profile        = var.container_app_environment_definition.workload_profile
  zone_redundancy_enabled = length(local.region_zones) > 1 ? var.container_app_environment_definition.zone_redundancy_enabled : false
}

# Container Apps Environment Private Endpoint
# Creates a private endpoint for Container Apps Environment with automatic DNS registration
resource "azurerm_private_endpoint" "container_apps_environment" {
  count               = var.flag_platform_landing_zone && var.container_app_environment_definition.deploy ? 1 : 0
  name                = lookup(local.caf_resource_names, "containerAppsPrivateEndpoint", "pe-cca-${local.caf_unique_seed}")
  location            = local.primary_vnet_location
  resource_group_name = azurerm_resource_group.this.name
  subnet_id           = module.ai_lz_vnet.subnets["PrivateEndpointsSubnet"].resource_id

  private_service_connection {
    name                           = "ccaConnection"
    private_connection_resource_id = module.container_apps_managed_environment[0].resource_id
    is_manual_connection           = false
    subresource_names              = ["managedEnvironments"]
  }

  private_dns_zone_group {
    name                 = "ccaDnsZoneGroup"
    private_dns_zone_ids = [module.private_dns_zones["container_apps_zone"].resource_id]
  }

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.privateEndpoint, {}),
    {
      Purpose = "Container Apps Environment Private Access"
    }
  )

  depends_on = [
    module.container_apps_managed_environment,
    module.private_dns_zones
  ]
}
