# ---------------------------------------------------------------------------------------------------------------------
# Azure AI Search Shared Private Links
# Required for private, managed connectivity from Azure AI Search to:
# - Main Storage Account (blob)
# - AI Foundry (openai_account)
#
# NOTE: These are *shared private link resources* owned by the Search service and require approval on the target resources.
# ---------------------------------------------------------------------------------------------------------------------

resource "azapi_resource" "ai_search_spl_storage_blob" {
  count = try(var.ks_ai_search_definition.deploy, true) && local.ai_foundry_should_deploy && local.ai_foundry_has_storage_accounts && local.ai_foundry_primary_storage_id != null ? 1 : 0

  type      = "Microsoft.Search/searchServices/sharedPrivateLinkResources@2023-11-01"
  name      = "spl-${local.ks_ai_search_name}-blob"
  parent_id = module.search_service[0].resource_id

  body = {
    properties = {
      privateLinkResourceId = local.ai_foundry_primary_storage_id
      groupId               = "blob"
      requestMessage        = "AI Landing Zone: allow Azure AI Search access to Storage Blob via shared private link."
    }
  }

  create_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  delete_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  read_headers              = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  update_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  schema_validation_enabled = false

  depends_on = [
    module.search_service,
    module.foundry_ptn,
    time_sleep.ai_search_deployment_complete,
    time_sleep.ai_foundry_deployment_complete
  ]
}

resource "azapi_resource" "ai_search_spl_foundry_openai" {
  count = try(var.ks_ai_search_definition.deploy, true) && local.ai_foundry_should_deploy ? 1 : 0

  type      = "Microsoft.Search/searchServices/sharedPrivateLinkResources@2023-11-01"
  name      = "spl-${local.ks_ai_search_name}-openai"
  parent_id = module.search_service[0].resource_id

  body = {
    properties = {
      privateLinkResourceId = module.foundry_ptn.resource_id
      groupId               = "openai_account"
      requestMessage        = "AI Landing Zone: allow Azure AI Search access to AI Foundry OpenAI account via shared private link."
    }
  }

  create_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  delete_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  read_headers              = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  update_headers            = var.enable_telemetry ? { "User-Agent" : local.avm_azapi_header } : null
  schema_validation_enabled = false

  provisioner "local-exec" {
    interpreter = ["pwsh", "-NoLogo", "-NoProfile", "-Command"]

    command = try(var.ks_ai_search_definition.auto_approve_shared_private_links, false) ? join(" ", [
      "pwsh -NoLogo -NoProfile -File ../scripts/common/approve-ai-search-shared-private-links.ps1",
      "-StorageAccountResourceId '${try(local.ai_foundry_primary_storage_id, "")}'",
      "-OpenAiAccountResourceId '${module.foundry_ptn.resource_id}'"
    ]) : "Write-Host 'SPL auto-approval disabled (ks_ai_search_definition.auto_approve_shared_private_links=false)'"
  }

  depends_on = [
    module.search_service,
    module.foundry_ptn,
    azapi_resource.ai_search_spl_storage_blob,
    time_sleep.ai_search_deployment_complete,
    time_sleep.ai_foundry_deployment_complete
  ]
}
