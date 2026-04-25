# ============================================================================
# Bot Service App ID Validation - Hybrid Approach
# ============================================================================
# This module validates that the user-provided MSA App ID exists in the
# Microsoft Entra ID tenant before deploying the Bot Service.
#
# Validation Strategy:
# - Uses Azure CLI via Terraform external data source
# - Queries service principals by appId during terraform plan
# - Provides clear error messages if App ID doesn't exist
# - Skips validation if Bot Service deployment is disabled
#
# Requirements:
# - Azure CLI must be installed (az)
# - User must be authenticated (az login)
# - User must have Directory.Read.All or equivalent permission
#
# Note: This approach was chosen over the msgraph Terraform provider due to:
# - msgraph v0.2.0 limitations (no OData filters, unreliable client secrets)
# - msgraph v0.4+ doesn't exist (only 0.1.1 and 0.2.0 available)
# - Azure CLI provides reliable, production-ready validation
# ============================================================================

# Determine if validation should run
locals {
  bot_app_id_validation_should_run = (
    local.bot_service_should_deploy &&
    var.bot_service_definition.msa_app_id != null &&
    var.bot_service_definition.msa_app_id != ""
  )

  bot_app_id_to_validate = var.bot_service_definition.msa_app_id
}

# External data source to validate App ID using Azure CLI
data "external" "bot_app_id_validation" {
  count = local.bot_app_id_validation_should_run ? 1 : 0

  program = ["pwsh", "-File", "${path.module}/scripts/validate-bot-app-id.ps1", "-AppId", local.bot_app_id_to_validate]

  # Note: This runs during terraform plan/apply
  # The script outputs JSON: { "exists": "true"/"false", "app_id": "...", "error": "..." }
}

# Parse validation results
locals {
  # Check if validation encountered an error (e.g., Azure CLI not available/authenticated)
  bot_app_id_validation_has_error = local.bot_app_id_validation_should_run ? (
    try(data.external.bot_app_id_validation[0].result.error != "", false)
  ) : false

  bot_app_id_validation_error = local.bot_app_id_validation_should_run ? (
    try(data.external.bot_app_id_validation[0].result.error, "")
  ) : ""

  bot_app_id_validation_exists = local.bot_app_id_validation_should_run ? (
    try(data.external.bot_app_id_validation[0].result.exists == "true", false)
  ) : true # Skip validation if not deploying

  # Generate helpful error message
  bot_app_id_validation_error_message = local.bot_app_id_validation_has_error ? format(
    <<-EOT
    Bot Service App ID Validation Error
    
    Failed to validate App ID '%s': %s
    
    Please resolve the error and try again.
    EOT
    ,
    local.bot_app_id_to_validate,
    local.bot_app_id_validation_error
    ) : (!local.bot_app_id_validation_exists ? format(
      <<-EOT
    Bot Service App ID Validation Failed
    
    The configured msa_app_id '%s' does not exist in the current Microsoft Entra ID tenant.
    
    Resolution Steps:
    
    1. Verify the App ID is correct in your tfvars file
    
    2. Create the Microsoft Entra app registration manually:
       
       Option A - Azure Portal:
       - Navigate to: Microsoft Entra ID > App registrations > New registration
       - Name: Give your bot app a meaningful name (e.g., 'ai-lz-bot-app-dev')
       - Supported account types: Select 'SingleTenant' to match your bot configuration
       - Redirect URI: Leave blank (not needed for bot service)
       - Click 'Register'
       - Copy the 'Application (client) ID' from the overview page
       - Update your tfvars: msa_app_id = "<copied-app-id>"
       
       Option B - Azure CLI:
       az ad app create --display-name "ai-lz-bot-app-dev" --sign-in-audience "AzureADMyOrg"
       # Copy the 'appId' from the output
       # Update your tfvars: msa_app_id = "<copied-app-id>"
       
       Option C - PowerShell:
       New-AzADApplication -DisplayName "ai-lz-bot-app-dev" -SignInAudience "AzureADMyOrg"
       # Copy the 'AppId' from the output
       # Update your tfvars: msa_app_id = "<copied-app-id>"
    
    3. Ensure the app registration has a service principal:
       az ad sp create --id "<your-app-id>"
    
    4. Re-run terraform plan after updating the App ID
    
    For more information, see:
    - Microsoft Learn: https://learn.microsoft.com/en-us/azure/bot-service/bot-service-quickstart-registration
    - AI Landing Zone Docs: docs/BOT_SERVICE_AUTOMATION_IMPLEMENTATION_PLAN.md
    EOT
      ,
      local.bot_app_id_to_validate
  ) : "")
}

# Validation resource - fails deployment if App ID validation has errors or App ID doesn't exist
resource "terraform_data" "bot_app_id_validation" {
  count = local.bot_app_id_validation_should_run ? 1 : 0

  lifecycle {
    precondition {
      condition     = !local.bot_app_id_validation_has_error && local.bot_app_id_validation_exists
      error_message = local.bot_app_id_validation_error_message
    }
  }
}
