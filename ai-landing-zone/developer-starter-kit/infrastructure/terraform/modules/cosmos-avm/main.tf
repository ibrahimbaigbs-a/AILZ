# Cosmos DB module using Azure Verified Module (AVM)
# Follows AI Landing Zone design pattern with AVM modules
# Reference: ai-landing-zone/terraform/main.genai_services.tf

terraform {
  required_version = ">= 1.3"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85"
    }
  }
}

# ====================
# Variables
# ====================

variable "cosmosdb_account_name" {
  description = "Cosmos DB account name"
  type        = string
}

variable "database_name" {
  description = "Cosmos DB database name"
  type        = string
}

variable "container_name" {
  description = "Cosmos DB container name"
  type        = string
}

variable "location" {
  description = "Azure region for deployment"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "partition_key_path" {
  description = "Partition key path"
  type        = string
  default     = "/conversationId"
}

variable "throughput" {
  description = "Throughput (RU/s) for the container (400-1000000)"
  type        = number
  default     = 400
  validation {
    condition     = var.throughput >= 400 && var.throughput <= 1000000
    error_message = "Throughput must be between 400 and 1000000 RU/s"
  }
}

variable "enable_autoscale" {
  description = "Enable autoscale throughput"
  type        = bool
  default     = false
}

# ====================
# Azure Verified Module
# ====================

# Use official AVM for Cosmos DB
# https://registry.terraform.io/modules/Azure/avm-res-documentdb-databaseaccount/azurerm
module "cosmosdb" {
  source  = "Azure/avm-res-documentdb-databaseaccount/azurerm"
  version = "0.8.0"

  location            = var.location
  name                = var.cosmosdb_account_name
  resource_group_name = var.resource_group_name

  # Cosmos DB configuration
  offer_type = "Standard"
  consistency_policy = {
    consistency_level = "Session"
  }

  # Security settings
  key_based_metadata_write_disabled = true
  local_authentication_disabled     = false # Enable for RBAC-only when ready
  automatic_failover_enabled        = false
  free_tier_enabled                 = false

  # Managed identity
  managed_identities = {
    system_assigned = true
  }

  # SQL database and container configuration
  sql_databases = {
    (var.database_name) = {
      name = var.database_name
      containers = {
        (var.container_name) = {
          name               = var.container_name
          partition_key_path = var.partition_key_path
          partition_key_kind = "Hash"
          
          indexing_policy = {
            indexing_mode = "consistent"
            automatic     = true
            included_path = [
              {
                path = "/*"
              }
            ]
            excluded_path = [
              {
                path = "/_etag/?"
              }
            ]
          }

          default_ttl = -1 # No automatic expiration
          
          # Throughput configuration (autoscale OR manual, not both)
          autoscale_max_throughput = var.enable_autoscale ? var.throughput : null
          throughput               = var.enable_autoscale ? null : var.throughput
        }
      }
    }
  }

  # Tags
  tags = var.tags

  # Enable telemetry (required by AVM)
  enable_telemetry = false
}

# ====================
# Outputs
# ====================

output "account_name" {
  description = "Cosmos DB account name"
  value       = module.cosmosdb.name
}

output "account_id" {
  description = "Cosmos DB account resource ID"
  value       = module.cosmosdb.resource_id
}

output "endpoint" {
  description = "Cosmos DB account endpoint"
  value       = module.cosmosdb.endpoint
}

output "database_name" {
  description = "Cosmos DB database name"
  value       = var.database_name
}

output "container_name" {
  description = "Cosmos DB container name"
  value       = var.container_name
}

output "partition_key_path" {
  description = "Partition key path"
  value       = var.partition_key_path
}

output "principal_id" {
  description = "System-assigned managed identity principal ID"
  value       = try(module.cosmosdb.system_assigned_mi_principal_id, "")
}
