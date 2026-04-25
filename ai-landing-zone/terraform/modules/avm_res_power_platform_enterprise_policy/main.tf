terraform {
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.4.0"
    }
  }
}

variable "name" {
  type        = string
  description = "Name of the Power Platform enterprise policy resource."
}

variable "location" {
  type        = string
  description = "Azure region where the enterprise policy will be created."
}

variable "resource_group_id" {
  type        = string
  description = "Resource group ID that will contain the enterprise policy."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags to apply to the enterprise policy resource."
}

variable "identity" {
  type = object({
    type = optional(string, "SystemAssigned")
  })
  default     = {}
  description = "Managed identity configuration for the enterprise policy."
}

variable "lockbox" {
  type = object({
    state = string
  })
  default     = null
  description = "Optional Lockbox configuration for the enterprise policy."
}

variable "encryption" {
  type = object({
    key_vault_resource_id = string
    key_name              = string
    key_version           = optional(string)
  })
  default     = null
  description = "Optional customer-managed key encryption configuration."
}

variable "virtual_networks" {
  type = list(object({
    id          = string
    subnet_name = string
  }))
  default     = []
  description = "List of virtual network bindings for network injection."
}

variable "enable_telemetry" {
  type        = bool
  default     = true
  description = "Controls whether AVM telemetry headers are sent with AzAPI calls."
}

variable "user_agent" {
  type        = string
  default     = null
  description = "Optional telemetry header emitted when enable_telemetry is true."
}

locals {
  identity_type = try(var.identity.type, "SystemAssigned")

  telemetry_headers = var.enable_telemetry && try(length(var.user_agent) > 0, false) ? {
    "User-Agent" = var.user_agent
  } : null

  resolved_virtual_networks = [
    for vn in var.virtual_networks : {
      id = vn.id
      subnet = {
        name = vn.subnet_name
      }
    }
  ]

  encryption_block = var.encryption == null ? {} : {
    encryption = {
      keyVault = {
        id = var.encryption.key_vault_resource_id
        key = merge(
          {
            name = var.encryption.key_name
          },
          var.encryption.key_version == null ? {} : {
            version = var.encryption.key_version
          }
        )
      }
    }
  }
}

resource "azapi_resource" "enterprise_policy" {
  type      = "Microsoft.PowerPlatform/enterprisePolicies@2020-10-30-preview"
  name      = var.name
  parent_id = var.resource_group_id
  location  = var.location

  schema_validation_enabled = false

  tags = var.tags

  body = {
    kind = "NetworkInjection"
    identity = {
      type = local.identity_type
    }
    properties = merge(
      {
        networkInjection = {
          virtualNetworks = local.resolved_virtual_networks
        }
      },
      var.lockbox == null ? {} : {
        lockbox = {
          state = var.lockbox.state
        }
      },
      local.encryption_block
    )
  }

  create_headers = local.telemetry_headers
  delete_headers = local.telemetry_headers
  read_headers   = local.telemetry_headers
  update_headers = local.telemetry_headers

  response_export_values = ["*"]
}
