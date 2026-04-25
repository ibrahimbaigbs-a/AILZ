# AI Landing Zone — Bicep Implementation

> **Version**: 1.9.4 | **Last Updated**: February 4, 2026 | **Estimated Setup Time**: 45-90 minutes | **Difficulty**: ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

| Term | Definition |
|------|------------|
| **Azure Verified Modules (AVM)** | Pre-built, tested, and Microsoft-maintained Bicep modules for common Azure resource patterns |
| **Bicep** | A domain-specific language (DSL) for deploying Azure resources declaratively |
| **Private Endpoints** | Network interfaces that connect privately and securely to Azure services |
| **AI Landing Zone** | A pre-configured infrastructure pattern for deploying secure AI workloads on Azure |
| **Deployment Toggles** | Boolean parameters that enable/disable specific Azure resources |
| **Phased Deployment** | Splitting deployment into 6 sequential phases to avoid Azure template size limits |
| **CAF Naming** | Cloud Adoption Framework naming convention for consistent Azure resource naming |
| **BYOR (Bring Your Own Resources)** | Reusing existing Azure resources instead of creating new ones |

---

## 🎯 What is the AI Landing Zone?

**In Simple Terms:** The AI Landing Zone is a ready-to-deploy infrastructure template that creates all the Azure resources you need to build and run AI applications securely. Think of it like a fully-furnished office building for your AI workloads—networking, security, monitoring, and AI services are all set up and connected.

**Technical Overview:** This Bicep implementation provisions a secure, configurable environment for **generative AI workloads** on Azure. It's built on **Azure Verified Modules (AVM)** with custom modules, following enterprise security patterns.

| Aspect | Details |
|--------|---------|
| **Deployment Modes** | Single deployment, Phased deployment (6 phases) |
| **Feature Parity** | 100% with Terraform implementation |
| **Target Audience** | Platform engineers, cloud architects, DevOps teams |
| **Primary Use Case** | Azure AI Foundry, generative AI applications, RAG patterns |

---

## 🏗️ Architecture

This architecture delivers a full **AI Landing Zone** built around **Azure AI Foundry**. The **AI Foundry Agent service**, together with **AI Search, Cosmos DB, Storage, and Key Vault**, operates securely and seamlessly. A dedicated **Azure Container Apps** environment enables custom **GenAI applications**, while an optional **Logic Apps Standard plan** provides integration workflows with managed scale.

![Architecture](./docs/architecture.png)
_AI Landing Zone Architecture_

### Why Use This Architecture?

| Without AI Landing Zone | With AI Landing Zone |
|-------------------------|----------------------|
| Manual resource creation (hours/days) | Automated deployment (45-90 minutes) |
| Security gaps and misconfigurations | Enterprise security by default |
| No network isolation | Private endpoints for all services |
| Manual RBAC configuration | Automated managed identity setup |
| No monitoring | Application Insights + Log Analytics included |

### Key Design Principles

- 🔒 **Security First**: Network isolation via Private Endpoints, managed identities, RBAC
- 📦 **Modular Design**: Deploy everything or only the components you need
- 🔄 **Flexible Integration**: Standalone mode or platform-integrated mode
- 📊 **Observability Built-in**: Monitoring, logging, and telemetry configured automatically

---

## 📖 Documentation

- [**How to deploy the Landing Zone.**](./docs/how_to_use.md)
  Step-by-step instructions on creating or reusing resources, setting up isolation, and configuring parameters. Includes a minimal example and notes on running `azd provision`.

  ![Demo](./docs/demo.gif)

- [**Parameter reference.**](./docs/parameters.md)
  A complete list of parameters and outputs, along with the related resources and modules, aligned with the strongly typed contracts defined in [`types.bicep`](./infra/common/types.bicep).

- [**Phased Deployment Guide.**](../docs/PHASED_DEPLOYMENT_USER_GUIDE.md)
  Deploy in 6 phases for large environments to avoid Azure template size limits. Phases 1-6 are fully implemented: Core Infrastructure, AI/Data Platform, Management & Bastion, Network Security, Application Gateway, and Optional Services.

