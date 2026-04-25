# Azure CLI Integration Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 20 minutes  
**Difficulty Level:** ⭐⭐ Beginner (step-by-step instructions)

## Overview

**What is Azure CLI?**  
Azure CLI (Command Line Interface) is a tool that lets you control Azure services by typing commands instead of clicking through websites. It's like having a remote control for all your Azure resources.

**Why Use Commands Instead of the Portal?**

1. **Faster** - Type one command instead of clicking through 10 web pages
2. **Repeatable** - Save commands to run the same tasks again later
3. **Automatable** - Put commands in scripts to run automatically
4. **Professional** - Most Azure documentation uses CLI commands

**Real-World Example:**  
Instead of:

1. Opening browser → Logging into Azure Portal → Finding your resource → Clicking through menus → Copying the connection string

You type one command:

```bash
az cognitiveservices account keys list --name myresource --resource-group mygroup
```

And get the answer instantly!

**What You'll Learn:**

- 🔧 **Install Azure CLI** - Get the tools on your computer (10 minutes)
- 🔐 **Login to Azure** - Connect CLI to your Azure account
- 🤖 **Manage AI Resources** - Commands to view and control AI services
- 🚀 **Deploy Faster** - Use Azure Developer CLI for one-command deployments
- 📦 **Practical Scripts** - Copy-paste examples for common tasks
- 🔍 **Fix Problems** - Solutions when things don't work

**📚 Glossary of Terms:**

