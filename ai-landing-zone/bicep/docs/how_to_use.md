# Deploying AI Landing Zone (Bicep)

> **Version**: 1.9.4 | **Last Updated**: February 4, 2026 | **Estimated Setup Time**: 45-90 minutes | **Difficulty**: ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

| Term | Definition |
|------|------------|
| **azd** | Azure Developer CLI - a tool that simplifies deploying applications to Azure |
| **Bicep** | A domain-specific language for deploying Azure resources declaratively |
| **Resource Group** | A logical container that holds related Azure resources |
| **Deployment Toggles** | Boolean parameters that enable/disable specific Azure resources |
| **Private Endpoints** | Network interfaces that connect privately to Azure services |
| **CAF Naming** | Cloud Adoption Framework naming convention for Azure resources |

---

## Table of Contents

1. [Prerequisites](#1-prerequisites)
2. [Quick start with azd](#2-quick-start-with-azd)
3. [Accessing VMs](#3-accessing-vms)
4. [Configuration options](#4-configuration-options)
5. [Reference docs](#5-reference-docs)
6. [Important notes](#6-important-notes)
7. [CI/CD pipelines (overview)](#7-cicd-pipelines-overview)
8. [Troubleshooting](#8-troubleshooting)
9. [Next Steps](#9-next-steps)

---

## 1) Prerequisites

Before you begin, ensure you have the following:

| Requirement | How to Verify | Installation Guide |
|-------------|---------------|-------------------|
| ✅ Azure CLI | `az --version` | [Install Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) |
| ✅ Azure Developer CLI | `azd version` | [Install azd](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd) |
| ✅ Signed in to Azure | `az account show` | Run `az login` |
| ✅ Owner or Contributor + UAA | Azure Portal → Subscriptions → Access Control | Contact your Azure admin |

💡 **Behind the scenes:** The Azure Developer CLI (azd) simplifies deployments by handling resource creation, parameter passing, and deployment orchestration automatically.

---

## 2) Quick start with azd

### 📥 Deployment steps

#### Step 1: Sign in to Azure

```bash
az login
```

2. **Create the resource group** where you're gonna deploy the AI Landing Zone Resources

   ```bash
   az group create --name "rg-aiml-dev" --location "eastus2"
   ```

3. **Initialize the project**

   In an empty folder (e.g., `deploy`), run:

   ```bash
   azd init -t Azure/AI-Landing-Zones -e aiml-dev
   ```

4. **Set environment variables** `AZURE_LOCATION`, `AZURE_RESOURCE_GROUP`, `AZURE_SUBSCRIPTION_ID`.

**Bash (Linux/macOS, WSL, Cloud Shell)**

```bash
export AZURE_LOCATION="eastus2"
export AZURE_RESOURCE_GROUP="rg-aiml-dev"
export AZURE_SUBSCRIPTION_ID="00000000-1111-2222-3333-444444444444"
```

**PowerShell (Windows/PowerShell Core)**

```bicep
using 'main.bicep'

param location = 'eastus2'
param resourceToken = 'aiml-dev-token'
param baseName = 'myailz'
param namingConfiguration = {}
param taggingConfiguration = {}
param deployToggles = {
  acaEnvironmentNsg: true
  agentNsg: true
  apiManagement: true
  apiManagementNsg: true
  appConfig: true
  appInsights: true
  applicationGateway: true
  applicationGatewayNsg: true
  applicationGatewayPublicIp: true
  bastionHost: true
  bastionNsg: true
  buildVm: true
  containerApps: true
  containerEnv: true
  containerRegistry: true
  cosmosDb: true
  devopsBuildAgentsNsg: true
  fabricCapacity: false
  logicAppStandardPlan: false
  botService: false
  powerPlatformEnterprisePolicy: false
  firewall: true
  groundingWithBingSearch: true
  jumpVm: true
  jumpboxNsg: true
  keyVault: true
  logAnalytics: true
  peNsg: true
  searchService: true
  secondaryVirtualNetwork: true
  storageAccount: true
  virtualNetwork: true
  wafPolicy: true
}
param resourceIds = {}
param flagPlatformLandingZone = false
param primaryVNetLocation = 'eastus'
param secondaryVNetLocation = 'centralus'
```

> [!TIP]
> Flip `deployToggles.botService` to `true` only after supplying a matching `botServiceDefinition` parameter with the bot `endpoint` and `msaAppId`. Other fields default automatically, so you can add overrides incrementally.

- **Inspect the build output**: The command writes `main.json` next to the template and surfaces any syntax errors or missing module references without reaching out to Azure.
- **Optional parameter validation**: Run `az bicep build --file bicep/infra/dev-minimal.bicepparam` to confirm the parameter file compiles, or use `az deployment sub what-if --template-file bicep/infra/main.bicep --parameters bicep/infra/dev-minimal.bicepparam` to dry-run against a subscription when you're ready to test in Azure.

## 3) Accessing VMs

> [!NOTE]  
> VM deployment is optional. This section applies only if you chose to deploy the Jump VM or Build VM during provisioning.

### VM Credentials

The template uses auto-generated random passwords by default for security. You can optionally provide custom passwords (or SSH keys for the Linux Build VM) as parameters during deployment.

**Default usernames:**

- Jump VM (Windows): `azureuser`
- Build VM (Linux): `builduser`

### Resetting Passwords

If you used auto-generated passwords (default), reset them through the Azure Portal before connecting:

1. Navigate to the VM resource
2. Go to **Help** → **Reset password**
3. Enter the username and your new password
4. Click **Update**

![Reset Password in Azure Portal](reset_password.png)

### Connecting to VMs

- **Jump VM (Windows)**: Azure Bastion or RDP
- **Build VM (Linux)**: SSH

Both VMs provide access to resources within the virtual network.

## 4) Configuration options

Update parameters in the `bicep/infra/main.bicepparam` file:

```bicep
using 'main.bicep'

param location = 'eastus2'
param resourceToken = 'aiml-dev-token'
param baseName = 'myailz'
param namingConfiguration = {}
param taggingConfiguration = {}
param deployToggles = {
  acaEnvironmentNsg: true
  agentNsg: true
  apiManagement: true
  ...
   fabricCapacity: false
   logicAppStandardPlan: false
   botService: false
   powerPlatformEnterprisePolicy: false
  storageAccount: true
  virtualNetwork: true
  wafPolicy: true
}
param resourceIds = {}
param flagPlatformLandingZone = false
```

The template derives a deterministic `resourceToken` from the subscription, resource group, and location when
you omit it; overriding the value keeps CAF-generated names stable across redeployments. `baseName` remains a
convenient seed for workloads that rely on short identifiers, while the `namingConfiguration` and
`taggingConfiguration` parameters let you override CAF aliases globally or per resource without editing the
template.

The template supports flexible deployment patterns through parameter configuration:

### Platform Integration

- **Standalone mode**: Creates all networking and DNS resources
- **Platform-integrated mode**: Reuses existing platform DNS zones and networking

### Resource Reuse

- **New resources**: Template creates all components from scratch
- **Existing resources**: Reuse components via `resourceIds` parameter
- **Hybrid**: Mix of new and existing resources as needed

### CAF Naming and Tagging Overrides

The Bicep template now drives resource names and tags through the CAF-aware `namingConfiguration` and
`taggingConfiguration` parameters. Each well-known resource exposes an alias that can be overridden without
touching module internals.

- Use `namingConfiguration.resources.<alias>` to adjust prefixes, abbreviations, or provide explicit names.
- Use `taggingConfiguration.resources.<alias>.tags` to merge tag dictionaries for a specific resource.
- Use `namingConfiguration.global.version` or `namingConfiguration.resources.<alias>.version` to inject a version segment (e.g., `v1`) between the environment and location code in generated names.
- Newly supported aliases include `secondaryVirtualNetwork`, `powerPlatformSubnet`,
  `secondaryPowerPlatformSubnet`, `fabricIntegrationSubnet`, and
  `secondaryFabricIntegrationSubnet` in addition to earlier entries such as `hubToSpokePeering`,
  `aiFoundryAccount`, `virtualNetwork`, and `bingGrounding`.

**Version Segment Example:**

```bicep
namingConfiguration: {
  global: {
    version: 'v1'  // Applied to all resources
  }
  resources: {
    virtualNetwork: {
      version: 'v2'  // Overrides global version for this resource only
    }
  }
}
// Result: snet-foundry-ailz-dev-v1-eus2-001 (global), vnet-ailz-dev-v2-eus2-001 (override)
```

### AI Foundry Options

- **Full setup**: AI Foundry with all dependencies (Search, Cosmos DB, Key Vault, and Storage)
- **Project only**: AI Foundry project only (no Agent Service or dependencies)
- **Custom models**: Configure specific AI model deployments
- **Fabric capacity**: Enable `deployToggles.fabricCapacity` and customize `fabricCapacityDefinition` to stand up a Microsoft Fabric capacity for ingestion and analytics scenarios.
- **Power Platform network injection**: Enable `deployToggles.powerPlatformEnterprisePolicy` and optionally tailor `powerPlatformEnterprisePolicyDefinition` to deploy an enterprise policy that binds the dedicated Power Platform subnets (primary and secondary) for Copilot Studio agents.
- **Power Platform connectivity**: By default, the template carves out `powerPlatformSubnet` and `fabricIntegrationSubnet`
  when you deploy the primary VNet so that downstream teams can request network injection safely. NSGs reuse the
  private-endpoint ruleset unless you override them via CAF naming/tagging.

### Azure Bot Service

- **Toggle**: Set `deployToggles.botService = true` to create a new Bot Service registration. Leave it `false` when reusing an existing bot via `resourceIds.botServiceResourceId`.
- **Required inputs**: When deploying a new bot you must provide `botServiceDefinition` with at least `endpoint` and `msaAppId`; other settings (kind, SKU, identity hints) default sensibly.
- **Default channels**: The wrapper enables Microsoft Teams and Microsoft 365 extensions automatically. Override `botServiceDefinition.channels` to append or replace channels.
- **Authentication**: Local authentication is disabled by default (`disableLocalAuth = true`). Supply `botServiceDefinition.disableLocalAuth = false` only when you need the legacy app secrets flow.

### Logic Apps Standard Plan

- **Toggle**: Set `deployToggles.logicAppStandardPlan = true` to provision the dedicated App Service plan for Logic Apps Standard workflows. Leave it `false` when you point `resourceIds.logicAppStandardPlanResourceId` at an existing plan.
- **Defaults**: The wrapper emits an `Elastic` plan on Linux workers using the `WS1` SKU with a single worker (`capacity = 1`). Override `logicAppStandardPlanDefinition.sku` to change tiers or worker counts.
- **CAF integration**: Names and tags inherit the CAF alias `logicAppStandardPlan`, so overrides flow through the shared `namingConfiguration` and `taggingConfiguration` parameters automatically.
- **Advanced scenarios**: Provide `logicAppStandardPlanDefinition.appServiceEnvironmentResourceId` when hosting inside an ASE, and opt in to diagnostics, locks, or per-site scaling through their corresponding optional properties.

### Paired-region network (optional)

Use the `secondaryVirtualNetwork` toggle when you want a paired-region network that mirrors the private endpoint,
Power Platform, and Fabric subnets. You can tailor the secondary deployment with:

- `primaryVNetLocation` — override the default deployment location for the primary virtual network when needed.
- `secondaryVNetLocation` — override the default paired region calculated from the primary location.
- `secondaryVNetDefinition` — adjust address space, DNS servers, or subnet CIDR blocks to match your recovery plan.
- `resourceIds.secondaryVirtualNetworkResourceId` — point to an existing DR network instead of provisioning a new one.

## 5) Reference docs

For detailed configuration and examples, see:

- **[Parameters](./parameters.md)** — Complete parameter reference
- **[Defaults](./defaults.md)** — Default values for all input parameters
- **[Examples](./examples.md)** — Common deployment scenarios

## 6) Important notes

- **Naming**: CAF-driven defaults combine the autogenerated token, `baseName`, and any CAF
  `namingConfiguration` overrides; use `namingConfiguration.resources.<alias>` for explicit values when
  required
- **Global resources**: Storage accounts and Container Registry require globally unique names
- **Platform integration**: Set `flagPlatformLandingZone = true` to integrate with existing platform DNS zones
- **VM deployment**: Build/Jump VMs only deploy when required parameters are provided (SSH keys, passwords)

## 7) CI/CD pipelines (overview)

Two GitHub Actions workflows ship with the repository so non-technical operators can preview and deploy the landing zone without authoring scripts:

- **Bicep Deployment** (`.github/workflows/bicep-deploy.yml`) – runs either a `what-if` preview or a full deployment against the resource-group–scoped Bicep template.
- **Terraform Deployment** (`.github/workflows/terraform-deploy.yml`) – executes `plan`, `apply`, or `destroy` against the Terraform configuration, publishing plan artifacts and optional state outputs.

### Configure Azure federated identity once

1. Create an Azure AD application with a federated credential that trusts GitHub Actions for your repository ([guide](https://learn.microsoft.com/azure/developer/github/connect-from-azure?tabs=azure-portal%2Clinux#deploy-to-azure)).
2. In GitHub, create an environment (for example `dev`, `test`, or `prod`) and add the following **environment secrets** sourced from that application:
   - `AZURE_CLIENT_ID`
   - `AZURE_TENANT_ID`
   - `AZURE_SUBSCRIPTION_ID`
3. (Optional) Require environment approvals so production deployments need a manual reviewer.

### Running the Bicep workflow

1. Navigate to **Actions → Bicep Deployment → Run workflow**.
2. Pick the environment you prepared (defaults to `dev`), provide the target resource group, and choose **preview** (what-if), **validate**, or **deploy**.
3. Optionally override the primary and/or secondary virtual network locations to deploy to specific paired regions.
4. When the run completes, download the artifact for the detailed what-if output or review the deployment outputs surfaced in the job summary.

#### Large template handling

The AI Landing Zone template may exceed Azure Resource Manager API size limits when using `what-if` or `validate` operations. The workflow handles this automatically:

- **HTTP 413 detection**: When the validation API returns "Request Entity Too Large", the workflow recognizes the error pattern (empty stdout + JSON parsing error in stderr) and marks validation as passed based on successful Bicep compilation.
- **Bicep compilation validation**: Since Bicep `build` already validates syntax, resource types, dependencies, parameter usage, and expressions, a successful compilation indicates template correctness for large deployments.
- **Deployment API tolerance**: The actual `deploy` operation has higher size limits than `what-if` or `validate`, so you can proceed directly to deployment after Bicep compilation succeeds.
- **Workflow behavior**: If validation fails with HTTP 413, you'll see a warning message explaining the size limit, confirmation that Bicep compilation passed, and automatic override to success status so the workflow completes without manual intervention.

### Running the Terraform workflow

1. Navigate to **Actions → Terraform Deployment → Run workflow**.
2. Choose the environment, adjust the working directory or `.tfvars` input if required, and select **plan**, **apply**, or **destroy**.
3. Inspect the plan summary in the job output; for apply/destroy runs, approvals (if configured) gate the execution before the workflow promotes changes.

Validation workflows (`bicep-validation.yml`, `terraform-validation.yml`) remain available for pull requests and ad-hoc checks; the deployment workflows build on the same structure while handling authentication, plan artifacts, and operator-friendly summaries.

---

## 8) Troubleshooting

### Common Issues and Solutions

| Issue | Symptom | Solution |
|-------|---------|----------|
| **Template too large** | HTTP 413 error during what-if | Use [Phased Deployment](../../docs/PHASED_DEPLOYMENT_USER_GUIDE.md) for large deployments |
| **Soft-delete conflicts** | "Resource already exists in soft-deleted state" | Purge the soft-deleted resource: `az keyvault purge --name <vault-name>` |
| **Private DNS conflicts** | "DNS zone already exists" | Set `flagPlatformLandingZone = true` to reuse existing zones |
| **RBAC propagation delay** | "Principal not found" errors | Wait 2-5 minutes and retry deployment |
| **SKU not available** | "SKU not available in region" | Check [Azure SKU availability](https://aka.ms/azurelimits) |
| **Authentication failed** | "AADSTS..." errors | Run `az login` and `azd auth login` again |

### ❌ Error: Template Exceeds Size Limits

**Symptom:** HTTP 413 error when running `what-if` or `validate`

**Solution:**
1. Use **Phased Deployment** which splits the template into 6 smaller phases
2. See [Phased Deployment User Guide](../../docs/PHASED_DEPLOYMENT_USER_GUIDE.md) for details

### ❌ Error: Soft-Delete Resource Conflict

**Symptom:** "A vault/app config/cognitive service with the same name already exists in soft deleted state"

**Solution:**
```bash
# For Key Vault
az keyvault purge --name <vault-name>

# For App Configuration
az appconfig purge --name <config-name>

# For Cognitive Services
az cognitiveservices account purge --name <account-name> --resource-group <rg> --location <location>
```

### 💡 Getting Help

1. **Check workflow logs**: Review GitHub Actions logs for detailed error messages
2. **Search issues**: [GitHub Issues](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues)
3. **Review deployment analysis**: [Deployment Failure Analysis](../../docs/DEPLOYMENT_FAILURE_ANALYSIS.md)

---

## 9) Next Steps

After successfully deploying the AI Landing Zone:

| Goal | Resource |
|------|----------|
| 🎯 Deploy your first AI project | [Developer Starter Kit](../../developer-starter-kit/README.md) |
| 🔐 Review security configuration | [Security Guide](../../docs/Security.md) |
| 📊 Set up monitoring dashboards | [Monitoring Guide](../../docs/Monitoring.md) |
| 💰 Optimize deployment costs | [Cost Optimization](../../docs/Cost-Optimization.md) |
| 🌐 Configure advanced networking | [Networking Guide](../../docs/Networking.md) |
| 🤖 Add Bot Service integration | [Bot Service User Guide](../../docs/BOT_SERVICE_USER_GUIDE.md) |

---

## 📎 Resources

| Resource | Description |
|----------|-------------|
| [Parameter Reference](./parameters.md) | Complete list of all parameters |
| [Default Values](./defaults.md) | Default values for all inputs |
| [Examples](./examples.md) | Common deployment scenarios |
| [Phased Deployment Guide](../../docs/PHASED_DEPLOYMENT_USER_GUIDE.md) | 6-phase deployment for large environments |
| [Terraform Implementation](../../terraform/README.md) | Terraform version with 100% parity |
