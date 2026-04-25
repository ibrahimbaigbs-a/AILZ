# GitHub Actions Workflow Usage Guide

**Version:** 1.0  
**Last Updated:** December 2, 2025  
**Estimated Reading Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Table of Contents

- [What Are These Workflows?](#what-are-these-workflows)
- [Glossary of Terms](#glossary-of-terms)
- [Prerequisites](#prerequisites)
- [Workflow Overview](#workflow-overview)
- [Deployment Modes](#deployment-modes)
- [Step-by-Step Deployment](#step-by-step-deployment)
- [Advanced Features](#advanced-features)
- [Monitoring Deployments](#monitoring-deployments)
- [Post-Deployment Verification](#post-deployment-verification)
- [Troubleshooting](#troubleshooting)
- [Next Steps](#next-steps)
- [Resources](#resources)

---

## What Are These Workflows?

The **Deploy New Agent Project** workflows are automated GitHub Actions that provision Azure infrastructure and deploy AI agent projects to Azure AI Foundry. Think of them as your personal DevOps assistant that:

- 🚀 **Automates infrastructure deployment** - Creates resource groups, storage, Cosmos DB, and more
- 🔧 **Scaffolds new projects** - Generates starter code for Python, .NET, or Node.js agents
- 🛡️ **Enforces security** - Runs security scans, RBAC assignments, and red teaming tests
- 📦 **Deploys MCP servers** - Provisions Model Context Protocol servers for agent extensibility
- 🏷️ **Manages tagging** - Applies organizational tags for cost tracking and governance
- 🔐 **Configures RBAC** - Assigns Owner role for full resource management

**In Simple Terms:** These workflows turn your agent code into running Azure infrastructure in under 30 minutes, handling all the complexity of cloud deployment automatically.

---

## 📚 Glossary of Terms

| Term                                 | Definition                                                                       |
| ------------------------------------ | -------------------------------------------------------------------------------- |
| **GitHub Actions**                   | Automation platform built into GitHub for CI/CD pipelines and workflow execution |
| **Workflow Dispatch**                | Manual trigger for GitHub Actions workflows from the Actions tab                 |
| **Resource Group**                   | Logical container for Azure resources (storage, databases, compute)              |
| **RBAC (Role-Based Access Control)** | Azure permission system controlling who can access and manage resources          |
| **Owner Role**                       | Highest-level Azure RBAC role with full permissions on a resource or scope       |
| **Custom Tags**                      | Key-value metadata applied to Azure resources for organization and cost tracking |
| **Terraform**                        | Infrastructure as Code (IaC) tool for declarative resource provisioning          |
| **Bicep**                            | Microsoft's domain-specific language for Azure infrastructure deployment         |
| **Security Scanning**                | Automated checks for vulnerabilities, misconfigurations, and secrets in code     |

---

## Prerequisites

Before running these workflows, ensure you have:

### ✅ Required Access

- [ ] **GitHub Repository Access** - Write permissions to trigger workflows
- [ ] **Azure Subscription** - Active Azure subscription with Owner or Contributor role
- [ ] **Azure AD Permissions** - Ability to create service principals and assign RBAC roles

### ✅ Required Secrets

Configure these secrets in your GitHub repository (`Settings` → `Secrets and variables` → `Actions`):

| Secret Name             | Description                                  | How to Obtain                                                                                                                      |
| ----------------------- | -------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| `AZURE_CREDENTIALS`     | Service principal credentials in JSON format | Run: `az ad sp create-for-rbac --name "github-actions-sp" --role contributor --scopes /subscriptions/{subscription-id} --sdk-auth` |
| `AZURE_SUBSCRIPTION_ID` | Your Azure subscription GUID                 | Run: `az account show --query id -o tsv`                                                                                           |

**Example AZURE_CREDENTIALS format:**

```json
{
  "clientId": "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
  "clientSecret": "your-client-secret",
  "subscriptionId": "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx",
  "tenantId": "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
}
```

### ✅ Required Configuration

1. **AI Landing Zone Deployed** - Main AI Landing Zone infrastructure must be deployed first
2. **Configuration File Created** - Create `.github/ai-landing-zone-config.yml` with discovered resources:

```yaml
ai_foundry_instance_name: "your-ai-foundry-name"
cosmos_db_account_name: "your-cosmos-db-account"
cosmos_db_resource_group: "your-ai-lz-resource-group"
ai_search_service_name: "your-ai-search-name"
application_insights_connection_string: "InstrumentationKey=xxx;IngestionEndpoint=https://..."
resource_group_name: "your-ai-lz-resource-group"
```

3. **Security Group Created** - Create Azure AD Security Group for RBAC:

```bash
az ad group create --display-name "AI-Agent-Developers" --mail-nickname "ai-agent-devs"
# Note the Object ID for the workflow parameter
```

---

## Workflow Overview

### Available Workflows

| Workflow                                 | File                               | Purpose                     | When to Use                                                                  |
| ---------------------------------------- | ---------------------------------- | --------------------------- | ---------------------------------------------------------------------------- |
| **Deploy New Agent Project (Terraform)** | `deploy-new-project-terraform.yml` | Deploys using Terraform IaC | Production environments, multi-cloud scenarios, existing Terraform workflows |
| **Deploy New Agent Project (Bicep)**     | `deploy-new-project-bicep.yml`     | Deploys using Azure Bicep   | Azure-native deployments, simpler syntax, faster iteration                   |

Both workflows are **functionally equivalent** and differ only in the infrastructure provisioning technology.

### Workflow Jobs

Each workflow executes these jobs in sequence:

```mermaid
graph TD
    A[Resource Discovery] --> B[Validation]
    B --> C[Security Scanning]
    C --> D[Deploy Infrastructure]
    D --> E[Deploy Models]
    E --> F[Deploy RBAC]
    F --> G[Deploy MCP Servers]
    G --> H[Red Teaming]
    H --> I[Security Assessment]
    I --> J[Build & Test]
    J --> K[Summary]
```

**Job Descriptions:**

1. **Resource Discovery** - Discovers existing AI Landing Zone resources
2. **Validation** - Validates input parameters, region support, and quotas
3. **Security Scanning** - Runs Checkov, Bicep/Terraform linting, secret detection
4. **Deploy Infrastructure** - Creates resource group, storage, Cosmos DB container
5. **Deploy Models** - Deploys LLM and embedding models to AI Foundry
6. **Deploy RBAC** - Assigns Owner role and AI Foundry permissions
7. **Deploy MCP Servers** - Provisions selected MCP servers to Container Apps
8. **Red Teaming** - Runs automated security testing against deployed agents
9. **Security Assessment** - Checks Defender for Cloud security posture
10. **Build & Test** - Builds agent code and runs unit tests
11. **Summary** - Generates deployment report with resource URLs and status

---

## Deployment Modes

The workflows support 5 deployment modes:

### 1. Deploy Existing Project (`deploy-existing`)

**Use When:** You already have agent code and want to deploy it to Azure

**Real-World Scenarios:**

- ✅ Deploying a completed agent from your local development environment
- ✅ Promoting an agent from dev to staging/production
- ✅ Re-deploying after code changes
- ✅ Moving an agent from another cloud provider to Azure

**What It Does:**

1. **Infrastructure Deployment** (8-12 minutes):

   - Creates dedicated resource group (e.g., `rg-hello-world-python-dev`)
   - Deploys Azure Storage Account with Data Lake Gen2 enabled
   - Creates Cosmos DB container for agent state management
   - Provisions Key Vault for secrets (API keys, connection strings)
   - Configures private endpoints for secure networking

2. **AI Model Deployment** (5-8 minutes, if models selected):

   - Deploys embedding model (default: `text-embedding-3-large`)
   - Deploys chat model (default: `gpt-4o`)
   - Links models to existing AI Foundry instance
   - Validates model availability in target region

3. **MCP Server Provisioning** (6-10 minutes, if MCP servers selected):

   - Deploys selected MCP servers as Azure Container Apps
   - Default servers: azure-pricing, github, azure-devops, microsoft-learn-docs
   - Configures CORS for cross-origin requests
   - Generates `mcp_config.json` with server URLs

4. **RBAC Configuration** (1-2 minutes):

   - Assigns Owner role to specified security group
   - Configures AI Foundry Search roles (Search Index Contributor, Search Service Contributor)
   - Enables managed identity authentication

5. **Security Scanning** (3-5 minutes):
   - Runs Checkov for infrastructure security analysis
   - Performs secret detection scan
   - Executes AI Red Teaming evaluation
   - Generates compliance report

**Example Configuration:**

```yaml
deployment_mode: deploy-existing
project_path: samples/hello-world-python
environment: dev
security_group_object_id: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
mcp_servers: azure-pricing,github,azure-devops,microsoft-learn-docs
embedding_model: text-embedding-3-large
chat_model: gpt-4o
```

**💡 Behind the Scenes:** This mode uses your existing agent code (from `project_path`) and deploys it alongside all required Azure infrastructure. The workflow automatically detects Python, .NET, or Node.js projects and configures the deployment accordingly.

**Cost Estimate (Monthly):**

- Storage Account: ~$5-10 (Standard LRS, 10GB)
- Cosmos DB: ~$25-50 (400 RU/s autoscale)
- Key Vault: ~$0.50-1 (basic tier)
- Container Apps (4 MCP servers): ~$20-40
- AI Models (usage-based): Variable (estimate $50-200 for moderate use)
- **Total**: ~$100-300/month

**⚠️ What This Mode Does NOT Do:**

- Does NOT generate new agent code (use `scaffold-*` modes for that)
- Does NOT modify existing code files
- Does NOT install local dependencies (only Azure deployment)

**✅ Success Criteria:**
After deployment completes, you should see:

- ✅ Resource group with 5+ resources
- ✅ MCP servers responding to health checks
- ✅ AI models linked to AI Foundry
- ✅ Security scan passed with no critical issues

### 2. Scaffold Python Project (`scaffold-python`)

**Use When:** Starting a new Python agent from scratch

**What It Does:**

- Generates Python project structure
- Installs Microsoft Agent Framework
- Creates sample agent code with MCP integration
- Configures orchestration pattern (if specified)
- Deploys to Azure

**Orchestration Patterns:**

You can specify how multiple agents work together using the `orchestration_pattern` parameter:

| Pattern          | Description                         | Use Case                                  | Example                       |
| ---------------- | ----------------------------------- | ----------------------------------------- | ----------------------------- |
| `none` (default) | Single agent, no orchestration      | Simple Q&A, single task                   | Weather bot, calculator       |
| `sequential`     | Agents execute in order (waterfall) | Data pipelines, multi-step workflows      | Extract → Analyze → Summarize |
| `concurrent`     | Agents execute in parallel          | Independent tasks, batch processing       | Fetch news + weather + stocks |
| `group-chat`     | Agents collaborate via discussion   | Brainstorming, multi-perspective analysis | Architecture review by team   |
| `handoff`        | Agents route tasks to specialists   | Escalation workflows, routing             | L1 → L2 → L3 support          |

**Example:**

```yaml
# Single agent (no orchestration)
deployment_mode: scaffold-python
project_path: samples/weather-bot
orchestration_pattern: none

# Sequential pipeline (document processing)
deployment_mode: scaffold-python
project_path: samples/doc-processor
orchestration_pattern: sequential

# Concurrent execution (morning briefing)
deployment_mode: scaffold-python
project_path: samples/briefing-agent
orchestration_pattern: concurrent

# Group chat (architecture review)
deployment_mode: scaffold-python
project_path: samples/design-review-agent
orchestration_pattern: group-chat

# Handoff/routing (customer support)
deployment_mode: scaffold-python
project_path: samples/support-agent
orchestration_pattern: handoff
```

For detailed orchestration pattern specifications, see [Workflow Parameters Reference](WORKFLOW_PARAMETERS_REFERENCE.md#6-orchestration_pattern).

### 3. Scaffold .NET Project (`scaffold-dotnet`)

**Use When:** Starting a new .NET agent from scratch

**What It Does:**

- Generates .NET project structure
- Installs Microsoft.Agents.AI.AzureAI package
- Creates sample agent code with MCP integration
- Configures orchestration pattern (if specified)
- Deploys to Azure

**Orchestration Patterns:**

Same orchestration options as Python scaffolding:

- `none` - Single agent (default)
- `sequential` - Waterfall execution
- `concurrent` - Parallel execution
- `group-chat` - Collaborative discussion
- `handoff` - Task routing and escalation

**Example:**

```yaml
# Single .NET agent
deployment_mode: scaffold-dotnet
project_path: samples/my-dotnet-agent
orchestration_pattern: none

# Group chat orchestration (code review)
deployment_mode: scaffold-dotnet
project_path: samples/code-review-agent
orchestration_pattern: group-chat
```

For detailed orchestration pattern specifications, see [Workflow Parameters Reference](WORKFLOW_PARAMETERS_REFERENCE.md#6-orchestration_pattern).

### 4. Scaffold Node.js Project (`scaffold-nodejs`)

**Use When:** Starting a new Node.js/TypeScript agent

**What It Does:**

- Generates Node.js project with TypeScript
- Installs required npm packages
- Creates sample agent code
- Configures orchestration pattern (if specified)
- Deploys to Azure

**Orchestration Patterns:**

Same orchestration options as Python and .NET scaffolding:

- `none` - Single agent (default)
- `sequential` - Waterfall execution
- `concurrent` - Parallel execution
- `group-chat` - Collaborative discussion
- `handoff` - Task routing and escalation

**Example:**

```yaml
# Single Node.js agent
deployment_mode: scaffold-nodejs
project_path: samples/my-nodejs-agent
orchestration_pattern: none

# Concurrent orchestration (parallel tasks)
deployment_mode: scaffold-nodejs
project_path: samples/data-aggregator
orchestration_pattern: concurrent
```

For detailed orchestration pattern specifications, see [Workflow Parameters Reference](WORKFLOW_PARAMETERS_REFERENCE.md#6-orchestration_pattern).

### 5. Infrastructure Only (`infrastructure-only`)

**Use When:** You only need Azure resources provisioned without deploying agent application code

**Real-World Scenarios:**

- ✅ **Pre-provisioning for testing**: Set up infrastructure before agent code is ready
- ✅ **Environment preparation**: Create dev/staging environments in advance
- ✅ **Resource validation**: Test infrastructure deployment without code dependencies
- ✅ **Cost pre-estimation**: Deploy infrastructure to get accurate cost projections
- ✅ **Network configuration**: Set up private endpoints and DNS before application deployment
- ✅ **Security review**: Isolate infrastructure for security team approval before code deployment

**What It Does (Deployment Time: 18-25 minutes):**

1. **Full Infrastructure Deployment** ✅:

   - Resource Group creation
   - Storage Account (Standard LRS, HNS enabled, RBAC authentication)
   - Cosmos DB Container (within existing Cosmos account)
   - Key Vault (for future secrets management)
   - Private Endpoints (Storage Blob, Storage DFS, Cosmos DB)
   - Private DNS Zones (automatic registration)

2. **AI Model Deployment** ✅ (if models != 'none'):

   - Embedding model (e.g., `text-embedding-3-large`)
   - Chat model (e.g., `gpt-4o`)
   - Model-to-AI-Foundry linking
   - Regional availability validation

3. **MCP Server Provisioning** ✅ (if mcp_servers != 'none'):

   - Azure Container Apps for each selected MCP server
   - External ingress configuration
   - Health endpoint validation
   - `mcp_config.json` generation

4. **RBAC Assignments** ✅:

   - Owner role for security group
   - AI Foundry Search roles (if AI Foundry exists)
   - Storage Blob Data Contributor (if needed)

5. **Security Scanning** ✅:
   - Infrastructure security scan (Checkov)
   - Secret detection
   - AI Red Teaming evaluation
   - Compliance validation

**What It Does NOT Do** ❌:

- ❌ Does NOT scaffold new agent code
- ❌ Does NOT deploy existing agent code
- ❌ Does NOT install Microsoft Agent Framework SDK
- ❌ Does NOT run build and test steps
- ❌ Does NOT create agent configuration files

**Workflow Execution Flow (Infrastructure-Only Mode):**

```
┌─────────────────────────────────────┐
│   Security Scanning                 │  ⏱️ 2-3 min
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Resource Discovery                │  ⏱️ 30-60 sec
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Detect Project Type               │  ⏱️ 10-20 sec
│   (Sets: skip_build=true,           │
│    project_type=none)                │
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Validate Model Availability       │  ⏱️ 1-2 min
│   (Runs even if models='none')      │
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Deploy Infrastructure             │  ⏱️ 8-12 min
│   (Bicep/Terraform execution)       │
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Deploy AI Models                  │  ⏱️ 5-8 min
│   (if embedding_model/chat_model    │
│    != 'none')                       │
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Deploy MCP Servers                │  ⏱️ 6-10 min
│   (if mcp_servers != 'none')        │
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   AI Foundry RBAC Assignments       │  ⏱️ 1-2 min
│   (Search Index Contributor,        │
│    Search Service Contributor)      │
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   🚫 SKIP: Scaffold Project         │  (Skipped)
└─────────────────────────────────────┘
┌─────────────────────────────────────┐
│   🚫 SKIP: Install Agent Framework  │  (Skipped)
└─────────────────────────────────────┘
┌─────────────────────────────────────┐
│   🚫 SKIP: Build and Test           │  (Skipped)
└─────────────────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Security Assessment               │  ⏱️ 3-5 min
│   (Red Teaming, Compliance)         │
└──────────┬──────────────────────────┘
           ↓
┌─────────────────────────────────────┐
│   Deployment Summary                │  ⏱️ 10-20 sec
│   ✅ Infrastructure ready           │
│   ⚠️  No agent code deployed        │
└─────────────────────────────────────┘
```

**Example Configuration:**

```yaml
deployment_mode: infrastructure-only
project_path: samples/infrastructure-test # Used for naming only
environment: dev
security_group_object_id: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
# Optional: Deploy models and MCP servers for testing
mcp_servers: azure-pricing,github # Or "none" to skip
embedding_model: text-embedding-3-large # Or "none" to skip
chat_model: gpt-4o # Or "none" to skip
```

**Example Configuration (Infrastructure ONLY, No Models/MCP):**

```yaml
deployment_mode: infrastructure-only
project_path: samples/minimal-infra
environment: dev
security_group_object_id: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
mcp_servers: none # Skip MCP deployment
embedding_model: none # Skip embedding model
chat_model: none # Skip chat model
# Result: Only Storage, Cosmos DB, Key Vault, Private Endpoints deployed (~12-15 minutes)
```

**💡 Pro Tip: Two-Phase Deployment Strategy**

For complex projects, use infrastructure-only mode first, then deploy code separately:

```bash
# Phase 1: Provision infrastructure (Week 1)
deployment_mode: infrastructure-only
# Review infrastructure, get security approval

# Phase 2: Deploy agent code (Week 2)
deployment_mode: deploy-existing
# Code deploys to pre-existing infrastructure
```

This approach isolates infrastructure issues from application deployment problems, making troubleshooting easier.

**Cost Estimate (Monthly, Infrastructure Only):**

- Storage Account: ~$5-10
- Cosmos DB: ~$25-50
- Key Vault: ~$0.50-1
- Container Apps (if MCP servers deployed): ~$20-40
- AI Models (if deployed): Variable
- **Total**: ~$30-100/month (depending on options)

**✅ Success Criteria:**
After deployment completes:

- ✅ Resource group exists with expected resources
- ✅ Private endpoints connected and DNS configured
- ✅ RBAC assignments completed (Owner role, AI Foundry roles)
- ✅ MCP servers healthy (if deployed)
- ✅ Models linked to AI Foundry (if deployed)
- ⚠️ **No agent application code deployed** (as expected)

---

## Step-by-Step Deployment

### Basic Deployment (No Custom Configuration)

**Step 1: Navigate to GitHub Actions**

1. Go to your repository on GitHub
2. Click the **Actions** tab
3. Select **Deploy New Agent Project (Terraform)** or **Deploy New Agent Project (Bicep)**
4. Click **Run workflow** button

**Step 2: Fill Required Parameters**

```yaml
Project Path: samples/hello-world-python
Environment: dev
Security Group Object ID: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx # From prerequisites
Deployment Mode: deploy-existing
```

**Step 3: Leave Optional Parameters as Defaults**

- Orchestration Pattern: `none`
- AI Landing Zone Resource Group: _(leave empty - uses config file)_
- MCP Servers: `azure-pricing,github,azure-devops,microsoft-learn-docs` _(comma-separated list, or "none" to skip)_
- Embedding Model: `text-embedding-3-large` _(or "none" to skip deployment)_
- Chat Model: `gpt-4o` _(or "none" to skip deployment)_
- Custom Tags: `{}` _(empty JSON object)_

**Note:** Azure region is auto-discovered from the AI Landing Zone infrastructure - no need to specify it manually!

**Step 4: Start Workflow**

Click **Run workflow** and wait 20-30 minutes for completion.

**Step 5: Review Deployment Summary**

GitHub Actions will display a summary with:

- ✅ Resources deployed
- 🏷️ Tags applied
- 🔐 RBAC assignments
- 🛡️ Security scan results
- 📊 Red teaming results

---

### Advanced Deployment (With Custom Tags)

**Use Case:** Deploying with organizational tagging for cost tracking

**Step 1: Prepare Custom Tags JSON**

```json
{
  "CostCenter": "CC-12345",
  "Owner": "TeamAlpha",
  "Department": "Engineering",
  "BusinessUnit": "Cloud",
  "ApplicationID": "APP-5678",
  "Compliance": "PCI-DSS"
}
```

**Step 2: Run Workflow with Custom Tags**

Fill all required parameters as above, then set:

```yaml
Custom Tags:
  {
    "CostCenter": "CC-12345",
    "Owner": "TeamAlpha",
    "Department": "Engineering",
    "BusinessUnit": "Cloud",
    "ApplicationID": "APP-5678",
    "Compliance": "PCI-DSS",
  }
```

**Step 3: Verify Tags Applied**

After deployment, check Azure Portal:

1. Navigate to the resource group
2. Click **Tags**
3. Verify 10 total tags (4 default + 6 custom)

---

## Advanced Features

### Custom Tagging

See [Custom Tagging Guide](CUSTOM_TAGGING_GUIDE.md) for detailed documentation.

**Quick Reference:**

- **Format:** JSON object with string key-value pairs
- **Example:** `{"CostCenter":"12345","Owner":"TeamA"}`
- **Limits:** Max 50 tags total (including 4 defaults)
- **Tag Name:** 1-512 characters
- **Tag Value:** 1-256 characters

### RBAC Configuration

See [RBAC Configuration Guide](RBAC_CONFIGURATION_GUIDE.md) for detailed documentation.

**Automatic Assignments:**

- ✅ **Owner role** on resource group (Security Group)
- ✅ **Storage Blob Data Contributor** on Storage Account
- ✅ **Search Index Contributor** on AI Search (if enabled)
- ✅ **Search Service Contributor** on AI Search (if enabled)

### MCP Server Selection

Choose which MCP servers to deploy:

**Tier 1 (High Priority) - Default:**

- `azure-pricing` - Azure cost analysis
- `github` - GitHub repository management
- `azure-devops` - Azure DevOps integration
- `microsoft-learn-docs` - Microsoft documentation search
- `azure` - Azure resource management

**Tier 2 (Medium Priority):**

- `markitdown` - Document conversion (PDF, DOCX → Markdown)
- `playwright` - Web automation and scraping
- `sqlserver` - SQL Server database queries
- `terraform` - Infrastructure as Code operations

**Example:**

```yaml
# Deploy selected MCP servers
MCP Servers: azure-pricing,github,markitdown,playwright

# Skip MCP server deployment
MCP Servers: none
# OR
MCP Servers: ""
```

### Model Selection

**Embedding Models:**

- `text-embedding-3-large` (default) - Best quality, higher cost
- `text-embedding-3-small` - Faster, lower cost
- `text-embedding-ada-002` - Legacy model

**Chat Models (Top Recommendations):**

- **GPT-5.1 Series** (Production): `gpt-5.1`, `gpt-5.1-chat`, `gpt-5.1-codex`
- **GPT-4o Series** (Balanced): `gpt-4o`, `gpt-4o-mini` (default)
- **o-Series Reasoning** (Complex tasks): `o3`, `o3-mini`, `o4-mini`
- **Anthropic Claude** (Alternatives): `claude-3.5-sonnet`, `claude-3.5-haiku`

**Example:**

```yaml
# Deploy both embedding and chat models
Embedding Model: text-embedding-3-large
Chat Model: gpt-5.1

# Deploy only chat model (no embedding)
Embedding Model: none
Chat Model: gpt-4o-mini

# Skip all model deployments
Embedding Model: none
Chat Model: none
```

---

## Monitoring Deployments

### Real-Time Progress

Monitor workflow execution in GitHub Actions:

1. **Job-Level Progress** - Each job shows as green ✅ or red ❌
2. **Step-Level Details** - Expand jobs to see individual steps
3. **Live Logs** - View real-time output from Azure CLI commands

### Key Checkpoints

| Checkpoint                | What to Look For           | Expected Time |
| ------------------------- | -------------------------- | ------------- |
| **Resource Discovery**    | AI Foundry instance found  | 1-2 min       |
| **Validation**            | All parameters valid       | 2-3 min       |
| **Security Scanning**     | No critical findings       | 3-5 min       |
| **Deploy Infrastructure** | Resource group created     | 5-10 min      |
| **Deploy Models**         | Models available in region | 5-8 min       |
| **Deploy RBAC**           | Owner role assigned        | 1-2 min       |
| **Deploy MCP Servers**    | Health checks pass         | 5-10 min      |

### Troubleshooting Failed Jobs

If a job fails:

1. **Expand the failed job** - Click to see which step failed
2. **Read the error message** - Look for actionable error text
3. **Check remediation steps** - Many errors include fix instructions
4. **Review validation logs** - Check if pre-deployment validation caught issues

Common failure patterns:

- ❌ **RBAC failures** - Usually permission issues (see [RBAC Guide](RBAC_CONFIGURATION_GUIDE.md))
- ❌ **Model deployment failures** - Region doesn't support model (check validation output)
- ❌ **Security scan failures** - Non-blocking warnings vs. blocking errors

---

## Post-Deployment Verification

### Step 1: Verify Resource Group

```bash
az group show --name "rg-hello-world-python-dev" --query "{Name:name,Location:location,Tags:tags}"
```

**Expected Output:**

```json
{
  "Name": "rg-hello-world-python-dev",
  "Location": "eastus",
  "Tags": {
    "Environment": "dev",
    "Project": "hello-world-python",
    "ManagedBy": "GitHubActions",
    "CreatedDate": "2025-12-02T10:30:00Z",
    "CostCenter": "CC-12345" // If custom tags used
  }
}
```

### Step 2: Verify RBAC Assignment

```bash
az role assignment list \
  --assignee "YOUR-SECURITY-GROUP-OBJECT-ID" \
  --scope "/subscriptions/YOUR-SUBSCRIPTION-ID/resourceGroups/rg-hello-world-python-dev" \
  --role "Owner" \
  --query "[].{Role:roleDefinitionName,Scope:scope}"
```

**Expected Output:**

```json
[
  {
    "Role": "Owner",
    "Scope": "/subscriptions/.../resourceGroups/rg-hello-world-python-dev"
  }
]
```

### Step 3: Verify Deployed Resources

```bash
az resource list \
  --resource-group "rg-hello-world-python-dev" \
  --query "[].{Name:name,Type:type,Location:location}" \
  --output table
```

**Expected Resources:**

- Storage Account (Standard_LRS with HNS enabled)
- Cosmos DB Container (within existing Cosmos DB account)
- Private Endpoints (if configured)

### Step 4: Verify MCP Servers

```bash
az containerapp list \
  --resource-group "rg-hello-world-python-dev" \
  --query "[].{Name:name,Status:properties.runningStatus,FQDN:properties.configuration.ingress.fqdn}" \
  --output table
```

**Expected Output:**

```
Name                               Status    FQDN
---------------------------------  --------  -------------------------------------
mcp-azure-pricing-hello-world-dev  Running   mcp-azure-pricing-hello-world-dev.eastus.azurecontainerapps.io
mcp-github-hello-world-dev         Running   mcp-github-hello-world-dev.eastus.azurecontainerapps.io
...
```

### Step 5: Test MCP Server Health

```bash
curl https://mcp-azure-pricing-hello-world-dev.eastus.azurecontainerapps.io/health
```

**Expected Output:**

```json
{ "status": "healthy", "version": "1.0.0" }
```

---

## Troubleshooting

### Common Issues and Solutions

#### Issue 1: "Security Group Object ID validation failed"

**Error Message:**

```
❌ ERROR: Security Group Object ID must be a valid GUID
Format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
Received: AI-Agent-Developers (this is a group NAME, not Object ID)
```

**Root Cause:** You provided a group name instead of the Object ID (GUID).

**Solution:**

```bash
# Method 1: Get Object ID by group name
az ad group show --group "AI-Agent-Developers" --query id -o tsv

# Method 2: List all groups and find the correct one
az ad group list --query "[].{Name:displayName,ObjectId:id}" --output table

# Method 3: Search by email (if group has mail-enabled)
az ad group list --filter "mail eq 'ai-agents@contoso.com'" --query "[0].id" -o tsv
```

**Expected Output:**

```
xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
```

Use this GUID in the `security_group_object_id` workflow parameter.

**💡 Pro Tip:** Save commonly used Object IDs in your team's documentation to avoid repeated lookups.

---

#### Issue 2: "Owner role assignment failed"

**Error Message:**

```
⚠️  Warning: Owner role assignment failed. This may be due to:
   - Insufficient permissions to assign Owner role
   - Service principal lacks User Access Administrator role
   - RBAC propagation delay (retry in 5 minutes)

Deployment will continue, but manual role assignment required.
```

**Root Cause:** The GitHub Actions service principal doesn't have permission to assign the Owner role.

**Solution 1: Grant Service Principal Permissions (Recommended)**

```bash
# Get your service principal Object ID from GitHub Actions credentials
SERVICE_PRINCIPAL_ID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"  # From AZURE_CREDENTIALS

# Assign User Access Administrator role at subscription level
az role assignment create \
  --assignee "$SERVICE_PRINCIPAL_ID" \
  --role "User Access Administrator" \
  --scope "/subscriptions/$(az account show --query id -o tsv)"

# Wait 2-3 minutes for RBAC propagation
sleep 180

# Re-run the workflow
```

**Solution 2: Manual Role Assignment (Temporary Workaround)**

```bash
# Assign Owner role to security group manually
RESOURCE_GROUP="rg-hello-world-python-dev"  # From deployment logs
SECURITY_GROUP_ID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

az role assignment create \
  --assignee "$SECURITY_GROUP_ID" \
  --role "Owner" \
  --scope "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP"
```

**Verification:**

```bash
# Verify role assignment
az role assignment list \
  --all \
  --assignee "$SECURITY_GROUP_ID" \
  --query "[?roleDefinitionName=='Owner'].{Scope:scope,Role:roleDefinitionName}" \
  --output table
```

**Expected Output:**

```
Scope                                                          Role
-------------------------------------------------------------  ------
/subscriptions/xxx/resourceGroups/rg-hello-world-python-dev    Owner
```

---

#### Issue 3: "Custom tags JSON validation failed"

**Error Message:**

```
❌ ERROR: Invalid JSON format in custom_tags parameter
Expected format: {"Key1":"Value1","Key2":"Value2"}
Received: {CostCenter:12345,Owner:TeamAlpha}

JSON Parse Error: Expecting property name enclosed in double quotes
```

**Root Cause:** JSON requires double quotes around both keys and values.

**Common Mistakes:**

```json
// ❌ WRONG: Missing quotes around keys
{CostCenter:"12345",Owner:"TeamAlpha"}

// ❌ WRONG: Single quotes instead of double quotes
{'CostCenter':'12345','Owner':'TeamAlpha'}

// ❌ WRONG: Unquoted numeric values (should be strings for tags)
{"CostCenter":12345,"Owner":"TeamAlpha"}

// ✅ CORRECT: Double quotes around keys and values
{"CostCenter":"12345","Owner":"TeamAlpha"}
```

**Solution:**

```json
// Valid custom tags JSON
{
  "CostCenter": "CC-12345",
  "Owner": "TeamAlpha",
  "Department": "Engineering",
  "Environment": "Development",
  "ApplicationID": "APP-5678"
}
```

**Validation Before Submission:**

```bash
# Test JSON validity using jq
echo '{"CostCenter":"12345","Owner":"TeamAlpha"}' | jq .

# Expected output: Formatted JSON (success)
# Error output: parse error message (fix needed)
```

**💡 Pro Tip:** Use a JSON validator (https://jsonlint.com) or VS Code's JSON formatter before pasting into GitHub Actions.

---

#### Issue 4: "Model not available in region"

**Error Message:**

```
❌ Model 'gpt-5.1' is not available in region 'eastus'

Available models in eastus:
- gpt-4o
- gpt-4o-mini
- gpt-4
- text-embedding-3-large
- text-embedding-3-small

Recommended alternatives:
1. Use 'gpt-4o' (latest stable model)
2. Deploy to 'eastus2' (supports gpt-5.1)
```

**Root Cause:** The selected AI model is not deployed in the Azure region where your AI Landing Zone is located.

**Solution 1: Choose Alternative Model**

```yaml
# Change chat_model to available model
chat_model: gpt-4o # Instead of gpt-5.1
```

**Solution 2: Check Model Availability**

```bash
# List all models available in your region
az cognitiveservices account list-models \
  --location eastus \
  --query "[?kind=='OpenAI'].name" \
  --output table

# Check specific model availability
az cognitiveservices account list-models \
  --location eastus \
  --query "[?name=='gpt-5.1'].{Name:name,Kind:kind,Locations:locations[]}" \
  --output table
```

**Solution 3: Find Regions Supporting Your Model**

```bash
# Find regions where gpt-5.1 is available
for region in eastus eastus2 westus westus2 westus3 centralus northcentralus southcentralus; do
  echo "Checking $region..."
  az cognitiveservices account list-models \
    --location $region \
    --query "[?name=='gpt-5.1'].name" \
    --output tsv 2>/dev/null && echo "  ✅ gpt-5.1 available in $region" || echo "  ❌ Not available"
done
```

**💡 Behind the Scenes:** The workflow's `validate-model-availability` job automatically checks model availability and recommends alternatives if your selection isn't available.

---

#### Issue 5: "Private DNS zone conflict detected"

**Error Message:**

```
❌ ERROR: Private DNS zone 'privatelink.blob.core.windows.net' already exists in resource group 'rg-dns-zones'
Deployment cannot create duplicate DNS zone.

Conflicting DNS zone details:
- Zone: privatelink.blob.core.windows.net
- Resource Group: rg-dns-zones
- Subscription: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
```

**Root Cause:** Private DNS zone already exists in another resource group in the same subscription.

**Solution 1: Automatic Import (Recommended)**

The workflow should automatically detect and import existing DNS zones. If this fails, check deployment logs:

```bash
# Check if DNS zone import step ran
gh run view RUN-ID --log | grep "Import existing Private DNS zones"
```

**Solution 2: Manual DNS Zone Linking**

```bash
# Link existing DNS zone to your VNet
DNS_ZONE_RG="rg-dns-zones"
VNET_RG="rg-ailz-shared-dev"
VNET_NAME="vnet-ailz-eastus-dev"

az network private-dns link vnet create \
  --resource-group "$DNS_ZONE_RG" \
  --zone-name "privatelink.blob.core.windows.net" \
  --name "link-to-ailz-vnet" \
  --virtual-network "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$VNET_RG/providers/Microsoft.Network/virtualNetworks/$VNET_NAME" \
  --registration-enabled false
```

**Solution 3: Delete Conflicting DNS Zone (Use with Caution)**

⚠️ **WARNING:** Only delete if DNS zone is unused and you have permission.

```bash
# Verify DNS zone is unused
az network private-dns link vnet list \
  --resource-group "rg-dns-zones" \
  --zone-name "privatelink.blob.core.windows.net" \
  --output table

# If no links exist, safe to delete
az network private-dns zone delete \
  --resource-group "rg-dns-zones" \
  --name "privatelink.blob.core.windows.net" \
  --yes
```

---

#### Issue 6: "Deployment timeout after 60 minutes"

**Error Message:**

```
⚠️  Warning: Deployment exceeded 60-minute timeout
Last known status: Deploying Cosmos DB Container

Possible causes:
- Azure region experiencing high load
- Large-scale infrastructure deployment in progress
- Network connectivity issues
```

**Root Cause:** Azure resource deployment is taking longer than expected (typically due to regional capacity issues).

**Solution 1: Check Deployment Status**

```bash
# Check Azure deployment status
az deployment group show \
  --resource-group "rg-hello-world-python-dev" \
  --name "main" \
  --query "{State:properties.provisioningState,Duration:properties.duration}" \
  --output table
```

**Solution 2: Re-run Workflow (Idempotent)**

Workflows are designed to be idempotent - re-running will continue from where it left off:

```bash
# Re-run failed workflow
gh run rerun RUN-ID --failed
```

**Solution 3: Deploy to Different Region**

If timeouts persist, consider deploying AI Landing Zone to a less congested region:

```bash
# Check Azure status page for region health
# https://status.azure.com/en-us/status

# Recommended regions with good availability:
# - eastus2 (US East 2)
# - westus3 (US West 3)
# - canadacentral (Canada Central)
# - northeurope (North Europe)
```

---

#### Issue 7: "MCP server health check failed"

**Error Message:**

```
❌ MCP Server Health Check Failed
Server: mcp-azure-pricing-hello-world-dev
Endpoint: https://mcp-azure-pricing-hello-world-dev.eastus.azurecontainerapps.io/health
Status: 503 Service Unavailable

Container logs:
[ERROR] Failed to connect to Azure Pricing API
[ERROR] Check managed identity permissions
```

**Root Cause:** MCP server container started but cannot access required Azure services.

**Solution 1: Verify Container App Status**

```bash
# Check container app status
az containerapp show \
  --resource-group "rg-hello-world-python-dev" \
  --name "mcp-azure-pricing-hello-world-dev" \
  --query "{Status:properties.runningStatus,Replicas:properties.replicaCount}" \
  --output table
```

**Solution 2: Check Container Logs**

```bash
# Stream container logs
az containerapp logs show \
  --resource-group "rg-hello-world-python-dev" \
  --name "mcp-azure-pricing-hello-world-dev" \
  --follow
```

**Solution 3: Verify Managed Identity Permissions**

```bash
# Get container app managed identity
IDENTITY_ID=$(az containerapp show \
  --resource-group "rg-hello-world-python-dev" \
  --name "mcp-azure-pricing-hello-world-dev" \
  --query "identity.principalId" -o tsv)

# Check role assignments
az role assignment list \
  --all \
  --assignee "$IDENTITY_ID" \
  --output table
```

**Solution 4: Restart Container App**

```bash
# Restart container app
az containerapp revision restart \
  --resource-group "rg-hello-world-python-dev" \
  --name "mcp-azure-pricing-hello-world-dev" \
  --revision "$(az containerapp revision list --resource-group rg-hello-world-python-dev --name mcp-azure-pricing-hello-world-dev --query '[0].name' -o tsv)"
```

**Expected Output After Fix:**

```bash
curl https://mcp-azure-pricing-hello-world-dev.eastus.azurecontainerapps.io/health
# {"status":"healthy","version":"1.0.0","timestamp":"2025-12-08T10:30:00Z"}
```

---

#### Issue 8: "AI Foundry RBAC assignment skipped unexpectedly"

**Error Message:**

```
ℹ️  Info: AI Foundry RBAC assignment job skipped
Reason: Condition 'needs.resource-discovery.outputs.ai_foundry_instance_name != ''' evaluated to false
```

**Root Cause:** Workflow could not discover the AI Foundry instance in your AI Landing Zone.

**Solution 1: Verify AI Foundry Exists**

```bash
# List AI Foundry instances in Landing Zone resource group
AILZ_RG="rg-ailz-shared-dev"  # From ai-landing-zone-config.yml

az resource list \
  --resource-group "$AILZ_RG" \
  --resource-type "Microsoft.CognitiveServices/accounts" \
  --query "[?kind=='AIServices' || kind=='OpenAI'].{Name:name,Kind:kind,Location:location}" \
  --output table
```

**Expected Output:**

```
Name                          Kind         Location
----------------------------  -----------  ----------
ai-foundry-ailz-eastus-dev    AIServices   eastus
```

**Solution 2: Check ai-landing-zone-config.yml**

Verify the configuration file points to the correct resource group:

```yaml
# .github/ai-landing-zone-config.yml
ai_landing_zone:
  resource_group: "rg-ailz-shared-dev" # Must match actual RG name
  location: "eastus" # Must match AI Foundry location
```

**Solution 3: Manually Assign RBAC Roles**

If auto-discovery fails, assign roles manually:

```bash
# Get AI Foundry resource ID
AI_FOUNDRY_ID=$(az cognitiveservices account show \
  --resource-group "rg-ailz-shared-dev" \
  --name "ai-foundry-ailz-eastus-dev" \
  --query id -o tsv)

# Get AI Search resource ID
AI_SEARCH_ID=$(az search service show \
  --resource-group "rg-ailz-shared-dev" \
  --name "srch-ailz-eastus-dev" \
  --query id -o tsv)

# Assign Search Index Contributor
az role assignment create \
  --assignee-object-id "$(az cognitiveservices account show --ids $AI_FOUNDRY_ID --query identity.principalId -o tsv)" \
  --assignee-principal-type ServicePrincipal \
  --role "Search Index Data Contributor" \
  --scope "$AI_SEARCH_ID"

# Assign Search Service Contributor
az role assignment create \
  --assignee-object-id "$(az cognitiveservices account show --ids $AI_FOUNDRY_ID --query identity.principalId -o tsv)" \
  --assignee-principal-type ServicePrincipal \
  --role "Search Service Contributor" \
  --scope "$AI_SEARCH_ID"
```

---

### 🔍 Debugging Tips

**Enable Verbose Logging:**

Set GitHub Actions secret `ACTIONS_STEP_DEBUG` to `true` for detailed workflow logs:

```bash
# Via GitHub CLI
gh secret set ACTIONS_STEP_DEBUG --body "true" --repo YOUR-ORG/YOUR-REPO

# Re-run workflow to see detailed logs
```

**Check Workflow Run Logs:**

```bash
# List recent workflow runs
gh run list --workflow "Deploy New Agent Project (Terraform)" --limit 10

# View specific run logs
gh run view RUN-ID --log

# Download logs for offline analysis
gh run download RUN-ID --name workflow-logs
```

**Verify Azure CLI Authentication:**

```bash
# Test Azure CLI authentication locally
az account show

# List accessible subscriptions
az account list --query "[].{Name:name,SubscriptionId:id,State:state}" --output table
```

**Common Root Causes:**

1. **RBAC Permissions**: Service principal lacks required roles
2. **Regional Capacity**: Azure region experiencing high demand
3. **DNS Conflicts**: Private DNS zones already exist in different resource groups
4. **Quota Limits**: Subscription quota exceeded for compute/storage
5. **Network Issues**: Transient connectivity problems during deployment

For more troubleshooting, see:

- [Troubleshooting Guide](TROUBLESHOOTING.md) (comprehensive guide)
- [GitHub Actions Debugging](https://docs.github.com/en/actions/monitoring-and-troubleshooting-workflows/enabling-debug-logging)
- [Azure Deployment Troubleshooting](https://learn.microsoft.com/azure/azure-resource-manager/troubleshooting/overview)

---

## Next Steps

After successful deployment:

1. **📖 Read Agent Development Guides**

   - [Microsoft Agent Framework Guide](microsoft-agent-framework/OVERVIEW.md)
   - [MCP Integration Guide](microsoft-agent-framework/MCP_INTEGRATION.md)
   - [Multi-Agent Orchestration](microsoft-agent-framework/MULTI_AGENT_ORCHESTRATION.md)

2. **🔧 Configure Local Development**

   - [VS Code Setup](local-development/vscode-setup.md)
   - [Foundry Local Setup](local-development/foundry-local-setup.md)
   - [Environment Variables](local-development/environment-variables.md)

3. **🛡️ Review Security Best Practices**

   - [Security Red Teaming Guide](SECURITY_RED_TEAMING.md)
   - [MCP Security Hardening](MCP_SECURITY_HARDENING.md)
   - [Compliance Framework](COMPLIANCE_FRAMEWORK.md)

4. **📊 Explore Sample Projects**
   - [Hello World Python](../samples/hello-world-python/README.md)
   - [Multi-Modal Agent](../samples/multi-modal-agent/README.md)
   - [File Upload Agent](../samples/file-upload-agent/README.md)

---

## Resources

### Official Documentation

- [Azure AI Foundry Documentation](https://learn.microsoft.com/azure/ai-services/foundry/)
- [Microsoft Agent Framework GitHub](https://github.com/microsoft/agent-framework)
- [GitHub Actions Documentation](https://docs.github.com/actions)
- [Azure RBAC Documentation](https://learn.microsoft.com/azure/role-based-access-control/)

### Internal Guides

- [Custom Tagging Guide](CUSTOM_TAGGING_GUIDE.md) - Detailed tagging documentation
- [RBAC Configuration Guide](RBAC_CONFIGURATION_GUIDE.md) - Permission management
- [Workflow Parameters Reference](WORKFLOW_PARAMETERS_REFERENCE.md) - All 10 parameters explained
- [MCP Configuration Guide](MCP_CONFIGURATION.md) - MCP server setup

### Quick Reference Commands

```bash
# Check workflow status
gh run list --workflow "Deploy New Agent Project (Terraform)"

# Get deployment logs
gh run view RUN-ID --log

# List deployed resources
az resource list --resource-group "rg-PROJECT-ENV" --output table

# Check RBAC assignments
az role assignment list --all --query "[?principalId=='OBJECT-ID']" --output table

# Verify tags
az group show --name "rg-PROJECT-ENV" --query tags
```

---

**Questions or Issues?**

- 📧 Email: ai-landing-zone-support@example.com
- 💬 Teams: AI Landing Zone Support Channel
- 🐛 GitHub Issues: [Create Issue](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues/new)

---

**Document Version History:**

| Version | Date             | Changes                                                                                                                                                                                                      |
| ------- | ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1.1     | December 8, 2025 | Enhanced documentation with workflow execution diagrams, timing expectations, detailed deployment mode explanations, expanded troubleshooting (8 issues), real-world scenarios, cost estimates, and pro tips |
| 1.0     | December 2, 2025 | Initial documentation covering both workflows, custom tagging, and RBAC features                                                                                                                             |
