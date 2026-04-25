# =============================================================================
# Container Apps GitHub Runner - Variables
# =============================================================================

variable "name" {
  type        = string
  description = "Name of the Container Apps Job for GitHub Runner."
}

variable "location" {
  type        = string
  description = "Azure region for the Container Apps Job."
}

variable "resource_group_name" {
  type        = string
  description = "Name of the resource group."
}

variable "container_apps_environment_id" {
  type        = string
  description = "Resource ID of the Container Apps Environment."
}

variable "container_registry_login_server" {
  type        = string
  description = "Container registry login server (e.g., myacr.azurecr.io)."
}

variable "container_image" {
  type        = string
  description = "Container image name and tag (e.g., github-actions-runner:1.0)."
  default     = "github-actions-runner:latest"
}

variable "github_owner" {
  type        = string
  description = "GitHub repository owner (organization or username)."
}

variable "github_repo" {
  type        = string
  description = "GitHub repository name. For org-level runners, use the organization name."
}

variable "github_pat" {
  type        = string
  description = "GitHub Personal Access Token with repo/admin:org scope."
  sensitive   = true
}

variable "runner_scope" {
  type        = string
  description = "Runner scope: 'repo' for repository-level, 'org' for organization-level."
  default     = "repo"
  validation {
    condition     = contains(["repo", "org"], var.runner_scope)
    error_message = "runner_scope must be 'repo' or 'org'."
  }
}

variable "max_executions" {
  type        = number
  description = "Maximum concurrent job executions."
  default     = 10
  validation {
    condition     = var.max_executions >= 1 && var.max_executions <= 50
    error_message = "max_executions must be between 1 and 50."
  }
}

variable "min_executions" {
  type        = number
  description = "Minimum job executions (set to 0 for scale-to-zero)."
  default     = 0
  validation {
    condition     = var.min_executions >= 0 && var.min_executions <= 10
    error_message = "min_executions must be between 0 and 10."
  }
}

variable "polling_interval" {
  type        = number
  description = "Polling interval in seconds for checking GitHub queue."
  default     = 30
  validation {
    condition     = var.polling_interval >= 15 && var.polling_interval <= 300
    error_message = "polling_interval must be between 15 and 300."
  }
}

variable "replica_timeout" {
  type        = number
  description = "Maximum job execution time in seconds (default: 30 minutes)."
  default     = 1800
  validation {
    condition     = var.replica_timeout >= 60 && var.replica_timeout <= 86400
    error_message = "replica_timeout must be between 60 and 86400."
  }
}

variable "replica_retry_limit" {
  type        = number
  description = "Number of retries for failed job executions."
  default     = 0
  validation {
    condition     = var.replica_retry_limit >= 0 && var.replica_retry_limit <= 5
    error_message = "replica_retry_limit must be between 0 and 5."
  }
}

variable "cpu" {
  type        = string
  description = "CPU allocation per job execution."
  default     = "2.0"
  validation {
    condition     = contains(["0.25", "0.5", "1.0", "2.0", "4.0"], var.cpu)
    error_message = "cpu must be one of: 0.25, 0.5, 1.0, 2.0, 4.0"
  }
}

variable "memory" {
  type        = string
  description = "Memory allocation per job execution."
  default     = "4Gi"
  validation {
    condition     = contains(["0.5Gi", "1Gi", "2Gi", "4Gi", "8Gi", "16Gi"], var.memory)
    error_message = "memory must be one of: 0.5Gi, 1Gi, 2Gi, 4Gi, 8Gi, 16Gi"
  }
}

variable "user_assigned_identity_id" {
  type        = string
  description = "Optional. User-assigned managed identity resource ID for ACR pull."
  default     = ""
}

variable "runner_name_prefix" {
  type        = string
  description = "Optional. Runner name prefix for identification."
  default     = "aca-runner"
}

variable "runner_labels" {
  type        = string
  description = "Optional. Custom runner labels (comma-separated)."
  default     = "self-hosted,linux,x64,azure,container-apps,ai-landing-zone"
}

variable "runner_group" {
  type        = string
  description = "Optional. Runner group name."
  default     = "Default"
}

variable "tags" {
  type        = map(string)
  description = "Tags to apply to the job."
  default     = {}
}
