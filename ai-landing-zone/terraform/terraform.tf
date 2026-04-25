terraform {
  required_version = ">= 1.10.0, < 2.0"

  required_providers {
    # AzAPI pinned to ~> 2.4 due to Azure Verified Module constraints
    # Current AVM modules (0.x series) require azapi ~> 2.0 with upper bound < 3.0.0
    # Specifically: avm-res-operationalinsights-workspace v0.4.2 blocks AzAPI 3.x
    # Sample repo target: ~> 3.5 | Current: ~> 2.4 (installed: 2.8.0)
    # Will upgrade when AVM modules release versions supporting AzAPI 3.x+
    # Tracking: https://github.com/Azure/terraform-azurerm-avm
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.4"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.37"
    }
    modtm = {
      source  = "azure/modtm"
      version = "~> 0.3"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.13"
    }
  }
}
