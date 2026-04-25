module "log_analytics_workspace" {
  source  = "Azure/avm-res-operationalinsights-workspace/azurerm"
  version = "~> 0.4"
  count   = var.law_definition.resource_id == null ? 1 : 0

  location                                  = azurerm_resource_group.this.location
  name                                      = local.log_analytics_workspace_name
  resource_group_name                       = azurerm_resource_group.this.name
  enable_telemetry                          = var.enable_telemetry
  log_analytics_workspace_retention_in_days = var.law_definition.retention
  log_analytics_workspace_sku               = var.law_definition.sku
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.logAnalyticsWorkspace, {}),
    coalesce(var.law_definition.tags, {})
  )
}

module "application_insights" {
  source   = "Azure/avm-res-insights-component/azurerm"
  version  = "~> 0.2"
  for_each = var.law_definition.resource_id == null ? { for k, v in var.app_insights_definitions : k => v if v.deploy } : {}

  location            = azurerm_resource_group.this.location
  name                = coalesce(each.value.name, format("%s-%s", local.application_insights_name_base, each.key))
  resource_group_name = azurerm_resource_group.this.name
  enable_telemetry    = var.enable_telemetry

  application_type              = each.value.application_type
  workspace_id                  = module.log_analytics_workspace[0].resource_id
  retention_in_days             = each.value.retention_in_days
  daily_data_cap_in_gb          = each.value.daily_data_cap_in_gb
  sampling_percentage           = each.value.sampling_percentage
  disable_ip_masking            = each.value.disable_ip_masking
  local_authentication_disabled = each.value.local_authentication_disabled

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.applicationInsights, {}),
    coalesce(each.value.tags, {}),
    { "app-insights-type" = each.key } # Tag to identify frontend vs backend
  )

  depends_on = [module.log_analytics_workspace]
}

# =====================================================================================================================
# Azure Monitor Private Link Scope (AMPLS)
# Enables private ingestion for Application Insights (frontend and/or backend) via Private Endpoint
# AMPLS is created if at least one App Insights instance is enabled
# =====================================================================================================================

resource "azurerm_monitor_private_link_scope" "this" {
  # Create AMPLS if enabled AND at least one App Insights instance is deployed
  count = var.enable_azure_monitor_private_link_scope && var.law_definition.resource_id == null && (try(var.app_insights_definitions["backend"].deploy, false) || try(var.app_insights_definitions["frontend"].deploy, false)) ? 1 : 0

  name                = lookup(local.caf_resource_names, "monitorPrivateLinkScope", format("ampls-%s", local.caf_unique_seed))
  resource_group_name = azurerm_resource_group.this.name

  # CRITICAL: Explicitly set access modes to Open so that:
  # 1. AI Foundry portal Tracing page can query App Insights data from the browser
  # 2. Ingestion from services outside the VNet (e.g., AI Foundry backend) works
  # Default is 'Open' but explicit is better for clarity and parity with Bicep.
  ingestion_access_mode = "Open"
  query_access_mode     = "Open"

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.azureMonitorPrivateLinkScope, {}),
    { "monitoring-scope" = "private-link" }
  )
}

resource "azurerm_monitor_private_link_scoped_service" "backend_app_insights" {
  # Only create if AMPLS exists AND backend App Insights is deployed
  count = length(azurerm_monitor_private_link_scope.this) > 0 && try(var.app_insights_definitions["backend"].deploy, false) ? 1 : 0

  name                = "backend-appinsights"
  resource_group_name = azurerm_resource_group.this.name
  scope_name          = azurerm_monitor_private_link_scope.this[0].name
  linked_resource_id  = module.application_insights["backend"].resource_id
}

resource "azurerm_monitor_private_link_scoped_service" "frontend_app_insights" {
  count = length(azurerm_monitor_private_link_scope.this) > 0 && try(var.app_insights_definitions["frontend"].deploy, false) ? 1 : 0

  name                = "frontend-appinsights"
  resource_group_name = azurerm_resource_group.this.name
  scope_name          = azurerm_monitor_private_link_scope.this[0].name
  linked_resource_id  = module.application_insights["frontend"].resource_id
}

resource "azurerm_monitor_private_link_scoped_service" "log_analytics" {
  count = length(azurerm_monitor_private_link_scope.this) > 0 && var.law_definition.resource_id == null ? 1 : 0

  name                = "log-analytics"
  resource_group_name = azurerm_resource_group.this.name
  scope_name          = azurerm_monitor_private_link_scope.this[0].name
  linked_resource_id  = module.log_analytics_workspace[0].resource_id
}

