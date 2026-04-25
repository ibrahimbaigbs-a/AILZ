# Storage Account module using Azure Verified Module (AVM)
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

variable "storage_account_name" {
  description = "Storage account name (3-24 characters, lowercase alphanumeric only)"
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "Storage account name must be 3-24 characters, lowercase alphanumeric only."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for the storage account"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "sku" {
  description = "Storage SKU (Standard_LRS, Standard_GRS, Standard_RAGRS, Standard_ZRS)"
  type        = string
  default     = "Standard_LRS"
  validation {
    condition     = contains(["Standard_LRS", "Standard_GRS", "Standard_RAGRS", "Standard_ZRS"], var.sku)
    error_message = "SKU must be one of: Standard_LRS, Standard_GRS, Standard_RAGRS, Standard_ZRS"
  }
}

variable "access_tier" {
  description = "Storage account access tier (Hot, Cool, Cold)"
  type        = string
  default     = "Hot"
  validation {
    condition     = contains(["Hot", "Cool", "Cold"], var.access_tier)
    error_message = "Access tier must be Hot, Cool, or Cold"
  }
}

variable "containers" {
  description = "Names of blob containers to create"
  type        = list(string)
  default     = []
}

variable "minimum_tls_version" {
  description = "Minimum TLS version (TLS1_2)"
  type        = string
  default     = "TLS1_2"
  validation {
    condition     = var.minimum_tls_version == "TLS1_2"
    error_message = "Only TLS1_2 is supported by AVM"
  }
}

variable "enable_hierarchical_namespace" {
  description = "Enable ADLS Gen2 hierarchical namespace"
  type        = bool
  default     = true
}

# ====================
# Azure Verified Module
# ====================

# Use official AVM for Storage Account
# https://registry.terraform.io/modules/Azure/avm-res-storage-storageaccount/azurerm
module "storage_account" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.6.3"

  location            = var.location
  name                = var.storage_account_name
  resource_group_name = var.resource_group_name

  # SKU configuration
  account_tier             = split("_", var.sku)[0] # "Standard" or "Premium"
  account_replication_type = split("_", var.sku)[1] # "LRS", "GRS", "RAGRS", "ZRS"
  access_tier              = var.access_tier

  # Storage account kind and features
  account_kind                     = "StorageV2"
  enable_https_traffic_only        = true
  min_tls_version                  = var.minimum_tls_version
  shared_access_key_enabled        = false # Force RBAC-only authentication
  is_hns_enabled                   = var.enable_hierarchical_namespace
  public_network_access_enabled    = true # Change to false for production with private endpoints
  allow_nested_items_to_be_public  = false
  network_rules = {
    default_action = "Allow" # Change to "Deny" for production
    bypass         = ["AzureServices"]
  }

  # Managed identity
  managed_identities = {
    system_assigned = true
  }

  # Blob service configuration
  blob_properties = {
    delete_retention_policy = {
      days = 7
    }
    container_delete_retention_policy = {
      days = 7
    }
  }

  # Tags
  tags = var.tags

  # Enable telemetry (required by AVM)
  enable_telemetry = false
}

# Create blob containers
resource "azurerm_storage_container" "containers" {
  for_each              = toset(var.containers)
  name                  = each.value
  storage_account_name  = module.storage_account.name
  container_access_type = "private"

  metadata = {
    createdBy = "Terraform-AVM"
    purpose   = "Agent data storage"
  }
}

# ====================
# Outputs
# ====================

output "storage_account_name" {
  description = "Storage Account name"
  value       = module.storage_account.name
}

output "storage_account_id" {
  description = "Storage Account resource ID"
  value       = module.storage_account.resource_id
}

output "blob_endpoint" {
  description = "Storage Account primary blob endpoint"
  value       = module.storage_account.primary_blob_endpoint
}

output "dfs_endpoint" {
  description = "Storage Account primary DFS endpoint (ADLS Gen2)"
  value       = try(module.storage_account.primary_dfs_endpoint, "")
}

output "principal_id" {
  description = "System-assigned managed identity principal ID"
  value       = try(module.storage_account.system_assigned_mi_principal_id, "")
}

output "container_names" {
  description = "Created container names"
  value       = var.containers
}