- [**Power Platform Deployment.**](./power-platform-README.md)
  Separate workflow for deploying dedicated virtual networks for Copilot Studio Agents with Network Injection support.

## Deployment Automation Philosophy

The Bicep implementation follows a **simple and direct** automation approach:

### **🚀 Resource Group Handling**

- **Automatically created** if missing (no manual pre-creation required)
- Creates resource group with environment tags extracted from parameter file
- **Fully automated** deployment experience (100% parity with Terraform)

### **⚡ Pre-Deployment Strategy**

- **Relies on Azure ARM deployment idempotency** (no explicit cleanup steps)
- Azure Resource Manager handles resource conflicts and state reconciliation
- **Philosophy**: "Trust Azure ARM to manage conflicts intelligently"

### **🎯 Error Handling**

- **Fail-fast approach** for immediate error feedback
- Graceful degradation for large templates (HTTP 413 size limits)
- **Philosophy**: "Provide fast feedback for development and testing"

### **✅ Best For**

- Rapid iteration and development environments
- Scenarios where Azure ARM idempotency is sufficient
- Teams preferring simpler workflow automation

### **Comparison with Terraform**

For detailed comparison of Bicep vs Terraform automation approaches, see [Workflow Behavioral Comparison](../logs/WORKFLOW_BEHAVIORAL_COMPARISON_2025-11-28.md).

## Key Features

### Azure Bot Service Integration

The AI Landing Zone includes **Azure Bot Service** support to enable AI Foundry agents to publish to Microsoft Teams, Microsoft 365 Copilot, and other bot channels.

**Key Capabilities:**

- ✅ Automated Bot Service deployment with managed identity integration
- ✅ Pre-deployment validation (App ID existence and conflict detection)
- ✅ Application Insights telemetry integration (frontend instance)
- ✅ Support for reusing existing Bot Service resources
- ✅ Configurable messaging endpoints for custom bot implementations

**Prerequisites:**

- Microsoft Entra ID app registration (created manually before deployment)
- Application (client) ID for bot authentication
- Messaging endpoint URL (Azure Functions, App Service, or Container Apps)

**Quick Start:**

Enable Bot Service in your parameter file (`main.bicepparam`):

```bicep
param deployToggles = {
  botService: true
  // ... other toggles ...
}

param botServiceDefinition = {
  deploy: true
  msaAppId: '12345678-1234-1234-1234-123456789012' // Your Entra App ID
  endpointUrl: 'https://your-function-app.azurewebsites.net/api/messages'
}
```

**Comprehensive Guide:**

For detailed setup instructions, troubleshooting, and common scenarios, see:

- 📖 [**Bot Service User Guide**](../docs/BOT_SERVICE_USER_GUIDE.md) - Prerequisites, configuration, troubleshooting
- 🔧 [**Workflow Validation Details**](../docs/BOT_SERVICE_WORKFLOW_VALIDATION.md) - GitHub Actions validation logic

**Common Troubleshooting:**

| Issue                      | Quick Fix                                                                           |
| -------------------------- | ----------------------------------------------------------------------------------- |
| App ID doesn't exist       | Verify App ID in Microsoft Entra ID: `az ad sp list --filter "appId eq '<app-id>'"` |
| App ID already in use      | Reuse existing bot by setting `resourceIds.botServiceResourceId` parameter          |
| Endpoint validation failed | Verify endpoint returns HTTP 200: `curl -X POST <endpoint-url>`                     |

For more details, see the [Bot Service User Guide](../docs/BOT_SERVICE_USER_GUIDE.md).

---

## 🚀 Quick Start

### Prerequisites

Before deploying, ensure you have:

| Requirement | How to Verify |
|-------------|---------------|
| ✅ Azure CLI installed | `az --version` |
| ✅ Azure Developer CLI installed | `azd version` |
| ✅ Signed in to Azure | `az account show` |
| ✅ Owner or Contributor + UAA role | Check subscription access in Azure Portal |

