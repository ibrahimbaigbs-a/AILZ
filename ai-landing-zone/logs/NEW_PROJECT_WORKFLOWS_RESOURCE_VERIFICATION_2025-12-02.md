# New Project Workflows - Azure Resource Deployment Verification

**Date:** December 2, 2025  
**Workflows Analyzed:**

- `deploy-new-project-bicep.yml`
- `deploy-new-project-terraform.yml`

**Purpose:** Document all Azure resources deployed by the Developer Starter Kit workflows

---

## Executive Summary

Both workflows deploy **identical Azure resources** for new agent projects with the following resource types:

✅ **Core Infrastructure (Always Deployed):**

1. Resource Group (dedicated per project)
2. Storage Account with Azure Data Lake Storage Gen2
3. Cosmos DB Container (in existing AI Landing Zone account)

✅ **Optional Components (Conditionally Deployed):** 4. LLM Model Deployments (Embedding + Chat models to AI Foundry) 5. RBAC Role Assignments (AI Foundry → AI Search integration) 6. MCP Servers (deployed as Azure Container Apps)

✅ **Observability & Monitoring (Auto-Configured):**

- Application Insights integration (auto-discovered from AI Landing Zone)
- OpenTelemetry SDK installation (Python, .NET, Node.js)
- Distributed tracing with Azure Monitor
- Automated telemetry capture and logging

✅ **Security & Compliance (Automated):**

- Security scanning (Checkov, secret detection)
- Runtime security assessment (Defender for Cloud)
- AI Red Teaming tests
- Cost estimation

---

## Detailed Resource Inventory

### 1. Resource Group (Always Deployed)

**Resource Type:** `Microsoft.Resources/resourceGroups`  
**Deployment Method:** Azure CLI  
**Naming Convention:** User-defined or auto-generated based on project name

**Configuration:**

- **Location:** Inherited from AI Landing Zone (auto-discovered)
- **Tags:** Environment, Project, ManagedBy, CreatedDate, + custom tags
- **RBAC:** Security Group assigned as Owner

**Bicep Workflow (lines 1400-1432):**

```bash
az group create \
  --name "$RG_NAME" \
  --location "$LOCATION" \
  --tags Environment="$ENV" Project="$PROJECT" ManagedBy="GitHubActions"
```

**Terraform Workflow (lines 1206-1238):**

```bash
az group create \
  --name "$RG_NAME" \
  --location "$LOCATION" \
  --tags Environment="$ENV" Project="$PROJECT" ManagedBy="GitHubActions"
```

**Purpose:**

- Logical isolation for project resources
- Cost tracking and management
- Dedicated access control boundary

---

### 2. Storage Account (Always Deployed)

**Resource Type:** `Microsoft.Storage/storageAccounts`  
**Deployment Method:** Bicep Module / Terraform Module  
**Module Path:**

- Bicep: `modules/storage.bicep`
- Terraform: `modules/storage/main.tf`

**Configuration:**

- **Name:** `<sanitized-project-name><environment>` (3-24 chars, lowercase alphanumeric)
- **SKU:** Standard_LRS (configurable)
- **Kind:** StorageV2
- **Access Tier:** Hot (configurable to Cool/Cold)
- **TLS Version:** 1.2 minimum
- **Hierarchical Namespace:** Enabled (Azure Data Lake Storage Gen2)
- **Public Access:** Disabled (blob containers)
- **HTTPS Only:** Enabled

**Storage Containers (always created):**

1. `agent-data` - Agent runtime data storage
2. `uploads` - User file uploads for processing
3. `logs` - Application and diagnostic logs

**RBAC Assignments:**

- Security Group → Storage Blob Data Contributor role

**Bicep Template (lines 88-96):**

```bicep
module storage 'modules/storage.bicep' = {
  name: 'storage-deployment'
  params: {
    storageAccountName: storageAccountName
    location: location
    tags: tags
    containers: storageContainers
  }
}
```

**Terraform Template (lines 77-87):**

```terraform
module "storage" {
  source = "./modules/storage"

  storage_account_name = local.storage_account_name
  resource_group_name  = data.azurerm_resource_group.current.name
  location             = var.location
  tags                 = local.common_tags
  containers           = local.storage_containers
  sku                  = var.storage_sku
  access_tier          = var.storage_access_tier
  minimum_tls_version  = var.storage_minimum_tls_version
}
```

