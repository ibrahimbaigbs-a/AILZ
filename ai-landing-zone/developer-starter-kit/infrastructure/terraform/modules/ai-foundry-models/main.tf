# AI Foundry Model Deployment Module
# Deploys LLM models (embedding and chat) to an existing Cognitive Services account

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85"
    }
  }
}

# Data source to reference existing Cognitive Services account
data "azurerm_cognitive_account" "ai_foundry" {
  name                = var.cognitive_services_account_name
  resource_group_name = var.resource_group_name
}

# Deploy embedding model (text-embedding-3-large)
resource "azurerm_cognitive_deployment" "embedding" {
  count = var.embedding_model.deploy ? 1 : 0

  name                 = var.embedding_model.deployment_name
  cognitive_account_id = data.azurerm_cognitive_account.ai_foundry.id

  model {
    format  = "OpenAI"
    name    = var.embedding_model.name
    version = var.embedding_model.version
  }

  scale {
    type     = var.embedding_model.sku_name
    capacity = var.embedding_model.capacity
  }

  version_upgrade_option = "OnceNewDefaultVersionAvailable"

  lifecycle {
    create_before_destroy = true
  }
}

# Deploy chat model (gpt-4o, gpt-5, etc.)
resource "azurerm_cognitive_deployment" "chat" {
  count = var.chat_model.deploy ? 1 : 0

  name                 = var.chat_model.deployment_name
  cognitive_account_id = data.azurerm_cognitive_account.ai_foundry.id

  model {
    format  = "OpenAI"
    name    = var.chat_model.name
    version = var.chat_model.version
  }

  scale {
    type     = var.chat_model.sku_name
    capacity = var.chat_model.capacity
  }

  rai_policy_name        = "Microsoft.Default"
  version_upgrade_option = "OnceNewDefaultVersionAvailable"

  lifecycle {
    create_before_destroy = true
  }

  # Deploy chat model after embedding model to avoid conflicts
  depends_on = [
    azurerm_cognitive_deployment.embedding
  ]
}
