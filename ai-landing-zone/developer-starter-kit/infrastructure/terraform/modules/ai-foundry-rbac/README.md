# AI Foundry RBAC Assignment Module

Terraform module for assigning Azure AI Search roles to AI Foundry's system-assigned managed identity.

## Features

- Assigns "Search Index Data Contributor" role for indexing operations
- Assigns "Search Service Contributor" role for service management
- Uses AI Foundry's system-assigned managed identity for secure authentication
- Configurable deployment toggle for flexible multi-stage workflows
- Graceful degradation support for identity polling issues

## Usage

```hcl
module "ai_foundry_rbac" {
  source = "./modules/ai-foundry-rbac"

  cognitive_services_account_name   = "ai-foundry-hub-name"
  cognitive_services_resource_group = "rg-ai-landing-zone"
  ai_search_service_name            = "ai-search-service-name"
  ai_search_resource_group          = "rg-ai-landing-zone"
  deploy_rbac                       = true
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

| Name                              | Description                                                                                     | Type     | Default | Required |
| --------------------------------- | ----------------------------------------------------------------------------------------------- | -------- | ------- | :------: |
| cognitive_services_account_name   | Name of the Cognitive Services account (AI Foundry hub) with system-assigned managed identity   | `string` | n/a     |   yes    |
| cognitive_services_resource_group | Name of the resource group containing the Cognitive Services account                            | `string` | n/a     |   yes    |
| ai_search_service_name            | Name of the Azure AI Search service to grant permissions to                                     | `string` | n/a     |   yes    |
| ai_search_resource_group          | Name of the resource group containing the Azure AI Search service                               | `string` | n/a     |   yes    |
| deploy_rbac                       | Whether to deploy RBAC role assignments (set to false to skip if identity polling issues occur) | `bool`   | `true`  |    no    |

## Outputs

| Name                               | Description                                           |
| ---------------------------------- | ----------------------------------------------------- |
| rbac_deployed                      | Indicates whether RBAC role assignments were deployed |
| principal_id                       | Principal ID of the AI Foundry managed identity       |
| ai_foundry_account_id              | AI Foundry Cognitive Services account ID              |
| ai_search_service_id               | Azure AI Search service ID                            |
| search_index_contributor_role_id   | Role assignment ID for Search Index Data Contributor  |
| search_service_contributor_role_id | Role assignment ID for Search Service Contributor     |
| deployment_status                  | Deployment status message                             |

## Role Assignments

### Search Index Data Contributor

Grants AI Foundry the ability to:

- Create, update, and delete search indexes
- Upload documents to indexes
- Query search indexes

### Search Service Contributor

Grants AI Foundry the ability to:

- Manage search service configuration
- Create and manage data sources
- Configure indexers

## Prerequisites

- AI Foundry Cognitive Services account must have **system-assigned managed identity enabled**
- Azure AI Search service must exist in the same or accessible subscription
- User deploying must have **Owner or User Access Administrator** role on AI Search service

## Deployment Toggle Usage

The `deploy_rbac` variable enables flexible deployment workflows:

### Scenario 1: Standard Deployment (RBAC Enabled)

```hcl
deploy_rbac = true  # Default - create role assignments automatically
```

### Scenario 2: Multi-Stage Deployment (RBAC Disabled Initially)

```hcl
deploy_rbac = false  # Skip RBAC during initial deployment
```

Then enable later after identity propagation:

```hcl
deploy_rbac = true  # Enable in subsequent deployment
```

### Scenario 3: Manual RBAC Management

```hcl
deploy_rbac = false  # Skip automation, manage roles manually via Azure Portal/CLI
```

## Graceful Degradation

If identity polling encounters transient issues, set `deploy_rbac = false` to:

- Complete infrastructure deployment without RBAC assignment
- Allow manual role configuration via Azure Portal or Azure CLI
- Re-enable later via `deploy_rbac = true` for automated management

## Manual RBAC Configuration

If automated deployment fails or `deploy_rbac = false`, assign roles manually:

```bash
# Get AI Foundry managed identity principal ID
PRINCIPAL_ID=$(az cognitiveservices account show \
  --name <ai-foundry-name> \
  --resource-group <rg-name> \
  --query "identity.principalId" \
  --output tsv)

# Assign Search Index Data Contributor role
az role assignment create \
  --assignee $PRINCIPAL_ID \
  --role "Search Index Data Contributor" \
  --scope /subscriptions/<sub-id>/resourceGroups/<rg-name>/providers/Microsoft.Search/searchServices/<search-name>

# Assign Search Service Contributor role
az role assignment create \
  --assignee $PRINCIPAL_ID \
  --role "Search Service Contributor" \
  --scope /subscriptions/<sub-id>/resourceGroups/<rg-name>/providers/Microsoft.Search/searchServices/<search-name>
```

## Integration with AI Foundry Models

This module is designed to work alongside the `ai-foundry-models` module:

```hcl
# Deploy models first
module "ai_foundry_models" {
  source = "./modules/ai-foundry-models"
  # ... configuration
}

# Then assign RBAC for AI Search integration
module "ai_foundry_rbac" {
  source = "./modules/ai-foundry-rbac"

  cognitive_services_account_name   = module.ai_foundry_models.cognitive_services_account_name
  cognitive_services_resource_group = var.ai_landing_zone_resource_group
  ai_search_service_name            = var.ai_search_service_name
  ai_search_resource_group          = var.ai_landing_zone_resource_group
  deploy_rbac                       = true

  depends_on = [module.ai_foundry_models]
}
```

## Troubleshooting

### Error: "Cannot find managed identity"

**Cause:** AI Foundry instance doesn't have system-assigned managed identity enabled.

**Resolution:**

```bash
az cognitiveservices account update \
  --name <ai-foundry-name> \
  --resource-group <rg-name> \
  --assign-identity [system]
```

### Error: "Principal ID not found in directory"

**Cause:** Managed identity hasn't propagated to Azure AD yet.

**Resolution:** Wait 60-120 seconds and retry, or use `deploy_rbac = false` and re-enable later.

### Error: "Insufficient privileges"

**Cause:** User doesn't have permissions to assign roles on AI Search service.

**Resolution:** Request Owner or User Access Administrator role on the AI Search service resource.

## Notes

- Role assignments use `skip_service_principal_aad_check = true` to handle eventual consistency
- Principal type set to `ServicePrincipal` for managed identity RBAC
- Both roles are required for full AI Foundry + AI Search integration
- RBAC assignments are idempotent - safe to re-run

## Related Modules

- `ai-foundry-models` - Deploy LLM models to AI Foundry hub
