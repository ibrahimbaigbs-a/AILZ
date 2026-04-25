# =============================================================================
# Container Apps Job - GitHub Actions Runner
# AI Landing Zone - Serverless Self-Hosted Runner (Terraform)
#
# This module deploys an event-driven Container Apps Job that runs GitHub Actions
# as ephemeral self-hosted runners. The job scales to zero when idle and
# automatically spins up runners when workflows are queued.
#
# Key features:
# - Event-driven scaling via KEDA github-runner scaler
# - Ephemeral runners (single job execution, then exit)
# - VNet integration for private endpoint access
# - Managed identity for ACR image pull
# - Pay-per-execution billing model
#
# Reference: https://learn.microsoft.com/en-us/azure/container-apps/tutorial-ci-cd-runners-jobs
# =============================================================================

# =============================================================================
# Locals
# =============================================================================
locals {
  # Compute GitHub API URLs based on runner scope
  github_api_url = "https://api.github.com"
  gh_url         = var.runner_scope == "org" ? "https://github.com/${var.github_owner}" : "https://github.com/${var.github_owner}/${var.github_repo}"

  registration_token_api_url = var.runner_scope == "org" ? "${local.github_api_url}/orgs/${var.github_owner}/actions/runners/registration-token" : "${local.github_api_url}/repos/${var.github_owner}/${var.github_repo}/actions/runners/registration-token"

  # Default tags
  default_tags = {
    "ai-landing-zone-component" = "github-runner"
    "github-owner"              = var.github_owner
    "github-repo"               = var.github_repo
    "runner-scope"              = var.runner_scope
  }

  tags = merge(local.default_tags, var.tags)
}

# =============================================================================
# Container Apps Job - GitHub Runner
# =============================================================================
resource "azurerm_container_app_job" "github_runner" {
  name                         = var.name
  location                     = var.location
  resource_group_name          = var.resource_group_name
  container_app_environment_id = var.container_apps_environment_id
  replica_timeout_in_seconds   = var.replica_timeout
  replica_retry_limit          = var.replica_retry_limit

  # Event-driven trigger configuration for KEDA github-runner scaler
  event_trigger_config {
    parallelism              = var.max_executions
    replica_completion_count = 1

    scale {
      min_executions              = var.min_executions
      max_executions              = var.max_executions
      polling_interval_in_seconds = var.polling_interval

      rules {
        name             = "github-runner-scale-rule"
        type             = "github-runner"
        custom_rule_type = "github-runner"

        metadata = {
          owner                     = var.github_owner
          repos                     = var.runner_scope == "repo" ? var.github_repo : ""
          runnerScope               = var.runner_scope
          targetWorkflowQueueLength = "1"
          applicationID             = ""
          installationID            = ""
          labels                    = var.runner_labels
        }

        authentication {
          secret_name       = "github-pat"
          trigger_parameter = "personalAccessToken"
        }
      }
    }
  }

  template {
    container {
      name   = "github-runner"
      image  = "${var.container_registry_login_server}/${var.container_image}"
      cpu    = var.cpu
      memory = var.memory

      env {
        name        = "GITHUB_PAT"
        secret_name = "github-pat"
      }

      env {
        name  = "GH_URL"
        value = local.gh_url
      }

      env {
        name  = "REGISTRATION_TOKEN_API_URL"
        value = local.registration_token_api_url
      }

      env {
        name  = "RUNNER_NAME_PREFIX"
        value = var.runner_name_prefix
      }

      env {
        name  = "RUNNER_LABELS"
        value = var.runner_labels
      }

      env {
        name  = "RUNNER_GROUP"
        value = var.runner_group
      }
    }
  }

  # Registry configuration for ACR
  registry {
    server   = var.container_registry_login_server
    identity = var.user_assigned_identity_id != "" ? var.user_assigned_identity_id : "System"
  }

  secret {
    name  = "github-pat"
    value = var.github_pat
  }

  # Identity configuration
  dynamic "identity" {
    for_each = var.user_assigned_identity_id != "" ? [1] : []
    content {
      type         = "UserAssigned"
      identity_ids = [var.user_assigned_identity_id]
    }
  }

  dynamic "identity" {
    for_each = var.user_assigned_identity_id == "" ? [1] : []
    content {
      type = "SystemAssigned"
    }
  }

  tags = local.tags

  lifecycle {
    ignore_changes = [
      # Ignore changes to secrets (managed externally)
      secret
    ]
  }
}
