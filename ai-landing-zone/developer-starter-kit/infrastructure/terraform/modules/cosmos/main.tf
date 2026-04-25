# Cosmos DB module for conversation persistence
# Creates database and container, or adds container to existing account

terraform {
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

variable "database_name" {
  description = "Cosmos DB database name"
  type        = string
}

variable "container_name" {
  description = "Cosmos DB container name"
  type        = string
}

variable "existing_account_name" {
  description = "Name of existing Cosmos DB account (if empty, will look for one in current resource group)"
  type        = string
  default     = ""
}

variable "existing_account_rg" {
  description = "Resource group containing existing Cosmos DB account"
  type        = string
  default     = ""
}

variable "partition_key_path" {
  description = "Partition key path"
  type        = string
  default     = "/conversationId"
}

variable "throughput" {
  description = "Throughput (RU/s) for the container"
  type        = number
  default     = 400
}

variable "resource_group_name" {
  description = "Resource group name for deployment"
  type        = string
}

variable "location" {
  description = "Azure region (used only if creating new account)"
  type        = string
}

# ====================
# Locals
# ====================

locals {
  use_existing_account = var.existing_account_name != ""
  target_resource_group = var.existing_account_rg != "" ? var.existing_account_rg : var.resource_group_name
  
  # Account name: use provided or construct from database name
  account_name = local.use_existing_account ? var.existing_account_name : split("/", azurerm_cosmosdb_sql_database.database.id)[8]
}

# ====================
# Data Sources
# ====================

# Reference existing Cosmos DB account if provided
data "azurerm_cosmosdb_account" "existing" {
  count               = local.use_existing_account ? 1 : 0
  name                = var.existing_account_name
  resource_group_name = local.target_resource_group
}

# ====================
# Resources
# ====================

# Note: If no existing account is specified, this module expects the account to already exist
# in the current resource group. Cosmos DB accounts are typically shared across multiple projects.
# For standalone deployment, uncomment the resource below:

/*
resource "azurerm_cosmosdb_account" "account" {
  count               = local.use_existing_account ? 0 : 1
  name                = "${var.database_name}-account"
  location            = var.location
  resource_group_name = var.resource_group_name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  
  consistency_policy {
    consistency_level = "Session"
  }
  
  geo_location {
    location          = var.location
    failover_priority = 0
  }
  
  enable_automatic_failover = false
  enable_multiple_write_locations = false
}
*/

# SQL Database
resource "azurerm_cosmosdb_sql_database" "database" {
  name                = var.database_name
  resource_group_name = local.target_resource_group
  account_name        = local.use_existing_account ? data.azurerm_cosmosdb_account.existing[0].name : var.existing_account_name
}

# SQL Container for conversation storage
resource "azurerm_cosmosdb_sql_container" "container" {
  name                = var.container_name
  resource_group_name = local.target_resource_group
  account_name        = local.use_existing_account ? data.azurerm_cosmosdb_account.existing[0].name : var.existing_account_name
  database_name       = azurerm_cosmosdb_sql_database.database.name
  partition_key_path  = var.partition_key_path
  throughput          = var.throughput
  
  indexing_policy {
    indexing_mode = "consistent"
    
    included_path {
      path = "/*"
    }
    
    excluded_path {
      path = "/_etag/?"
    }
  }
  
  default_ttl = -1 # No automatic expiration
}

# ====================
# Outputs
# ====================

output "account_name" {
  description = "Cosmos DB account name"
  value       = local.use_existing_account ? data.azurerm_cosmosdb_account.existing[0].name : local.account_name
}

output "account_id" {
  description = "Cosmos DB account ID"
  value       = local.use_existing_account ? data.azurerm_cosmosdb_account.existing[0].id : azurerm_cosmosdb_sql_database.database.id
}

output "endpoint" {
  description = "Cosmos DB account endpoint"
  value       = local.use_existing_account ? data.azurerm_cosmosdb_account.existing[0].endpoint : "https://${local.account_name}.documents.azure.com:443/"
}

output "database_name" {
  description = "Cosmos DB database name"
  value       = azurerm_cosmosdb_sql_database.database.name
}

output "container_name" {
  description = "Cosmos DB container name"
  value       = azurerm_cosmosdb_sql_container.container.name
}

output "partition_key_path" {
  description = "Partition key path"
  value       = var.partition_key_path
}
