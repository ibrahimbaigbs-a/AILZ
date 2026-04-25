# AI Foundry Model Deployment Module

Terraform module for deploying LLM models (embedding and chat) to an existing Azure Cognitive Services account (AI Foundry hub).

## Features

- Deploys embedding models (e.g., text-embedding-3-large) for Azure AI Search integration
- Deploys chat models (e.g., GPT-5.1, GPT-5, GPT-4o, o-series) for conversational AI
- Supports configurable SKUs, versions, and capacities
- Enables automatic version upgrades when new default versions are available
- Includes Microsoft Default RAI policy for responsible AI guardrails
- Sequential deployment to avoid conflicts (embedding first, then chat)

## Usage

```hcl
module "ai_foundry_models" {
  source = "./modules/ai-foundry-models"

  cognitive_services_account_name = "ai-foundry-hub-name"
  resource_group_name            = "rg-ai-landing-zone"

  embedding_model = {
    deploy          = true
    name            = "text-embedding-3-large"
    deployment_name = "text-embedding-3-large"
    version         = "1"
    sku_name        = "Standard"
    capacity        = 1
  }

  chat_model = {
    deploy          = true
    name            = "gpt-5.1"
    deployment_name = "gpt-5.1-chat"
    version         = "2025-01-15"
    sku_name        = "GlobalStandard"
    capacity        = 10
  }

  tags = {
    Environment = "dev"
    Project     = "my-agent"
    ManagedBy   = "Terraform"
  }
}
```

## Requirements

| Name      | Version  |
| --------- | -------- |
| terraform | >= 1.5.0 |
| azurerm   | ~> 3.85  |

## Providers

| Name    | Version |
| ------- | ------- |
| azurerm | ~> 3.85 |

## Inputs

| Name                            | Description                                                          | Type            | Default          | Required |
| ------------------------------- | -------------------------------------------------------------------- | --------------- | ---------------- | :------: |
| cognitive_services_account_name | Name of the existing Cognitive Services account (AI Foundry hub)     | `string`        | n/a              |   yes    |
| resource_group_name             | Name of the resource group containing the Cognitive Services account | `string`        | n/a              |   yes    |
| embedding_model                 | Embedding model deployment configuration                             | `object({...})` | See variables.tf |    no    |
| chat_model                      | Chat model deployment configuration                                  | `object({...})` | See variables.tf |    no    |
| tags                            | Tags to apply to model deployments                                   | `map(string)`   | `{}`             |    no    |

## Outputs

| Name                            | Description                                                     |
| ------------------------------- | --------------------------------------------------------------- |
| embedding_deployment_name       | Embedding model deployment name                                 |
| embedding_model_name            | Embedding model name (use `embedding_model` workflow parameter) |
| chat_deployment_name            | Chat model deployment name                                      |
| chat_model_name                 | Chat model name (use `chat_model` workflow parameter)           |
| cognitive_services_account_name | Cognitive Services account name                                 |
| cognitive_services_account_id   | Cognitive Services account ID                                   |
| models_deployed                 | Indicates which models were deployed (embedding, chat, or both) |

## Supported Models

### Embedding Models

- text-embedding-3-large (recommended for Azure AI Search)
- text-embedding-3-small
- text-embedding-ada-002

### Chat Models (GPT-5.1 Series - Latest)

- gpt-5.1 (400K context, best reasoning)
- gpt-5.1-chat (128K context, conversational)
- gpt-5.1-codex (code specialized)

### Chat Models (GPT-5 Series)

- gpt-5 (production-ready)
- gpt-5-mini (cost-effective)
- gpt-5-nano (lightweight)
- gpt-5-chat (conversational)
- gpt-5-pro (advanced)

### Chat Models (GPT-4.1 Series)

- gpt-4.1
- gpt-4.1-mini
- gpt-4.1-nano

### Chat Models (o-series Reasoning Models)

- o4-mini
- o3
- o3-mini
- o3-pro
- codex-mini

### Chat Models (GPT-4o Series)

- gpt-4o (multi-modal)
- gpt-4o-mini (cost-effective)

### Third-Party Models (via Azure Foundry)

- DeepSeek V3.1/R1 series
- Llama 4 Maverick/3.3
- Grok 3/4 series
- Mistral Document AI
- Claude 3.5/3 Sonnet/Opus
- Gemini 2.0 Flash/Pro

## Regional Availability

Before deployment, verify model availability in your target Azure region using:

```bash
az cognitiveservices account list-models \
  --resource-group <rg-name> \
  --name <cognitive-account-name> \
  --query "[?name=='<model-name>'].name" \
  --output tsv
```

## Dependencies

This module requires:

- Existing Azure Cognitive Services account (AI Foundry hub)
- Appropriate Azure RBAC permissions to create cognitive deployments
- Region support for selected models

## Notes

- Embedding models are deployed before chat models to avoid conflicts
- Both deployments use `create_before_destroy` lifecycle to enable updates
- Version upgrade option set to `OnceNewDefaultVersionAvailable` for automatic updates
- Chat models include Microsoft Default RAI policy for responsible AI guardrails
- Capacity can be scaled based on workload requirements

## Related Modules

- `ai-foundry-rbac` - RBAC role assignments for AI Foundry integration with Azure AI Search
