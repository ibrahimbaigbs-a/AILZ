# Terraform Backend Configuration for Azure Storage
# This enables remote state management for GitHub Actions workflows
# and supports incremental deployments without destroying/recreating resources.
#
# Prerequisites:
# 1. Create an Azure Storage Account for Terraform state
# 2. Create a container named "tfstate" in the storage account
# 3. Configure GitHub Secrets with storage account access credentials
#
# State File Structure:
# - Container: tfstate
# - Key: {resource_group_name}.tfstate (dynamic per deployment)
#
# Benefits:
# - ✅ Persistent state across workflow runs
# - ✅ Support for incremental updates (terraform plan/apply)
# - ✅ State locking to prevent concurrent modifications
# - ✅ Team collaboration with shared state
# - ✅ State history and versioning (via storage account features)

terraform {
  backend "azurerm" {
    # Backend configuration is provided via CLI parameters or environment variables
    # to support multiple environments and dynamic resource group names.
    #
    # Required parameters (passed via -backend-config or TF_VAR_* environment variables):
    # - resource_group_name: Resource group containing the storage account
    # - storage_account_name: Storage account for Terraform state
    # - container_name: Container name (typically "tfstate")
    # - key: State file name (e.g., "rg-ai-lz-tf-int-eastus2-v1_7_0.tfstate")
    # - use_azuread_auth: true (required - storage account has key-based auth disabled)
    #
    # Authentication:
    # Uses Azure AD (Entra ID) authentication instead of storage account keys.
    # This is required because the backend storage account has key-based authentication
    # disabled for security compliance (Microsoft Secure Future Initiative).
    #
    # The authenticated identity (Service Principal or Managed Identity) must have:
    # - "Storage Blob Data Contributor" or "Storage Blob Data Owner" role on the storage account
    #
    # For GitHub Actions: Uses OIDC with Managed Identity (configured via ARM_* env vars)
    # For Local Development: Uses Azure CLI authentication (az login)
    #
    # Example CLI usage:
    #   terraform init \
    #     -backend-config="resource_group_name=rg-terraform-state" \
    #     -backend-config="storage_account_name=sttfstateailz" \
    #     -backend-config="container_name=tfstate" \
    #     -backend-config="key=rg-ai-lz-tf-int-eastus2-v1_7_0.tfstate" \
    #     -backend-config="use_azuread_auth=true"
  }
}