**Security Features:**

- RBAC-only authentication (no Shared Key)
- Private endpoint capable
- Encryption at rest (Microsoft-managed keys)
- Soft delete enabled for blobs and containers

**Purpose:**

- Document storage for RAG scenarios
- File upload processing
- Agent runtime state persistence
- Audit logging and diagnostics

---

### 3. Cosmos DB Container (Always Deployed)

**Resource Type:** `Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers`  
**Deployment Method:** Bicep Module / Terraform Module  
**Module Path:**

- Bicep: `modules/cosmos.bicep`
- Terraform: `modules/cosmos/main.tf`

**Configuration:**

- **Account:** Uses existing AI Landing Zone Cosmos DB account (auto-discovered)
- **Database Name:** `<project-name>-db` (created if doesn't exist)
- **Container Name:** `<project-name>-conversations`
- **Partition Key:** `/projectId` (default, configurable)
- **Throughput:** 400 RU/s (configurable, can use serverless)
- **Indexing:** Automatic (all paths indexed by default)

**RBAC Assignments (if new account):**

- Security Group → Cosmos DB Built-in Data Contributor role

**Bicep Template (lines 99-107):**

```bicep
module cosmosDb 'modules/cosmos.bicep' = {
  name: 'cosmosdb-deployment'
  params: {
    databaseName: cosmosDbDatabaseName
    containerName: cosmosDbContainerName
    existingAccountName: existingCosmosDbAccountName
    existingAccountResourceGroup: existingCosmosDbResourceGroup
  }
}
```

**Terraform Template (lines 90-102):**

```terraform
module "cosmos" {
  source = "./modules/cosmos"

  database_name            = local.cosmos_db_database_name
  container_name           = local.cosmos_db_container_name
  existing_account_name    = var.existing_cosmos_db_account_name
  existing_account_rg      = var.existing_cosmos_db_resource_group != "" ? var.existing_cosmos_db_resource_group : data.azurerm_resource_group.current.name
  partition_key_path       = var.cosmos_partition_key_path
  throughput               = var.cosmos_throughput
  resource_group_name      = data.azurerm_resource_group.current.name
  location                 = var.location
}
```

**Purpose:**

- Conversation state management
- Session persistence
- Chat history storage
- Multi-turn agent interactions

---

### 4. LLM Model Deployments (Optional)

**Resource Type:** `Microsoft.CognitiveServices/accounts/deployments`  
**Deployment Method:** Bicep Module / Azure CLI  
**Module Path:** `modules/ai-foundry-models.bicep`  
**Target:** Existing AI Landing Zone AI Foundry Cognitive Services account

**Deployment Conditions:**

- User selects embedding and/or chat model (not 'none')
- Model is available in target Azure region (pre-validated)
- AI Foundry instance is discovered successfully

**Available Models:**

#### Embedding Models (Vector Search / RAG)

1. **text-embedding-3-large** (default)

   - Dimensions: 3072
   - Version: 1
   - SKU: Standard
   - Capacity: 1 (1K tokens/min)
   - Best for: Production RAG scenarios

2. **text-embedding-3-small**

   - Dimensions: 1536
   - Version: 1
   - SKU: Standard
   - Capacity: 1
   - Best for: Cost-optimized scenarios

3. **text-embedding-ada-002**
   - Dimensions: 1536
   - Version: 2
   - SKU: Standard
   - Capacity: 1
   - Best for: Legacy compatibility

#### Chat Models (Conversational AI / Reasoning)

**Azure OpenAI Models:**

1. **gpt-4o** (default)

   - Version: 2024-08-06
   - SKU: GlobalStandard
   - Capacity: 10 (10K tokens/min)
   - Multimodal: Yes (text + vision)

2. **gpt-4o-mini**

   - Version: 2024-07-18
   - SKU: GlobalStandard
   - Capacity: 10
   - Multimodal: Yes
   - Best for: Cost-optimized production

3. **gpt-4**

   - Version: turbo-2024-04-09
   - SKU: Standard
   - Capacity: 10
   - Best for: Legacy compatibility

4. **o3-mini**
   - Version: 2025-01-31
   - SKU: GlobalStandard
   - Capacity: 10
   - Best for: Advanced reasoning

**Third-Party Models (Regional Availability Varies):**

- Claude 3.7 Sonnet (Anthropic)
- Gemini 2.0 Flash (Google)
- Llama 4 Maverick (Meta)
- DeepSeek V3.1/R1
- Grok 3/4 (xAI)

**Bicep Deployment (lines 1571-1708):**

```bash
az deployment group create \
  --name "deploy-llm-models-$(date)" \
  --resource-group "$AI_LZ_RG" \
  --template-file modules/ai-foundry-models.bicep \
  --parameters \
    cognitiveServicesAccountName="$COGNITIVE_ACCOUNT" \
    embeddingModel="{ \"deploy\": true, \"name\": \"text-embedding-3-large\", ... }" \
    chatModel="{ \"deploy\": true, \"name\": \"gpt-4o\", ... }"
```

**Terraform Deployment:** Similar via Azure CLI in workflow (lines 1483-1578)

**Purpose:**

- Enable AI-powered agent capabilities
- Support RAG (Retrieval Augmented Generation)
- Multi-modal understanding (vision + text)
- Advanced reasoning and code generation

---

### 5. RBAC Role Assignments (Optional)

**Deployment Method:** Bicep Module / Terraform PowerShell Script  
**Module Path:** `modules/ai-foundry-rbac.bicep`  
**Deployment Condition:** `DEPLOY_AI_FOUNDRY_RBAC=true` (default enabled)

**Role Assignments Created:**

#### AI Foundry → AI Search Integration

1. **Search Index Data Contributor**

   - Principal: AI Foundry System-Assigned Managed Identity
   - Scope: AI Search service
   - Purpose: Create/update search indexes for RAG

2. **Search Service Contributor**
   - Principal: AI Foundry System-Assigned Managed Identity
   - Scope: AI Search service
   - Purpose: Configure search service settings

#### Project Resource Access

3. **Storage Blob Data Contributor**

   - Principal: Security Group (user-provided)
   - Scope: Project Storage Account
   - Purpose: Upload/download agent data

4. **Cosmos DB Built-in Data Contributor** (if new account)

   - Principal: Security Group (user-provided)
   - Scope: Cosmos DB account
   - Purpose: Manage conversation state

5. **Owner** (Resource Group)
   - Principal: Security Group (user-provided)
   - Scope: Project Resource Group
   - Purpose: Full administrative access

**Bicep Deployment (lines 1732-1821):**

```bash
az deployment group create \
  --name "deploy-ai-foundry-rbac-$(date)" \
  --resource-group "$AI_LZ_RG" \
  --template-file modules/ai-foundry-rbac.bicep \
  --parameters \
    aiFoundryCognitiveServicesAccountName="$AI_FOUNDRY_ACCOUNT" \
    aiSearchServiceName="$AI_SEARCH_SERVICE" \
    deployRbacAssignments=true
```

**Terraform Deployment:** PowerShell script with identity polling (lines 1608-1670)

**Graceful Degradation:**

- Workflow continues if RBAC fails (transient identity issues)
- Manual remediation guidance provided
- Retry recommended after 5-15 minutes (identity propagation delay)

---

### 6. MCP Servers (Optional)

**Resource Type:** `Microsoft.App/containerApps`  
**Deployment Method:** Azure CLI (Container Apps)  
**Deployment Condition:** User provides comma-separated list (not 'none')

**Available MCP Servers:**

| Server Name              | Purpose                                   | Use Cases                                            |
| ------------------------ | ----------------------------------------- | ---------------------------------------------------- |
| **azure-pricing**        | Azure cost analysis via Retail Prices API | Budget planning, cost estimation, service comparison |
| **github**               | Repository management via GitHub API      | PR reviews, issue tracking, code search              |
| **azure-devops**         | Work items, pipelines, boards             | DevOps workflows, sprint planning                    |
| **microsoft-learn-docs** | Documentation search                      | API reference, troubleshooting                       |
| **azure**                | Resource management via Azure SDK         | ARM operations, resource queries                     |
| **markitdown**           | PDF/DOCX to Markdown conversion           | Document processing agents                           |
| **playwright**           | Web automation & testing                  | Browser-based tasks, scraping                        |
| **sql-server**           | Database queries & schema inspection      | Data-driven agents                                   |
| **terraform**            | IaC operations, state inspection          | Infrastructure automation                            |

**Deployment Configuration:**

- **Naming:** `mcp-<server-name>-<project-name>-<environment>`
- **Environment:** Existing Container Apps Environment (auto-discovered)
- **Registry:** Azure Container Registry (auto-discovered)
- **Ingress:** External HTTP enabled
- **Authentication:** System-assigned managed identity
- **Health Check:** HTTP 200 validation post-deployment

**Workflow Deployment (Bicep lines 2225-2339, Terraform lines similar):**

```bash
# For each selected server:
az containerapp create \
  --name "mcp-${SERVER_NAME}-${PROJECT_NAME}-${ENV}" \
  --resource-group "$RG_NAME" \
  --environment "$CAE_NAME" \
  --image "$ACR_NAME.azurecr.io/mcp-servers/${SERVER_NAME}:latest" \
  --ingress external \
  --target-port 8080 \
  --min-replicas 0 \
  --max-replicas 10
```

**Configuration Generation:**

- `mcp_config.json` - Server endpoints and auth details
- `.env.mcp` - Environment variables for local development
- Scaffolded code samples for MCP integration

**Purpose:**

- Extend agent capabilities via Model Context Protocol
- Enable tool usage and function calling
- Integrate external services and APIs
- Support multi-agent orchestration

---

## Workflow Input Parameters

### Required Inputs (All Workflows)

1. **project_path** - Agent project directory path
2. **environment** - Deployment environment (dev/staging/prod)
3. **security_group_object_id** - Entra ID Security Group for RBAC

### Optional Inputs (Configurable)

4. **deployment_mode** - deploy-existing | scaffold-python/dotnet/nodejs | infrastructure-only
5. **orchestration_pattern** - none | sequential | concurrent | group-chat | handoff
6. **mcp_servers** - Comma-separated MCP server list (default: azure-pricing,github,microsoft-learn-docs)
7. **embedding_model** - text-embedding-3-large | text-embedding-3-small | ada-002 | none
8. **chat_model** - gpt-4o | gpt-4o-mini | gpt-5.1 | o3-mini | third-party | none
9. **custom_tags** - JSON object for custom Azure resource tags
10. **ai_landing_zone_resource_group** - Override auto-discovery of AI Landing Zone RG

---

## Automated Validation & Security

### Pre-Deployment Validation

1. **Resource Availability Check** (Bicep only - lines 318-538)

   - Azure region supports required services
   - Service SKUs available in region
   - Network address space conflicts detection
   - DNS zone availability validation
   - Subscription quota verification

2. **Model Availability Validation** (Both workflows)

   - Embedding model supported in region
   - Chat model supported in region
   - Cognitive Services account validation

3. **Security Scanning** (Both workflows)
   - Checkov IaC security analysis
   - Bicep/Terraform linting
   - Secret detection (gitleaks-like)
   - Syntax validation

### Post-Deployment Security

4. **Runtime Security Assessment** (Both workflows - Defender for Cloud)

   - Security score calculation
   - Critical/High/Medium vulnerability counts
   - CIS benchmark compliance check
   - Microsoft Cloud Security Benchmark validation

5. **AI Red Teaming** (Both workflows)
   - Automated adversarial prompt testing
   - Jailbreak attempt simulation
   - Prompt injection detection
   - Security posture assessment
   - Pass/fail rate calculation

### Cost Management

6. **Pre-Deployment Cost Estimation** (Both workflows)
   - Monthly cost range (min/max)
   - Per-resource cost breakdown
   - Azure Pricing API integration
   - Budget alert recommendations

---

## Resource Discovery Mechanism

Both workflows automatically discover existing AI Landing Zone resources:

**Discovery Sources (Priority Order):**

1. Workflow input parameter (`ai_landing_zone_resource_group`)
2. Repository configuration file (`.github/ai-landing-zone-config.yml`)
3. Azure resource query (auto-discovery via tags)

**Discovered Resources:**

- AI Foundry Cognitive Services account
- Cosmos DB account
- AI Search service
- Application Insights connection string
- Azure region
- Virtual Network (for Container Apps)
- Container Registry (for MCP servers)

**Discovery Method Output (lines 152-293):**

```bash
ai_foundry_instance_name: <discovered-name>
cosmos_db_account_name: <discovered-name>
ai_search_service_name: <discovered-name>
application_insights_connection_string: <connection-string>
azure_region: <region>
discovery_method: "config-file" | "auto-discovery" | "input-parameter"
```

---

## Observability & Monitoring Configuration

### Application Insights Integration (Auto-Configured)

**Setup Method:** Automatic discovery + configuration injection  
**Deployment Condition:** Always enabled (if AI Landing Zone has App Insights deployed)

**Configuration Sources:**

1. **Resource Discovery** - Auto-discovers Application Insights from AI Landing Zone
2. **Connection String Injection** - Automatically injects connection string into agent configuration
3. **OpenTelemetry SDK Installation** - Installs language-specific telemetry packages

**Bicep Workflow (lines 213-230):**

```bash
# Discover Application Insights
APP_INSIGHTS=$(az monitor app-insights component list \
  --resource-group "$AI_LZ_RG" \
  --query "[0].connectionString" -o tsv)

if [ -n "$APP_INSIGHTS" ]; then
  echo "✅ Found Application Insights with connection string"
  echo "application_insights_connection_string=$APP_INSIGHTS" >> $GITHUB_OUTPUT
fi
```

**Terraform Workflow (lines 214-230):** Identical discovery mechanism

---

### OpenTelemetry SDK Installation

**Installation Trigger:** Application Insights connection string is available  
**Supported Languages:** Python, .NET, Node.js  
**Installation Method:** Automated package installation during build phase

#### Python Projects (Bicep lines 2407-2410, Terraform lines 2111-2130)

**Packages Installed:**

```python
# requirements.txt additions
opentelemetry-api>=1.20.0
opentelemetry-sdk>=1.20.0
azure-monitor-opentelemetry>=1.0.0
azure-monitor-opentelemetry-exporter>=1.0.0
opentelemetry-instrumentation>=0.43b0
```

**Auto-Generated Agent Code (lines 2508-2520):**

```python
from agent_framework_azure_ai import AzureAIAgent, setup_observability

# Setup observability (Application Insights integration)
setup_observability()

def main():
    agent = AzureAIAgent(
        name="project-name",
        description="AI agent with MCP integration",
        enable_observability=True  # Automatic telemetry
    )
```

**Environment Variables Configured:**

```bash
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=...
OTEL_SERVICE_NAME=<project-name>
OTEL_RESOURCE_ATTRIBUTES=deployment.environment=dev|staging|prod
```

#### .NET Projects (Terraform lines 2130-2145)

**Packages Installed:**

```xml
<PackageReference Include="Azure.Monitor.OpenTelemetry.Exporter" Version="1.0.0" />
<PackageReference Include="OpenTelemetry.Extensions.Hosting" Version="1.7.0" />
```

**Configuration File (appsettings.json):**

```json
{
  "ApplicationInsights": {
    "ConnectionString": "InstrumentationKey=..."
  },
  "OpenTelemetry": {
    "ServiceName": "<project-name>",
    "Environment": "dev|staging|prod"
  }
}
```

#### Node.js Projects (Terraform lines 2145-2160)

**Packages Installed:**

```json
{
  "dependencies": {
    "@azure/monitor-opentelemetry-exporter": "^1.0.0",
    "@opentelemetry/api": "^1.7.0",
    "@opentelemetry/sdk-node": "^0.45.0"
  }
}
```

**Environment Variables (.env):**

```bash
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=...
OTEL_SERVICE_NAME=<project-name>
OTEL_RESOURCE_ATTRIBUTES=deployment.environment=dev|staging|prod
```

---

### Telemetry Capabilities

**Automatic Data Capture:**

- ✅ **HTTP Request/Response** - Incoming and outgoing HTTP calls
- ✅ **Database Queries** - Cosmos DB operations with duration tracking
- ✅ **Storage Operations** - Azure Blob Storage read/write operations
- ✅ **AI Model Invocations** - LLM API calls with token usage and latency
- ✅ **Exceptions & Errors** - Unhandled exceptions with stack traces
- ✅ **Custom Events** - Agent-specific events and business logic
- ✅ **Dependencies** - External service calls (AI Search, MCP servers)
- ✅ **Performance Metrics** - CPU, memory, request duration

**Distributed Tracing:**

- ✅ End-to-end transaction tracking across services
- ✅ Correlation IDs for multi-service calls
- ✅ Dependency mapping visualization
- ✅ Performance bottleneck identification

**Custom Metrics (Agent Framework):**

- ✅ Agent conversation turns
- ✅ Tool/function call success rates
- ✅ MCP server response times
- ✅ RAG retrieval accuracy
- ✅ User satisfaction scores

---

### Application Insights Features Enabled

**Built-in Dashboards:**

1. **Application Dashboard** - Overview of health, performance, and usage
2. **Performance** - Response times, server response times, dependency duration
3. **Failures** - Exception rates, failed requests, dependency failures
4. **Availability** - Uptime monitoring (if web tests configured)
5. **Live Metrics** - Real-time telemetry stream

**Alerting & Notifications:**

- Anomaly detection on request rates and response times
- Failure rate threshold alerts
- Dependency timeout alerts
- Custom metric alerts (e.g., high LLM token usage)

**Analytics Capabilities:**

- Kusto Query Language (KQL) for log analysis
- Custom queries for agent performance analysis
- Funnel analysis for user conversation flows
- Cohort analysis for user behavior tracking

**Integration Points:**

- ✅ **Azure Monitor** - Unified monitoring experience
- ✅ **Log Analytics** - Advanced log querying
- ✅ **Azure Dashboards** - Custom visualization
- ✅ **Power BI** - Business intelligence reporting
- ✅ **GitHub Actions** - CI/CD pipeline telemetry

---

## Key Differences: Bicep vs Terraform Workflows

| Aspect                          | Bicep Workflow                   | Terraform Workflow              |
| ------------------------------- | -------------------------------- | ------------------------------- |
| **Pre-Deployment Validation**   | ✅ Comprehensive (lines 318-538) | ⚠️ Basic validation only        |
| **Regional Service Checks**     | ✅ Validates all services        | ❌ No validation                |
| **DNS Zone Conflict Detection** | ✅ Automated                     | ❌ Manual                       |
| **Quota Verification**          | ✅ Automated                     | ❌ Manual                       |
| **IaC Linting**                 | Bicep CLI                        | Terraform fmt/validate          |
| **Security Scanning Tool**      | Checkov                          | Checkov                         |
| **Deployment Tool**             | Azure CLI (az deployment)        | Terraform CLI (terraform apply) |
| **State Management**            | Azure deployment history         | Terraform state file            |
| **OpenTelemetry Installation**  | ✅ Automated (all languages)     | ✅ Automated (all languages)    |

**Recommendation:** Bicep workflow provides more robust pre-deployment validation, reducing deployment failures.

---

## Resource Tagging Strategy

**Default Tags (Always Applied):**

```json
{
  "Environment": "dev|staging|prod",
  "Project": "<project-name>",
  "ManagedBy": "GitHubActions|Bicep|Terraform",
  "CreatedDate": "2025-12-02T00:00:00Z"
}
```

**Custom Tags (User-Defined):**

```json
{
  "CostCenter": "AI-Platform",
  "Owner": "john.doe@company.com",
  "DataClass": "Public|Confidential|Restricted",
  "Criticality": "High|Medium|Low",
  "Compliance": "GDPR|HIPAA|SOC2"
}
```

**Tag Inheritance:**

- Resource Group → All child resources
- Custom tags merged with default tags
- Consistent tagging across Bicep and Terraform

---

## Deployment Outputs

Both workflows generate identical outputs for downstream consumption:

```yaml
Outputs:
  resource_group_name: <project-rg-name>
  storage_account_name: <storage-account-name>
  storage_account_url: https://<storage-account>.blob.core.windows.net
  cosmos_db_database_name: <project-name>-db
  cosmos_db_container_name: <project-name>-conversations
  cosmos_db_endpoint: https://<cosmos-account>.documents.azure.com:443/
  embedding_deployment_name: text-embedding-3-large (if deployed)
  chat_deployment_name: gpt-4o (if deployed)
  mcp_servers_deployed: azure-pricing,github,microsoft-learn-docs (if deployed)
  mcp_config_file: /path/to/mcp_config.json
  rbac_deployed: true|false
  security_score: 85 (Defender for Cloud)
  deployment_status: success|partial|failed
```

---

## Compliance & Security Alignment

### CIS Microsoft Azure Foundations Benchmark 2.0.0

- ✅ Storage account public access disabled
- ✅ HTTPS-only enforcement
- ✅ TLS 1.2 minimum
- ✅ RBAC-only authentication (no Shared Key)
- ✅ Soft delete enabled

### Microsoft Cloud Security Benchmark

- ✅ IM-1: Centralized identity (Managed Identity)
- ✅ DP-1: Encryption at rest
- ✅ DP-2: Encryption in transit
- ✅ NS-1: Network segmentation (private endpoints capable)
- ✅ LT-1: Centralized logging (App Insights integration)

### AI-Specific Security

- ✅ AI Red Teaming automated testing
- ✅ Prompt injection detection
- ✅ Model access controls (RBAC)
- ✅ Audit logging for AI operations

---

## Cost Considerations

### Monthly Cost Estimates (Typical Project)

**Always-On Resources:**

- Storage Account (Standard LRS, 100GB): ~$2-5/month
- Cosmos DB Container (400 RU/s): ~$24/month
- Resource Group: Free

**Optional Components:**

- Embedding Model (text-embedding-3-large, 1M tokens): ~$1.30/month
- Chat Model (gpt-4o, 1M input + 1M output tokens): ~$15-30/month
- MCP Servers (3 servers, 0-1 replicas): ~$0-30/month (consumption-based)

**Total Estimated Range:** $27-90/month (varies by usage)

**Cost Optimization Tips:**

1. Use serverless Cosmos DB for unpredictable workloads
2. Scale MCP servers to zero when idle
3. Use gpt-4o-mini instead of gpt-4o for cost savings
4. Implement Azure Cost Management budgets and alerts

---

## Next Steps After Deployment

1. **Configure Agent Application**

   - Update `.env` with deployed resource URLs
   - Set Application Insights connection string
   - Configure LLM model endpoints

2. **Verify RBAC Assignments**

   - Confirm Security Group access to Storage/Cosmos
   - Test AI Foundry → AI Search integration
   - Validate MCP server authentication

3. **Deploy Application Code**

   - Build agent application (workflow automated)
   - Run unit tests (workflow automated)
   - Deploy to Azure (Container Apps, Web Apps, Functions)

4. **Monitor & Optimize**
   - Review Application Insights telemetry
   - Analyze cost reports in Azure Cost Management
   - Review Defender for Cloud recommendations
   - Address AI Red Teaming findings

---

## References

1. **Workflow Files**

   - `.github/workflows/deploy-new-project-bicep.yml`
   - `.github/workflows/deploy-new-project-terraform.yml`

2. **Infrastructure Templates**

   - `ai-landing-zone/developer-starter-kit/infrastructure/main.bicep`
   - `ai-landing-zone/developer-starter-kit/infrastructure/terraform/main.tf`

3. **Module Documentation**

   - Storage: `infrastructure/modules/storage.bicep` / `modules/storage/main.tf`
   - Cosmos DB: `infrastructure/modules/cosmos.bicep` / `modules/cosmos/main.tf`
   - AI Foundry Models: `infrastructure/modules/ai-foundry-models.bicep`
   - RBAC: `infrastructure/modules/ai-foundry-rbac.bicep`

4. **AI Landing Zone Requirements**
   - `.github/instructions/AI_Landing_Zone_Requirements.instructions.md`

---

## Conclusion

**Resource Parity:** ✅ **100% Parity** - Both Bicep and Terraform workflows deploy identical Azure resources with equivalent configurations.

**Key Strengths:**

- Automated resource discovery reduces manual configuration
- Comprehensive security scanning and validation
- AI-specific security testing (Red Teaming)
- Cost transparency with pre-deployment estimation
- Flexible model selection (Azure OpenAI + third-party)
- MCP server integration for extensibility

**Deployment Success Factors:**

1. Valid Security Group Object ID
2. Azure region supports selected models
3. AI Landing Zone resources discoverable
4. Sufficient subscription quotas
5. Network configuration allows Container Apps (for MCP)

---

**Report Generated:** December 2, 2025  
**Verification Tool:** GitHub Copilot Workflow Analysis  
**Next Review:** After workflow enhancements or new resource additions