resource "azurerm_private_endpoint" "azure_monitor" {
  count = length(azurerm_monitor_private_link_scope.this) > 0 ? 1 : 0

  name                = format("pe-%s", azurerm_monitor_private_link_scope.this[0].name)
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  subnet_id           = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id

  private_service_connection {
    name                           = format("psc-%s", azurerm_monitor_private_link_scope.this[0].name)
    is_manual_connection           = false
    private_connection_resource_id = azurerm_monitor_private_link_scope.this[0].id
    subresource_names              = ["azuremonitor"]
  }

  private_dns_zone_group {
    name = "default"
    private_dns_zone_ids = [
      (var.flag_platform_landing_zone ? module.private_dns_zones.monitor_zone.resource_id : local.private_dns_zones_existing.monitor_zone.resource_id)
    ]
  }

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.privateEndpoint, {}),
    { "private-link" = "azure-monitor" }
  )

  depends_on = [
    module.hub_vnet_peering,
    module.private_dns_zones,
    module.ai_lz_vnet,
    module.application_insights,
    module.log_analytics_workspace
  ]
}

# =====================================================================================================================
# Network Security Perimeter (NSP) for Log Analytics Workspace
# Provides granular public network access control following Zero Trust principles
# =====================================================================================================================
# Reference: https://learn.microsoft.com/en-us/azure/private-link/network-security-perimeter-concepts
# NSP complements AMPLS by controlling public network access with IP/subscription-based rules
# Deploy in Transition mode first to analyze access patterns, then enforce rules gradually

resource "azurerm_network_security_perimeter" "law" {
  count = var.enable_network_security_perimeter && var.law_definition.resource_id == null ? 1 : 0

  name                = lookup(local.caf_resource_names, "networkSecurityPerimeter", format("nsp-%s", local.caf_unique_seed))
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.networkSecurityPerimeter, {}),
    coalesce(var.network_security_perimeter_config.tags, {})
  )
}

# NSP Profile with access rules
resource "azurerm_network_security_perimeter_profile" "law" {
  count = var.enable_network_security_perimeter && var.law_definition.resource_id == null ? 1 : 0

  name                          = "default-profile"
  network_security_perimeter_id = azurerm_network_security_perimeter.law[0].id

  # Inbound access rules (empty in Transition mode - populated after log analysis)
  dynamic "inbound_access_rule" {
    for_each = var.network_security_perimeter_config.inbound_access_rules
    content {
      name      = inbound_access_rule.value.name
      direction = try(inbound_access_rule.value.direction, "Inbound")

      dynamic "source" {
        for_each = length(try(inbound_access_rule.value.address_prefixes, [])) > 0 ? [1] : []
        content {
          address_prefixes = inbound_access_rule.value.address_prefixes
        }
      }

      dynamic "source" {
        for_each = length(try(inbound_access_rule.value.subscriptions, [])) > 0 ? [1] : []
        content {
          subscriptions = inbound_access_rule.value.subscriptions
        }
      }
    }
  }

  # Outbound access rules (empty in Transition mode - populated after log analysis)
  dynamic "outbound_access_rule" {
    for_each = var.network_security_perimeter_config.outbound_access_rules
    content {
      name      = outbound_access_rule.value.name
      direction = try(outbound_access_rule.value.direction, "Outbound")

      dynamic "destination" {
        for_each = try(outbound_access_rule.value.fqdn, null) != null ? [1] : []
        content {
          fqdn = outbound_access_rule.value.fqdn
        }
      }
    }
  }
}

# Associate Log Analytics Workspace with NSP
resource "azapi_resource" "law_nsp_association" {
  count = var.enable_network_security_perimeter && var.law_definition.resource_id == null ? 1 : 0

  type      = "Microsoft.Network/networkSecurityPerimeters/resourceAssociations@2023-08-01-preview"
  name      = format("%s-association", module.log_analytics_workspace[0].resource.name)
  parent_id = azurerm_network_security_perimeter.law[0].id

  body = jsonencode({
    properties = {
      privateLinkResource = {
        id = module.log_analytics_workspace[0].resource_id
      }
      profile = {
        id = azurerm_network_security_perimeter_profile.law[0].id
      }
      accessMode = var.network_security_perimeter_config.access_mode # "Transition" or "Enforced"
    }
  })

  depends_on = [
    module.log_analytics_workspace,
    azurerm_network_security_perimeter_profile.law
  ]
}

# Diagnostic settings for NSP access logs (critical for Transition mode analysis)
resource "azurerm_monitor_diagnostic_setting" "nsp" {
  count = var.enable_network_security_perimeter && var.network_security_perimeter_config.enable_diagnostic_logs && var.law_definition.resource_id == null ? 1 : 0

  name                       = format("diag-%s", azurerm_network_security_perimeter.law[0].name)
  target_resource_id         = azurerm_network_security_perimeter.law[0].id
  log_analytics_workspace_id = module.log_analytics_workspace[0].resource_id

  # NSP access logs - critical for understanding access patterns in Transition mode
  enabled_log {
    category = "NspAccessLogs"
  }

  # NSP public inbound traffic logs
  enabled_log {
    category = "NspPublicInboundPerimeterRulesAllowed"
  }

  # NSP public outbound traffic logs
  enabled_log {
    category = "NspPublicOutboundPerimeterRulesAllowed"
  }

  # NSP metrics
  metric {
    category = "AllMetrics"
    enabled  = true
  }

  depends_on = [
    azurerm_network_security_perimeter.law,
    module.log_analytics_workspace
  ]
}

