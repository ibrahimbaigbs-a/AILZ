data "external" "ai_foundry_identity" {
  count = var.enable_ai_foundry_rbac_assignments && try(var.ai_foundry_definition.deploy, true) ? 1 : 0
  program = [
    "pwsh",
    "-File",
    "${path.module}/../scripts/terraform/get-ai-foundry-identity.ps1"
  ]

  query = {
    resource_id     = module.foundry_ptn.resource_id
    api_version     = "2025-04-01-preview"
    timeout_seconds = tostring(var.ai_foundry_identity_wait_seconds)
    poll_seconds    = "30"
  }

  depends_on = [module.foundry_ptn]
}
