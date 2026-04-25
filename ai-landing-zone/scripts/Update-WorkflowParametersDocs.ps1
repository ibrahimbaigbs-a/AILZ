#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Updates WORKFLOW_PARAMETERS_REFERENCE.md to reflect 10-input design with selection-based intent pattern.

.DESCRIPTION
    This script comprehensively updates the workflow parameters reference documentation by:
    - Replacing sections 9-15 with new consolidated sections 7-10
    - Updating all example scenarios to remove azure_region and deploy_* booleans
    - Preserving model selection guidance, cost tables, and best practices
    - Maintaining consistent formatting and structure
#>

[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

# File path
$DocFile = Join-Path $PSScriptRoot '..\developer-starter-kit\docs\WORKFLOW_PARAMETERS_REFERENCE.md'

Write-Host "📝 Updating WORKFLOW_PARAMETERS_REFERENCE.md with 10-input design..." -ForegroundColor Cyan

# Read current content
$Content = Get-Content $DocFile -Raw

#region Section 7-10 Replacement (Remove old sections 9-15, add new 7-10)

# Define the new consolidated sections content
$NewSections = @"
## 7. mcp_servers (Optional - MCP Server Selection)

**Type**: String (comma-separated list)  
**Default**: `""` (empty - no MCP servers deployed)  
**Required**: No

### Purpose

Specifies which Model Context Protocol (MCP) servers to provision as Azure Container Apps for extensible tool capabilities. MCP servers enable agents to perform specialized operations like Azure pricing analysis, GitHub repository management, document conversion, and database queries.

### Selection = Intent Pattern

**Empty or "none" = Skip deployment** (no separate boolean toggle needed)

When this parameter is empty (`""`) or set to `"none"`, the workflow skips MCP server provisioning entirely. To deploy MCP servers, provide a comma-separated list of server names from the supported options below.

### Supported MCP Servers

**Priority Tier 1 (Production-Ready):**
- `azure-pricing` - Azure Retail Prices API integration for cost analysis
- `github` - Repository management, PR reviews, issue tracking
- `azure-devops` - Work items, pipelines, boards integration
- `microsoft-learn-docs` - Documentation search from Microsoft Learn
- `azure` - Azure resource management via Azure SDK

**Priority Tier 2 (Recommended):**
- `markitdown` - Document conversion (PDF, DOCX, HTML → Markdown)
- `playwright` - Web automation and browser-based tasks
- `sql-server` - Database queries and schema inspection
- `terraform` - Infrastructure as Code operations

### Examples

**Multiple MCP Servers**:
```yaml
mcp_servers: "azure-pricing,github,microsoft-learn-docs"
```

**Single MCP Server**:
```yaml
mcp_servers: "azure-pricing"
```

**Skip MCP Server Deployment**:
```yaml
mcp_servers: "none"
# OR
mcp_servers: ""
```

### Best Practices

✅ **Do**:
- Select only the MCP servers your agent actually needs to reduce costs
- Use `azure-pricing` for cost estimation and budget analysis agents
- Use `github` for CI/CD automation and repository management agents
- Use `microsoft-learn-docs` for documentation search and Q&A agents
- Test with fewer servers in dev/staging environments

❌ **Don't**:
- Deploy all MCP servers unnecessarily (increases Azure costs)
- Use invalid server names (workflow validates against supported list)
- Mix tier 1 and tier 2 servers without understanding cost implications

### Cost Considerations

Each MCP server deploys as a separate Azure Container App with:
- **Compute**: ~$30-50/month per server (0.25 vCPU, 0.5 GB RAM)
- **Ingress**: Additional costs for HTTP requests
- **Storage**: Minimal (~$1/month)

**Example Costs** (estimated monthly):
- 1 MCP server: ~$30-50
- 3 MCP servers: ~$90-150
- 9 MCP servers (all): ~$270-450

### Deployment Behavior

1. **Validation**: Workflow verifies selected servers are in supported list
2. **Provisioning**: Each server deployed to Azure Container Apps in project resource group
3. **Configuration**: Environment variables and managed identity automatically configured
4. **Health Checks**: Post-deployment validation ensures servers respond correctly
5. **Integration**: MCP server URLs registered in agent's `mcp_config.json`

### Related Parameters

- `deployment_mode`: Affects MCP server compute tier and scaling
- `orchestration_pattern`: Determines how agents call MCP servers
- `ai_landing_zone_resource_group`: Required for VNet integration

---

## 8. embedding_model (Optional - Embedding Model Selection)

**Type**: Choice (dropdown)  
**Default**: `"none"` (no embedding model deployed)  
**Required**: No

### Purpose

Specifies which embedding model to deploy for vector search, semantic search, and Retrieval-Augmented Generation (RAG) scenarios. Embedding models convert text into high-dimensional vectors that capture semantic meaning, enabling similarity searches and context retrieval.

### Selection = Intent Pattern

**Selecting "none" = Skip deployment** (no separate boolean toggle needed)

When this parameter is set to `"none"`, the workflow skips embedding model deployment entirely. To deploy an embedding model, select one of the available options below.

### Available Embedding Models

| Model                       | Dimensions | Max Tokens | Use Case                  | Cost (per 1M tokens) |
| --------------------------- | ---------- | ---------- | ------------------------- | -------------------- |
| `text-embedding-3-large`    | 3072       | 8191       | **Best quality** for RAG  | $0.13                |
| `text-embedding-3-small`    | 1536       | 8191       | **Balanced** cost/quality | $0.02                |
| `text-embedding-ada-002`    | 1536       | 8191       | Legacy (compatibility)    | $0.10                |
| `none`                      | -          | -          | Skip deployment           | $0.00                |

### When to Use Each Model

**text-embedding-3-large** (Recommended for Production):
- Production RAG applications requiring highest accuracy
- Enterprise knowledge bases with critical information retrieval
- Complex domain-specific document search
- Multi-lingual semantic search

**text-embedding-3-small** (Recommended for Development):
- Development and testing environments
- Cost-sensitive applications with acceptable quality trade-offs
- Medium-complexity RAG scenarios
- Quick prototyping and experimentation

**text-embedding-ada-002**:
- Legacy applications requiring backward compatibility
- Migration from older OpenAI embedding models
- Generally superseded by text-embedding-3-small (better quality, lower cost)

**none**:
- Agents without RAG or vector search requirements
- Infrastructure testing without AI models
- Budget-constrained environments

### Examples

**Production RAG Agent**:
```yaml
embedding_model: "text-embedding-3-large"
```

**Development Agent**:
```yaml
embedding_model: "text-embedding-3-small"
```

**No Embedding Model**:
```yaml
embedding_model: "none"
```

### Best Practices

✅ **Do**:
- Use `text-embedding-3-large` for production RAG applications
- Use `text-embedding-3-small` for dev/staging to reduce costs
- Select `"none"` if agent doesn't need vector search or RAG
- Verify model availability in auto-discovered Azure region

❌ **Don't**:
- Use `text-embedding-ada-002` for new projects (higher cost, lower quality)
- Deploy embedding models unnecessarily (increases Azure costs)
- Mix embedding models between dev/staging/prod (vector incompatibility)

### Regional Availability

⚠️ **Important**: The workflow automatically validates that the selected embedding model is available in the **auto-discovered Azure region** (inherited from AI Landing Zone infrastructure).

If the model is not available in the region, the workflow will:
1. Display a clear error message with available regions
2. Skip the embedding model deployment (preventing deployment failure)
3. Complete infrastructure deployment successfully

### Cost Considerations

**Embedding Model Costs** (estimated monthly, based on usage):
- **Low usage** (1M tokens/month): $0.02 - $0.13
- **Medium usage** (100M tokens/month): $2.00 - $13.00
- **High usage** (1B tokens/month): $20.00 - $130.00

**Cost Optimization**:
- Use `text-embedding-3-small` for 85% cost savings vs `text-embedding-3-large`
- Cache embeddings for frequently accessed documents
- Batch embedding requests to reduce API calls

### Integration

When an embedding model is deployed, the workflow automatically:
1. Provisions the model in Azure AI Foundry
2. Links the model to the project's Azure AI Search instance
3. Configures indexing pipelines for Azure Blob Storage
4. Sets up managed identity authentication
5. Registers model endpoint in agent configuration

### Related Parameters

- `chat_model`: Often used together for RAG (retrieve + generate)
- `ai_landing_zone_resource_group`: Required for AI Search integration
- `deployment_mode`: Affects model quota and throughput

---

## 9. chat_model (Optional - Chat Model Selection)

**Type**: Choice (dropdown)  
**Default**: `"none"` (no chat model deployed)  
**Required**: No

### Purpose

Specifies which Large Language Model (LLM) to deploy for conversational AI, reasoning, code generation, and multi-modal scenarios. The chat model is the primary AI engine that powers your agent's responses and decision-making capabilities.

### Selection = Intent Pattern

**Selecting "none" = Skip deployment** (no separate boolean toggle needed)

When this parameter is set to `"none"`, the workflow skips chat model deployment entirely. To deploy a chat model, select one of the 40+ available options below.

### Available Chat Models

#### **Azure OpenAI Models (Latest Generation)**

**GPT-5.1 Series** (Recommended for Production - Highest Quality):
- `gpt-5.1` - 400K context, best reasoning ($5.00 per 1M tokens)
- `gpt-5.1-chat` - 128K context, conversational ($3.00 per 1M tokens)
- `gpt-5.1-codex` - Code specialized ($4.00 per 1M tokens)

**GPT-5 Series** (Balanced Quality & Cost):
- `gpt-5` - 200K context, general purpose ($3.50 per 1M tokens)
- `gpt-5-mini` - 64K context, cost-optimized ($1.50 per 1M tokens)
- `gpt-5-nano` - 32K context, edge deployment ($0.75 per 1M tokens)
- `gpt-5-chat` - Conversational ($2.50 per 1M tokens)
- `gpt-5-pro` - Enterprise features ($6.00 per 1M tokens)

**GPT-4.1 Series** (Proven Reliability):
- `gpt-4.1` - 128K context, production-ready ($2.50 per 1M tokens)
- `gpt-4.1-mini` - 64K context, cost-effective ($1.00 per 1M tokens)
- `gpt-4.1-nano` - 32K context, lightweight ($0.50 per 1M tokens)

**o-Series Reasoning Models** (Advanced Reasoning):
- `o4-mini` - Fast reasoning ($1.50 per 1M tokens)
- `o3` - Deep reasoning ($4.00 per 1M tokens)
- `o3-mini` - Balanced reasoning ($2.00 per 1M tokens)
- `o3-pro` - Enterprise reasoning ($7.00 per 1M tokens)
- `codex-mini` - Code reasoning ($1.75 per 1M tokens)

**GPT-4o Series** (Multi-Modal):
- `gpt-4o` - Text + Vision ($2.50 per 1M tokens)
- `gpt-4o-mini` - Cost-optimized multi-modal ($0.60 per 1M tokens)

#### **Third-Party Models via Azure AI Foundry**

**Anthropic Claude**:
- `claude-3.7-sonnet` - Latest, best quality ($3.00 per 1M tokens)
- `claude-3.5-sonnet` - Proven, reliable ($3.00 per 1M tokens)
- `claude-3.5-haiku` - Fast, cost-effective ($1.00 per 1M tokens)

**Google Gemini**:
- `gemini-2.0-flash` - Fast, multi-modal ($0.075 per 1M tokens)
- `gemini-1.5-flash` - Balanced ($0.075 per 1M tokens)
- `gemini-1.5-pro` - Highest quality ($1.25 per 1M tokens)

**Meta Llama**:
- `llama-4-maverick` - Latest generation ($0.50 per 1M tokens)
- `llama-3.3-70b` - High quality ($0.70 per 1M tokens)
- `llama-3.2-11b-vision` - Multi-modal ($0.35 per 1M tokens)
- `llama-3.2-90b-vision` - Large multi-modal ($0.80 per 1M tokens)

**Mistral AI**:
- `mistral-large-2411` - Enterprise ($2.00 per 1M tokens)
- `mistral-small-2409` - Cost-optimized ($0.20 per 1M tokens)

**DeepSeek**:
- `deepseek-v3.1` - Advanced reasoning ($0.27 per 1M tokens)
- `deepseek-r1` - Research preview ($0.14 per 1M tokens)

**xAI Grok**:
- `grok-3` - Latest generation ($5.00 per 1M tokens)
- `grok-4` - Next-gen preview ($7.00 per 1M tokens)

**Special**:
- `none` - Skip deployment ($0.00)

### Model Selection Guide

| Use Case                  | Recommended Model      | Alternative              | Rationale                           |
| ------------------------- | ---------------------- | ------------------------ | ----------------------------------- |
| **Production Agent**      | `gpt-5.1`              | `claude-3.7-sonnet`      | Highest quality, best reasoning     |
| **Cost-Optimized Prod**   | `gpt-5-mini`           | `gemini-2.0-flash`       | 70% cost savings, good quality      |
| **Development/Testing**   | `gpt-4o-mini`          | `claude-3.5-haiku`       | Low cost, fast iteration            |
| **Code Generation**       | `gpt-5.1-codex`        | `codex-mini`             | Code-specialized training           |
| **Multi-Modal (Vision)**  | `gpt-4o`               | `llama-3.2-90b-vision`   | Text + image understanding          |
| **Advanced Reasoning**    | `o3-pro`               | `deepseek-v3.1`          | Complex problem-solving             |
| **Enterprise (Sensitive)**| `gpt-5-pro`            | `mistral-large-2411`     | Enhanced security, compliance       |
| **Edge Deployment**       | `gpt-5-nano`           | `llama-3.2-11b-vision`   | Small footprint, fast inference     |

### Examples

**Production Conversational Agent**:
```yaml
chat_model: "gpt-5.1"
```

**Cost-Optimized Development**:
```yaml
chat_model: "gpt-4o-mini"
```

**Multi-Modal Agent (Text + Vision)**:
```yaml
chat_model: "gpt-4o"
```

**Code Generation Agent**:
```yaml
chat_model: "gpt-5.1-codex"
```

**No Chat Model**:
```yaml
chat_model: "none"
```

### Best Practices

✅ **Do**:
- Use `gpt-5.1` or `claude-3.7-sonnet` for production agents requiring highest accuracy
- Use `gpt-5-mini` or `gemini-2.0-flash` for cost-sensitive production workloads
- Use `gpt-4o-mini` for development and testing (low cost, fast iteration)
- Select multi-modal models (`gpt-4o`, `llama-3.2-90b-vision`) for vision tasks
- Select `"none"` if agent doesn't need LLM capabilities
- Verify model availability in auto-discovered Azure region

❌ **Don't**:
- Deploy expensive models (`gpt-5-pro`, `o3-pro`) for simple conversational tasks
- Use reasoning models (`o3`, `o4-mini`) for basic chat (slower, costlier)
- Deploy models unnecessarily (increases Azure costs)
- Mix models between dev/staging/prod without cost analysis

### Regional Availability

⚠️ **Important**: The workflow automatically validates that the selected chat model is available in the **auto-discovered Azure region** (inherited from AI Landing Zone infrastructure).

If the model is not available in the region, the workflow will:
1. Display a clear error message with available regions
2. Skip the chat model deployment (preventing deployment failure)
3. Complete infrastructure deployment successfully

**Regional Availability Examples**:
- `gpt-5.1 series`: East US, West US, North Europe, West Europe
- `gpt-4o series`: Available in most Azure regions
- `claude-3.7-sonnet`: Limited regions (check Azure AI Foundry)
- `gemini-2.0-flash`: Select regions only

### Cost Considerations

**Chat Model Costs** (estimated monthly, based on usage):

| Usage Level        | GPT-4o-mini | GPT-5-mini | GPT-5.1 | Claude-3.7 | o3-pro |
| ------------------ | ----------- | ---------- | ------- | ---------- | ------ |
| Low (1M tokens)    | $0.60       | $1.50      | $5.00   | $3.00      | $7.00  |
| Medium (100M)      | $60         | $150       | $500    | $300       | $700   |
| High (1B)          | $600        | $1,500     | $5,000  | $3,000     | $7,000 |

**Cost Optimization Strategies**:
- Use `gpt-5-mini` for 70% cost savings vs `gpt-5.1` with minimal quality loss
- Use `gemini-2.0-flash` for 98.5% cost savings vs `gpt-5.1` (ultra-low-cost)
- Cache common prompts and responses
- Implement token limits per conversation
- Use smaller models for simple tasks, larger models for complex reasoning

### Integration

When a chat model is deployed, the workflow automatically:
1. Provisions the model in Azure AI Foundry
2. Links the model to the project's AI Foundry instance
3. Configures API endpoints with managed identity authentication
4. Sets up telemetry collection to Application Insights
5. Registers model endpoint in agent configuration
6. Validates model availability in auto-discovered region

### Related Parameters

- `embedding_model`: Often used together for RAG (retrieve context, then generate response)
- `orchestration_pattern`: Determines how multiple agents coordinate LLM calls
- `ai_landing_zone_resource_group`: Required for AI Foundry integration
- `deployment_mode`: Affects model quota, throughput, and SKU

---

## 10. custom_tags (Optional - Custom Resource Tagging)

**Type**: String (JSON object)  
**Default**: `"{}"` (empty JSON object - only default tags applied)  
**Required**: No

### Purpose

Allows users to define custom Azure resource tags in JSON format to supplement the default tags applied by the AI Landing Zone solution. Custom tags enable fine-grained resource organization, cost allocation, governance, and compliance tracking tailored to your organizational requirements.

### Default Tags (Always Applied)

The workflow automatically applies these default tags to all deployed resources:

| Tag         | Value                        | Purpose                      |
| ----------- | ---------------------------- | ---------------------------- |
| Environment | `dev`, `staging`, or `prod`  | Deployment environment       |
| ManagedBy   | `GitHub Actions`             | Deployment automation system |
| Project     | Derived from `project_path`  | Project name                 |
| CreatedDate | ISO 8601 timestamp           | Resource creation date       |

### Custom Tags Format

Custom tags must be provided as a valid JSON object with string key-value pairs:

```json
{
  "CostCenter": "CC-12345",
  "Owner": "DataScienceTeam",
  "Compliance": "SOC2",
  "AutoDelete": "30days"
}
```

### Examples

**Governance Tags**:
```yaml
custom_tags: '{"CostCenter":"CC-12345","Owner":"ProdTeam","Compliance":"SOC2","DataClassification":"Confidential"}'
```

**Cost Allocation Tags**:
```yaml
custom_tags: '{"Department":"Engineering","Project":"CustomerInsights","BudgetCode":"FY25-Q2-AI"}'
```

**Lifecycle Tags**:
```yaml
custom_tags: '{"AutoDelete":"30days","BackupPolicy":"Daily","DisasterRecovery":"Enabled"}'
```

**No Custom Tags** (Only Defaults):
```yaml
custom_tags: "{}"
# OR
custom_tags: ''
```

### Best Practices

✅ **Do**:
- Use consistent tag naming conventions across your organization
- Include `CostCenter` or `BudgetCode` for cost allocation
- Include `Owner` or `Team` for accountability
- Use `Compliance` tags for regulatory requirements (SOC2, HIPAA, GDPR)
- Use `AutoDelete` for development/test resources with expiration policies
- Validate JSON syntax before deployment (use online validators)
- Align tags with Azure Policy requirements

❌ **Don't**:
- Exceed Azure's 50-tag limit per resource
- Use reserved tag names (Environment, ManagedBy, Project, CreatedDate)
- Include sensitive information in tag values (passwords, API keys)
- Use special characters not supported by Azure (`, @, #, $, %)
- Exceed tag name limit (512 characters) or value limit (256 characters)
- Use inconsistent capitalization (e.g., `costCenter` vs `CostCenter`)

### Azure Tag Restrictions

Azure enforces these limitations on resource tags:

- **Maximum tags per resource**: 50
- **Tag name max length**: 512 characters
- **Tag value max length**: 256 characters
- **Reserved names**: Cannot use `hidden-`, `link:`, or `ms-` prefixes
- **Allowed characters**: Letters, numbers, spaces, and these symbols: `. - _ : = + / @`
- **Case sensitivity**: Tag names are case-insensitive, values are case-sensitive

### Validation

The workflow performs these validations on custom tags:

1. **JSON Syntax**: Ensures valid JSON object format
2. **Reserved Names**: Prevents overriding default tags (Environment, ManagedBy, Project, CreatedDate)
3. **Character Limits**: Validates tag name and value lengths
4. **Special Characters**: Checks for unsupported symbols
5. **Tag Count**: Verifies total tags (default + custom) don't exceed 50

**Validation Failure Behavior**:
- Invalid JSON: Workflow fails with clear error message
- Reserved names: Workflow warns and ignores reserved custom tags
- Limit exceeded: Workflow fails with remediation guidance

### Common Tag Patterns

**Development Environment**:
```json
{
  "AutoDelete": "7days",
  "Owner": "DevTeam",
  "Purpose": "Experimentation"
}
```

**Staging Environment**:
```json
{
  "AutoDelete": "30days",
  "Owner": "QATeam",
  "Purpose": "Integration Testing",
  "AlertLevel": "Low"
}
```

**Production Environment**:
```json
{
  "CostCenter": "CC-12345",
  "Owner": "ProdTeam",
  "Compliance": "SOC2",
  "BackupPolicy": "Daily",
  "DisasterRecovery": "Enabled",
  "AlertLevel": "Critical",
  "SLA": "99.9"
}
```

### Cost Management Integration

Custom tags are automatically integrated with:
- **Azure Cost Management**: Filter and group costs by custom tags
- **Budget Alerts**: Configure alerts based on tag-based cost thresholds
- **Cost Reports**: Generate reports by CostCenter, Department, Project, etc.

### Governance Integration

Custom tags are automatically enforced via:
- **Azure Policy**: Require specific tags for resource deployment
- **RBAC**: Scope permissions based on tag values
- **Compliance Dashboards**: Track resources by Compliance tag

### Related Parameters

- `environment`: Automatically applied as default tag
- `ai_landing_zone_resource_group`: Inherits tags from parent infrastructure
- `deployment_mode`: May influence tag-based automation policies

---
"@

# Find the start of section 9 (deploy_mcp_servers) and end of section 15 (custom_tags)
$StartPattern = '## 9\. deploy_mcp_servers'
$EndPattern = '(?s)## 10\. Example Scenarios.*?(?=##\s+(?!10\.))'  # Match Example Scenarios section header

# Replace sections 9-15 with new sections 7-10
$Content = $Content -replace "(?s)$StartPattern.*?(?=$EndPattern)", $NewSections

#endregion

#region Update Example Scenarios (Remove azure_region, deploy_* booleans, update parameter names)

Write-Host "  - Updating example scenarios..." -ForegroundColor Yellow

# Example 1: Production Deployment
$OldExample1 = @'
**Example**: Production agent with full monitoring

```yaml
project_path: "ai-projects/customer-support-agent"
environment: "prod"
azure_region: "eastus"
security_group_object_id: "12345678-1234-1234-1234-123456789012"
deployment_mode: "complete"
ai_landing_zone_resource_group: "rg-ailz-prod-eastus"
deploy_mcp_servers: true
deploy_embedding_model: true
embedding_model_name: "text-embedding-3-large"
deploy_chat_model: true
chat_model_name: "gpt-5.1"
deploy_ai_foundry_rbac: true
custom_tags: '{"CostCenter":"CC-12345","Owner":"ProdTeam","Compliance":"SOC2"}'
```
'@

$NewExample1 = @'
**Example**: Production agent with full monitoring

```yaml
project_path: "ai-projects/customer-support-agent"
environment: "prod"
security_group_object_id: "12345678-1234-1234-1234-123456789012"
deployment_mode: "complete"
orchestration_pattern: "none"
ai_landing_zone_resource_group: "rg-ailz-prod-eastus"
mcp_servers: "azure-pricing,github,microsoft-learn-docs"
embedding_model: "text-embedding-3-large"
chat_model: "gpt-5.1"
custom_tags: '{"CostCenter":"CC-12345","Owner":"ProdTeam","Compliance":"SOC2"}'
```

**Changes from 15-input design**:
- ❌ Removed `azure_region` - now auto-discovered from AI Landing Zone resource group
- ❌ Removed `deploy_mcp_servers` boolean - use `mcp_servers: "server1,server2"` or `"none"`
- ❌ Removed `deploy_embedding_model` boolean - use `embedding_model: "model-name"` or `"none"`
- ❌ Removed `deploy_chat_model` boolean - use `chat_model: "model-name"` or `"none"`
- ❌ Removed `deploy_ai_foundry_rbac` boolean - always enabled
- ✅ Renamed `embedding_model_name` → `embedding_model`
- ✅ Renamed `chat_model_name` → `chat_model`
- ✅ Added `orchestration_pattern` for multi-agent coordination
'@

$Content = $Content -replace [regex]::Escape($OldExample1), $NewExample1

# Example 2: Development Agent
$OldExample2 = @'
**Example**: Development agent with minimal resources

```yaml
project_path: "ai-projects/document-qa-agent"
environment: "dev"
azure_region: "westus2"
security_group_object_id: "87654321-4321-4321-4321-210987654321"
deployment_mode: "incremental"
ai_landing_zone_resource_group: "rg-ailz-dev-westus2"
deploy_mcp_servers: true
deploy_embedding_model: true
embedding_model_name: "text-embedding-3-small"
deploy_chat_model: true
chat_model_name: "gpt-4o-mini"
deploy_ai_foundry_rbac: true
custom_tags: '{"CostCenter":"CC-67890","Owner":"DevTeam","AutoDelete":"30days"}'
```
'@

$NewExample2 = @'
**Example**: Development agent with minimal resources

```yaml
project_path: "ai-projects/document-qa-agent"
environment: "dev"
security_group_object_id: "87654321-4321-4321-4321-210987654321"
deployment_mode: "incremental"
orchestration_pattern: "sequential"
ai_landing_zone_resource_group: "rg-ailz-dev-westus2"
mcp_servers: "azure-pricing,markitdown,sql-server"
embedding_model: "text-embedding-3-small"
chat_model: "gpt-4o-mini"
custom_tags: '{"CostCenter":"CC-67890","Owner":"DevTeam","AutoDelete":"30days"}'
```

**Changes from 15-input design**:
- ❌ Removed `azure_region` - inherits `westus2` from AI Landing Zone
- ❌ Removed all `deploy_*` boolean toggles (selection implies intent)
- ✅ Added `orchestration_pattern: "sequential"` for multi-step workflows
'@

$Content = $Content -replace [regex]::Escape($OldExample2), $NewExample2

# Example 3: Infrastructure Testing (No Models)
$OldExample3 = @'
**Example**: Infrastructure testing without AI models

```yaml
project_path: "ai-projects/infra-test"
environment: "test"
azure_region: "eastus"
security_group_object_id: "11111111-1111-1111-1111-111111111111"
deployment_mode: "validate"
ai_landing_zone_resource_group: "rg-ailz-test-eastus"
deploy_mcp_servers: false
deploy_embedding_model: false
embedding_model_name: ""
deploy_chat_model: false
chat_model_name: ""
deploy_ai_foundry_rbac: false
custom_tags: "{}"
```
'@

$NewExample3 = @'
**Example**: Infrastructure testing without AI models

```yaml
project_path: "ai-projects/infra-test"
environment: "staging"
security_group_object_id: "11111111-1111-1111-1111-111111111111"
deployment_mode: "validate"
orchestration_pattern: "none"
ai_landing_zone_resource_group: "rg-ailz-staging-eastus"
mcp_servers: "none"
embedding_model: "none"
chat_model: "none"
custom_tags: "{}"
```

**Changes from 15-input design**:
- ❌ Removed `azure_region` - inherits from AI Landing Zone
- ❌ Removed all `deploy_*` booleans - use `"none"` instead
- ✅ Changed `environment: "test"` → `"staging"` (recommended terminology)
- ✅ All optional parameters set to `"none"` (skip deployment)
'@

$Content = $Content -replace [regex]::Escape($OldExample3), $NewExample3

#endregion

# Write updated content
$Content | Set-Content $DocFile -NoNewline

Write-Host "✅ WORKFLOW_PARAMETERS_REFERENCE.md updated successfully!" -ForegroundColor Green
Write-Host ""
Write-Host "Summary of changes:" -ForegroundColor Cyan
Write-Host "  - Replaced sections 9-15 with new sections 7-10" -ForegroundColor White
Write-Host "  - Section 7: mcp_servers (comma-separated)" -ForegroundColor White
Write-Host "  - Section 8: embedding_model (choice with 'none')" -ForegroundColor White
Write-Host "  - Section 9: chat_model (choice with 'none', 40+ models)" -ForegroundColor White
Write-Host "  - Section 10: custom_tags (renumbered from 15)" -ForegroundColor White
Write-Host "  - Updated all example scenarios (removed azure_region, deploy_* booleans)" -ForegroundColor White
Write-Host "  - Added 'Changes from 15-input design' notes to examples" -ForegroundColor White