- **CLI (Command Line Interface)** - A text-based way to give commands to programs
- **Terminal/Shell** - The window where you type CLI commands
- **Azure CLI (az)** - Microsoft's official tool for managing Azure
- **azd (Azure Developer CLI)** - Newer tool designed for deploying apps quickly
- **Authentication** - Proving who you are (logging in)
- **Resource Group** - A folder in Azure that contains related resources
- **Subscription** - Your Azure account (like a billing account)
- **Service Principal** - A non-human identity for automated scripts

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Azure CLI Installation](#azure-cli-installation)
3. [Azure CLI Authentication](#azure-cli-authentication)
4. [AI Foundry Commands](#ai-foundry-commands)
5. [Azure Developer CLI (azd)](#azure-developer-cli-azd)
6. [Common Workflows](#common-workflows)
7. [Advanced Topics](#advanced-topics)
8. [Troubleshooting](#troubleshooting)
9. [Next Steps](#next-steps)

---

## Prerequisites

Before starting, ensure you have:

- **Azure Subscription** with appropriate permissions
- **PowerShell 7+** (Windows) or **Bash** (macOS/Linux)
- **Administrator/sudo access** for installation
- **Internet connection** for downloading installers

---

## Azure CLI Installation

### Windows Installation

**Method 1: Using winget (Recommended)**

```powershell
# Install Azure CLI
winget install Microsoft.AzureCLI

# Verify installation
az --version
```

**Method 2: Using MSI Installer**

1. Download from: https://aka.ms/installazurecliwindows
2. Run the installer
3. Follow installation wizard
4. Restart terminal
5. Verify: `az --version`

**Method 3: Using PowerShell Script**

```powershell
# Run as Administrator
Invoke-WebRequest -Uri https://aka.ms/installazurecliwindows -OutFile .\AzureCLI.msi
Start-Process msiexec.exe -Wait -ArgumentList '/I AzureCLI.msi /quiet'
Remove-Item .\AzureCLI.msi
```

### macOS Installation

**Method 1: Using Homebrew (Recommended)**

```bash
# Install Azure CLI
brew update
brew install azure-cli

# Verify installation
az --version
```

**Method 2: Using Installation Script**

```bash
# Download and run installer
curl -L https://aka.ms/InstallAzureCli | bash

# Restart shell
exec -l $SHELL

# Verify
az --version
```

### Linux Installation

**Method 1: Using APT (Debian/Ubuntu)**

```bash
# Install prerequisites
sudo apt-get update
sudo apt-get install ca-certificates curl apt-transport-https lsb-release gnupg

# Add Microsoft repository
curl -sL https://packages.microsoft.com/keys/microsoft.asc | \
    gpg --dearmor | \
    sudo tee /etc/apt/trusted.gpg.d/microsoft.gpg > /dev/null

echo "deb [arch=amd64] https://packages.microsoft.com/repos/azure-cli/ $(lsb_release -cs) main" | \
    sudo tee /etc/apt/sources.list.d/azure-cli.list

# Install Azure CLI
sudo apt-get update
sudo apt-get install azure-cli

# Verify
az --version
```

**Method 2: Using YUM/DNF (RHEL/CentOS/Fedora)**

```bash
# Import Microsoft repository key
sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc

# Add repository
sudo sh -c 'echo -e "[azure-cli]
name=Azure CLI
baseurl=https://packages.microsoft.com/yumrepos/azure-cli
enabled=1
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc" > /etc/yum.repos.d/azure-cli.repo'

# Install (use dnf on Fedora)
sudo yum install azure-cli

# Verify
az --version
```

### Verify Installation

```bash
# Check version
az --version

# Expected output includes:
# azure-cli                         2.55.0
# core                              2.55.0
# telemetry                         1.1.0

# Check available commands
az --help

# Update to latest version
az upgrade
```

---

## Azure CLI Authentication

### Method 1: Interactive Login (Recommended for Development)

```bash
# Login with browser authentication
az login

# Login and select specific subscription
az login --use-device-code

# Login to specific tenant
az login --tenant <TENANT_ID>

# Verify logged-in account
az account show

# List all subscriptions
az account list --output table
```

**Expected Output:**

```
Name                     SubscriptionId                        TenantId
-----------------------  ------------------------------------  ------------------------------------
Visual Studio Enterprise  12345678-1234-1234-1234-123456789012  87654321-4321-4321-4321-210987654321
```

### Method 2: Service Principal (CI/CD Pipelines)

```bash
# Create service principal
az ad sp create-for-rbac --name "ai-agent-cicd" \
  --role "Contributor" \
  --scopes /subscriptions/<SUBSCRIPTION_ID>

# Output includes:
# {
#   "appId": "12345678-1234-1234-1234-123456789012",
#   "displayName": "ai-agent-cicd",
#   "password": "<CLIENT_SECRET>",
#   "tenant": "87654321-4321-4321-4321-210987654321"
# }

# Login with service principal
az login --service-principal \
  --username <APP_ID> \
  --password <CLIENT_SECRET> \
  --tenant <TENANT_ID>
```

**Store credentials securely:**

```bash
# Linux/macOS - Add to .env
export AZURE_CLIENT_ID="<APP_ID>"
export AZURE_CLIENT_SECRET="<CLIENT_SECRET>"
export AZURE_TENANT_ID="<TENANT_ID>"

# Windows PowerShell
$env:AZURE_CLIENT_ID="<APP_ID>"
$env:AZURE_CLIENT_SECRET="<CLIENT_SECRET>"
$env:AZURE_TENANT_ID="<TENANT_ID>"
```

### Method 3: Managed Identity (Azure Resources)

```bash
# Login with system-assigned managed identity
az login --identity

# Login with user-assigned managed identity
az login --identity --username <CLIENT_ID>

# Verify identity
az account show
```

### Set Active Subscription

```bash
# Set default subscription
az account set --subscription <SUBSCRIPTION_ID_or_NAME>

# Verify
az account show --query "{Name:name, SubscriptionId:id, TenantId:tenantId}" --output table
```

---

## AI Foundry Commands

### Install AI Foundry Extension

```bash
# Install extension
az extension add --name ai-foundry --allow-preview

# Or update if already installed
az extension update --name ai-foundry

# Verify installation
az extension list --output table | grep ai-foundry
```

### List AI Foundry Resources

```bash
# List all AI Foundry resources in subscription
az cognitiveservices account list --query "[?kind=='AIFoundry']" --output table

# List in specific resource group
az cognitiveservices account list \
  --resource-group <RESOURCE_GROUP> \
  --query "[?kind=='AIFoundry']" \
  --output table

# Get specific AI Foundry resource details
az cognitiveservices account show \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP>
```

### Get AI Foundry Connection Information

```bash
# Get endpoint
az cognitiveservices account show \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --query "properties.endpoint" --output tsv

# Get API keys
az cognitiveservices account keys list \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --query "{Key1:key1, Key2:key2}" --output table

# Get resource ID
az cognitiveservices account show \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --query "id" --output tsv
```

### Manage Model Deployments

```bash
# List deployed models
az cognitiveservices account deployment list \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --output table

# Get deployment details
az cognitiveservices account deployment show \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --deployment-name <DEPLOYMENT_NAME>

# Create model deployment
az cognitiveservices account deployment create \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --deployment-name gpt-4o-deployment \
  --model-name gpt-4o \
  --model-version "2024-05-13" \
  --sku-capacity 10 \
  --sku-name "Standard"

# Delete deployment
az cognitiveservices account deployment delete \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --deployment-name <DEPLOYMENT_NAME>
```

### Query Available Models

```bash
# List available models for AI Foundry
az cognitiveservices account list-models \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --query "[].{Name:name, Version:version, Capabilities:capabilities}" \
  --output table

# Check if specific model is available
az cognitiveservices account list-models \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --query "[?name=='gpt-4o'].{Name:name, Version:version}" \
  --output table

# Get embedding models
az cognitiveservices account list-models \
  --name <AI_FOUNDRY_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --query "[?contains(name, 'embedding')].{Name:name, Version:version}" \
  --output table
```

### Monitor and Diagnostics

```bash
# Get diagnostic settings
az monitor diagnostic-settings list \
  --resource <AI_FOUNDRY_RESOURCE_ID>

# Create diagnostic setting for Application Insights
az monitor diagnostic-settings create \
  --name ai-foundry-diagnostics \
  --resource <AI_FOUNDRY_RESOURCE_ID> \
  --workspace <LOG_ANALYTICS_WORKSPACE_ID> \
  --logs '[{"category": "Audit", "enabled": true}]' \
  --metrics '[{"category": "AllMetrics", "enabled": true}]'

# View metrics
az monitor metrics list \
  --resource <AI_FOUNDRY_RESOURCE_ID> \
  --metric "TotalCalls" \
  --start-time 2025-11-26T00:00:00Z \
  --end-time 2025-11-26T23:59:59Z \
  --interval PT1H
```

### Storage Account Commands (for Agent Data)

```bash
# Get storage connection string
az storage account show-connection-string \
  --name <STORAGE_ACCOUNT_NAME> \
  --resource-group <RESOURCE_GROUP> \
  --query "connectionString" --output tsv

# List containers
az storage container list \
  --account-name <STORAGE_ACCOUNT_NAME> \
  --output table

# Create container
az storage container create \
  --name agent-data \
  --account-name <STORAGE_ACCOUNT_NAME>

# Upload file to blob
az storage blob upload \
  --account-name <STORAGE_ACCOUNT_NAME> \
  --container-name agent-data \
  --name document.pdf \
  --file ./local-document.pdf

# List blobs
az storage blob list \
  --account-name <STORAGE_ACCOUNT_NAME> \
  --container-name agent-data \
  --output table
```

### Cosmos DB Commands (for Agent State)

```bash
# Get Cosmos DB connection string
az cosmosdb keys list \
  --name <COSMOS_DB_ACCOUNT> \
  --resource-group <RESOURCE_GROUP> \
  --type connection-strings \
  --query "connectionStrings[0].connectionString" --output tsv

# List databases
az cosmosdb sql database list \
  --account-name <COSMOS_DB_ACCOUNT> \
  --resource-group <RESOURCE_GROUP> \
  --output table

# List containers
az cosmosdb sql container list \
  --account-name <COSMOS_DB_ACCOUNT> \
  --resource-group <RESOURCE_GROUP> \
  --database-name <DATABASE_NAME> \
  --output table

# Create container
az cosmosdb sql container create \
  --account-name <COSMOS_DB_ACCOUNT> \
  --resource-group <RESOURCE_GROUP> \
  --database-name <DATABASE_NAME> \
  --name agent-state \
  --partition-key-path "/agentId" \
  --throughput 400
```

---

## Azure Developer CLI (azd)

### Install azd

**Windows:**

```powershell
# Using winget
winget install Microsoft.Azd

# Or using PowerShell script
powershell -ex AllSigned -c "Invoke-RestMethod 'https://aka.ms/install-azd.ps1' | Invoke-Expression"
```

**macOS:**

```bash
# Using Homebrew
brew tap azure/azd
brew install azd
```

**Linux:**

```bash
# Using installation script
curl -fsSL https://aka.ms/install-azd.sh | bash
```

**Verify Installation:**

```bash
azd version
```

### Initialize New Project

```bash
# Initialize from template
azd init --template ai-agent-starter

# Or initialize in existing directory
azd init

# Follow interactive prompts to configure:
# - Environment name
# - Azure subscription
# - Region
```

### Authentication

```bash
# Login to Azure
azd auth login

# Login with specific tenant
azd auth login --tenant-id <TENANT_ID>

# Check login status
azd auth login --check-status
```

### Provision Infrastructure

```bash
# Provision all resources defined in infra/
azd provision

# Provision with specific environment
azd provision --environment production

# Preview changes before provisioning
azd provision --preview
```

### Deploy Application

```bash
# Deploy application code
azd deploy

# Deploy specific service
azd deploy <SERVICE_NAME>

# Deploy and provision (full deployment)
azd up
```

### Manage Environments

```bash
# List environments
azd env list

# Create new environment
azd env new staging

# Set environment values
azd env set AZURE_LOCATION eastus2
azd env set AI_FOUNDRY_MODEL_NAME gpt-4o

# View environment values
azd env get-values

# Refresh environment configuration
azd env refresh
```

### Monitor and Logs

```bash
# Open Azure Portal for environment
azd monitor

# View application logs
azd monitor --logs

# Open Application Insights
azd monitor --overview
```

---

## Common Workflows

### Workflow 1: Setup New Developer Environment

```bash
#!/bin/bash
# setup-dev-environment.sh

set -e

echo "🚀 Setting up Azure development environment..."

# 1. Login to Azure
echo "Step 1: Authenticating..."
az login

# 2. Set subscription
SUBSCRIPTION_ID="<YOUR_SUBSCRIPTION_ID>"
az account set --subscription $SUBSCRIPTION_ID
echo "✓ Subscription set to: $(az account show --query name -o tsv)"

# 3. Get AI Foundry connection info
RESOURCE_GROUP="rg-ai-landing-zone"
AI_FOUNDRY_NAME="ai-foundry-instance"

echo "Step 2: Retrieving AI Foundry connection information..."
ENDPOINT=$(az cognitiveservices account show \
  --name $AI_FOUNDRY_NAME \
  --resource-group $RESOURCE_GROUP \
  --query "properties.endpoint" -o tsv)

API_KEY=$(az cognitiveservices account keys list \
  --name $AI_FOUNDRY_NAME \
  --resource-group $RESOURCE_GROUP \
  --query "key1" -o tsv)

echo "✓ AI Foundry endpoint: $ENDPOINT"

# 4. Get Storage connection string
STORAGE_ACCOUNT="staifoundry"
echo "Step 3: Retrieving Storage connection string..."
STORAGE_CONNECTION=$(az storage account show-connection-string \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --query "connectionString" -o tsv)

echo "✓ Storage account configured"

# 5. Get Cosmos DB connection string
COSMOS_ACCOUNT="cosmos-ai-foundry"
echo "Step 4: Retrieving Cosmos DB connection string..."
COSMOS_CONNECTION=$(az cosmosdb keys list \
  --name $COSMOS_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --type connection-strings \
  --query "connectionStrings[0].connectionString" -o tsv)

echo "✓ Cosmos DB configured"

# 6. Get Application Insights connection string
APP_INSIGHTS="appi-ai-foundry"
echo "Step 5: Retrieving Application Insights connection string..."
APPINSIGHTS_CONNECTION=$(az monitor app-insights component show \
  --app $APP_INSIGHTS \
  --resource-group $RESOURCE_GROUP \
  --query "connectionString" -o tsv)

echo "✓ Application Insights configured"

# 7. Create .env file
echo "Step 6: Creating .env file..."
cat > .env << EOF
# Azure Configuration
AZURE_SUBSCRIPTION_ID=$SUBSCRIPTION_ID
AZURE_RESOURCE_GROUP=$RESOURCE_GROUP

# Azure AI Foundry
AZURE_AI_FOUNDRY_ENDPOINT=$ENDPOINT
AZURE_AI_FOUNDRY_API_KEY=$API_KEY

# Storage Account
AZURE_STORAGE_CONNECTION_STRING=$STORAGE_CONNECTION

# Cosmos DB
AZURE_COSMOS_CONNECTION_STRING=$COSMOS_CONNECTION

# Application Insights
AZURE_APP_INSIGHTS_CONNECTION_STRING=$APPINSIGHTS_CONNECTION

# Local Development
FOUNDRY_LOCAL_ENABLED=false
LOG_LEVEL=INFO
EOF

echo "✓ .env file created successfully"
echo ""
echo "✅ Environment setup complete!"
echo "⚠️  IMPORTANT: Keep your .env file secure and never commit it to Git"
```

### Workflow 2: Deploy Model to AI Foundry

```bash
#!/bin/bash
# deploy-model.sh

RESOURCE_GROUP="rg-ai-landing-zone"
AI_FOUNDRY_NAME="ai-foundry-instance"
MODEL_NAME="gpt-4o"
DEPLOYMENT_NAME="gpt-4o-deployment"
MODEL_VERSION="2024-05-13"
CAPACITY=10

echo "🚀 Deploying model: $MODEL_NAME"

# Check if model is available
echo "Checking model availability..."
AVAILABLE=$(az cognitiveservices account list-models \
  --name $AI_FOUNDRY_NAME \
  --resource-group $RESOURCE_GROUP \
  --query "[?name=='$MODEL_NAME'].name" -o tsv)

if [ -z "$AVAILABLE" ]; then
  echo "❌ Model $MODEL_NAME is not available in this region"
  exit 1
fi

echo "✓ Model is available"

# Create deployment
echo "Creating deployment..."
az cognitiveservices account deployment create \
  --name $AI_FOUNDRY_NAME \
  --resource-group $RESOURCE_GROUP \
  --deployment-name $DEPLOYMENT_NAME \
  --model-name $MODEL_NAME \
  --model-version $MODEL_VERSION \
  --sku-capacity $CAPACITY \
  --sku-name "Standard"

echo "✅ Model deployed successfully!"
echo "Deployment name: $DEPLOYMENT_NAME"
```

### Workflow 3: Backup and Restore Agent Data

```bash
#!/bin/bash
# backup-agent-data.sh

STORAGE_ACCOUNT="staifoundry"
CONTAINER_NAME="agent-data"
BACKUP_DIR="./backups/$(date +%Y%m%d)"

echo "📦 Backing up agent data..."

# Create backup directory
mkdir -p $BACKUP_DIR

# Download all blobs
az storage blob download-batch \
  --account-name $STORAGE_ACCOUNT \
  --source $CONTAINER_NAME \
  --destination $BACKUP_DIR \
  --pattern "*"

echo "✅ Backup complete: $BACKUP_DIR"

# Optional: Upload to backup storage account
# az storage blob upload-batch \
#   --account-name backup-storage \
#   --destination backups \
#   --source $BACKUP_DIR
```

### Workflow 4: Monitor Agent Performance

```bash
#!/bin/bash
# monitor-agent.sh

RESOURCE_GROUP="rg-ai-landing-zone"
AI_FOUNDRY_NAME="ai-foundry-instance"
START_TIME=$(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%SZ)
END_TIME=$(date -u +%Y-%m-%dT%H:%M:%SZ)

echo "📊 Agent Performance Report"
echo "Time range: $START_TIME to $END_TIME"
echo ""

# Get resource ID
RESOURCE_ID=$(az cognitiveservices account show \
  --name $AI_FOUNDRY_NAME \
  --resource-group $RESOURCE_GROUP \
  --query "id" -o tsv)

# Total API calls
echo "Total API Calls:"
az monitor metrics list \
  --resource $RESOURCE_ID \
  --metric "TotalCalls" \
  --start-time $START_TIME \
  --end-time $END_TIME \
  --interval PT15M \
  --aggregation Total \
  --output table

# Token usage
echo ""
echo "Token Usage:"
az monitor metrics list \
  --resource $RESOURCE_ID \
  --metric "TotalTokens" \
  --start-time $START_TIME \
  --end-time $END_TIME \
  --interval PT15M \
  --aggregation Total \
  --output table

# Success rate
echo ""
echo "Success Rate:"
az monitor metrics list \
  --resource $RESOURCE_ID \
  --metric "SuccessRate" \
  --start-time $START_TIME \
  --end-time $END_TIME \
  --interval PT15M \
  --aggregation Average \
  --output table
```

---

## Advanced Topics

### Using Azure CLI with Python

```python
import subprocess
import json
from typing import Dict, Any

class AzureCLIHelper:
    """Helper class for Azure CLI operations"""

    @staticmethod
    def run_command(command: list[str]) -> Dict[str, Any]:
        """Execute Azure CLI command and return JSON result"""
        try:
            result = subprocess.run(
                ["az"] + command + ["--output", "json"],
                capture_output=True,
                text=True,
                check=True
            )
            return json.loads(result.stdout) if result.stdout else {}
        except subprocess.CalledProcessError as e:
            raise Exception(f"Azure CLI error: {e.stderr}")

    @staticmethod
    def get_ai_foundry_endpoint(name: str, resource_group: str) -> str:
        """Get AI Foundry endpoint URL"""
        command = [
            "cognitiveservices", "account", "show",
            "--name", name,
            "--resource-group", resource_group,
            "--query", "properties.endpoint"
        ]
        result = AzureCLIHelper.run_command(command)
        return result.strip('"')

    @staticmethod
    def get_api_key(name: str, resource_group: str) -> str:
        """Get AI Foundry API key"""
        command = [
            "cognitiveservices", "account", "keys", "list",
            "--name", name,
            "--resource-group", resource_group,
            "--query", "key1"
        ]
        result = AzureCLIHelper.run_command(command)
        return result.strip('"')

# Usage
if __name__ == "__main__":
    endpoint = AzureCLIHelper.get_ai_foundry_endpoint(
        "ai-foundry-instance",
        "rg-ai-landing-zone"
    )
    print(f"Endpoint: {endpoint}")
```

### Using Azure CLI with .NET

```csharp
using System.Diagnostics;
using System.Text.Json;

public class AzureCLIHelper
{
    public static async Task<JsonDocument> RunCommandAsync(params string[] args)
    {
        var startInfo = new ProcessStartInfo
        {
            FileName = "az",
            Arguments = string.Join(" ", args) + " --output json",
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            UseShellExecute = false,
            CreateNoWindow = true
        };

        using var process = Process.Start(startInfo);
        if (process == null) throw new Exception("Failed to start Azure CLI process");

        var output = await process.StandardOutput.ReadToEndAsync();
        var error = await process.StandardError.ReadToEndAsync();
        await process.WaitForExitAsync();

        if (process.ExitCode != 0)
            throw new Exception($"Azure CLI error: {error}");

        return JsonDocument.Parse(output);
    }

    public static async Task<string> GetAIFoundryEndpointAsync(string name, string resourceGroup)
    {
        var result = await RunCommandAsync(
            "cognitiveservices", "account", "show",
            "--name", name,
            "--resource-group", resourceGroup,
            "--query", "properties.endpoint"
        );

        return result.RootElement.GetString() ?? throw new Exception("Endpoint not found");
    }
}

// Usage
var endpoint = await AzureCLIHelper.GetAIFoundryEndpointAsync(
    "ai-foundry-instance",
    "rg-ai-landing-zone"
);
Console.WriteLine($"Endpoint: {endpoint}");
```

### JMESPath Query Examples

```bash
# Filter resources by tag
az resource list \
  --query "[?tags.Environment=='Production'].{Name:name, Type:type}" \
  --output table

# Get specific properties
az cognitiveservices account show \
  --name ai-foundry-instance \
  --resource-group rg-ai-landing-zone \
  --query "{Endpoint:properties.endpoint, Location:location, Sku:sku.name}"

# Sort results
az cognitiveservices account list \
  --query "sort_by([?kind=='AIFoundry'], &name)[].{Name:name, Location:location}" \
  --output table

# Count resources
az resource list \
  --resource-group rg-ai-landing-zone \
  --query "length(@)" \
  --output tsv
```

---

## Troubleshooting

### Issue 1: Authentication Fails

**Symptoms:** `az login` fails or times out

**Solutions:**

```bash
# Clear cached credentials
az account clear

# Login with device code (for restricted environments)
az login --use-device-code

# Check firewall/proxy settings
az config set core.no_color=true
az config set core.collect_telemetry=false

# Login to specific cloud (e.g., Government)
az cloud set --name AzureUSGovernment
az login
```

### Issue 2: Permission Denied

**Symptoms:** "Authorization failed" or "Forbidden"

**Solutions:**

```bash
# Check current account
az account show

# List role assignments
az role assignment list \
  --assignee $(az account show --query user.name -o tsv) \
  --output table

# Request access from subscription admin
# Required role: "Cognitive Services Contributor" or "Owner"
```

### Issue 3: Resource Not Found

**Symptoms:** "ResourceNotFound" error

**Solutions:**

```bash
# Verify resource exists
az resource list \
  --name <RESOURCE_NAME> \
  --output table

# Check resource group
az group list --output table

# Verify subscription
az account show --query "{Name:name, SubscriptionId:id}"

# List all resources in resource group
az resource list \
  --resource-group <RESOURCE_GROUP> \
  --output table
```

### Issue 4: Command Not Found

**Symptoms:** "Command not found: az"

**Solutions:**

```bash
# Windows: Restart terminal after installation
# Add to PATH if needed:
setx PATH "%PATH%;C:\Program Files\Microsoft SDKs\Azure\CLI2\wbin"

# macOS/Linux: Reload shell
source ~/.bashrc  # or ~/.zshrc

# Verify installation
which az
az --version
```

---

## Next Steps

Now that you have Azure CLI configured, proceed to:

1. **[Hello World Agent (Python)](../../samples/hello-world-python/README.md)** - Build your first Python agent
2. **[Hello World Agent (.NET)](../../samples/hello-world-dotnet/README.md)** - Build your first .NET agent
3. **[GitHub Actions Deployment](../../.github/workflows/README.md)** - Automate deployments
4. **[Infrastructure as Code](../../infra/bicep/README.md)** - Manage infrastructure with Bicep

---

## Additional Resources

- [Azure CLI Documentation](https://learn.microsoft.com/en-us/cli/azure/)
- [Azure CLI Reference](https://learn.microsoft.com/en-us/cli/azure/reference-index)
- [Azure Developer CLI](https://learn.microsoft.com/en-us/azure/developer/azure-developer-cli/)
- [JMESPath Query Tutorial](https://jmespath.org/tutorial.html)
- [Azure AI Foundry CLI Extension](https://learn.microsoft.com/en-us/azure/ai-foundry/cli-reference)
- [Azure CLI on GitHub](https://github.com/Azure/azure-cli)

---

**Last Updated:** November 26, 2025  
**Feedback:** Report issues in the [AI Landing Zone repository](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues).
