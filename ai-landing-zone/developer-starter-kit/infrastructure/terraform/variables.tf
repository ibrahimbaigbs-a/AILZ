# Variables for Developer Starter Kit Terraform deployment

variable "project_name" {
  description = "Name of the project (3-24 characters, lowercase alphanumeric and hyphens only)"
  type        = string
  
  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.project_name))
    error_message = "Project name must be 3-24 characters, lowercase alphanumeric and hyphens only."
  }
}

variable "environment" {
  description = "Environment name (dev, test, or prod)"
  type        = string
  
  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "Environment must be dev, test, or prod."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
  default     = "eastus"
}

variable "resource_group_name" {
  description = "Name of the resource group where resources will be deployed"
  type        = string
}

variable "security_group_object_id" {
  description = "Object ID of the security group that will be granted access to resources"
  type        = string
  
  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.security_group_object_id))
    error_message = "Security group object ID must be a valid GUID."
  }
}

variable "existing_cosmos_db_account_name" {
  description = "Name of existing Cosmos DB account (optional, will create container in existing account)"
  type        = string
  default     = ""
}

variable "existing_cosmos_db_resource_group" {
  description = "Resource group containing existing Cosmos DB account"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# Storage Account variables

variable "storage_sku" {
  description = "Storage SKU"
  type        = string
  default     = "Standard_LRS"
  
  validation {
    condition     = contains(["Standard_LRS", "Standard_GRS", "Standard_RAGRS", "Standard_ZRS"], var.storage_sku)
    error_message = "Storage SKU must be one of: Standard_LRS, Standard_GRS, Standard_RAGRS, Standard_ZRS."
  }
}

variable "storage_access_tier" {
  description = "Storage account access tier"
  type        = string
  default     = "Hot"
  
  validation {
    condition     = contains(["Hot", "Cool"], var.storage_access_tier)
    error_message = "Storage access tier must be Hot or Cool."
  }
}

variable "storage_minimum_tls_version" {
  description = "Minimum TLS version"
  type        = string
  default     = "TLS1_2"
  
  validation {
    condition     = contains(["TLS1_2", "TLS1_3"], var.storage_minimum_tls_version)
    error_message = "Minimum TLS version must be TLS1_2 or TLS1_3."
  }
}

# Cosmos DB variables

variable "cosmos_partition_key_path" {
  description = "Partition key path for Cosmos DB container"
  type        = string
  default     = "/conversationId"
}

variable "cosmos_throughput" {
  description = "Throughput (RU/s) for the Cosmos DB container"
  type        = number
  default     = 400
  
  validation {
    condition     = var.cosmos_throughput >= 400 && var.cosmos_throughput <= 1000000
    error_message = "Cosmos DB throughput must be between 400 and 1000000 RU/s."
  }
}
