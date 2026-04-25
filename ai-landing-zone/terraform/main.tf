provider "azurerm" {
  subscription_id = "6fc38e58-9d69-4a48-9c3b-71fea978b093"
  features {
    key_vault {
      recover_soft_deleted_key_vaults = true
      recover_soft_deleted_keys       = true
      recover_soft_deleted_secrets    = true
    }
    api_management {
      recover_soft_deleted = true
    }
    app_configuration {
      recover_soft_deleted = true
    }
    cognitive_account {
      purge_soft_delete_on_destroy = false
    }
  }
  storage_use_azuread             = true
  resource_provider_registrations = "none"
}

resource "azurerm_resource_group" "this" {
  location = var.location
  name     = var.resource_group_name
  tags     = local.caf_tagging_global_tags
}

# used to randomize resource names that are globally unique
resource "random_string" "name_suffix" {
  length  = 4
  special = false
  upper   = false
}

# Dedicated random suffix for resources with soft-delete (APIM, App Config, Key Vault, CosmosDB)
# This prevents naming conflicts from soft-deleted resources
# Change soft_delete_version keeper value (e.g., "v1" -> "v2") to generate new names when needed
resource "random_string" "soft_delete_suffix" {
  length  = 6
  special = false
  upper   = false

  keepers = {
    # Change this value to force new suffix when encountering soft-delete conflicts
    # Example: Change "v1" to "v2" if soft-deleted resources block current names
    # Applies to: APIM, App Config, Key Vault, CosmosDB (30-day continuous backup retention)
    soft_delete_version = var.soft_delete_suffix_version
  }
}

data "azurerm_client_config" "current" {}

module "avm_utl_regions" {
  source  = "Azure/avm-utl-regions/azurerm"
  version = "~> 0.9"
}

