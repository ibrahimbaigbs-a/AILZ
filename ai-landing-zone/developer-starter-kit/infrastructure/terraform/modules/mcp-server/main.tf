# MCP Server Deployment Module for Azure Container Apps (Terraform)
# Deploys Model Context Protocol (MCP) servers as separate Container Apps instances

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

variable "mcp_server_name" {
  description = "Name of the MCP server (e.g., 'azure-pricing', 'github', 'azure-devops')"
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.mcp_server_name))
    error_message = "MCP server name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, test, prod)"
  type        = string
  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "Environment must be dev, test, or prod."
  }
}

variable "location" {
  description = "Azure region for deployment"
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}

variable "container_apps_environment_id" {
  description = "Container Apps Environment resource ID"
  type        = string
}

variable "acr_login_server" {
  description = "Azure Container Registry login server"
  type        = string
}

variable "docker_image_name" {
  description = "Docker image name for the MCP server"
  type        = string
}

variable "docker_image_tag" {
  description = "Docker image tag (default: latest)"
  type        = string
  default     = "latest"
}

variable "enable_managed_identity" {
  description = "Enable managed identity for the Container App"
  type        = bool
  default     = true
}

variable "environment_variables" {
  description = "Environment variables for the MCP server"
  type = list(object({
    name  = string
    value = string
  }))
  default = []
}

variable "secrets" {
  description = "Secrets for the MCP server (stored securely)"
  type = list(object({
    name  = string
    value = string
  }))
  default   = []
  sensitive = true
}

variable "cpu_cores" {
  description = "CPU cores allocated to the container (0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0)"
  type        = number
  default     = 0.5
  validation {
    condition     = contains([0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0], var.cpu_cores)
    error_message = "CPU cores must be one of: 0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0"
  }
}

variable "memory_size" {
  description = "Memory allocated to the container (e.g., '1.0Gi')"
  type        = string
  default     = "1.0Gi"
}

variable "min_replicas" {
  description = "Minimum number of replicas"
  type        = number
  default     = 1
}

variable "max_replicas" {
  description = "Maximum number of replicas for auto-scaling"
  type        = number
  default     = 3
  validation {
    condition     = var.max_replicas >= 1 && var.max_replicas <= 10
    error_message = "Max replicas must be between 1 and 10."
  }
}

variable "enable_external_ingress" {
  description = "Enable external ingress (HTTPS access from internet)"
  type        = bool
  default     = true
}

variable "target_port" {
  description = "Target port for the container (default: 8080)"
  type        = number
  default     = 8080
}

variable "enable_cors" {
  description = "Enable CORS for cross-origin requests"
  type        = bool
  default     = true
}

variable "cors_allowed_origins" {
  description = "Allowed CORS origins (empty = all origins)"
  type        = list(string)
  default     = []
}

variable "application_insights_connection_string" {
  description = "Application Insights connection string for telemetry"
  type        = string
  default     = ""
  sensitive   = true
}

# ========================================
# Local Variables
# ========================================

locals {
  # Resource naming following CAF conventions
  container_app_name    = "mcp-${var.mcp_server_name}-${var.project_name}-${var.environment}"
  full_image_reference  = "${var.acr_login_server}/${var.docker_image_name}:${var.docker_image_tag}"

  # Base environment variables
  base_environment_variables = [
    {
      name  = "MCP_SERVER_NAME"
      value = var.mcp_server_name
    },
    {
      name  = "MCP_HOST"
      value = "0.0.0.0"
    },
    {
      name  = "MCP_PORT"
      value = tostring(var.target_port)
    },
    {
      name  = "ENVIRONMENT"
      value = var.environment
    }
  ]

  # Application Insights environment variables
  app_insights_env_vars = var.application_insights_connection_string != "" ? [
    {
      name        = "APPLICATIONINSIGHTS_CONNECTION_STRING"
      secret_name = "app-insights-connection-string"
    }
  ] : []

  # Combine all environment variables
  all_environment_variables = concat(
    local.base_environment_variables,
    var.environment_variables
  )

  # Application Insights secrets
  app_insights_secrets = var.application_insights_connection_string != "" ? [
    {
      name  = "app-insights-connection-string"
      value = var.application_insights_connection_string
    }
  ] : []

  # Combine all secrets
  all_secrets = concat(var.secrets, local.app_insights_secrets)

  # CORS configuration
  cors_policy = var.enable_cors ? {
    allowed_origins    = length(var.cors_allowed_origins) > 0 ? var.cors_allowed_origins : ["*"]
    allowed_methods    = ["GET", "POST", "PUT", "DELETE", "OPTIONS"]
    allowed_headers    = ["*"]
    expose_headers     = []
    max_age            = 3600
    allow_credentials  = false
  } : null

  # Merged tags
  merged_tags = merge(
    var.tags,
    {
      MCPServer  = var.mcp_server_name
      Project    = var.project_name
      Environment = var.environment
    }
  )
}

