# Storage Account module with Azure Data Lake Storage Gen2 support
# Creates a storage account with blob containers for agent data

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

variable "storage_account_name" {
  description = "Storage account name (3-24 characters, lowercase alphanumeric only)"
  type        = string
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
}

variable "sku" {
  description = "Storage SKU"
  type        = string
  default     = "Standard_LRS"
}

variable "access_tier" {
  description = "Storage account access tier"
  type        = string
  default     = "Hot"
}

variable "containers" {
  description = "Names of blob containers to create"
  type        = list(string)
}

variable "minimum_tls_version" {
  description = "Minimum TLS version"
  type        = string
  default     = "TLS1_2"
}

variable "resource_group_name" {
  description = "Resource group name"
  type        = string
}

# ====================
# Resources
# ====================

# Storage Account with ADLS Gen2 enabled
resource "azurerm_storage_account" "main" {
  name                     = var.storage_account_name
  resource_group_name      = var.resource_group_name
  location                 = var.location
  account_tier             = split("_", var.sku)[0]
  account_replication_type = split("_", var.sku)[1]
  account_kind             = "StorageV2"
  access_tier              = var.access_tier
  
  # Security settings
  https_traffic_only_enabled       = true
  min_tls_version                  = var.minimum_tls_version
  is_hns_enabled                   = true  # Enable Hierarchical Namespace for ADLS Gen2
  allow_nested_items_to_be_public  = false
  shared_access_key_enabled        = false # Force RBAC-only authentication
  
  # Network rules
  network_rules {
    default_action = "Allow" # Change to "Deny" for production with private endpoints
    bypass         = ["AzureServices"]
  }
  
  # Blob properties
  blob_properties {
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }
  
  tags = var.tags
}

# Blob containers
resource "azurerm_storage_container" "containers" {
  for_each              = toset(var.containers)
  name                  = each.value
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
  
  metadata = {
    createdBy = "Terraform"
    purpose   = "Agent data storage"
  }
}

# ====================
# Outputs
# ====================

output "storage_account_name" {
  description = "Storage Account name"
  value       = azurerm_storage_account.main.name
}

output "storage_account_id" {
  description = "Storage Account ID"
  value       = azurerm_storage_account.main.id
}

output "blob_endpoint" {
  description = "Storage Account primary blob endpoint"
  value       = azurerm_storage_account.main.primary_blob_endpoint
}

output "dfs_endpoint" {
  description = "Storage Account primary DFS endpoint (ADLS Gen2)"
  value       = azurerm_storage_account.main.primary_dfs_endpoint
}

output "container_names" {
  description = "Created container names"
  value       = [for c in azurerm_storage_container.containers : c.name]
}
