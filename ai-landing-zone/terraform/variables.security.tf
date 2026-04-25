# Security Group Object IDs variable for Key Vault, Storage Account, Container Apps, and App Configuration RBAC
variable "security_group_object_ids" {
  type        = list(string)
  default     = []
  description = <<DESCRIPTION
Optional. Security Group Object IDs to grant Key Vault, Storage Account, Container Apps, and App Configuration access.
When specified, these groups receive:
- Key Vault: 'Key Vault Secrets User' role for reading secrets
- Storage Account: 'Storage Blob Data Contributor' role for read/write/delete access to blob containers and data (REQUIRED for AI Foundry File search)
- Container Apps Environment: 'Container Apps Contributor' role for managing Container Apps
- App Configuration: 'App Configuration Data Reader' and 'App Configuration Data Owner' roles

This enables secure credential management, blob storage access, Container Apps management, and configuration access for authorized security groups using Entra ID (Azure AD) authentication.
DESCRIPTION
}
