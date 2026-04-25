# =====================================================================================================================
# Power Platform Dedicated Network Infrastructure - Variables
# =====================================================================================================================

# ---------------------------------------------------------------------------------------------------------------------
# Global Configuration
# ---------------------------------------------------------------------------------------------------------------------

variable "resource_group_name" {
  description = "Name of the resource group for Power Platform dedicated infrastructure"
  type        = string
}

variable "primary_vnet_location" {
  description = "Primary region for Power Platform VNet (e.g., westus)"
  type        = string
  default     = "westus"
}

variable "secondary_vnet_location" {
  description = "Secondary region for Power Platform VNet - should be paired region (e.g., eastus for westus)"
  type        = string
  default     = "eastus"
}

variable "enable_telemetry" {
  description = "Enable/Disable usage telemetry collection for Microsoft to improve the template"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Baseline tags applied to all resources"
  type        = map(string)
  default     = {}
}

# ---------------------------------------------------------------------------------------------------------------------
# CAF Naming Configuration
# ---------------------------------------------------------------------------------------------------------------------

variable "caf_naming_configuration" {
  description = "CAF naming configuration for Power Platform resources"
  type = object({
    global = optional(object({
      prefix         = optional(string, "")
      workload       = optional(string, "pp")
      environment    = optional(string, "dev")
      version        = optional(string, "")
      location       = optional(string, "")
      locationCode   = optional(string, "")
      instance       = optional(string, "001")
      suffix         = optional(string, "")
      separator      = optional(string, "-")
      forceLowercase = optional(bool, true)
    }), {})
    resources = optional(map(object({
      name = optional(string, "")
    })), {})
  })
  default = {
    global = {
      workload       = "pp"
      environment    = "dev"
      version        = "v1"
      instance       = "001"
      forceLowercase = true
    }
    resources = {}
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# CAF Tagging Configuration
# ---------------------------------------------------------------------------------------------------------------------

variable "caf_tagging_configuration" {
  description = "CAF tagging configuration for Power Platform resources"
  type = object({
    global = optional(map(string), {})
    resources = optional(map(object({
      tags = optional(map(string), {})
    })), {})
  })
  default = {
    global    = {}
    resources = {}
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Virtual Network Configuration
# ---------------------------------------------------------------------------------------------------------------------

variable "vnet_definition" {
  description = "Primary VNet configuration for Power Platform"
  type = object({
    address_space                    = string
    ddos_protection_plan_resource_id = optional(string, null)
    dns_servers                      = optional(list(string), [])
    subnets = map(object({
      enabled                               = bool
      address_prefix                        = string
      delegations                           = optional(list(any), [])
      service_endpoints                     = optional(list(string), [])
      private_endpoint_network_policies     = optional(string, "Enabled")
      private_link_service_network_policies = optional(string, "Enabled")
    }))
  })
}

variable "deploy_secondary_virtual_network" {
  description = "Deploy secondary VNet for DR"
  type        = bool
  default     = true
}

variable "secondary_vnet_definition" {
  description = "Secondary VNet configuration for Power Platform DR"
  type = object({
    address_space                    = string
    ddos_protection_plan_resource_id = optional(string, null)
    dns_servers                      = optional(list(string), [])
    subnets = map(object({
      enabled                               = bool
      address_prefix                        = string
      delegations                           = optional(list(any), [])
      service_endpoints                     = optional(list(string), [])
      private_endpoint_network_policies     = optional(string, "Enabled")
      private_link_service_network_policies = optional(string, "Enabled")
    }))
  })
  default = {
    address_space = "10.211.0.0/16"
    subnets = {
      SecondaryPowerPlatformSubnet = {
        enabled        = true
        address_prefix = "10.211.1.0/24"
      }
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Network Security Groups
# ---------------------------------------------------------------------------------------------------------------------

variable "nsgs_definition" {
  description = "Network Security Groups configuration"
  type = object({
    deploy = bool
  })
  default = {
    deploy = true
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# NAT Gateway Configuration
# ---------------------------------------------------------------------------------------------------------------------

variable "nat_gateway_definition" {
  description = "Primary NAT Gateway configuration"
  type = object({
    deploy                  = bool
    idle_timeout_in_minutes = optional(number, 10)
    zones                   = optional(list(string), ["1", "2", "3"])
  })
  default = {
    deploy                  = true
    idle_timeout_in_minutes = 10
    zones                   = ["1", "2", "3"]
  }
}

variable "secondary_nat_gateway_definition" {
  description = "Secondary NAT Gateway configuration for DR"
  type = object({
    deploy                  = bool
    idle_timeout_in_minutes = optional(number, 10)
    zones                   = optional(list(string), ["1", "2", "3"])
  })
  default = {
    deploy                  = true
    idle_timeout_in_minutes = 10
    zones                   = ["1", "2", "3"]
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Power Platform Enterprise Policy
# ---------------------------------------------------------------------------------------------------------------------

variable "power_platform_enterprise_policy_definition" {
  description = "Power Platform Enterprise Policy configuration for Network Injection"
  type = object({
    deploy                    = bool
    network_injection_enabled = optional(bool, true)
    description               = optional(string, "Enterprise policy for Power Platform Network Injection")
  })
  default = {
    deploy                    = true
    network_injection_enabled = true
    description               = "Enterprise policy for Power Platform Network Injection - enforces private endpoint connectivity for Copilot Studio Agents"
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Power Platform Environment (Optional)
# ---------------------------------------------------------------------------------------------------------------------

variable "power_platform_environment_definition" {
  description = "Power Platform environment configuration"
  type = object({
    deploy            = bool
    display_name      = optional(string, "Copilot Studio - Dev Environment")
    environment_type  = optional(string, "Sandbox")
    region            = optional(string, "unitedstates")
    description       = optional(string, "Development environment for Copilot Studio Agents with Network Injection")
    security_group_id = optional(string, null)
  })
  default = {
    deploy           = false
    display_name     = "Copilot Studio - Dev Environment"
    environment_type = "Sandbox"
    region           = "unitedstates"
    description      = "Development environment for Copilot Studio Agents with Network Injection"
  }
}