### Deployment Options

| Option | Best For | Time | Guide |
|--------|----------|------|-------|
| 🏃 **Quick Deploy (azd)** | Development, testing | 45-60 min | [How to Use](./docs/how_to_use.md) |
| 📊 **Phased Deploy** | Production, large environments | 60-90 min | [Phased Guide](../docs/PHASED_DEPLOYMENT_USER_GUIDE.md) |
| ⚙️ **GitHub Actions** | CI/CD automation | 45-90 min | [Workflow Guide](../../.github/workflows/deploy-ailz-bicep-phased.yml) |

### 📥 Step 1: Clone and Initialize

```bash
# Clone the repository
git clone https://github.com/mcaps-microsoft/ai-first-migrate-ailz.git
cd ai-first-migrate-ailz

# Sign in to Azure
az login
azd auth login
```

### ✏️ Step 2: Configure Parameters

Edit `ai-landing-zone/bicep/infra/main.bicepparam` with your settings:

```bicep
using 'main.bicep'

param location = 'eastus2'
param baseName = 'myailz'
param deployToggles = {
  virtualNetwork: true
  keyVault: true
  storageAccount: true
  cosmosDb: true
  searchService: true
  // ... configure based on your needs
}
```

💡 **Behind the scenes:** The template uses deployment toggles to enable/disable resources, so you only pay for what you need.

### 🚀 Step 3: Deploy

```bash
# Set environment variables
export AZURE_LOCATION="eastus2"
export AZURE_RESOURCE_GROUP="rg-ailz-dev"
export AZURE_SUBSCRIPTION_ID="your-subscription-id"

# Deploy
azd provision
```

✅ **Success Check:** After deployment completes, verify resources in the Azure Portal under your resource group.

---

## 🔧 Troubleshooting

### Common Issues and Solutions

| Issue | Symptom | Solution |
|-------|---------|----------|
| **Template too large** | HTTP 413 error during deployment | Use [Phased Deployment](../docs/PHASED_DEPLOYMENT_USER_GUIDE.md) |
| **Soft-delete conflicts** | "Resource already exists in soft-deleted state" | Increment `soft_delete_suffix_version` in parameters |
| **Private DNS conflicts** | DNS zone already exists error | Set `flagPlatformLandingZone = true` to reuse existing zones |
| **RBAC propagation delay** | Role assignment not found errors | Wait 2-5 minutes and retry |
| **SKU not available** | SKU not available in region | Check [Azure region SKU availability](https://aka.ms/azurelimits) |

### 💡 Getting Help

1. **Check the logs**: Review GitHub Actions workflow logs for detailed error messages
2. **Search existing issues**: [GitHub Issues](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues)
3. **Review documentation**: [Deployment Failure Analysis](../docs/DEPLOYMENT_FAILURE_ANALYSIS.md)

---

## 📚 Next Steps

| Goal | Resource |
|------|----------|
| 🎯 Deploy your first AI project | [Developer Starter Kit](../developer-starter-kit/README.md) |
| 🔐 Configure security settings | [Security Guide](../docs/Security.md) |
| 📊 Set up monitoring | [Monitoring Guide](../docs/Monitoring.md) |
| 💰 Optimize costs | [Cost Optimization](../docs/Cost-Optimization.md) |
| 🌐 Configure networking | [Networking Guide](../docs/Networking.md) |

---

## 📎 Resources

| Resource | Description |
|----------|-------------|
| [Phased Deployment User Guide](../docs/PHASED_DEPLOYMENT_USER_GUIDE.md) | Comprehensive guide for 6-phase deployment |
| [Parameter Reference](./docs/parameters.md) | Complete list of all parameters and outputs |
| [Terraform Implementation](../terraform/README.md) | Terraform version with 100% feature parity |
| [Azure AI Foundry Documentation](https://learn.microsoft.com/azure/ai-studio/) | Official Microsoft documentation |
| [Azure Verified Modules](https://azure.github.io/Azure-Verified-Modules/) | AVM registry and documentation |
