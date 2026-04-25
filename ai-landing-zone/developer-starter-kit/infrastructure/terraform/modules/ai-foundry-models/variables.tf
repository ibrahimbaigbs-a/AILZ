# Input Variables for AI Foundry Model Deployment Module

variable "cognitive_services_account_name" {
  description = "Name of the existing Cognitive Services account (AI Foundry hub)"
  type        = string
}

variable "resource_group_name" {
  description = "Name of the resource group containing the Cognitive Services account"
  type        = string
}

variable "embedding_model" {
  description = "Embedding model deployment configuration"
  type = object({
    deploy          = bool
    name            = string
    deployment_name = string
    version         = string
    sku_name        = string
    capacity        = number
  })
  default = {
    deploy          = true
    name            = "text-embedding-3-large"
    deployment_name = "text-embedding-3-large"
    version         = "1"
    sku_name        = "GlobalStandard"
    capacity        = 300
  }
}

variable "chat_model" {
  description = "Chat model deployment configuration"
  type = object({
    deploy          = bool
    name            = string
    deployment_name = string
    version         = string
    sku_name        = string
    capacity        = number
  })
  default = {
    deploy          = true
    name            = "gpt-4o"
    deployment_name = "gpt-4o"
    version         = "2024-08-06"
    sku_name        = "GlobalStandard"
    capacity        = 10
  }
}

variable "tags" {
  description = "Tags to apply to model deployments"
  type        = map(string)
  default     = {}
}
