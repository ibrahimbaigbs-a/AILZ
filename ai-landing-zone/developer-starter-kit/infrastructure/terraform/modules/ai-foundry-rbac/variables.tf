# Input Variables for AI Foundry RBAC Assignment Module

variable "cognitive_services_account_name" {
  description = "Name of the Cognitive Services account (AI Foundry hub) with system-assigned managed identity"
  type        = string
}

variable "cognitive_services_resource_group" {
  description = "Name of the resource group containing the Cognitive Services account"
  type        = string
}

variable "ai_search_service_name" {
  description = "Name of the Azure AI Search service to grant permissions to"
  type        = string
}

variable "ai_search_resource_group" {
  description = "Name of the resource group containing the Azure AI Search service"
  type        = string
}

variable "deploy_rbac" {
  description = "Whether to deploy RBAC role assignments (set to false to skip if identity polling issues occur)"
  type        = bool
  default     = true
}
