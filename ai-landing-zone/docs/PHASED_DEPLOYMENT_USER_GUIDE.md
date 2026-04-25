# Phased Deployment User Guide

**Version**: 2.0  
**Last Updated**: February 4, 2026  
**Estimated Setup Time**: 20-45 minutes (per phase)  
**Difficulty Level**: ⭐⭐ Intermediate

---

## 📚 Table of Contents

1. [Overview](#overview)
2. [Configuration Files](#configuration-files)
3. [When to Use Phased Deployment](#when-to-use-phased-deployment)
4. [Deployment Phases](#deployment-phases)
5. [Prerequisites](#prerequisites)
6. [Step-by-Step Guide](#step-by-step-guide)
7. [Phase Execution Order](#phase-execution-order)
8. [Troubleshooting](#troubleshooting)
9. [Cost Management](#cost-management)
10. [FAQ](#faq)

---

## Overview

The **Phased Deployment Workflow** splits the AI Landing Zone deployment into **6 sequential phases** to avoid Azure template size limits. Each phase adds specific services incrementally, ensuring successful deployments without hitting the 174 MB compiled ARM JSON limit.

### What is Phased Deployment?

Instead of deploying all 20+ services at once (which creates a 174 MB template that exceeds Azure limits), you deploy services in smaller groups:

- **Phase 1**: Core infrastructure (6 services, ~20-30 MB)
- **Phase 2**: Data + Compute (10 additional services, ~30-40 MB)
- **Phase 3-6**: Additional services as needed

### Key Benefits

✅ **Avoids template size limits** - Each phase stays within Azure API limits  
✅ **Incremental deployment** - Add services gradually without breaking existing resources  
✅ **Cost control** - Deploy only what you need, when you need it  
✅ **Lower risk** - Smaller deployments are easier to troubleshoot  
✅ **Flexible** - Skip phases you don't need

---

## Configuration Files

The phased deployment uses two primary configuration files:

### Parameter File: `dev-full-phased.bicepparam`

**Location**: [`ai-landing-zone/bicep/infra/dev-full-phased.bicepparam`](../bicep/infra/dev-full-phased.bicepparam)

This centralized parameter file contains all configuration for phases 1-6:

| Section | Purpose |
|---------|----------|
| `deployToggles` | Enable/disable individual services per phase |
| `performanceConfiguration` | Storage and compute performance settings |
| `namingConfiguration` | CAF-compliant naming conventions |
| `subnetAddressPrefixes` | Network CIDR ranges for all subnets |
| `securityGroupObjectIds` | Entra ID groups for RBAC assignments |
| `appInsightsDefinitions` | Frontend and backend Application Insights config |
| `networkSecurityPerimeterConfig` | Network security perimeter settings |
| `tags` | Resource tagging strategy |

**Key Deployment Toggles**:
```bicep
param deployToggles = {
  // Phase 1: Core Infrastructure
  virtualNetwork: true
  logAnalytics: true
  keyVault: true
  storageAccount: true
  searchService: true
  appInsights: true
  
  // Phase 2: AI/Data Platform
  aiFoundry: true
  cosmosDb: true
  containerAppsEnvironment: true
  containerRegistry: true
  
  // Phase 3-6: Management, Security, Gateway, Optional
  jumpVm: true
  bastion: true
  firewall: true
  applicationGateway: false  // Enable for public-facing apps
  botService: true
  // ... more toggles
}
```

### Workflow File: `deploy-ailz-bicep-phased.yml`

**Location**: [`.github/workflows/deploy-ailz-bicep-phased.yml`](../../.github/workflows/deploy-ailz-bicep-phased.yml)

This GitHub Actions workflow orchestrates the phased deployment:

| Job | Purpose |
|-----|----------|
| `generate-resource-group-name` | Auto-generate CAF-compliant resource group names |
| `security-scanning` | Checkov IaC analysis + secret detection |
| `estimate-deployment-cost` | Pre-deployment cost estimation |
| `validate-inputs` | Validate phase selection and inputs |
| `register-resource-providers` | Ensure Azure providers are registered |
| `deploy-phase-1` through `deploy-phase-6` | Phase-specific deployment jobs |
| `deployment-summary` | Generate deployment summary report |

**Workflow Inputs**:

#### Core Configuration

| Input | Emoji | Description | Default |
|-------|-------|-------------|---------|
| `environment` | 🔑 | GitHub Environment - Holds Azure OIDC federated credentials for secure deployment | `Integration` |
| `resource-group` | 📁 | Azure Resource Group - Target resource group for all deployment phases (leave empty to auto-generate based on location) | *(auto-generated)* |
| `location` | 🌍 | Azure Region - Primary deployment region for AI Landing Zone infrastructure | `eastus2` |
| `operation` | 🚀 | Deployment Operation - Choose deployment mode: `validate` (test without changes), `deploy` (full deployment) | `deploy` |

#### Phase Selection

| Input | Emoji | Description | Default |
|-------|-------|-------------|---------|
| `deploy-phase-1` | 📦 | Phase 1: Core Infrastructure - Virtual Network, AI Search, Storage Account, Key Vault, Log Analytics Workspace, Application Insights (frontend + backend), Microsoft Defender for Cloud | `true` |
| `deploy-phase-2` | 🤖 | Phase 2: AI/Data Platform - Azure AI Foundry (gpt-4.1, text-embedding-3-large), Bing Grounding, Cosmos DB, Container Apps Environment, Container Registry, App Configuration | `false` |
| `deploy-phase-3` | 🖥️ | Phase 3: Management & Bastion - JumpBox VMSS (Windows Server/Win11, Entra ID auth), Build VM VMSS (Ubuntu 20.04/22.04, Entra ID auth), Azure Bastion (RDP/SSH access), Azure Update Manager | `false` |
| `deploy-phase-4` | 🔒 | Phase 4: Network Security - Azure Firewall (Premium tier), Firewall Policy (IDPS, TLS inspection), Network Rules (Windows 365, Fabric, DNS), Route Tables | `false` |
| `deploy-phase-5` | 🌐 | Phase 5: Application Gateway - Application Gateway v2 (WAF_v2 SKU), Web Application Firewall Policy (OWASP 3.2), NSG with required rules, Public IP (Standard SKU) | `false` |
| `deploy-phase-6` | 🔌 | Phase 6: Optional Services - API Management (Developer/Premium tier), Azure Bot Service (Entra ID auth, Teams/M365 channels), Logic Apps Workflow Standard. Note: Power Platform requires separate workflow | `false` |

#### AI Foundry Configuration (Phase 2)

| Input | Emoji | Description | Default |
|-------|-------|-------------|---------|
| `ai-foundry-agent-service` | 🧩 | AI Foundry Agent Service - Enable capability hosts so Foundry Agent Service can use BYO Search/Storage/Cosmos ("standard agent setup"). Requires a Cosmos DB connection | `false` |
| `ai-foundry-rbac` | 🔐 | AI Foundry RBAC - Override RBAC assignments for AI Foundry project connections. Use `use-config` to honor bicepparam, or set `true`/`false` to force. Helpful for reruns when role assignments already exist | `use-config` |

#### Bot Service Configuration (Phase 6)

| Input | Emoji | Description | Default |
|-------|-------|-------------|---------|
| `bot-service-endpoint` | 🤖 | Bot Service Messaging Endpoint - HTTPS URL where Azure sends user messages to your bot. Leave empty to auto-generate placeholder. Update after deploying your bot application | `https://placeholder.azurewebsites.net/api/messages` |
| `bot-service-app-id` | 🔑 | Bot Service Microsoft Entra App ID - Application (client) ID from Azure AD App Registration. Required if Phase 6 enables Bot Service | *(empty)* |
| `bot-service-display-name` | 📛 | Bot Service Display Name - Human-readable name for your bot (e.g., "AI Landing Zone Bot"). Leave empty to auto-generate from resource group | *(auto-generated)* |
| `bot-service-sku` | 💰 | Bot Service SKU - Pricing tier for Bot Service (F0=Free, S1=Standard with SLA) | `F0` |

#### JumpBox VMSS Configuration (Phase 3)

| Input | Emoji | Description | Default |
|-------|-------|-------------|---------|
| `jumpbox-os-version` | 💻 | JumpBox Operating System - Windows version for JumpBox Virtual Machine Scale Set. Options: `WindowsServer2022`, `WindowsServer2025`, `Windows11` | `WindowsServer2022` |
| `jumpbox-sku` | ⚡ | JumpBox VM Size (SKU) - Virtual machine size for JumpBox instances (affects performance and cost). Options: `Standard_B2s` to `Standard_E8s_v3` | `Standard_D4s_v3` |
| `jumpbox-instance-count` | 🔢 | JumpBox Instance Count - Number of VM instances in scale set (minimum 2 for high availability) | `2` |

#### Build VM VMSS Configuration (Phase 3)

| Input | Emoji | Description | Default |
|-------|-------|-------------|---------|
| `buildvm-os-version` | 🐧 | Build VM Operating System - Linux distribution version for Build VM Virtual Machine Scale Set. Options: `Ubuntu2004LTS`, `Ubuntu2204LTS` | `Ubuntu2204LTS` |
| `buildvm-sku` | ⚡ | Build VM Size (SKU) - Virtual machine size for Build VM instances (affects performance and cost). Options: `Standard_B2s` to `Standard_E8s_v3` | `Standard_D4s_v3` |
| `buildvm-instance-count` | 🔢 | Build VM Instance Count - Number of VM instances in scale set (minimum 2 for high availability) | `2` |
| `buildvm-github-runner` | 🏃 | VMSS Runner - Format: `owner/repo` for VMSS-based runner. Uses VM quota. Leave empty to disable | *(empty)* |

#### Advanced Configuration

| Input | Emoji | Description | Default |
|-------|-------|-------------|---------|
| `enable-pe-subnet-migration` | 🔄 | PE Subnet Migration - Auto-migrate private endpoints when expanding PE subnet CIDR. Deletes and recreates PEs in new expanded subnet. Brief connectivity disruption expected | `false` |
| `vmss-hostname-version` | 🔄 | VMSS Hostname Version - Controls computerNamePrefix uniqueness for Azure AD device registration (bump to v2, v3, etc. to resolve device join conflicts after VMSS deletion/recreation) | `v2` |

---

## When to Use Phased Deployment

### ✅ Use Phased Deployment When:

- Deploying the AI Landing Zone for the first time
- Template size errors occur with monolithic deployment
- You want to minimize initial costs (deploy core first, add services later)
- Testing deployment in non-production environments
- Gradually scaling infrastructure

### ❌ Use Single Deployment When:

- Deploying fewer than 10 services total
- Template size is confirmed to be under 30 MB
- All services are absolutely required immediately
- Re-deploying to update existing resources (not adding new ones)

---

## Deployment Phases

### Phase 1: Core Infrastructure (REQUIRED)

**Services**: 8 essential services  
**Estimated Time**: 25-35 minutes  
**Estimated Cost**: ~$75-150/month

| Service                    | Purpose                                                |
| -------------------------- | ------------------------------------------------------ |
| Virtual Network            | Core networking with hub-spoke topology                |
| AI Search                  | Azure AI Search (semantic + vector search)             |
| Storage Account            | Storage for AI models and data (Data Lake Gen2)        |
| Key Vault                  | Secrets management (RBAC-enabled)                      |
| Log Analytics Workspace    | Centralized logging and monitoring                     |
| Application Insights       | Dual instances (frontend + backend telemetry)          |
| Microsoft Defender for Cloud | Subscription-level security monitoring               |
| Network Security Groups    | Private endpoint, agent, and Container Apps NSGs       |

**What You Get**: Complete networking + security baseline + monitoring foundation

---

### Phase 2: AI/Data Platform (RECOMMENDED)

**Services**: 8 additional services  
**Estimated Time**: 35-45 minutes  
**Estimated Cost**: +$150-300/month

| Service                    | Purpose                                                |
| -------------------------- | ------------------------------------------------------ |
| Azure AI Foundry Hub       | Central AI platform with model deployments             |
| Azure AI Foundry Project   | Default project with gpt-4.1 + text-embedding-3-large  |
| Bing Grounding             | AI grounding capability for enhanced responses         |
| Cosmos DB                  | State management and agent data persistence            |
| Container Apps Environment | Serverless container hosting for AI agents             |
| Container Registry         | Container image storage (Premium SKU for private endpoints) |
| App Configuration          | Centralized configuration management                   |
| AI Foundry RBAC            | Automatic role assignments for Search/Storage/Cosmos   |

**What You Get**: Complete AI platform + data layer + compute environment

---

### Phase 3: Management & Bastion (IMPLEMENTED ✅)

**Services**: 5 services  
**Estimated Time**: 25-35 minutes  
**Estimated Cost**: +$200-400/month

| Service                    | Purpose                                                |
| -------------------------- | ------------------------------------------------------ |
| JumpBox VMSS               | Windows Server/Win11 VMs with Entra ID authentication  |
| Build VM VMSS              | Ubuntu 20.04/22.04 for CI/CD with Entra ID auth        |
| Azure Bastion              | Secure RDP/SSH access without public IPs               |
| Azure Update Manager       | Automated OS patching and update schedules             |
| Bastion NSG                | Network security for Bastion subnet                    |

**Configurable Options**:
- JumpBox OS: Windows Server 2022, Windows Server 2025, Windows 11
- Build VM OS: Ubuntu 20.04 LTS, Ubuntu 22.04 LTS
- VM SKUs: Standard_B2s to Standard_E8s_v3
- Instance counts: Configurable per scale set

**What You Get**: Secure management access + build infrastructure + automated patching

---

### Phase 4: Network Security (IMPLEMENTED ✅)

**Services**: 4 services  
**Estimated Time**: 20-30 minutes  
**Estimated Cost**: +$300-500/month

| Service                    | Purpose                                                |
| -------------------------- | ------------------------------------------------------ |
| Azure Firewall             | Premium tier with IDPS and threat intelligence         |
| Firewall Policy            | TLS inspection, application rules, network rules       |
| Network Rules              | Windows 365, Fabric, DNS resolution rules              |
| Route Tables               | User-defined routes for traffic inspection             |

**Security Features**:
- IDPS (Intrusion Detection and Prevention)
- TLS inspection for encrypted traffic
- Threat intelligence-based filtering
- DNS proxy for secure name resolution

**What You Get**: Enterprise-grade network security with deep packet inspection

---

### Phase 5: Application Gateway (IMPLEMENTED ✅)

**Services**: 4 services  
**Estimated Time**: 25-35 minutes  
**Estimated Cost**: +$150-300/month

| Service                    | Purpose                                                |
| -------------------------- | ------------------------------------------------------ |
| Application Gateway v2     | WAF_v2 SKU with autoscaling                            |
| WAF Policy                 | OWASP 3.2 rule set with custom rules                   |
| Application Gateway NSG    | GatewayManager ports (65200-65535) required rules      |
| Public IP                  | Standard SKU public IP for ingress                     |

**WAF Features**:
- OWASP 3.2 Core Rule Set
- Bot protection
- Rate limiting
- Custom rules for application-specific security

**What You Get**: Layer 7 load balancing + web application firewall protection

---

### Phase 6: Optional Services (IMPLEMENTED ✅)

**Services**: 4 optional services  
**Estimated Time**: 15-25 minutes  
**Estimated Cost**: Varies by service selection

| Service                    | Purpose                                                | Cost Estimate    |
| -------------------------- | ------------------------------------------------------ | ---------------- |
| API Management             | Developer/Premium tier API gateway                     | $50-400/month    |
| Azure Bot Service          | Entra ID auth, Teams/M365 Copilot channels             | $0-50/month (F0/S1) |
| Logic Apps Workflow        | Standard plan for integration workflows                | $50-150/month    |
| Microsoft Fabric Capacity  | Data ingestion and processing (separate workflow)      | $300+/month      |

**Bot Service Configuration**:
- Microsoft Entra App ID (required)
- Messaging endpoint URL
- Display name (auto-generated if empty)
- SKU selection (F0 Free, S1 Standard)

**Note**: Power Platform requires a separate deployment workflow.

**What You Get**: Integration services for Teams bots, APIs, and workflow automation

---

## Prerequisites

### Required

- ✅ Azure Subscription with appropriate permissions
- ✅ GitHub repository with the AI Landing Zone code
- ✅ Azure federated credentials configured in GitHub environment
- ✅ Resource group created in Azure
- ✅ GitHub Actions enabled in repository

### Recommended

- 📖 Familiarity with Azure Resource Manager deployments
- 📖 Understanding of GitHub Actions workflows
- 📖 Access to Azure Portal for verification

---

## Step-by-Step Guide

### Step 1: Clone the Repository

First, clone the AI Landing Zone repository to your local machine or fork it to your GitHub organization.

**Option A: Clone directly (read-only)**
```bash
git clone https://github.com/mcaps-microsoft/ai-first-migrate-ailz.git
cd ai-first-migrate-ailz
```

**Option B: Fork and clone (recommended for customization)**
1. Navigate to [github.com/mcaps-microsoft/ai-first-migrate-ailz](https://github.com/mcaps-microsoft/ai-first-migrate-ailz)
2. Click **Fork** in the top-right corner
3. Clone your forked repository:
   ```bash
   git clone https://github.com/<your-org>/ai-first-migrate-ailz.git
   cd ai-first-migrate-ailz
   ```

✅ **Success Check**: You should see the `ai-landing-zone/` directory with `bicep/` and `terraform/` subdirectories.

---

### Step 2: Configure Azure Authentication

The phased deployment workflow uses **OIDC (OpenID Connect)** for secure, secretless authentication to Azure. You have two options:

#### Option A: User-Assigned Managed Identity (Recommended) 🌟

User-Assigned Managed Identities are the **preferred approach** for GitHub Actions deployments because they:
- ✅ Are fully managed by Azure (no credential rotation needed)
- ✅ Follow Azure security best practices
- ✅ Simplify identity lifecycle management
- ✅ Support federated credentials for GitHub Actions

**Step 1: Create a User-Assigned Managed Identity**

```bash
# Set variables
RESOURCE_GROUP="rg-github-identities"
LOCATION="eastus2"
IDENTITY_NAME="id-github-ailz-deployer"

# Create resource group for identities (if not exists)
az group create --name $RESOURCE_GROUP --location $LOCATION

# Create the user-assigned managed identity
az identity create \
  --name $IDENTITY_NAME \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION

# Get the identity's principal ID and client ID
PRINCIPAL_ID=$(az identity show --name $IDENTITY_NAME --resource-group $RESOURCE_GROUP --query principalId -o tsv)
CLIENT_ID=$(az identity show --name $IDENTITY_NAME --resource-group $RESOURCE_GROUP --query clientId -o tsv)
IDENTITY_ID=$(az identity show --name $IDENTITY_NAME --resource-group $RESOURCE_GROUP --query id -o tsv)

echo "Principal ID: $PRINCIPAL_ID"
echo "Client ID: $CLIENT_ID"
```

**Step 2: Configure Federated Credentials for GitHub Actions**

You have two options for configuring the federated credential subject:

**Option 2a: Using Repository Name (Simple)**

```bash
# Create federated credential for GitHub Actions environment
az identity federated-credential create \
  --name "github-actions-integration" \
  --identity-name $IDENTITY_NAME \
  --resource-group $RESOURCE_GROUP \
  --issuer "https://token.actions.githubusercontent.com" \
  --subject "repo:mcaps-microsoft/ai-first-migrate-ailz:environment:Integration" \
  --audiences "api://AzureADTokenExchange"
```

> 💡 **Tip**: Replace `mcaps-microsoft/ai-first-migrate-ailz` with your org/repo and `Integration` with your environment name.

**Option 2b: Using Repository and Owner IDs (Recommended for Enterprise)** 🌟

Using IDs instead of names is more secure and resilient to repository renames:

```bash
# First, get your repository and owner IDs using GitHub CLI
gh api repos/<your-org>/<your-repo> --jq '{repo_id: .id, owner_id: .owner.id, owner_login: .owner.login, owner_type: .owner.type}'

# Example output:
# {
#   "repo_id": 1131193969,
#   "owner_id": 119689310,
#   "owner_login": "mcaps-microsoft",
#   "owner_type": "Organization"
# }
```

Then create the federated credential using the IDs:

```bash
# Replace with your actual IDs from the gh api output
OWNER_ID="119689310"
REPO_ID="1131193969"
ENVIRONMENT="Integration"

# Create federated credential using IDs (more resilient to repo renames)
az identity federated-credential create \
  --name "github-actions-integration" \
  --identity-name $IDENTITY_NAME \
  --resource-group $RESOURCE_GROUP \
  --issuer "https://token.actions.githubusercontent.com" \
  --subject "repository_owner_id:${OWNER_ID}:repository_id:${REPO_ID}:environment:${ENVIRONMENT}" \
  --audiences "api://AzureADTokenExchange"
```

> 📝 **Why use IDs?** 
> - ✅ **Resilient to renames**: If your repository or organization is renamed, the federated credential continues to work
> - ✅ **More secure**: IDs are immutable and cannot be spoofed by creating a new repo with the same name
> - ✅ **Enterprise best practice**: Recommended for production deployments

**Step 3: Grant Azure Permissions**

```bash
# Get subscription ID
SUBSCRIPTION_ID=$(az account show --query id -o tsv)

# Assign Contributor role at subscription level
az role assignment create \
  --assignee-object-id $PRINCIPAL_ID \
  --assignee-principal-type ServicePrincipal \
  --role "Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"

# Assign User Access Administrator for RBAC assignments
az role assignment create \
  --assignee-object-id $PRINCIPAL_ID \
  --assignee-principal-type ServicePrincipal \
  --role "User Access Administrator" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"
```

**Step 4: Configure GitHub Environment Secrets**

- Go to your repository → **Settings** → **Environments**
- Create environment: `Integration`
- Add these secrets:

| Secret Name | Value | How to Get |
|-------------|-------|------------|
| `AZURE_CLIENT_ID` | Managed Identity Client ID | `az identity show --name $IDENTITY_NAME --resource-group $RESOURCE_GROUP --query clientId -o tsv` |
| `AZURE_TENANT_ID` | Your Azure AD Tenant ID | `az account show --query tenantId -o tsv` |
| `AZURE_SUBSCRIPTION_ID` | Your Azure Subscription ID | `az account show --query id -o tsv` |

✅ **Success Check**: Navigate to **Actions** → any workflow → **Run workflow** dropdown should show your environment.

---

#### Option B: Azure AD App Registration (Alternative)

If your organization requires App Registrations instead of Managed Identities, use this approach:

<details>
<summary>📋 Click to expand App Registration instructions</summary>

**Step 1: Create an Azure AD App Registration**

```bash
# Create the app registration
az ad app create --display-name "GitHub-AILZ-Deployer"

# Note the appId from the output
APP_ID=$(az ad app list --display-name "GitHub-AILZ-Deployer" --query "[0].appId" -o tsv)

# Create a service principal
az ad sp create --id $APP_ID
```

**Step 2: Configure Federated Credentials**

- Navigate to **Azure Portal** → **Microsoft Entra ID** → **App registrations**
- Select your app → **Certificates & secrets** → **Federated credentials**
- Click **Add credential** and configure:
  - **Scenario**: GitHub Actions deploying Azure resources
  - **Organization**: Your GitHub org (e.g., `mcaps-microsoft`)
  - **Repository**: `ai-first-migrate-ailz`
  - **Entity type**: Environment
  - **Environment name**: `Integration` (or your environment name)

**Step 3: Grant Azure Permissions**

```bash
# Get subscription ID
SUBSCRIPTION_ID=$(az account show --query id -o tsv)

# Assign Contributor role at subscription level
az role assignment create \
  --assignee $APP_ID \
  --role "Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"

# Assign User Access Administrator for RBAC assignments
az role assignment create \
  --assignee $APP_ID \
  --role "User Access Administrator" \
  --scope "/subscriptions/$SUBSCRIPTION_ID"
```

**Step 4: Configure GitHub Environment Secrets**

- Go to your repository → **Settings** → **Environments**
- Create environment: `Integration`
- Add these secrets:

| Secret Name | Value |
|-------------|-------|
| `AZURE_CLIENT_ID` | Your App Registration Application (client) ID |
| `AZURE_TENANT_ID` | Your Azure AD Tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Your Azure Subscription ID |

</details>

---

### Step 3: Resource Group Configuration

You have **two options** for resource group management:

#### Option A: Auto-Generate Resource Group (Recommended) 🌟

Leave the **📁 Resource Group** input **empty** and the workflow will automatically:
- Generate a CAF-compliant name based on location and version
- Create the resource group if it doesn't exist
- Use naming pattern: `rg-ailz-<env>-<location>-<version>`

**Example auto-generated names**:
- `rg-ailz-int-eastus2-v1_9_7` (Integration, East US 2)
- `rg-ailz-prod-westus2-v1_9_7` (Production, West US 2)

**When to use**: First-time deployments, testing, following CAF naming standards.

#### Option B: Use Existing Resource Group

Specify your resource group name in the **📁 Resource Group** input field.

```bash
# Pre-create resource group (optional)
az group create \
  --name "rg-my-custom-ailz" \
  --location "eastus2" \
  --tags Environment=Integration Project=AILandingZone
```

**When to use**: Existing infrastructure, custom naming requirements, organizational policies.

> ⚠️ **Important**: When using an existing resource group, ensure it's in the same region you select in the workflow.

---

### Step 4: Run Phase 1 Deployment (Core Infrastructure)

1. **Navigate to GitHub Actions**:
   - Go to your repository on GitHub
   - Click the **Actions** tab

2. **Select the Phased Deployment Workflow**:
   - In the left sidebar, click **▶️ Deploy AI Landing Zone Bicep (Phased)**

3. **Click "Run workflow"**:
   - A dropdown panel appears with all configuration options

4. **Configure Phase 1 Inputs**:

   | Input | Recommended Value | Notes |
   |-------|-------------------|-------|
   | 🔑 Environment | `Integration` | Your GitHub environment with Azure credentials |
   | 📁 Resource Group | *(leave empty)* | Auto-generates CAF-compliant name |
   | 🌍 Location | `eastus2` | Supports all required services |
   | 📦 Phase 1 | ✅ Checked | Core infrastructure |
   | 🤖 Phase 2-6 | ❌ Unchecked | Deploy later |
   | 🚀 Operation | `deploy` | Full deployment |

   ![Phase 1 Configuration](../media/phase-1-config.png)

5. **Click "Run workflow"** button (green):
   - The workflow starts executing immediately

6. **Monitor Progress**:
   - Click on the running workflow to see detailed logs
   - Expand each job to see step-by-step progress
   - **Expected duration**: 25-35 minutes

   | Job | Duration | Status |
   |-----|----------|--------|
   | Generate Resource Group Name | ~10 seconds | ✅ |
   | Security Scanning | ~2 minutes | ✅ |
   | Estimate Deployment Cost | ~1 minute | ✅ |
   | Validate Inputs | ~30 seconds | ✅ |
   | Register Resource Providers | ~2 minutes | ✅ |
   | **Phase 1: Core Infrastructure** | **20-30 minutes** | ⏳ |
   | Deployment Summary | ~30 seconds | ✅ |

7. **Verify Phase 1 Resources**:

   **In Workflow Logs** (recommended):
   - Scroll to "Phase 1: Core Infrastructure" job
   - Expand "Verify Phase 1 Resources" step
   - Look for green checkmarks (✅) for each resource

   **In Azure Portal**:
   - Navigate to your resource group
   - Verify these resources exist:

   | Resource | Type | Count |
   |----------|------|-------|
   | Virtual Network | `Microsoft.Network/virtualNetworks` | 1 |
   | AI Search | `Microsoft.Search/searchServices` | 1 |
   | Storage Account | `Microsoft.Storage/storageAccounts` | 1 |
   | Key Vault | `Microsoft.KeyVault/vaults` | 1 |
   | Log Analytics | `Microsoft.OperationalInsights/workspaces` | 1 |
   | Application Insights | `Microsoft.Insights/components` | 2 |
   | Network Security Groups | `Microsoft.Network/networkSecurityGroups` | 3+ |

✅ **Success Check**: All resources show "Succeeded" provisioning state in Azure Portal.

---

### Step 5: Run Phase 2 Deployment (AI/Data Platform)

> ⚠️ **Prerequisite**: Phase 1 must complete successfully before starting Phase 2.

1. **Return to GitHub Actions**:
   - Navigate to **Actions** → **▶️ Deploy AI Landing Zone Bicep (Phased)**

2. **Click "Run workflow"**

3. **Configure Phase 2 Inputs**:

   | Input | Value | Notes |
   |-------|-------|-------|
   | 🔑 Environment | `Integration` | Same as Phase 1 |
   | 📁 Resource Group | *(same as Phase 1)* | **CRITICAL**: Must match Phase 1 |
   | 🌍 Location | `eastus2` | **CRITICAL**: Must match Phase 1 |
   | 📦 Phase 1 | ❌ Unchecked | Already deployed |
   | 🤖 Phase 2 | ✅ Checked | AI/Data platform |
   | 🧩 AI Foundry Agent Service | ✅ Checked | Enable for agent development |
   | 🔐 AI Foundry RBAC | `use-config` | Honor bicepparam settings |
   | 🚀 Operation | `deploy` | Full deployment |

   > 💡 **Tip**: If you left Resource Group empty in Phase 1, leave it empty again - the workflow remembers the auto-generated name.

4. **Click "Run workflow"** button

5. **Monitor Progress**:
   - **Expected duration**: 35-45 minutes
   - Phase 2 deploys AI Foundry, Cosmos DB, Container Apps, and more

6. **Verify Phase 2 Resources**:

   | Resource | Type | Notes |
   |----------|------|-------|
   | AI Foundry Hub | `Microsoft.CognitiveServices/accounts` | Kind: AIHub |
   | AI Foundry Project | `Microsoft.MachineLearningServices/workspaces` | Default project |
   | Cosmos DB | `Microsoft.DocumentDB/databaseAccounts` | Serverless tier |
   | Container Apps Environment | `Microsoft.App/managedEnvironments` | Serverless compute |
   | Container Registry | `Microsoft.ContainerRegistry/registries` | Premium SKU |
   | App Configuration | `Microsoft.AppConfiguration/configurationStores` | Centralized config |

✅ **Success Check**: AI Foundry Hub shows in Azure Portal with "gpt-4.1" and "text-embedding-3-large" model deployments.

---

### Step 6: Deploy Phases 3-6 (As Needed)

All phases are now fully implemented and available. Deploy them individually or together based on your requirements:

#### Phase 3: Management & Bastion

**When to deploy**: You need secure VM access for development, testing, or administration.

```yaml
# Workflow Inputs
Deploy Phase 3: ✅ (checked)

# 💻 JumpBox Configuration
JumpBox Operating System: WindowsServer2022  # or WindowsServer2025, Windows11
JumpBox VM Size: Standard_D4s_v3            # Adjust based on workload
JumpBox Instance Count: 2                    # Minimum for HA

# 🐧 Build VM Configuration  
Build VM Operating System: Ubuntu2204LTS
Build VM Size: Standard_D4s_v3
Build VM Instance Count: 2

# 🏃 Optional: GitHub Runner
VMSS Runner: owner/repo  # Format: "mcaps-microsoft/my-agent-repo" or leave empty
```

**Deployed Resources**: JumpBox VMSS, Build VM VMSS, Azure Bastion, Update Manager, Bastion NSG

---

#### Phase 4: Network Security (Firewall)

**When to deploy**: Production environments requiring enterprise-grade network security.

```yaml
Deploy Phase 4: ✅ (checked)
# No additional configuration required
```

**Deployed Resources**: Azure Firewall (Premium), Firewall Policy with IDPS, Route Tables

> ⚠️ **Cost Note**: Azure Firewall Premium costs ~$300-500/month. Consider skipping for dev/test environments.

---

#### Phase 5: Application Gateway

**When to deploy**: You need public-facing web applications with WAF protection.

```yaml
Deploy Phase 5: ✅ (checked)
# No additional configuration required
```

**Deployed Resources**: Application Gateway v2 (WAF_v2), WAF Policy (OWASP 3.2), Public IP, App Gateway NSG

---

#### Phase 6: Optional Services

**When to deploy**: You need Bot Service, API Management, or Logic Apps integration.

```yaml
Deploy Phase 6: ✅ (checked)

# 🤖 Bot Service Configuration (required if botService toggle is true)
Bot Service Endpoint: https://your-bot.azurewebsites.net/api/messages
Bot Service App ID: 12345678-1234-1234-1234-123456789012  # From Azure AD App Registration
Bot Service Display Name: AI Landing Zone Bot              # Or leave empty for auto-generation
Bot Service SKU: F0                                        # F0 (Free) or S1 (Standard)
```

**Deployed Resources**: Bot Service, API Management (if enabled), Logic Apps (if enabled)

> 📝 **Note**: Power Platform requires a separate workflow (`deploy-power-platform-bicep.yml`).

---

### Deploying Multiple Phases Together

You can deploy multiple phases in a single workflow run:

```yaml
# Example: Deploy Phases 1-3 together (first-time full setup)
Deploy Phase 1: ✅ (checked)
Deploy Phase 2: ✅ (checked)
Deploy Phase 3: ✅ (checked)
Deploy Phase 4: ❌ (unchecked)
Deploy Phase 5: ❌ (unchecked)
Deploy Phase 6: ❌ (unchecked)
```

The workflow automatically:
1. Deploys phases in sequential order (1 → 2 → 3)
2. Waits for each phase to complete before starting the next
3. Passes outputs between phases (VNet ID, DNS Zone IDs, etc.)

**Total time for Phases 1-3**: ~90-120 minutes

---

## Phase Execution Order

### ⚠️ CRITICAL: Always Deploy in Sequential Order

**Correct Order**:

```
Phase 1 → Phase 2 → Phase 3 → Phase 4 → Phase 5 → Phase 6
```

**Why Sequential?**:

- **Dependencies**: Later phases depend on resources from earlier phases
  - Phase 2 NSGs depend on Phase 1 VNet
  - Phase 3 JumpVM depends on Phase 1 Key Vault
  - Phase 3 Bastion depends on Phase 1 VNet

**What Happens if You Skip Phases?**:

- ❌ Phase 2 without Phase 1: **FAILS** (no VNet for NSGs)
- ❌ Phase 3 without Phase 1: **FAILS** (no Key Vault for JumpVM password)
- ❌ Phase 4 without Phase 1: **FAILS** (no VNet for Firewall)

### Can I Re-run the Same Phase?

✅ **YES** - Azure uses incremental deployment mode:

- Re-running Phase 1: Updates existing Phase 1 resources if parameters changed
- Safe to re-run for troubleshooting or parameter updates

### Can I Deploy Multiple Phases at Once?

✅ **YES** - Select multiple phases in workflow inputs:

```yaml
Deploy Phase 1: ✅ (checked)
Deploy Phase 2: ✅ (checked)
```

This will deploy Phase 1 first, then Phase 2 automatically.

---

## Troubleshooting

### Issue: "Template Spec creation failed - Request Entity Too Large"

**Cause**: Even Phase 1 template exceeds size limits (rare but possible)

**Solutions**:

1. Verify you're only deploying Phase 1 (not multiple phases)
2. Check if any additional services were accidentally enabled
3. Try removing optional features temporarily:
   - Disable `groundingWithBingSearch` if in Phase 2
   - Deploy minimal services first

---

### Issue: "Deployment failed - Resource not found"

**Cause**: Deployed phases out of order (e.g., Phase 2 before Phase 1)

**Solution**:

1. Deploy Phase 1 first
2. Then deploy Phase 2
3. Follow sequential order

---

### Issue: "Resource name conflict"

**Cause**: Manual changes made to resource names between phases

**Solution**:

1. Use consistent naming conventions
2. Don't manually rename resources in Azure Portal
3. Let the workflow manage resource naming

---

### Issue: "Phase 1 succeeded but resources not visible"

**Cause**: Wrong resource group or location

**Solution**:

1. Verify resource group name in workflow inputs
2. Check Azure Portal in correct region
3. Review workflow logs for actual deployment location

---

### Issue: "Permission denied during deployment"

**Cause**: Insufficient Azure permissions

**Solution**:

1. Verify Azure federated credentials are correct
2. Ensure service principal has Contributor role on resource group
3. Check GitHub environment secrets are properly configured

---

## Cost Management

### Phase 1 Costs (~$75-150/month)

| Service                       | Estimated Cost     |
| ----------------------------- | ------------------ |
| Virtual Network               | $0 (free tier)     |
| AI Search (Basic)             | ~$75/month         |
| Storage Account (Standard)    | ~$10-20/month      |
| Key Vault (Standard)          | ~$1/month          |
| Log Analytics                 | ~$2.30/GB ingested |
| Application Insights (x2)     | ~$2.30/GB ingested |
| Microsoft Defender for Cloud  | Free tier (basic)  |
| Network Security Groups       | $0 (free)          |

**Total Phase 1**: ~$75-150/month

---

### Phase 2 Additional Costs (+$150-300/month)

| Service                       | Estimated Cost                      |
| ----------------------------- | ----------------------------------- |
| Azure AI Foundry Hub          | ~$0 (usage-based)                   |
| AI Model Deployments          | Pay per 1K tokens (~$0.01-0.06)     |
| Cosmos DB (Serverless)        | Pay per request (~$50-100/month)    |
| Container Apps                | Pay per vCPU-second (~$30-50/month) |
| Container Registry (Premium)  | ~$50/month                          |
| App Configuration             | ~$1/month                           |
| Bing Grounding                | Pay per request                     |

**Total Phase 2 Additional**: ~$150-300/month

---

### Cost Optimization Tips

1. **Deploy Only What You Need**:

   - Start with Phase 1 + Phase 2 for AI development
   - Add Phase 3 only when you need secure management access
   - Phase 4 (Firewall) is expensive - deploy only for production

2. **Use Serverless Tiers**:

   - Cosmos DB: Use serverless mode for variable workloads
   - Container Apps: Auto-scales to zero when idle
   - AI Foundry: Pay only for tokens consumed

3. **Monitor Usage**:

   - Use Azure Cost Management
   - Set up budget alerts
   - Review Log Analytics ingestion rates

4. **Phase-Specific Cost Considerations**:

   - Phase 3 (VMs): ~$200-400/month - use smaller SKUs for dev
   - Phase 4 (Firewall): ~$300-500/month - defer until production
   - Phase 5 (App Gateway): ~$150-300/month - only if external access needed
   - Phase 6: Varies - Bot Service F0 is free

---

## FAQ

### Q: What happens to Phase 1 resources when I deploy Phase 2?

**A**: Phase 1 resources are **kept unchanged**. Azure uses **incremental deployment mode** by default, which:

- ✅ Keeps existing resources
- ✅ Adds new resources from Phase 2
- ✅ Updates existing resources only if parameters changed

---

### Q: Can I skip Phase 1 and deploy only Phase 2?

**A**: ❌ **NO** - Phase 2 depends on Phase 1 resources:

- Phase 2 NSGs require Phase 1 VNet
- Phase 2 App Insights requires Phase 1 Log Analytics
- Always deploy Phase 1 first

---

### Q: How long does each phase take to deploy?

**A**: Typical deployment times:

- **Phase 1**: 25-35 minutes
- **Phase 2**: 35-45 minutes
- **Phase 3**: 25-35 minutes
- **Phase 4**: 20-30 minutes
- **Phase 5**: 25-35 minutes
- **Phase 6**: 15-25 minutes

---

### Q: What if I need to remove a service from a phase?

**A**: Two options:

1. **Delete manually in Azure Portal** (service-specific deletion)
2. **Re-deploy with service disabled** (set toggle to `false` in parameters)

**Note**: Azure incremental mode does NOT delete resources not in the template.

---

### Q: Can I deploy Phase 1 and Phase 2 together?

**A**: ✅ **YES** - Select both phases in workflow inputs:

```yaml
Deploy Phase 1: ✅ (checked)
Deploy Phase 2: ✅ (checked)
```

The workflow will deploy Phase 1 first, then Phase 2 automatically.

---

### Q: What if my deployment fails midway through a phase?

**A**:

1. Check the workflow logs for error details
2. Fix the issue (permissions, quotas, etc.)
3. Re-run the same phase - Azure will resume from where it failed
4. Incremental mode ensures safe re-runs

---

### Q: Are all phases available?

**A**: Yes! All 6 phases are now fully implemented:

- **Phase 1** (Core Infrastructure): ✅ Available
- **Phase 2** (AI/Data Platform): ✅ Available  
- **Phase 3** (Management & Bastion): ✅ Available
- **Phase 4** (Network Security): ✅ Available
- **Phase 5** (Application Gateway): ✅ Available
- **Phase 6** (Optional Services): ✅ Available

The Power Platform deployment uses a separate workflow (`deploy-power-platform-bicep.yml`).

---

### Q: Can I customize which services are in each phase?

**A**: Currently, phases are predefined for optimal dependency order. Custom phase configuration requires:

1. Creating custom parameter files
2. Understanding resource dependencies
3. Testing thoroughly

**Recommendation**: Use predefined phases first, customize only if needed.

---

## Next Steps

### After Phase 1 Success:

✅ Verify resources in Azure Portal  
✅ Test AI Search connectivity  
✅ Deploy Phase 2 to add AI Foundry and compute resources

### After Phase 2 Success:

✅ Test Azure AI Foundry Hub and Project  
✅ Deploy container apps to Container Apps Environment  
✅ Test end-to-end AI workloads with gpt-4.1 and embeddings  
✅ Monitor costs in Azure Cost Management

### After Phase 3 Success:

✅ Connect to JumpBox via Azure Bastion  
✅ Verify Entra ID authentication on VMs  
✅ Test Build VM CI/CD capabilities  
✅ Configure Azure Update Manager schedules

### After Phases 4-6 Success:

✅ Test Firewall rules and traffic inspection (Phase 4)  
✅ Configure Application Gateway backends (Phase 5)  
✅ Test Bot Service channels (Phase 6)  
✅ Review security posture in Defender for Cloud

---

## Resources

### Configuration Files

| File | Description |
|------|-------------|
| [`dev-full-phased.bicepparam`](../bicep/infra/dev-full-phased.bicepparam) | Centralized parameter configuration for all 6 phases |
| [`deploy-ailz-bicep-phased.yml`](../../.github/workflows/deploy-ailz-bicep-phased.yml) | GitHub Actions phased deployment workflow |

### Documentation

| Guide | Description |
|-------|-------------|
| [AI Landing Zone Bicep README](../bicep/README.md) | Main Bicep implementation documentation |
| [AI Landing Zone Terraform README](../terraform/README.md) | Main Terraform implementation documentation |
| [Phased Deployment Quick Reference](./PHASED_DEPLOYMENT_QUICK_REFERENCE.md) | Quick start cheatsheet |
| [Cost Optimization Guide](./Cost-Optimization.md) | Cost management strategies |
| [Security Guide](./Security.md) | Security configuration and compliance |
| [Networking Guide](./Networking.md) | Network architecture and configuration |
| [Bot Service User Guide](./BOT_SERVICE_USER_GUIDE.md) | Phase 6 Bot Service setup |

### External Resources

- [Azure Resource Manager Documentation](https://learn.microsoft.com/azure/azure-resource-manager/)
- [Azure Bicep Documentation](https://learn.microsoft.com/azure/azure-resource-manager/bicep/)
- [GitHub Actions Documentation](https://docs.github.com/en/actions)

---

**Document Version**: 2.0  
**Last Updated**: February 4, 2026  
**Feedback**: Please create an issue in the repository for questions or improvements
