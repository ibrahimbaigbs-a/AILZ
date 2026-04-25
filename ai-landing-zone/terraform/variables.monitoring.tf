variable "law_definition" {
  type = object({
    resource_id = optional(string)
    name        = optional(string)
    retention   = optional(number, 30)
    sku         = optional(string, "PerGB2018")
    tags        = optional(map(string), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Log Analytics Workspace to be created for monitoring and logging.

- `resource_id` - (Optional) The resource ID of an existing Log Analytics Workspace to use. If provided, the workspace will not be created and the other inputs will be ignored.
- `name` - (Optional) The name of the Log Analytics Workspace. If not provided, a name will be generated.
- `retention` - (Optional) The data retention period in days for the workspace. Default is 30.
- `sku` - (Optional) The SKU of the Log Analytics Workspace. Default is "PerGB2018".
- `tags` - (Optional) Map of tags to assign to the Log Analytics Workspace.
DESCRIPTION
}

variable "app_insights_definitions" {
  type = map(object({
    deploy                        = optional(bool, true)
    name                          = optional(string)
    application_type              = optional(string, "web")
    retention_in_days             = optional(number, 90)
    daily_data_cap_in_gb          = optional(number, 10)
    sampling_percentage           = optional(number, 100)
    disable_ip_masking            = optional(bool, false)
    local_authentication_disabled = optional(bool, false)
    tags                          = optional(map(string), {})
  }))
  default = {
    frontend = {
      deploy           = true
      application_type = "web"
    }
    backend = {
      deploy           = true
      application_type = "other"
    }
  }
  description = <<DESCRIPTION
Configuration map for Application Insights instances to be created for application monitoring and telemetry.
Supports multiple instances (e.g., frontend and backend) for proper telemetry separation.

Example:
  app_insights_definitions = {
    frontend = {
      deploy           = true
      application_type = "web"
      retention_in_days = 90
    }
    backend = {
      deploy           = true
      application_type = "other"
      retention_in_days = 90
    }
  }

- `deploy` - (Optional) Whether to deploy this Application Insights instance. Default is true.
- `name` - (Optional) The name of the Application Insights instance. If not provided, a name will be generated using the key (e.g., 'frontend', 'backend').
- `application_type` - (Optional) The type of application. Valid values are 'web', 'other', 'java', 'phone', 'store', 'ios', 'Node.JS'. Default is 'web'.
- `retention_in_days` - (Optional) The data retention period in days. Valid values are 30, 60, 90, 120, 180, 270, 365, 550, 730. Default is 90.
- `daily_data_cap_in_gb` - (Optional) The daily data cap in GB. Default is 10.
- `sampling_percentage` - (Optional) The percentage of telemetry to sample. Default is 100 (no sampling).
- `disable_ip_masking` - (Optional) Disable IP address masking for privacy. Default is false.
- `local_authentication_disabled` - (Optional) Disable local authentication (API keys). Default is false.
- `tags` - (Optional) Map of tags to assign to the Application Insights instance.
DESCRIPTION
}

variable "enable_azure_monitor_private_link_scope" {
  type        = bool
  default     = true
  description = <<DESCRIPTION
Enable deployment of an Azure Monitor Private Link Scope (AMPLS) and Private Endpoint to support private ingestion for Azure Monitor resources.

When enabled (default), the deployment will create:
- An Azure Monitor Private Link Scope (if at least one Application Insights instance is enabled)
- Scoped service links for enabled Application Insights instances (frontend and/or backend) and the Log Analytics workspace
- A Private Endpoint in the PrivateEndpointSubnet with a Private DNS zone group for privatelink.monitor.azure.com

AMPLS is created if either frontend OR backend Application Insights is deployed. Each scoped service link is only 
created if that specific instance is enabled, allowing flexible frontend-only or backend-only configurations.

This supports private telemetry ingestion for AI Foundry, Bot Service, Container Apps, and other Azure services.
DESCRIPTION
}

variable "enable_network_security_perimeter" {
  type        = bool
  default     = false
  description = <<DESCRIPTION
Enable deployment of a Network Security Perimeter (NSP) for Log Analytics Workspace to control public network access.

When enabled, the deployment will create:
- A Network Security Perimeter resource
- An association between the Log Analytics Workspace and the NSP
- NSP profile with access rules (inbound/outbound)
- Diagnostic settings for NSP access logs

NSP Access Mode:
- Default: Transition mode (logs access patterns without blocking traffic) for initial deployment
- Enforced mode: Can be enabled later to block unauthorized public access

IMPORTANT: NSP complements AMPLS (does not replace it). AMPLS provides private endpoint connectivity,
while NSP controls public network access with granular rules. This follows Microsoft's recommended
security-in-depth approach for Zero Trust architecture.

Prerequisites:
- AMPLS should be deployed first (enable_azure_monitor_private_link_scope = true)
- Review NSP access logs in Transition mode before enabling Enforced mode
- Document all services that require public access before enforcement
DESCRIPTION
}

variable "network_security_perimeter_config" {
  type = object({
    access_mode = optional(string, "Transition")
    inbound_access_rules = optional(list(object({
      name             = string
      direction        = optional(string, "Inbound")
      address_prefixes = optional(list(string), [])
      subscriptions    = optional(list(string), [])
      description      = optional(string)
    })), [])
    outbound_access_rules = optional(list(object({
      name        = string
      direction   = optional(string, "Outbound")
      fqdn        = optional(string)
      description = optional(string)
    })), [])
    enable_diagnostic_logs = optional(bool, true)
    tags                   = optional(map(string), {})
  })
  default = {
    access_mode            = "Transition"
    inbound_access_rules   = []
    outbound_access_rules  = []
    enable_diagnostic_logs = true
    tags                   = {}
  }
  description = <<DESCRIPTION
Configuration object for Network Security Perimeter.

- `access_mode` - (Optional) NSP access mode. Valid values: 'Transition' (default - logs only), 'Enforced' (blocks unauthorized traffic). Default is 'Transition'.
- `inbound_access_rules` - (Optional) List of inbound access rules to allow traffic from specific sources:
  - `name` - (Required) Name of the access rule
  - `direction` - (Optional) Direction of traffic. Default is 'Inbound'
  - `address_prefixes` - (Optional) List of allowed IP address prefixes (CIDR notation)
  - `subscriptions` - (Optional) List of allowed Azure subscription IDs
  - `description` - (Optional) Description of the rule
- `outbound_access_rules` - (Optional) List of outbound access rules to allow traffic to specific destinations:
  - `name` - (Required) Name of the access rule
  - `direction` - (Optional) Direction of traffic. Default is 'Outbound'
  - `fqdn` - (Optional) Fully qualified domain name of allowed destination
  - `description` - (Optional) Description of the rule
- `enable_diagnostic_logs` - (Optional) Enable diagnostic logs for NSP access logging. Default is true.
- `tags` - (Optional) Tags to assign to NSP resources.

Example (Transition Mode - Recommended for initial deployment):
  network_security_perimeter_config = {
    access_mode              = "Transition"
    enable_diagnostic_logs   = true
  }

Example (Enforced Mode with rules):
  network_security_perimeter_config = {
    access_mode = "Enforced"
    inbound_access_rules = [
      {
        name             = "allow-azure-monitor-agents"
        subscriptions    = ["<subscription-id>"]
        description      = "Allow Azure Monitor Agents from subscription"
      },
      {
        name             = "allow-corporate-network"
        address_prefixes = ["10.0.0.0/8"]
        description      = "Allow corporate network IP ranges"
      }
    ]
    outbound_access_rules = [
      {
        name        = "allow-azure-services"
        fqdn        = "*.azure.com"
        description = "Allow Azure service endpoints"
      }
    ]
  }
DESCRIPTION
}
