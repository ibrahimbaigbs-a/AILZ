# Main Terraform configuration for Developer Starter Kit sample agent infrastructure
# This template orchestrates the deployment of all required Azure resources

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# ====================
# Local Variables
# ====================

locals {
  # Sanitize project name for storage account (remove hyphens, ensure lowercase)
  sanitized_project_name = lower(replace(var.project_name, "-", ""))
  
  # Resource naming following Azure best practices
  storage_account_name = "${local.sanitized_project_name}${var.environment}"
  cosmos_db_database_name = "${var.project_name}-db"
  cosmos_db_container_name = "${var.project_name}-conversations"
  
  # Storage container names
  storage_containers = ["agent-data", "uploads", "logs"]
  
  # Common tags
  common_tags = merge(
    var.tags,
    {
      Environment = var.environment
      Project     = var.project_name
      ManagedBy   = "Terraform"
      CreatedDate = formatdate("YYYY-MM-DD", timestamp())
    }
  )
}

# ====================
# Data Sources
# ====================

# Reference existing Cosmos DB account if provided
data "azurerm_cosmosdb_account" "existing" {
  count               = var.existing_cosmos_db_account_name != "" ? 1 : 0
  name                = var.existing_cosmos_db_account_name
  resource_group_name = var.existing_cosmos_db_resource_group != "" ? var.existing_cosmos_db_resource_group : data.azurerm_resource_group.current.name
}

# Current resource group
data "azurerm_resource_group" "current" {
  name = var.resource_group_name
}

# ====================
# Modules
# ====================

# Deploy Storage Account with Azure Data Lake Storage Gen2
module "storage" {
  source = "./modules/storage"
  
  storage_account_name = local.storage_account_name
  resource_group_name  = data.azurerm_resource_group.current.name
  location             = var.location
  tags                 = local.common_tags
  containers           = local.storage_containers
  sku                  = var.storage_sku
  access_tier          = var.storage_access_tier
  minimum_tls_version  = var.storage_minimum_tls_version
}

# Deploy Cosmos DB container (creates database if needed, uses existing account if provided)
module "cosmos" {
  source = "./modules/cosmos"
  
  database_name            = local.cosmos_db_database_name
  container_name           = local.cosmos_db_container_name
  existing_account_name    = var.existing_cosmos_db_account_name
  existing_account_rg      = var.existing_cosmos_db_resource_group != "" ? var.existing_cosmos_db_resource_group : data.azurerm_resource_group.current.name
  partition_key_path       = var.cosmos_partition_key_path
  throughput               = var.cosmos_throughput
  resource_group_name      = data.azurerm_resource_group.current.name
  location                 = var.location
}

# ====================
# RBAC Role Assignments
# ====================

# Assign Storage Blob Data Contributor role to security group
resource "azurerm_role_assignment" "storage_blob_contributor" {
  scope                = module.storage.storage_account_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = var.security_group_object_id
  principal_type       = "Group"
}

# Assign Cosmos DB Built-in Data Contributor role to security group (if new account created)
resource "azurerm_role_assignment" "cosmos_db_contributor" {
  count                = var.existing_cosmos_db_account_name == "" ? 1 : 0
  scope                = module.cosmos.account_id
  role_definition_name = "Cosmos DB Built-in Data Contributor"
  principal_id         = var.security_group_object_id
  principal_type       = "Group"
}

# ====================
# Outputs
# ====================

output "resource_group_name" {
  description = "Resource Group name"
  value       = data.azurerm_resource_group.current.name
}

output "storage_account_name" {
  description = "Storage Account name"
  value       = module.storage.storage_account_name
}

output "storage_account_id" {
  description = "Storage Account ID"
  value       = module.storage.storage_account_id
}

output "storage_blob_endpoint" {
  description = "Storage Account blob endpoint"
  value       = module.storage.blob_endpoint
}

output "cosmos_db_account_name" {
  description = "Cosmos DB account name"
  value       = module.cosmos.account_name
}

output "cosmos_db_database_name" {
  description = "Cosmos DB database name"
  value       = module.cosmos.database_name
}

output "cosmos_db_container_name" {
  description = "Cosmos DB container name"
  value       = module.cosmos.container_name
}

output "cosmos_db_endpoint" {
  description = "Cosmos DB endpoint"
  value       = module.cosmos.endpoint
}

output "storage_containers" {
  description = "Deployed storage containers"
  value       = local.storage_containers
}

output "environment" {
  description = "Environment"
  value       = var.environment
}

output "location" {
  description = "Location"
  value       = var.location
}
