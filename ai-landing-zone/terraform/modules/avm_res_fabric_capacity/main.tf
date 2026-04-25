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
  description = "Name of the Microsoft Fabric capacity resource."
}

variable "location" {
  type        = string
  description = "Azure region where the capacity will be created."
}

variable "resource_group_id" {
  type        = string
  description = "Resource group ID that will contain the capacity."
}

variable "sku" {
  type = object({
    name = string
    tier = optional(string)
  })
  description = "SKU configuration for the Fabric capacity."
}

variable "administration_members" {
  type        = list(string)
  default     = []
  description = "Administrator principal IDs or UPNs assigned to the capacity."
}

variable "tags" {
  type        = map(string)
  default     = {}
  description = "Tags to apply to the Fabric capacity resource."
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
  administration_block = length(var.administration_members) > 0 ? {
    administration = {
      members = var.administration_members
    }
  } : {}

  telemetry_headers = var.enable_telemetry && try(length(var.user_agent) > 0, false) ? {
    "User-Agent" = var.user_agent
  } : null

  sku_tier = coalesce(var.sku.tier, "Fabric")
}

resource "azapi_resource" "fabric_capacity" {
  type      = "Microsoft.Fabric/capacities@2023-11-01"
  name      = var.name
  parent_id = var.resource_group_id
  location  = var.location

  schema_validation_enabled = false

  body = {
    sku = {
      name = var.sku.name
      tier = local.sku_tier
    }
    properties = local.administration_block
  }

  tags = var.tags

  create_headers = local.telemetry_headers
  delete_headers = local.telemetry_headers
  read_headers   = local.telemetry_headers
  update_headers = local.telemetry_headers

  response_export_values = ["*"]
}
