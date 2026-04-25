# Azure AI Foundry Developer Onboarding Starter Kit

**Version:** 2.0  
**Last Updated:** February 4, 2026  
**Estimated Setup Time:** 10-15 minutes  
**Difficulty Level:** ⭐ Beginner

---

## 📚 Table of Contents

- [What is This?](#what-is-this)
- [Glossary of Terms](#glossary-of-terms)
- [Quick Start (5 Minutes)](#quick-start-5-minutes)
- [What's Included](#whats-included)
- [Learning Paths](#learning-paths)
- [Sample Projects](#sample-projects)
- [Infrastructure Templates](#infrastructure-templates)
- [Network Architecture](#network-architecture)
- [Key Vault Integration](#key-vault-integration) ← **NEW**
- [Documentation](#documentation)
- [MCP Server Integration](#mcp-server-integration)
- [Troubleshooting](#troubleshooting)
- [Next Steps](#next-steps)
- [Resources](#resources)

---

## What is This?

The **Azure AI Foundry Developer Onboarding Starter Kit** is your comprehensive guide to building AI agents with Azure AI Foundry. Think of it as your personal AI development assistant that provides:

- 🚀 **Ready-to-run sample agents** - Copy, customize, and deploy in minutes
- 📖 **Step-by-step tutorials** - From "Hello World" to production-ready multi-agent systems
- 🏗️ **Infrastructure templates** - Automated deployment with Bicep and Terraform
- 🔧 **Development environment setup** - Local testing before cloud deployment
- 🛡️ **Best practices** - Security, cost optimization, and performance patterns

**In Simple Terms:** Whether you're brand new to AI development or an experienced developer exploring Azure AI Foundry, this starter kit gets you from zero to deployed AI agent in under 30 minutes.

---

## 📚 Glossary of Terms

| Term                             | Definition                                                                                                                     |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| **Azure AI Foundry**             | Microsoft's platform for building, deploying, and managing AI agents and applications with enterprise security and scalability |
| **Agent**                        | An AI application that can reason, make decisions, use tools/functions, and complete tasks autonomously                        |
| **Microsoft Agent Framework**    | Official Python/.NET SDK for building agents with multi-modal capabilities, tool calling, and orchestration patterns           |
| **MCP (Model Context Protocol)** | Standard protocol for connecting agents to external tools and services (databases, APIs, documentation)                        |
| **Multi-Agent Orchestration**    | Coordinating multiple specialized agents to work together on complex tasks                                                     |
| **Function Calling**             | Ability for AI models to invoke external functions/APIs based on conversation context                                          |
| **Embedding Model**              | AI model that converts text into numerical vectors for semantic search and similarity matching                                 |
| **Private Endpoint**             | Secure network connection that keeps Azure resources off the public internet                                                   |

---

## 🚀 Quick Start (5 Minutes)

Get your first AI agent running in 5 simple steps:

### Step 1: Clone the Repository

```bash
git clone https://github.com/mcaps-microsoft/ai-first-migrate-ailz.git
cd ai-first-migrate-ailz/ai-landing-zone/developer-starter-kit
```

### Step 2: Choose Your Sample Agent

```bash
cd samples/hello-world-python  # or hello-world-dotnet for .NET
```

### Step 3: Install Microsoft Agent Framework

**Python:**

```bash
pip install agent-framework-azure-ai --pre
```

**. NET:**

```bash
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease
```

### Step 4: Configure Environment Variables

```bash
cp .env.example .env
# Edit .env with your Azure AI Foundry endpoint and key
```

### Step 5: Run Your First Agent

**Python:**

```bash
python hello_world_agent.py
```

**.NET:**

```bash
dotnet run
```

✅ **Success!** You just ran your first Azure AI Foundry agent locally!

---

## 🎁 What's Included

### 1. Sample Projects

| Project              | Language | Features                                     | Difficulty  |
| -------------------- | -------- | -------------------------------------------- | ----------- |
| `hello-world-python` | Python   | Basic agent, function calling, weather tool  | ⭐ Beginner |
| `hello-world-dotnet` | .NET     | Basic agent, calculator tool, error handling | ⭐ Beginner |

### 2. Infrastructure Templates

| Template                   | IaC Tool  | Purpose                                                                      |
| -------------------------- | --------- | ---------------------------------------------------------------------------- |
| `infrastructure/bicep`     | Bicep     | Deploy Azure resources (Storage, Cosmos DB, Application Insights, AI Search) |
| `infrastructure/terraform` | Terraform | Same as Bicep with 100% feature parity                                       |

### 3. MCP Server Integrations

Pre-configured MCP servers for common scenarios:

- **Azure Pricing Calculator** - Cost estimation queries
- **GitHub** - Repository management, PR reviews, code search
- **Azure DevOps** - Work items, pipelines, boards
- **Microsoft Learn Docs** - Documentation search and retrieval

### 4. Documentation Library

| Category                      | Topics Covered                                                                                                                                                            |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Local Development**         | Environment setup, VS Code configuration, debugging, Azure CLI                                                                                                            |
| **Microsoft Agent Framework** | Installation, function calling, multi-agent orchestration, observability, evaluation, multi-modal, MCP integration, human-in-loop, workflow patterns, prompt optimization |
| **Glossary**                  | Technical terms explained in plain language                                                                                                                               |

---

## 🛤️ Learning Paths

### Path 1: Complete Beginner (1-2 hours)

1. Read [What is Azure AI Foundry?](#what-is-this)
2. Complete [Quick Start](#quick-start-5-minutes)
3. Follow [Environment Variables Guide](docs/local-development/environment-variables.md)
4. Explore [Hello World Python Sample](samples/hello-world-python/)
5. Learn [Function Calling](docs/microsoft-agent-framework/FUNCTION_CALLING.md)

### Path 2: Intermediate Developer (2-3 hours)

1. Complete Path 1
2. Set up [Local Development Environment](docs/local-development/setup-guide.md)
3. Study [Multi-Agent Orchestration](docs/microsoft-agent-framework/ORCHESTRATION.md)
4. Implement [Observability](docs/microsoft-agent-framework/OBSERVABILITY.md)
5. Deploy with [GitHub Actions Workflow](.github/workflows/deploy-new-project-bicep.yml)

### Path 3: Advanced Developer (3-5 hours)

1. Complete Path 2
2. Build [Multi-Modal Agents](docs/microsoft-agent-framework/MULTI_MODAL.md)
3. Integrate [MCP Servers](docs/microsoft-agent-framework/MCP_INTEGRATION.md)
4. Implement [Human-in-the-Loop](docs/microsoft-agent-framework/HUMAN_IN_LOOP.md)
5. Master [Agent Evaluation](docs/microsoft-agent-framework/EVALUATION.md)
6. Optimize with [Prompt Engineering](docs/microsoft-agent-framework/PROMPT_OPTIMIZATION.md)

---

## 📦 Sample Projects

### Hello World Python

A simple conversational agent demonstrating core concepts:

- ✅ Microsoft Agent Framework setup
- ✅ Function calling (weather tool example)
- ✅ Error handling and retries
- ✅ Application Insights integration
- ✅ Local development with .env configuration

**Use Case:** Learn the basics of agent development  
**Location:** `samples/hello-world-python/`  
**Estimated Time:** 15 minutes

[View Python Sample →](samples/hello-world-python/README.md)

### Hello World .NET

Same functionality as Python sample, but using .NET:

- ✅ Microsoft Agents.AI.AzureAI SDK
- ✅ Calculator tool example
- ✅ Type-safe configuration
- ✅ Dependency injection patterns
- ✅ Production-ready logging

**Use Case:** .NET developers getting started  
**Location:** `samples/hello-world-dotnet/`  
**Estimated Time:** 15 minutes

[View .NET Sample →](samples/hello-world-dotnet/README.md)

---

## 🏗️ Infrastructure Templates

Both Bicep and Terraform templates provide **100% feature parity** with automated deployment:

### Deployed Resources

- ✅ **Azure Storage Account** (ADLS Gen2 enabled)
- ✅ **Cosmos DB Container** (for agent state/memory)
- ✅ **Application Insights** (telemetry and monitoring)
- ✅ **Azure AI Search Connection** (semantic search integration)
- ✅ **Private Endpoints** (secure network connectivity)
- ✅ **Managed Identities** (RBAC authentication)
- ✅ **Azure Key Vault** (automatic MCP secret storage with RBAC) ← **NEW**
- ✅ **MCP Servers** (optional - comma-separated selection)
- ✅ **MCP Servers** (optional - comma-separated selection)

### Quick Deploy with GitHub Actions

**Bicep:**

```bash
# Configure workflow inputs via GitHub UI:
# - Project Name: my-first-agent
# - Environment: dev
# - LLM Model: gpt-4o-mini
# - MCP Servers: azure-pricing,github,microsoft-learn-docs
```

**Terraform:**

```bash
# Same inputs as Bicep workflow
```

[View Infrastructure Documentation →](infrastructure/README.md)

---

## 🔐 Network Architecture

**Automatic Private Networking (Phase 2: Active)** - Your projects are fully private with zero configuration required!

### What You Get

✅ **Always-On Private Endpoints** - Automatically deployed when AI Landing Zone VNet exists  
✅ **5 Storage Private Endpoints** - Complete Storage Account coverage (blob, dfs, table, queue, file)  
✅ **VNet-Only MCP Servers** - Internal-only ingress (no public exposure)  
✅ **Zero Public Exposure** - Storage Account AND MCP servers isolated from internet  
✅ **Shared VNet Integration** - Reuses AI Landing Zone network infrastructure  
✅ **Auto-DNS Resolution** - Private DNS zones configured automatically

### How It Works

```
AI Landing Zone VNet
  ↓
┌─────────────────────────────────────────────┐
│ Container Apps Subnet (cae-snet)            │
│   ↓                                         │
│ Container Apps Environment (VNet-Integrated)│
│   ↓                                         │
│ MCP Servers (Internal Ingress ONLY)        │
│   ├─ azure-pricing.internal.xxx.io         │
│   ├─ github.internal.xxx.io                │
│   └─ azure-devops.internal.xxx.io          │
│                                             │
│ Public Access: DISABLED ❌                  │
│ External Ingress: FALSE ❌                  │
└─────────────────────────────────────────────┘
  ↓
┌─────────────────────────────────────────────┐
│ Private Endpoint Subnet (pe-snet)           │
│   ↓                                         │
│ 5 Storage Private Endpoints                │
│   ├─ Blob: privatelink.blob.core.windows.net
│   ├─ DFS (ADLS Gen2): privatelink.dfs.core.windows.net
│   ├─ Table: privatelink.table.core.windows.net
│   ├─ Queue: privatelink.queue.core.windows.net
│   └─ File: privatelink.file.core.windows.net
│                                             │
│ Public Access: DISABLED ❌                  │
└─────────────────────────────────────────────┘
  ↓
Your Storage Account (VNet-Only Access)
```

### What This Means for You

**Before Phase 2 (Hybrid: Storage Private, MCP Public):**

- ⚠️ Storage accessible only from VNet
- ❌ MCP servers accessible from public internet
- ⚠️ Mixed security posture

**After Phase 2 (Full Private: Storage + MCP VNet-Only):**

- ✅ Storage only accessible from your VNet
- ✅ MCP servers only accessible from your VNet
- ✅ Traffic stays within Microsoft backbone
- ✅ Lower latency, enhanced security
- ✅ Zero configuration needed
- ⚠️ **Requires VPN/Bastion for local development**

### Cost Impact

| Component                    | Monthly Cost | Annual Cost |
| ---------------------------- | ------------ | ----------- |
| 5 Storage Private Endpoints  | $33.50       | $402.00     |
| 1 Key Vault Private Endpoint | $7.30        | $87.60      |
| Container Apps Env (Shared)  | $0\*         | $0\*        |
| Data Transfer (same region)  | $0           | $0          |

\*Shared across all projects - cost amortized across AI Landing Zone

**When is it deployed?**

- ✅ **Always** - Both Storage and MCP private networking enabled by default
- ⏭️ **Skipped** if VNet not found (deployment continues with public access)

### Local Development with VNet-Only Mode

**Option 1: Azure Bastion (Recommended)**

```bash
# Connect to JumpBox VM via Azure Bastion
az network bastion rdp \
  --name "bastion-ai-landing-zone" \
  --resource-group "rg-ai-landing-zone-prod" \
  --target-resource-id "/subscriptions/.../jumpbox-vm"

# From JumpBox, test MCP connectivity
curl https://mcp-github-myproject-dev.internal.xxx.io/health
```

**Option 2: VPN Gateway (Remote Teams)**

```bash
# Configure Point-to-Site VPN to AI Landing Zone VNet
# Download VPN client config from Azure Portal
# Connect to VPN, then access internal endpoints

curl https://mcp-azure-pricing-myproject-dev.internal.xxx.io/health
```

**Option 3: Local MCP Servers (Development)**

```bash
# Run MCP servers locally in Docker for development
cd mcp-servers
docker-compose up

# Configure agent to use localhost MCP endpoints
export AZURE_PRICING_MCP_URL="http://localhost:8081"
export GITHUB_MCP_URL="http://localhost:8082"
```

**Need more details?**

- 📖 [Complete Private Networking Guide](docs/networking/PRIVATE_NETWORKING.md)
- 🏗️ [VNet-Only Mode Architecture](docs/networking/PRIVATE_NETWORKING.md#mcp-server-vnet-only-mode-phase-2-active)
- 🛠️ [Troubleshooting VNet Issues](docs/networking/PRIVATE_NETWORKING.md#troubleshooting-vnet-only-mode)
- 🔄 [Migration from Phase 1 to Phase 2](docs/networking/PRIVATE_NETWORKING.md#migration-from-phase-1-public-to-phase-2-vnet-only)

---

## 🔐 Key Vault Integration

**NEW:** All MCP authentication secrets are automatically stored in Azure Key Vault with RBAC-based access control and managed identity authentication.

### What You Get

✅ **Automatic Key Vault Deployment** - Production-grade Key Vault with RBAC, private endpoints, soft delete  
✅ **Secure Secret Storage** - GitHub tokens, Azure DevOps PATs, SQL connection strings stored in Key Vault (never in code)  
✅ **Managed Identity Authentication** - Agents authenticate via DefaultAzureCredential (no passwords/connection strings)  
✅ **Audit Logging** - All secret access logged to Application Insights for compliance monitoring  
✅ **Agent SDK Integration** - Python, .NET, and Node.js scaffolds include Key Vault secret retrieval code  
✅ **Private Endpoint** - Key Vault accessible only via VNet (Phase 2 VNet-only mode)

### What This Means for You

- **No Plaintext Secrets:** All authentication secrets stored in Azure Key Vault (CIS Azure Foundations compliant)
- **Zero Configuration:** Agent scaffolds include working Key Vault SDK code out-of-the-box
- **Production Security:** RBAC permissions, soft delete, purge protection enabled by default
- **Local Development:** VPN/Bastion options for accessing VNet-only Key Vault (see Private Networking)

### How It Works

```
GitHub Actions Workflow
  ↓
1. Provide secrets via workflow inputs
   - github_token: "ghp_xxxxxxxxxxxx"
   - azure_devops_pat: "xxxxxxxxxx"
  ↓
2. store-mcp-secrets job stores in Key Vault
   - az keyvault secret set --name "GITHUB-TOKEN" --value "$github_token"
  ↓
3. Agent retrieves at runtime
   - client.get_secret("GITHUB-TOKEN").value
  ↓
4. Audit logged to Application Insights
   - SecretGet operation: SUCCESS (identity: mcp-github-myproject-dev)
```

### Example: Python Agent with Key Vault

```python
# Automatically included in scaffolded agents!
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient
import os

# Initialize Key Vault client (managed identity authentication)
credential = DefaultAzureCredential()
key_vault_uri = os.getenv("KEY_VAULT_URI")
client = SecretClient(vault_url=key_vault_uri, credential=credential)

# Retrieve GitHub token securely
github_token = client.get_secret("GITHUB-TOKEN").value

# Use token for MCP authentication (no plaintext secret in code!)
mcp_client = GitHubMCP(token=github_token)
```

### RBAC Model

| Role                      | Assigned To            | Permissions                    |
| ------------------------- | ---------------------- | ------------------------------ |
| Key Vault Secrets Officer | Security Group (Devs)  | Create, Update, Delete secrets |
| Key Vault Secrets User    | Agent Managed Identity | Get, List secrets (read-only)  |

### Supported MCP Secrets

- ✅ GitHub Personal Access Token (`GITHUB-TOKEN`)
- ✅ Azure DevOps PAT (`AZURE-DEVOPS-PAT`)
- ✅ SQL Server Connection String (`SQL-SERVER-CONNECTION-STRING`)
- ✅ Terraform Cloud Token (`TERRAFORM-CLOUD-TOKEN`)

### Cost Impact

| Component                  | Monthly Cost | Details                                    |
| -------------------------- | ------------ | ------------------------------------------ |
| Key Vault (Standard SKU)   | $0.03        | ~1,000 secret operations/month (9 secrets) |
| Key Vault Private Endpoint | $7.30        | VNet-only access                           |

**Need more details?**

- 🔐 [Complete Key Vault Integration Guide](docs/security/KEY_VAULT_INTEGRATION.md)
- 📖 [Secret Retrieval Examples (Python/.NET/Node.js)](docs/security/KEY_VAULT_INTEGRATION.md#retrieving-secrets-in-your-agent)
- 🛠️ [Troubleshooting Key Vault Access](docs/security/KEY_VAULT_INTEGRATION.md#troubleshooting)
- 🔄 [Migration from Plaintext Secrets](docs/security/KEY_VAULT_INTEGRATION.md#migration-guide)

---

## 📖 Documentation

### Local Development

- [🏠 Setup Guide](docs/local-development/setup-guide.md) - Environment configuration (VS Code, Azure CLI, Foundry Local)
- [🌍 Environment Variables](docs/local-development/environment-variables.md) - .env management and secrets
- [🐛 Debugging Guide](docs/local-development/debugging-guide.md) - VS Code debugging, breakpoints, logs
- [☁️ Azure CLI Guide](docs/local-development/azure-cli-guide.md) - Authentication, resource queries

### Microsoft Agent Framework

- [📥 Installation](docs/microsoft-agent-framework/INSTALLATION.md) - Setup for Python/.NET
- [🔧 Function Calling](docs/microsoft-agent-framework/FUNCTION_CALLING.md) - Tool integration patterns
- [🤝 Multi-Agent Orchestration](docs/microsoft-agent-framework/ORCHESTRATION.md) - Sequential, concurrent, group chat, handoff patterns
- [👁️ Observability](docs/microsoft-agent-framework/OBSERVABILITY.md) - Application Insights, OpenTelemetry
- [📊 Evaluation](docs/microsoft-agent-framework/EVALUATION.md) - Quality metrics, groundedness, relevance
- [👁️‍🗨️ Multi-Modal](docs/microsoft-agent-framework/MULTI_MODAL.md) - Text + vision agents
- [🔌 MCP Integration](docs/microsoft-agent-framework/MCP_INTEGRATION.md) - Connect to external tools
- [🤲 Human-in-the-Loop](docs/microsoft-agent-framework/HUMAN_IN_LOOP.md) - Supervision and intervention
- [⚙️ Workflow Patterns](docs/microsoft-agent-framework/WORKFLOW_PATTERNS.md) - Complex orchestration
- [✨ Prompt Optimization](docs/microsoft-agent-framework/PROMPT_OPTIMIZATION.md) - Versioning and testing

### GitHub Actions Workflows

- [🚀 Workflow Usage Guide](docs/WORKFLOW_USAGE_GUIDE.md) - Complete guide to deploying projects with GitHub Actions
- [🏷️ Custom Tagging Guide](docs/CUSTOM_TAGGING_GUIDE.md) - Organizational tagging strategies and best practices
- [🔐 RBAC Configuration Guide](docs/RBAC_CONFIGURATION_GUIDE.md) - Security group setup and permission management
- [📋 Workflow Parameters Reference](docs/WORKFLOW_PARAMETERS_REFERENCE.md) - Comprehensive reference for all 15 workflow parameters

### Security & Compliance

- [🛡️ Continuous Security Testing](docs/CONTINUOUS_SECURITY_TESTING.md) - On-demand red teaming for ongoing development
- [🔴 Red Teaming Guide](docs/SECURITY_RED_TEAMING.md) - Adversarial testing and vulnerability assessment
- [🔧 Security Remediation](docs/SECURITY_REMEDIATION_GUIDE.md) - Fixing common security vulnerabilities
- [📋 Security Baseline Assessment](samples/security-baseline-assessment/README.md) - Microsoft Defender integration

---

## 🔌 MCP Server Integration

MCP (Model Context Protocol) servers enable agents to access external tools and data:

### Available MCP Servers

**Priority Tier 1 (High Priority - Production-Ready):**

| Server                   | Purpose                                        | Status       |
| ------------------------ | ---------------------------------------------- | ------------ |
| **Azure Pricing**        | Service family listings, cost calculations     | ✅ Available |
| **GitHub**               | Repository management, PR reviews, code search | ✅ Available |
| **Azure DevOps**         | Work items, pipelines, boards integration      | ✅ Available |
| **Microsoft Learn Docs** | Documentation search and retrieval             | ✅ Available |
| **Azure**                | Azure resource management and ARM operations   | ✅ Available |

**Priority Tier 2 (Medium Priority - Advanced Capabilities):**

| Server         | Purpose                                          | Status       |
| -------------- | ------------------------------------------------ | ------------ |
| **MarkItDown** | Document conversion (PDF, DOCX, HTML → Markdown) | ✅ Available |
| **Playwright** | Web automation, testing, screenshots, scraping   | ✅ Available |
| **SQL Server** | Database queries and schema inspection           | ✅ Available |
| **Terraform**  | Infrastructure as Code operations and state      | ✅ Available |

### Quick Integration

MCP servers are automatically provisioned when you deploy via GitHub Actions:

```yaml
# Deploy all Tier 1 servers
mcp-servers: "azure-pricing,github,azure-devops,microsoft-learn-docs,azure"

# Deploy Tier 1 + selected Tier 2 servers
mcp-servers: "azure-pricing,github,markitdown,playwright,sql-server,terraform"

# Deploy only specific servers
mcp-servers: "azure-pricing,markitdown"
```

**Result:** Selected MCP servers deployed as Azure Container Apps with generated `.env.mcp` file for local development.

**Learn More:**

- [MCP Servers Reference Guide →](docs/MCP_SERVERS_REFERENCE.md) - Complete capabilities, authentication, examples
- [MCP Integration Guide →](docs/microsoft-agent-framework/MCP_INTEGRATION.md) - Code examples and implementation patterns

---

## 🛠️ Troubleshooting

### Common Issues

#### Issue: "Module 'agent-framework-azure-ai' not found"

**Solution:**

```bash
# Don't forget the --pre flag for pre-release versions
pip install agent-framework-azure-ai --pre
```

#### Issue: "Authentication failed - Azure AI Foundry endpoint"

**Solution:**

```bash
# Check .env file has correct values
AZURE_AI_FOUNDRY_ENDPOINT=https://your-foundry.openai.azure.com/
AZURE_AI_FOUNDRY_KEY=your-api-key

# Verify Azure CLI authentication
az login
az account show
```

#### Issue: "Embedding model text-embedding-3-large not available"

**Solution:**
This model is not available in all Azure regions. The workflow will automatically skip deployment if unavailable in your target region. Choose a different region (e.g., eastus, westus, northeurope) or use a different embedding model.

#### Issue: "RBAC role assignments failed during deployment"

**Solution:**
If deployment fails due to identity polling issues, disable RBAC toggle during initial deployment:

**Terraform:**

```hcl
enable_ai_foundry_rbac_assignments = false
```

**Bicep:**

```bicep
aiFoundryRbac: false
```

Then apply RBAC manually or in a subsequent deployment run.

[View Complete Troubleshooting Guide →](docs/TROUBLESHOOTING.md)

---

## ⏭️ Next Steps

### 1. Deploy Your First Project (15 minutes)

Use GitHub Actions workflows to deploy infrastructure and agent projects automatically:

**Getting Started:**

1. Read the [Workflow Usage Guide](docs/WORKFLOW_USAGE_GUIDE.md) for step-by-step deployment instructions
2. Review [Workflow Parameters Reference](docs/WORKFLOW_PARAMETERS_REFERENCE.md) to understand all 15 configuration options
3. Configure [Custom Tags](docs/CUSTOM_TAGGING_GUIDE.md) for cost tracking and governance
4. Set up [RBAC permissions](docs/RBAC_CONFIGURATION_GUIDE.md) for team access

**Quick Deploy:**

- [Deploy with Bicep Workflow](.github/workflows/deploy-new-project-bicep.yml)
- [Deploy with Terraform Workflow](.github/workflows/deploy-new-project-terraform.yml)

**Deployment Modes:**

- **Deploy Existing Project** - Deploy your working agent code
- **Scaffold Python** - Generate new Python agent with orchestration patterns
- **Scaffold .NET** - Generate new C#/.NET agent with orchestration patterns
- **Scaffold Node.js** - Generate new TypeScript agent with orchestration patterns
- **Infrastructure Only** - Deploy Azure resources without code

**Orchestration Patterns:**

- `none` - Single agent (Q&A, simple automation)
- `sequential` - Multi-step workflows (data pipelines)
- `concurrent` - Parallel execution (batch processing)
- `group-chat` - Collaborative discussion (architecture review)
- `handoff` - Task routing and escalation (customer support tiers)

See [Workflow Parameters Reference](docs/WORKFLOW_PARAMETERS_REFERENCE.md#6-orchestration_pattern) for detailed pattern specifications.

### 2. Explore Advanced Features (30 minutes)

- [Multi-Agent Orchestration](docs/microsoft-agent-framework/ORCHESTRATION.md)
- [Multi-Modal Agents (Vision)](docs/microsoft-agent-framework/MULTI_MODAL.md)
- [Agent Evaluation Patterns](docs/microsoft-agent-framework/EVALUATION.md)

### 3. Build Your Own Agent (1-2 hours)

Copy a sample project and customize for your use case:

```bash
cp -r samples/hello-world-python my-custom-agent
cd my-custom-agent
# Edit agent code and deploy via GitHub Actions
```

### 4. Join the Community

- [Azure AI Community Forums](https://learn.microsoft.com/answers/tags/133/azure-ai-foundry)
- [GitHub Discussions](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/discussions)
- [Report Issues](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues)

---

## 📚 Resources

### Official Documentation

- [Azure AI Foundry Documentation](https://learn.microsoft.com/azure/ai-foundry/)
- [Microsoft Agent Framework GitHub](https://github.com/microsoft/agent-framework)
- [Model Context Protocol (MCP)](https://modelcontextprotocol.io/)
- [Azure OpenAI Service](https://learn.microsoft.com/azure/ai-services/openai/)

### Additional Learning

- [Azure Architecture Center - AI Patterns](https://learn.microsoft.com/azure/architecture/ai-ml/)
- [Microsoft Learn - AI Fundamentals](https://learn.microsoft.com/training/paths/get-started-with-artificial-intelligence-on-azure/)
- [GitHub Copilot Best Practices](https://github.com/features/copilot)

### Infrastructure as Code

- [Azure Verified Modules (AVM)](https://aka.ms/avm)
- [Bicep Documentation](https://learn.microsoft.com/azure/azure-resource-manager/bicep/)
- [Terraform Azure Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)

---

## 🤝 Contributing

We welcome contributions! See [CONTRIBUTING.md](../../CONTRIBUTING.md) for guidelines.

---

## 📜 License

This project is licensed under the MIT License - see [LICENSE](../../LICENSE) for details.

---

**Ready to build AI agents?** Start with the [Quick Start](#quick-start-5-minutes) or explore [Sample Projects](#sample-projects)!
