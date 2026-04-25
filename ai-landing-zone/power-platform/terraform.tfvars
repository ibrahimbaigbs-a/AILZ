# ==============================================================================
# AI Landing Zone - Power Platform Virtual Network Configuration
# ==============================================================================
# This file configures the dedicated virtual network infrastructure for Power
# Platform environments. This infrastructure is completely independent from
# the main AI Landing Zone deployment.
#
# IMPORTANT: This configuration requires a separate deployment workflow from
# the main AI Landing Zone deployment.
# ==============================================================================

# ------------------------------------------------------------------------------
# Resource Group Configuration
# ------------------------------------------------------------------------------
resource_group_name     = "rg-powerplatform-vnet-westus-dev-001"
primary_vnet_location   = "westus"
secondary_vnet_location = "eastus"

# ------------------------------------------------------------------------------
# Telemetry Configuration
# ------------------------------------------------------------------------------
enable_telemetry = true

# ------------------------------------------------------------------------------
# CAF Naming Configuration
# ------------------------------------------------------------------------------
caf_naming_configuration = {
  global = {
    workload    = "pp" # Power Platform
    environment = "dev"
    version     = "v1"
  }
  resources = {
    # VNet naming can be customized per resource if needed
    # vnet = {
    #   workload = "powerplatform"
    # }
  }
}

# ------------------------------------------------------------------------------
# CAF Tagging Configuration
# ------------------------------------------------------------------------------
caf_tagging_configuration = {
  global = {
    "WorkloadName"       = "PowerPlatform"
    "DataClassification" = "Confidential"
    "Criticality"        = "High"
    "BusinessUnit"       = "IT"
    "OpsCommitment"      = "Platform Operations"
    "OpsTeam"            = "Cloud Platform Team"
    "CostCenter"         = "IT-Infrastructure"
    "Owner"              = "cloudplatform@contoso.com"
    "Environment"        = "Development"
    "Compliance"         = "CIS-Azure-2.0, MCSB"
  }
  resources = {
    # Resource-specific tags can be added here
  }
}