# ========================================
# Resources
# ========================================

resource "azurerm_container_app" "mcp_server" {
  name                         = local.container_app_name
  location                     = var.location
  resource_group_name          = var.resource_group_name
  container_app_environment_id = var.container_apps_environment_id
  revision_mode                = "Single"
  tags                         = local.merged_tags

  dynamic "identity" {
    for_each = var.enable_managed_identity ? [1] : []
    content {
      type = "SystemAssigned"
    }
  }

  dynamic "secret" {
    for_each = { for s in local.all_secrets : s.name => s }
    content {
      name  = secret.value.name
      value = secret.value.value
    }
  }

  registry {
    server   = var.acr_login_server
    identity = "system"
  }

  dynamic "ingress" {
    for_each = var.enable_external_ingress ? [1] : []
    content {
      external_enabled = true
      target_port      = var.target_port
      transport        = "auto"
      allow_insecure_connections = false

      traffic_weight {
        latest_revision = true
        percentage      = 100
      }

      dynamic "cors_policy" {
        for_each = local.cors_policy != null ? [local.cors_policy] : []
        content {
          allowed_origins      = cors_policy.value.allowed_origins
          allowed_methods      = cors_policy.value.allowed_methods
          allowed_headers      = cors_policy.value.allowed_headers
          expose_headers       = cors_policy.value.expose_headers
          max_age              = cors_policy.value.max_age
          allow_credentials    = cors_policy.value.allow_credentials
        }
      }
    }
  }

  template {
    container {
      name   = var.mcp_server_name
      image  = local.full_image_reference
      cpu    = var.cpu_cores
      memory = var.memory_size

      # Environment variables
      dynamic "env" {
        for_each = { for e in local.all_environment_variables : e.name => e }
        content {
          name  = env.value.name
          value = lookup(env.value, "value", null)
          secret_name = lookup(env.value, "secret_name", null)
        }
      }

      # Application Insights secret references
      dynamic "env" {
        for_each = { for e in local.app_insights_env_vars : e.name => e }
        content {
          name        = env.value.name
          secret_name = env.value.secret_name
        }
      }

      # Liveness probe
      liveness_probe {
        transport = "HTTP"
        port      = var.target_port
        path      = "/health"
        initial_delay = 30
        interval_seconds = 10
        timeout = 5
        failure_count_threshold = 3
      }

      # Readiness probe
      readiness_probe {
        transport = "HTTP"
        port      = var.target_port
        path      = "/health"
        interval_seconds = 5
        timeout = 3
        success_count_threshold = 1
        failure_count_threshold = 3
      }
    }

    min_replicas = var.min_replicas
    max_replicas = var.max_replicas

    http_scale_rule {
      name                = "http-scaling-rule"
      concurrent_requests = "100"
    }
  }
}

# ========================================
# Outputs
# ========================================

output "container_app_name" {
  description = "Name of the deployed Container App"
  value       = azurerm_container_app.mcp_server.name
}

output "fqdn" {
  description = "Fully qualified domain name (FQDN) of the Container App"
  value       = var.enable_external_ingress ? azurerm_container_app.mcp_server.ingress[0].fqdn : ""
}

output "mcp_server_url" {
  description = "MCP server endpoint URL (HTTPS)"
  value       = var.enable_external_ingress ? "https://${azurerm_container_app.mcp_server.ingress[0].fqdn}" : ""
}

output "managed_identity_principal_id" {
  description = "System-assigned managed identity principal ID"
  value       = var.enable_managed_identity ? azurerm_container_app.mcp_server.identity[0].principal_id : ""
}

output "managed_identity_tenant_id" {
  description = "System-assigned managed identity tenant ID"
  value       = var.enable_managed_identity ? azurerm_container_app.mcp_server.identity[0].tenant_id : ""
}

output "resource_id" {
  description = "Resource ID of the Container App"
  value       = azurerm_container_app.mcp_server.id
}

output "health_endpoint" {
  description = "MCP server health endpoint"
  value       = var.enable_external_ingress ? "https://${azurerm_container_app.mcp_server.ingress[0].fqdn}/health" : ""
}
