# =============================================================================
# Container Apps GitHub Runner - Outputs
# =============================================================================

output "job_id" {
  description = "Resource ID of the Container Apps Job."
  value       = azurerm_container_app_job.github_runner.id
}

output "job_name" {
  description = "Name of the Container Apps Job."
  value       = azurerm_container_app_job.github_runner.name
}

output "runner_labels" {
  description = "Labels assigned to the GitHub runner for workflow targeting."
  value       = var.runner_labels
}

output "gh_url" {
  description = "GitHub URL for runner registration."
  value       = local.gh_url
}

output "runner_scope" {
  description = "Scope of the runner (repo or org)."
  value       = var.runner_scope
}

output "principal_id" {
  description = "Principal ID of the system-assigned managed identity (if using system-assigned)."
  value       = try(azurerm_container_app_job.github_runner.identity[0].principal_id, null)
}
