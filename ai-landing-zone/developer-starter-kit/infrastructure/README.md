# Infrastructure as Code Templates

**Version:** 1.0  
**Last Updated:** February 4, 2026  
**Feature Parity:** 100% between Bicep and Terraform

This directory contains **Bicep** and **Terraform** templates for deploying Azure infrastructure to support Developer Starter Kit sample agents.

## 📋 Table of Contents

- [Overview](#overview)
- [Choose Your IaC Tool](#choose-your-iac-tool)
- [Prerequisites](#prerequisites)
- [Quick Start - Bicep](#quick-start---bicep)
- [Quick Start - Terraform](#quick-start---terraform)
- [Infrastructure Components](#infrastructure-components)
- [Parameter Files](#parameter-files)
- [Deployment Methods](#deployment-methods)
- [Troubleshooting](#troubleshooting)
- [Cost Estimates](#cost-estimates)
- [Security Considerations](#security-considerations)
- [RBAC Automation](#rbac-automation)
- [Advanced Pre-Deployment Validation](#advanced-pre-deployment-validation)
- [Security Scanning & IaC Analysis](#-security-scanning--iac-analysis)

## 🎯 Overview

The templates in this directory deploy the following Azure resources:

- **Storage Account** with Azure Data Lake Storage Gen2 (ADLS Gen2) enabled
- **Cosmos DB Database and Container** for conversation persistence
- **RBAC Role Assignments** for secure, managed identity-based access (automated via workflows)

These templates support the **Hello World Python Agent** and **Hello World .NET Agent** sample projects, as well as any custom agent projects you create.

**Available Implementations:**

- **`bicep/`** - Azure Bicep templates (ARM DSL)
- **`terraform/`** - Terraform HCL templates (multi-cloud IaC)

Both implementations provide 100% feature parity and deploy identical Azure resources.

## 🔧 Choose Your IaC Tool

| Feature              | Bicep                            | Terraform                                  |
| -------------------- | -------------------------------- | ------------------------------------------ |
| **Language**         | Bicep DSL (ARM JSON abstraction) | HCL (HashiCorp Configuration Language)     |
| **Azure Native**     | ✅ Yes                           | ⚠️ Multi-cloud (Azure + AWS + GCP)         |
| **State Management** | Azure-managed                    | Local or remote (Azure Storage, S3, etc.)  |
| **Learning Curve**   | Easy for Azure users             | Moderate (worth it for multi-cloud)        |
| **Tooling**          | Azure CLI, VS Code extension     | Terraform CLI, VS Code extension           |
| **Best For**         | Azure-only projects              | Multi-cloud or Terraform-standardized orgs |

**Recommendation:**

- Use **Bicep** if you're new to IaC and working exclusively with Azure
- Use **Terraform** if your organization uses Terraform or needs multi-cloud support

## ✅ Prerequisites

### For Bicep Deployment

Before deploying, ensure you have:

1. **Azure CLI** installed ([Install Guide](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli))
2. **Bicep CLI** installed (automatically installed with Azure CLI, or run `az bicep install`)
3. **Azure Subscription** with permissions to create resources
4. **Security Group Object ID** (Azure AD group that will access the resources)
5. **jq** (for bash script - optional, only needed if using deploy.sh)

### For Terraform Deployment

Before deploying, ensure you have:

1. **Azure CLI** installed ([Install Guide](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli))
2. **Terraform CLI** installed ([Install Guide](https://www.terraform.io/downloads))
3. **Azure Subscription** with permissions to create resources
4. **Security Group Object ID** (Azure AD group that will access the resources)

### Check Prerequisites

**For Bicep:**

```bash
# Check Azure CLI version
az --version

# Check Bicep CLI version
az bicep version

# Login to Azure
az login

# Set your subscription (if you have multiple)
az account set --subscription "YOUR_SUBSCRIPTION_ID"

# Verify you're logged in
az account show
```

**For Terraform:**

```bash
# Check Terraform version
terraform version

# Check Azure CLI version
az --version

# Login to Azure
az login

# Set your subscription (if you have multiple)
az account set --subscription "YOUR_SUBSCRIPTION_ID"
```

## 🚀 Quick Start - Bicep

### Step 1: Get Your Security Group Object ID

You need the Object ID of an Azure AD security group that will be granted access to the resources.

```bash
# Find security groups you're a member of
az ad group list --filter "displayName eq 'YOUR_GROUP_NAME'" --query "[].{Name:displayName, ObjectId:id}" -o table

# Or search for groups by name pattern
az ad group list --query "[?contains(displayName, 'Developers')].{Name:displayName, ObjectId:id}" -o table
```

Copy the **ObjectId** value - you'll need it in the next step.

### Step 2: Update Parameter File

Edit the appropriate parameter file for your environment:

- `parameters/parameters.dev.json` - Development environment
- `parameters/parameters.test.json` - Test environment
- `parameters/parameters.prod.json` - Production environment

**Important:** Replace `YOUR_SECURITY_GROUP_OBJECT_ID` with the Object ID from Step 1.

```json
{
  "parameters": {
    "securityGroupObjectId": {
      "value": "12345678-1234-1234-1234-123456789012" // ← Replace this
    }
  }
}
```

### Step 3: Create Resource Group

```bash
# Create resource group (adjust name and location as needed)
az group create \
  --name rg-hello-world-agent-dev \
  --location eastus
```

### Step 4: Deploy Using Bash Script (Recommended)

The easiest way to deploy is using the provided bash script:

```bash
# Make script executable
chmod +x deploy.sh

# Deploy to dev environment
./deploy.sh --environment dev --project-name my-agent --security-group-id YOUR_GUID

# Or use a custom parameter file
./deploy.sh --parameter-file parameters/parameters.dev.json --resource-group rg-my-agent-dev
```

### Step 5: Verify Deployment

```bash
# List deployed resources
az resource list --resource-group rg-hello-world-agent-dev -o table

# Check storage account
az storage account show --name helloworldagentdev --query "{Name:name, Status:statusOfPrimary}" -o table

# Check Cosmos DB container
az cosmosdb sql container show \
  --account-name YOUR_COSMOS_ACCOUNT \
  --database-name hello-world-agent-db \
  --name hello-world-agent-conversations \
  --resource-group rg-hello-world-agent-dev
```

✅ **Success Checkpoint:** You should see your Storage Account and Cosmos DB container listed in the Azure Portal or CLI output.

## 🚀 Quick Start - Terraform

### Step 1: Get Your Security Group Object ID

You need the Object ID of an Azure AD security group that will be granted access to the resources.

```bash
# Find security groups you're a member of
az ad group list --filter "displayName eq 'YOUR_GROUP_NAME'" --query "[].{Name:displayName, ObjectId:id}" -o table

# Or search for groups by name pattern
az ad group list --query "[?contains(displayName, 'Developers')].{Name:displayName, ObjectId:id}" -o table
```

Copy the **ObjectId** value - you'll need it in the next step.

### Step 2: Update Terraform Variables File

Edit the appropriate tfvars file for your environment:

- `terraform/environments/dev.tfvars` - Development environment
- `terraform/environments/test.tfvars` - Test environment
- `terraform/environments/prod.tfvars` - Production environment

**Important:** Replace the placeholder values with your actual configuration:

```hcl
project_name                = "hello-world-agent"
environment                 = "dev"
location                    = "eastus"
resource_group_name         = "rg-hello-world-agent-dev"
security_group_object_id    = "YOUR_SECURITY_GROUP_OBJECT_ID"  # ← Replace this

storage_sku                 = "Standard_LRS"
storage_access_tier         = "Hot"
storage_minimum_tls_version = "TLS1_2"

cosmos_partition_key_path   = "/conversationId"
cosmos_throughput           = 400
```

### Step 3: Initialize Terraform

```bash
# Navigate to terraform directory
cd terraform/

# Initialize Terraform (downloads providers)
terraform init
```

### Step 4: Deploy Using Bash Script (Recommended)

The easiest way to deploy is using the provided bash script:

```bash
# Make script executable
chmod +x deploy.sh

# Deploy to dev environment
./deploy.sh --environment dev --project-name hello-world-agent --security-group-id YOUR_GUID

# Or use a custom tfvars file
./deploy.sh --var-file environments/dev.tfvars --resource-group rg-my-agent-dev
```

**Alternative - Manual Terraform Deployment:**

```bash
# Plan deployment (review changes)
terraform plan -var-file=environments/dev.tfvars -out=tfplan

# Apply deployment
terraform apply tfplan

# Or plan and apply in one step
terraform apply -var-file=environments/dev.tfvars -auto-approve
```

### Step 5: Verify Deployment

```bash
# Show Terraform outputs
terraform output

# List deployed resources
az resource list --resource-group rg-hello-world-agent-dev -o table

# Check storage account
az storage account show --name helloworldagentdev --query "{Name:name, Status:statusOfPrimary}" -o table
```

✅ **Success Checkpoint:** You should see Terraform outputs and your Storage Account and Cosmos DB container listed.

## 🏗️ Infrastructure Components

### Storage Account Module (`modules/storage.bicep`)

Deploys an Azure Storage Account with:

- **Azure Data Lake Storage Gen2 (ADLS Gen2)** enabled for hierarchical namespace
- **SKU:** Standard_LRS (locally redundant storage)
- **Access Tier:** Hot (for frequently accessed data)
- **TLS Version:** 1.2 minimum (industry standard security)
- **Public Access:** Disabled (RBAC-only authentication)
- **Containers:** `agent-data`, `uploads`, `logs`
- **Soft Delete:** Enabled (7-day retention for recovery)

**Use Cases:**

- Store agent files uploaded by users
- Store agent-generated data and logs
- Enable data ingestion for Azure AI Search

### Cosmos DB Module (`modules/cosmos.bicep`)

Deploys a Cosmos DB database and container with:

- **Database:** `{project-name}-db`
- **Container:** `{project-name}-conversations`
- **Partition Key:** `/conversationId` (optimized for multi-user scenarios)
- **Throughput:** 400 RU/s (dev), scalable for prod
- **Consistency:** Session (balance of performance and consistency)
- **Indexing:** Automatic (all paths indexed for flexible queries)

**Use Cases:**

- Store conversation history and state
- Enable multi-turn conversations
- Support conversation retrieval and analytics

### RBAC Role Assignments (`main.bicep`)

Automatically assigns the following roles to your security group:

1. **Storage Blob Data Contributor** - Allows reading and writing blobs
2. **Cosmos DB Built-in Data Contributor** - Allows reading and writing Cosmos DB data

**Why RBAC?**

- No API keys or connection strings to manage
- Uses Azure AD authentication (more secure)
- Supports managed identities for applications

## 📝 Parameter Files

### Bicep Parameters

#### Development (`bicep/parameters/parameters.dev.json`)

**Purpose:** Local development and testing

**Configuration:**

- Location: East US
- Storage: Standard_LRS (minimal redundancy)
- Cosmos DB: 400 RU/s (minimal throughput)
- Tags: Environment=dev, minimal metadata

**Cost:** ~$10-20/month

#### Test (`bicep/parameters/parameters.test.json`)

**Purpose:** Integration testing and QA

**Configuration:**

- Location: West US 2 (different from dev for testing)
- Storage: Standard_LRS
- Cosmos DB: 400 RU/s
- Tags: Environment=test, Owner=QA Team

**Cost:** ~$15-30/month

#### Production (`bicep/parameters/parameters.prod.json`)

**Purpose:** Production workloads

**Configuration:**

- Location: East US 2 (paired region for DR)
- Storage: Standard_GRS (geo-redundant storage - recommended)
- Cosmos DB: 1000+ RU/s (autoscale enabled)
- Tags: Environment=prod, CostCenter, Compliance tags
- Uses existing Cosmos DB account (shared across projects)

**Cost:** ~$50-200+/month (varies with usage)

### Terraform Variables

#### Development (`terraform/environments/dev.tfvars`)

**Purpose:** Local development and testing

**Configuration:**

- Location: East US
- Storage: Standard_LRS (minimal redundancy)
- Cosmos DB: 400 RU/s (minimal throughput)
- Tags: Environment=dev, minimal metadata

**Cost:** ~$10-20/month (same costs as Bicep)

#### Test (`terraform/environments/test.tfvars`)

**Purpose:** Integration testing and QA

**Configuration:**

- Location: West US 2
- Storage: Standard_LRS
- Cosmos DB: 400 RU/s
- Tags: Environment=test, Owner=QA Team

**Cost:** ~$15-30/month (same costs as Bicep)

#### Production (`terraform/environments/prod.tfvars`)

**Purpose:** Production workloads

**Configuration:**

- Location: East US 2 (paired region for DR)
- Storage: Standard_GRS (geo-redundant storage)
- Cosmos DB: 1000 RU/s
- Tags: Environment=prod, CostCenter, Compliance tags
- Uses existing Cosmos DB account (shared across projects)

**Cost:** ~$50-200+/month (same costs as Bicep, varies with usage)

> **Note:** Bicep and Terraform deploy **identical Azure resources** with the same SKUs and configurations, so costs are identical regardless of which IaC tool you choose.

### Customizing Parameters

**For Bicep:**

```bash
cp bicep/parameters/parameters.dev.json bicep/parameters/parameters.custom.json
```

Edit the values:

```json
{
  "projectName": {
    "value": "my-custom-agent" // 3-24 chars, lowercase alphanumeric and hyphens
  },
  "environment": {
    "value": "dev" // dev, test, or prod
  },
  "location": {
    "value": "westus" // Any Azure region
  }
}
```

**For Terraform:**

```bash
cp terraform/environments/dev.tfvars terraform/environments/custom.tfvars
```

Edit the values:

```hcl
project_name         = "my-custom-agent"  # 3-24 chars, lowercase alphanumeric and hyphens
environment          = "dev"              # dev, test, or prod
location             = "westus"           # Any Azure region
resource_group_name  = "rg-my-custom-agent-dev"
security_group_object_id = "YOUR_GUID"
```

## 🚀 Deployment Methods

### Bicep Deployment Methods

#### Method 1: Bash Script (Recommended for Beginners)

The `bicep/deploy.sh` script automates the entire deployment process with validation and helpful output.

```bash
# Navigate to bicep directory
cd bicep/

# Deploy with all parameters inline
./deploy.sh \
  --environment dev \
  --project-name my-agent \
  --security-group-id 12345678-1234-1234-1234-123456789012

# Deploy with parameter file
./deploy.sh --parameter-file parameters/parameters.dev.json

# Deploy to custom resource group
./deploy.sh \
  --parameter-file parameters/parameters.dev.json \
  --resource-group rg-custom-name
```

**Features:**

- ✅ Validates prerequisites (Azure CLI, Bicep, login status)
- ✅ Validates parameters (project name format, GUID format)
- ✅ Creates resource group if it doesn't exist
- ✅ Displays deployment progress
- ✅ Shows resource outputs and next steps

### Method 2: Azure CLI (For Experienced Users)

```bash
# Create resource group
az group create --name rg-my-agent-dev --location eastus

# Deploy Bicep template
az deployment group create \
  --name agent-infra-$(date +%Y%m%d-%H%M%S) \
  --resource-group rg-my-agent-dev \
  --template-file main.bicep \
  --parameters @parameters/parameters.dev.json \
  --parameters securityGroupObjectId="YOUR_GUID"
```

### Method 3: GitHub Actions Workflow (CI/CD)

See the dedicated GitHub Actions workflows section later in this document for deploying new projects using automated CI/CD pipelines.

### Terraform Deployment Methods

#### Method 1: Bash Script (Recommended for Beginners)

The `terraform/deploy.sh` script automates the entire deployment process with validation and helpful output.

```bash
# Navigate to terraform directory
cd terraform/

# Deploy with all parameters inline
./deploy.sh \
  --environment dev \
  --project-name my-agent \
  --security-group-id 12345678-1234-1234-1234-123456789012

# Deploy with tfvars file
./deploy.sh --var-file environments/dev.tfvars --resource-group rg-my-agent-dev

# Deploy to custom resource group
./deploy.sh \
  --var-file environments/dev.tfvars \
  --resource-group rg-custom-name

# Destroy infrastructure (cleanup)
./deploy.sh --var-file environments/dev.tfvars --destroy
```

**Features:**

- ✅ Validates prerequisites (Azure CLI, Terraform, login status)
- ✅ Validates parameters (project name format, GUID format)
- ✅ Creates resource group if it doesn't exist
- ✅ Runs terraform init, validate, plan, and apply
- ✅ Displays deployment progress and outputs
- ✅ Shows resource details and next steps

#### Method 2: Terraform CLI (For Experienced Users)

```bash
# Navigate to terraform directory
cd terraform/

# Create resource group
az group create --name rg-my-agent-dev --location eastus

# Initialize Terraform
terraform init

# Validate configuration
terraform validate

# Plan deployment
terraform plan -var-file=environments/dev.tfvars

# Apply deployment
terraform apply -var-file=environments/dev.tfvars

# View outputs
terraform output

# Destroy infrastructure (cleanup)
terraform destroy -var-file=environments/dev.tfvars
```

#### Method 3: GitHub Actions Workflow (CI/CD)

See the dedicated GitHub Actions workflows section later in this document for deploying new projects using automated CI/CD pipelines.

## 🔧 Troubleshooting

### General Issues

#### Error: "Azure CLI is not installed"

**Solution:** Install Azure CLI from https://docs.microsoft.com/en-us/cli/azure/install-azure-cli

```bash
# Windows (PowerShell)
Invoke-WebRequest -Uri https://aka.ms/installazurecliwindows -OutFile .\AzureCLI.msi
Start-Process msiexec.exe -ArgumentList '/I AzureCLI.msi /quiet'

# macOS
brew update && brew install azure-cli

# Linux (Ubuntu/Debian)
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
```

### Error: "Not logged in to Azure"

**Solution:** Run `az login` and follow the browser authentication prompt.

```bash
az login

# If you have multiple subscriptions
az account list --output table
az account set --subscription "YOUR_SUBSCRIPTION_ID"
```

### Bicep-Specific Issues

#### Error: "Storage account name already exists"

**Cause:** Storage account names must be globally unique across all of Azure.

**Solution:** Change the `projectName` in your parameter file to something more unique.

```json
{
  "projectName": {
    "value": "my-agent-unique123" // Add unique suffix
  }
}
```

#### Error: "Deployment failed: InvalidTemplateDeployment"

**Cause:** Parameter validation failed or template syntax error.

**Solution:**

1. **Validate template locally:**

   ```bash
   cd bicep/
   az bicep build --file main.bicep
   ```

2. **Check parameter file format:**

   ```bash
   cat parameters/parameters.dev.json | jq .
   ```

3. **Review error details:**
   ```bash
   az deployment group show \
     --name YOUR_DEPLOYMENT_NAME \
     --resource-group YOUR_RG \
     --query properties.error
   ```

### Terraform-Specific Issues

#### Error: "Terraform not found"

**Solution:** Install Terraform CLI from https://www.terraform.io/downloads

```bash
# Windows (PowerShell)
choco install terraform

# macOS
brew tap hashicorp/tap
brew install hashicorp/tap/terraform

# Linux (Ubuntu/Debian)
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform
```

#### Error: "Storage account name already exists" (Terraform)

**Cause:** Storage account names must be globally unique across all of Azure.

**Solution:** Change the `project_name` in your tfvars file:

```hcl
project_name = "my-agent-unique123"  # Add unique suffix
```

#### Error: "Terraform state lock timeout"

**Cause:** Another terraform process is running or a previous operation didn't complete cleanly.

**Solution:**

```bash
# Force unlock (use with caution - ensure no other process is running)
terraform force-unlock <LOCK_ID>

# Or wait for the lock to expire (usually 5-10 minutes)
```

#### Error: "Provider initialization failed"

**Solution:**

```bash
# Clear provider cache and reinitialize
rm -rf .terraform/
terraform init -upgrade
```

### Common Cross-Platform Issues

#### Error: "Role assignment failed: PrincipalNotFound"

**Cause:** The security group Object ID doesn't exist or you don't have permission to assign roles to it.

**Solution:**

1. **Verify the Object ID:**

   ```bash
   az ad group show --group YOUR_OBJECT_ID
   ```

2. **Check your permissions:**
   You need **Owner** or **User Access Administrator** role on the resource group to assign RBAC roles.

3. **Use a different security group:**
   Ask your Azure administrator for a group you have permissions to use.

### Error: "Cosmos DB container already exists"

**Cause:** Container already exists in the database (likely from a previous deployment).

**Solution:**

1. **Delete existing container:**

   ```bash
   az cosmosdb sql container delete \
     --account-name YOUR_ACCOUNT \
     --database-name YOUR_DATABASE \
     --name YOUR_CONTAINER \
     --resource-group YOUR_RG
   ```

2. **Or use a different project name** in your parameter file.

### Deployment is Slow (10+ minutes)

**Cause:** Azure resource provisioning can take time, especially for Cosmos DB.

**Expected Times:**

- Storage Account: 1-2 minutes
- Cosmos DB Database: 3-5 minutes
- Cosmos DB Container: 2-3 minutes
- RBAC Assignments: 1-2 minutes

**Total:** 7-12 minutes for a complete deployment

**Tip:** You can check deployment progress in the Azure Portal under **Resource Groups → Deployments**.

## 💰 Cost Estimates

### Development Environment (~$10-20/month)

- **Storage Account (Standard_LRS, Hot tier):** ~$0.50/month (1 GB stored)
- **Storage Transactions:** ~$0.50/month (10,000 transactions)
- **Cosmos DB (400 RU/s):** ~$9.49/month
- **Total:** ~$10.49/month

### Test Environment (~$15-30/month)

- **Storage Account:** ~$1/month (5 GB stored)
- **Storage Transactions:** ~$1/month (50,000 transactions)
- **Cosmos DB (400 RU/s):** ~$9.49/month
- **Total:** ~$11.49/month

### Production Environment (~$50-200+/month)

- **Storage Account (Standard_GRS):** ~$2-10/month (10-100 GB stored)
- **Storage Transactions:** ~$5-20/month (varies with usage)
- **Cosmos DB (1000 RU/s autoscale):** ~$43-150/month (varies with load)
- **Total:** ~$50-180/month

**Cost Optimization Tips:**

1. Use **Cool** or **Archive** tier for infrequently accessed data
2. Enable Cosmos DB **autoscale** to pay only for what you use
3. Set up **budget alerts** in Azure Cost Management
4. Delete **unused resources** promptly (especially dev/test)
5. Use **shared Cosmos DB account** across multiple projects (prod only)

## 🔒 Security Considerations

### Authentication and Authorization

✅ **RBAC-Only:** No storage account keys or Cosmos DB keys exposed  
✅ **Azure AD Integration:** All access via managed identities or Azure AD users  
✅ **Least Privilege:** Security group granted only necessary permissions

### Network Security

⚠️ **Current:** Public endpoints enabled (suitable for dev/test)  
✅ **Production Recommendation:** Enable private endpoints and virtual network integration

To enable private endpoints (advanced):

1. Create a Virtual Network
2. Add private endpoint for Storage Account (blob service)
3. Add private endpoint for Cosmos DB
4. Update network rules to deny public access

### Data Protection

✅ **Encryption at Rest:** All data encrypted using Microsoft-managed keys  
✅ **Encryption in Transit:** TLS 1.2 minimum enforced  
✅ **Soft Delete:** 7-day retention for accidental deletion recovery

### Compliance

✅ **GDPR:** Data residency enforced (deploy to EU regions if required)  
✅ **Audit Logs:** Azure Activity Log tracks all resource changes  
✅ **Access Reviews:** Regularly review security group membership

## 🔐 RBAC Automation

The Sample Project deployment workflows (`deploy-new-project-bicep.yml` and `deploy-new-project-terraform.yml`) **automatically configure RBAC** role assignments between AI Foundry and AI Search services, eliminating manual configuration steps documented in platform infrastructure READMEs.

### Automated Role Assignments

The following roles are **automatically assigned** during Sample Project deployment:

| Source Resource | Target Resource | Role                          | Purpose                                                          |
| --------------- | --------------- | ----------------------------- | ---------------------------------------------------------------- |
| AI Foundry      | AI Search       | Search Index Data Contributor | Allows AI Foundry to read/write search indexes for RAG scenarios |
| AI Foundry      | AI Search       | Search Service Contributor    | Allows AI Foundry to manage AI Search service configuration      |

### Configurable Toggle

RBAC deployment is controlled via workflow input parameter:

- **Parameter Name:** `deploy_ai_foundry_rbac`
- **Type:** Boolean
- **Default:** `true` (enabled)
- **Location:** `.github/workflows/deploy-new-project-bicep.yml` (lines 104-108)

**When to Disable:**

You may set `deploy_ai_foundry_rbac: false` in these scenarios:

1. **Identity Polling Failures:** Azure managed identity propagation delays (typically 5-15 minutes) may cause transient failures
2. **Multi-Stage Deployment:** Deploy infrastructure first, configure RBAC in a separate targeted run after identity propagation
3. **Manual RBAC Management:** Organizational policy requires manual role assignment approval via Azure Portal

### Graceful Degradation

The workflow implements **graceful degradation** to prevent deployment blocking:

- **continue-on-error: true** - Workflow continues even if RBAC deployment fails
- **Detailed Error Messages** - Logs provide specific failure reasons (identity not found, API errors, permission denied)
- **Manual Remediation Guidance** - On failure, workflow prints manual steps:
  ```
  ⚠️  WARNING: RBAC assignment failed but workflow will continue.
  You can manually assign the following roles in Azure Portal:
     1. Search Index Data Contributor (AI Foundry → AI Search)
     2. Search Service Contributor (AI Foundry → AI Search)
  Or re-run this workflow after Azure identity propagation completes (typically 5-15 minutes).
  ```

### Implementation Details

**Bicep Module:** `infrastructure/modules/ai-foundry-rbac.bicep`

- References existing AI Foundry Cognitive Services account
- References existing AI Search service
- Conditional deployment based on `deployRbacAssignments` parameter
- GUID-based role assignment names for idempotency
- Sequential assignment to avoid RBAC throttling

**Terraform Module:** (TBD - Future implementation)

### Deployment Status Reporting

The workflow summary shows RBAC deployment status:

**Success:**

```
## AI Foundry RBAC Assignments
- Status: ✅ Successfully deployed
- AI Foundry Principal ID: 12345678-1234-1234-1234-123456789012
- Roles Assigned:
  - Search Index Data Contributor (AI Foundry → AI Search)
  - Search Service Contributor (AI Foundry → AI Search)
```

**Failure:**

```
## AI Foundry RBAC Assignments
- Status: ❌ Deployment failed (see logs for details)
- Manual Action Required:
  1. Assign 'Search Index Data Contributor' role (AI Foundry → AI Search)
  2. Assign 'Search Service Contributor' role (AI Foundry → AI Search)
```

### Troubleshooting RBAC Deployment

**Issue:** RBAC deployment fails with "Principal not found"

**Cause:** AI Foundry managed identity not yet propagated to Azure AD (takes 5-15 minutes)

**Solution:**

1. Wait 10-15 minutes for identity propagation
2. Re-run workflow with `deploy_ai_foundry_rbac: true`
3. OR assign roles manually via Azure Portal

**Issue:** RBAC deployment fails with "Insufficient permissions"

**Cause:** GitHub service principal lacks permission to assign roles

**Solution:**

1. Verify service principal has "User Access Administrator" or "Owner" role on target resource group
2. Re-run workflow after permission correction

**Issue:** Workflow succeeds but agents cannot access AI Search

**Cause:** RBAC deployment was skipped or failed silently

**Solution:**

1. Check workflow summary for RBAC status
2. Manually verify role assignments in Azure Portal (AI Search → Access Control (IAM) → Role assignments)
3. Re-run workflow with `deploy_ai_foundry_rbac: true` to retry RBAC deployment

### Related Documentation

- **Feasibility Analysis:** `ai-landing-zone/docs/AI_FOUNDRY_RBAC_TOGGLE_FEASIBILITY.md`
- **Platform Manual Steps (Baseline):** `platform/infra-as-code-baseline/README.md` (Step 4)
- **Platform Manual Steps (Standard):** `platform/infra-as-code-standard/README.md` (Step 3)

## 🔍 Advanced Pre-Deployment Validation

The Sample Project deployment workflows include **comprehensive pre-deployment validation** that runs before infrastructure deployment, ensuring all required Azure services and SKUs are available in the target region. This **fail-fast** approach prevents deployment failures and saves time and costs.

### Validation Categories

The `validate-advanced-requirements` workflow job performs validation across **4 critical areas**:

#### 1️⃣ Region Support Verification

Validates that all required Azure services are available in the target deployment region:

| Service                      | Validation Type | Impact if Unavailable            |
| ---------------------------- | --------------- | -------------------------------- |
| Azure AI Foundry (Cognitive) | **Critical**    | ❌ Deployment blocked            |
| Azure AI Search              | Warning         | ⚠️ Deployment continues          |
| Cosmos DB                    | **Critical**    | ❌ Deployment blocked            |
| Container Apps (for MCP)     | Warning         | ⚠️ MCP deployment may be limited |

**How it works:**

- Queries Azure provider namespace (`Microsoft.CognitiveServices`, `Microsoft.Search`, `Microsoft.DocumentDB`, `Microsoft.App`)
- Validates service availability in selected region using `az provider show`
- Fails deployment if critical services unavailable
- Continues with warnings for optional services

#### 2️⃣ Subscription Quota Validation

Prevents deployment failures from quota exhaustion:

| Resource Type      | Quota Limit             | Warning Threshold | Impact                 |
| ------------------ | ----------------------- | ----------------- | ---------------------- |
| Cognitive Services | 200/subscription        | 180 (90%)         | ⚠️ Warns if near limit |
| Storage Accounts   | 250/region/subscription | 230 (92%)         | ⚠️ Warns if near limit |

**How it works:**

- Counts existing resources in target subscription/region
- Compares against Azure platform quota limits
- Warns if approaching quota limits (allows deployment to continue)
- Helps prevent quota-related deployment failures

#### 3️⃣ Service-Specific SKU Availability

Validates premium feature availability in the target region:

- **AI Search Standard SKU:** Required for private endpoints and premium features
- Region-specific SKU catalog queried using `az search service list-skus`
- Warnings issued if premium SKUs unavailable (may impact production features)

#### 4️⃣ DNS Zone Conflict Detection

Scans for existing Private DNS zones across the subscription:

**Zones Checked:**

- `privatelink.openai.azure.com` (Azure OpenAI)
- `privatelink.cognitiveservices.azure.com` (Cognitive Services)
- `privatelink.search.windows.net` (AI Search)
- `privatelink.documents.azure.com` (Cosmos DB)
- `privatelink.blob.core.windows.net` (Storage - Blob)
- `privatelink.dfs.core.windows.net` (Storage - ADLS Gen2)

**How it works:**

- Scans subscription for existing DNS zones using `az network private-dns zone list`
- Reports cross-resource-group DNS zones (informational)
- **Auto-import logic** in deployment handles zone conflicts gracefully
- Warnings don't block deployment (zones will be linked to VNETs)

### Workflow Integration

The validation job integrates seamlessly into the deployment workflow:

```yaml
validate-advanced-requirements:
  runs-on: ubuntu-latest
  needs: resource-discovery
  outputs:
    validation_passed: true/false # Gates deployment
    validation_errors: "..." # Critical errors
    validation_warnings: "..." # Informational warnings
```

**Deployment Gating:**

- `deploy-infrastructure` job **depends on** `validate-advanced-requirements`
- Infrastructure deployment **only runs if** `validation_passed=true`
- Fail-fast: Validation failures stop workflow before expensive operations
- Clear error messages guide users to choose supported Azure regions

### Validation Summary in Workflow

After validation completes, the workflow summary displays detailed results:

**Example - Validation Passed:**

```
## Pre-Deployment Validation Results
✅ All critical validations passed

### Service Availability in eastus
- ✅ Azure AI Foundry (Cognitive Services)
- ✅ Azure AI Search
- ✅ Cosmos DB
- ✅ Container Apps (for MCP servers)

### ⚠️ Validation Warnings
180 of 200 Cognitive Services accounts used (near quota limit)
2 DNS zones exist (auto-import enabled)
```

**Example - Validation Failed:**

```
## Pre-Deployment Validation Results
❌ Validation failed - deployment blocked

### Critical Errors
Azure AI Foundry not supported in region; Cosmos DB not supported in region;

Action Required: Choose a different Azure region that supports all required services,
or contact Azure support to enable services in westcentralus
```

### Troubleshooting Validation Failures

**Issue:** "Azure AI Foundry not supported in region"

**Cause:** Selected region doesn't have Azure OpenAI / Cognitive Services

**Solution:**

1. Choose a different region (eastus, westus2, westeurope recommended)
2. Verify region support: https://azure.microsoft.com/global-infrastructure/services/?products=cognitive-services
3. Contact Azure support to request service enablement (enterprise customers)

**Issue:** "Cosmos DB not supported in region"

**Cause:** Selected region doesn't have Cosmos DB service

**Solution:**

1. Choose a different region - Cosmos DB is available in most Azure regions
2. Verify region support: https://azure.microsoft.com/global-infrastructure/services/?products=cosmos-db

**Issue:** "Near Storage Account quota limit" warning

**Cause:** Subscription approaching 250 storage accounts per region limit

**Solution:**

1. Delete unused storage accounts in the region
2. Deploy to a different region
3. Request quota increase: https://docs.microsoft.com/azure/azure-portal/supportability/regional-quota-requests

**Issue:** "Container Apps not available" warning

**Cause:** Container Apps service not available in selected region

**Impact:** MCP server deployment may fail or be limited

**Solution:**

1. For production: AI Landing Zone region must support Container Apps (region is auto-discovered)
2. For dev/test: Deploy without MCP servers (`mcp_servers: "none"` or `mcp_servers: ""`)
3. Verify region support: https://azure.microsoft.com/global-infrastructure/services/?products=container-apps

### Benefits of Advanced Validation

✅ **Fail-Fast:** Stops deployment before expensive operations if region unsupported  
✅ **Cost Savings:** Prevents partial deployments that need manual cleanup  
✅ **Clear Guidance:** Actionable error messages with remediation steps  
✅ **Service Matrix:** Visual availability status (✅/❌/⚠️) for all services  
✅ **Quota Awareness:** Early warnings prevent quota-related failures  
✅ **Multi-Region Support:** Helps users choose correct Azure region upfront

### Implementation Details

**Bicep Workflow:** `.github/workflows/deploy-new-project-bicep.yml` (lines 312-475)  
**Terraform Workflow:** Coming soon (parity with Bicep implementation)

**Design Pattern:**

- Runs before infrastructure deployment (fail-fast)
- Uses Azure provider namespace queries (no resource provisioning)
- Graceful degradation: Warnings don't block deployment
- Comprehensive reporting in workflow summary
- Outputs individual service availability flags for downstream jobs

### Related Documentation

- **Requirements:** `AI_Landing_Zone_Requirements.instructions.md` (lines 23-25)
- **Implementation Notes:** `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` (Session 6 Part 5)

## 🔒 Security Scanning & IaC Analysis

The Sample Project deployment workflows include **automated security scanning** that analyzes infrastructure code for security vulnerabilities, misconfigurations, and exposed secrets. Security scanning runs in parallel with validation jobs and provides comprehensive security assessment without blocking deployments.

### Security Scanning Categories

The `security-scanning` workflow job performs analysis across **3 critical security areas**:

#### 1️⃣ Checkov IaC Security Analysis

**Bridgecrew Checkov** scans Bicep templates against 500+ security best practices, CIS benchmarks, and compliance policies:

| Check Category           | Examples                                             |
| ------------------------ | ---------------------------------------------------- |
| **Access Control**       | RBAC configured, no public access, least privilege   |
| **Encryption**           | Encryption at rest/transit, TLS 1.2+, managed keys   |
| **Network Security**     | Private endpoints, NSG rules, firewall enabled       |
| **Logging & Monitoring** | Diagnostic settings, audit logs, retention policies  |
| **Compliance**           | CIS Azure benchmarks, NIST, GDPR, HIPAA requirements |

**How it works:**

```bash
checkov --directory infrastructure/ \
  --framework bicep \
  --output json \
  --compact --quiet
```

**Results:**

- ✅ Passed checks count
- ❌ Failed checks count with check IDs and file paths
- ⏭️ Skipped checks count
- JSON artifact with full detailed findings (30-day retention)

**Example findings:**

```
Failed Checks Summary:
- [CKV_AZURE_35] Ensure storage account encryption with customer-managed keys in main.bicep
- [CKV_AZURE_109] Ensure storage account uses private endpoints in modules/storage.bicep
- [CKV_AZURE_140] Ensure Cosmos DB has local authentication disabled in modules/cosmos.bicep
```

#### 2️⃣ Bicep Linting

**Native Bicep compiler linting** validates code quality and best practices:

| Validation Type    | Checks                                                    |
| ------------------ | --------------------------------------------------------- |
| **Syntax Errors**  | Compilation errors, invalid resource definitions          |
| **API Versions**   | Deprecated API versions, outdated resource schemas        |
| **Best Practices** | Parameterization, naming conventions, resource references |
| **Code Quality**   | Unused parameters, missing required properties            |

**How it works:**

```bash
az bicep build --file {file}.bicep  # Runs on each .bicep file
```

**Results:**

- Files with errors (blocks deployment recommendation)
- Files with warnings (informational)
- Detailed error messages with line numbers

**Example findings:**

```
❌ Lint errors in modules/storage.bicep:
  Error BCP073: The property "kind" is read-only (line 45)
  Warning BCP081: Resource type "Microsoft.Storage/storageAccounts@2019-06-01" is deprecated
```

#### 3️⃣ Secret Detection

**Pattern-based scanning** detects exposed secrets and credentials in IaC files:

| Secret Type             | Pattern Examples                                            |
| ----------------------- | ----------------------------------------------------------- |
| **Generic Credentials** | password=, api_key=, secret=, token=, connectionstring=     |
| **Cloud Provider Keys** | AWS Access Keys (AKIA...), Google API Keys (AIza...)        |
| **Azure Credentials**   | DefaultEndpointsProtocol, AccountKey, SharedAccessSignature |

**How it works:**

```bash
grep -rniE "password\s*=\s*['\"][^'\"]{8,}" infrastructure/ \
  --include="*.bicep" --include="*.json" --include="*.yml"
```

**Results:**

- Pattern match count (0 = passed)
- Matched patterns with file paths (first 5 per pattern)
- Recommendations: Use GitHub Secrets or Azure Key Vault

**Example findings:**

```
⚠️ Potential secret pattern found: api_key=
modules/config.json:15: "api_key": "sk-1234567890abcdef"

⚠️ Potential Azure credentials found
parameters/dev.json:8: "DefaultEndpointsProtocol=https;AccountKey=..."
```

### Workflow Integration

Security scanning runs **in parallel** with validation jobs (non-blocking):

```yaml
security-scanning:
  runs-on: ubuntu-latest
  needs: detect-project-type
  outputs:
    checkov_passed: true/false
    bicep_lint_passed: true/false
    secret_scan_passed: true/false
    security_findings: { count }
```

**Design Decisions:**

- **Non-Blocking:** Scans don't stop deployment (warnings/advisories)
- **Parallel Execution:** Runs alongside validation for faster feedback
- **Continue on Error:** All scan steps use `continue-on-error: true`
- **Graceful Degradation:** Missing tools don't fail the workflow

### Security Summary in Workflow

After scanning completes, the workflow summary displays results:

**Example - All Passed:**

```
## 🔒 Security Scanning Results
### Scan Results
- ✅ Checkov IaC Security Analysis: Passed
- ✅ Bicep Linting: Passed
- ✅ Secret Detection: No secrets exposed

✅ Overall Security Status: All security scans passed
```

**Example - Findings Detected:**

```
## 🔒 Security Scanning Results
### Scan Results
- ⚠️ Checkov IaC Security Analysis: 5 issues found
- ❌ Bicep Linting: 2 errors found
- ✅ Secret Detection: No secrets exposed

⚠️ Overall Security Status: 7 findings detected

**Action Required:**
1. Review security findings in the security-scanning job logs
2. Download Checkov results artifact for detailed analysis
3. Address critical/high severity findings before production deployment
```

### Artifacts & Detailed Analysis

**Checkov Results Artifact:**

- Name: `checkov-security-results`
- Retention: 30 days
- Format: JSON (machine-readable)
- Location: Workflow run artifacts tab

**Download and analyze:**

```bash
# Download artifact from GitHub Actions UI
unzip checkov-security-results.zip

# View results
cat results_json.json | jq '.results.failed_checks[] | {
  check: .check_id,
  severity: .severity,
  file: .file_path,
  description: .check_name
}'
```

### Troubleshooting Security Findings

**Issue:** Checkov reports "Storage account encryption with customer-managed keys"

**Severity:** Medium

**Impact:** Data encrypted with Microsoft-managed keys (still secure)

**Solution (for production):**

1. Create Azure Key Vault with managed identity access
2. Generate customer-managed key (CMK) in Key Vault
3. Update storage.bicep to reference CMK:

```bicep
encryption: {
  services: { blob: { enabled: true } }
  keySource: 'Microsoft.Keyvault'
  keyvaultproperties: {
    keyname: 'storage-cmk'
    keyvaulturi: keyVaultUri
  }
}
```

**Issue:** Bicep lint reports "Deprecated API version"

**Severity:** Warning

**Impact:** Resource may lack latest features or security improvements

**Solution:**

1. Check latest API version: https://learn.microsoft.com/azure/templates/
2. Update resource definition:

```bicep
resource storage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  // Latest stable API version
}
```

**Issue:** Secret detection reports "api_key" pattern match

**Severity:** High (if actual secret)

**Impact:** Credential exposure if committed to repository

**Solution:**

1. **Remove secret from code immediately**
2. Rotate the compromised credential
3. Use GitHub Secrets:

```yaml
# In workflow
env:
  API_KEY: ${{ secrets.API_KEY }}
```

4. Or use Azure Key Vault:

```bicep
resource keyVault 'Microsoft.KeyVault/vaults@2023-02-01' existing = {
  name: keyVaultName
}

resource secret 'Microsoft.KeyVault/vaults/secrets@2023-02-01' existing = {
  parent: keyVault
  name: 'api-key'
}
```

**Issue:** Many Checkov failures for dev/test environment

**Severity:** Low (acceptable for non-production)

**Impact:** Security posture lower than production standards

**Solution:**

- **Dev/Test:** Document accepted risks, focus on critical/high findings
- **Production:** Address all critical and high severity findings
- **Compliance:** Enable private endpoints, customer-managed keys, audit logging

### Security Best Practices

✅ **Critical/High Findings:** Always address before production deployment  
✅ **Medium Findings:** Evaluate risk vs. effort, prioritize for production  
✅ **Low Findings:** Acceptable technical debt for dev/test, document decisions  
✅ **Secret Detection:** Never commit secrets, always use secret management  
✅ **Bicep Lint Errors:** Fix all errors, warnings can be deferred  
✅ **Regular Scans:** Run security scanning on every deployment  
✅ **Artifact Analysis:** Download Checkov JSON for detailed remediation planning

### Implementation Details

**Bicep Workflow:** `.github/workflows/deploy-new-project-bicep.yml` (lines 1003-1253)  
**Terraform Workflow:** Coming soon (parity with Bicep implementation)

**Design Pattern:**

- Runs after project type detection (no dependencies on validation/deployment)
- Parallel execution with other validation jobs
- Results displayed in summary (always, even if scans skipped/failed)
- Non-blocking: Deployment proceeds with security advisories

### Benefits

✅ **Automated Security:** No manual security reviews needed for common issues  
✅ **Shift-Left Security:** Find issues before deployment, not in production  
✅ **Compliance Ready:** CIS benchmarks, NIST, GDPR, HIPAA checks built-in  
✅ **Cost Savings:** Prevent misconfigurations that lead to security incidents  
✅ **Audit Trail:** Artifacts provide evidence of security scanning  
✅ **Educational:** Learn security best practices from check descriptions

### Related Documentation

- **Checkov Documentation:** https://www.checkov.io/
- **Azure Bicep Best Practices:** https://learn.microsoft.com/azure/azure-resource-manager/bicep/best-practices
- **CIS Azure Benchmarks:** https://www.cisecurity.org/benchmark/azure
- **Implementation Notes:** `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` (Session 6 Part 5)

## 📚 Additional Resources

- [Azure Bicep Documentation](https://docs.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure Storage Documentation](https://docs.microsoft.com/en-us/azure/storage/)
- [Cosmos DB Documentation](https://docs.microsoft.com/en-us/azure/cosmos-db/)
- [Azure RBAC Documentation](https://docs.microsoft.com/en-us/azure/role-based-access-control/)
- [Sample Agent README (Python)](../samples/hello-world-python/README.md)
- [Sample Agent README (.NET)](../samples/hello-world-dotnet/README.md)

## 🤝 Support

If you encounter issues:

1. Check the [Troubleshooting](#troubleshooting) section
2. Review [Azure Service Health](https://status.azure.com/)
3. Open an issue in this repository with:
   - Error message (full output)
   - Parameter file (redact sensitive values)
   - Deployment name and resource group
   - Azure CLI and Bicep versions

---

**Happy Deploying! 🚀**
