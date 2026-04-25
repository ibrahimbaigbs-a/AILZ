# Environment Variables Management Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 10 minutes  
**Difficulty Level:** ⭐⭐ Beginner (concepts to understand)

## Overview

**What are Environment Variables?**  
Environment variables are like a settings file that tells your program where to find things and how to connect to services. Think of them as a contact list for your code - instead of hardcoding a phone number in your app, you save it in contacts and reference it by name.

**Why Do I Need Them?**  
You need environment variables because:

1. **Security** - Keeps passwords and secret keys out of your code
2. **Flexibility** - Easy to switch between test and production environments
3. **Safety** - Prevents accidentally sharing secrets when you share code

**Real-World Example:**  
Instead of writing `password = "mysecretpassword123"` in your code (dangerous!), you write `password = os.getenv("DB_PASSWORD")` which reads the password from a secure file.

**What You'll Configure:**

- 🔐 **Connection Strings** - Text that tells your app how to connect to Azure services
- ☁️ **API Keys** - Secret passwords that let your code access AI models
- 💾 **Database Settings** - Information about where your data is stored
- 📊 **Monitoring** - Settings that help you track how your app is performing
- 🏠 **Local vs Cloud Toggle** - Switch between testing locally and using Azure

**📚 Glossary of Terms:**

- **Environment Variable** - A setting stored outside your code (like a configuration)
- **.env File** - A text file that stores environment variables (never share this!)
- **Connection String** - A special text format that contains connection information
- **API Key** - A secret password that lets your code access a service
- **Endpoint** - The web address (URL) where a service is located
- **Credential** - Any secret information used to prove identity (passwords, keys, etc.)

---

## Table of Contents

1. [Environment File Structure](#environment-file-structure)
2. [Creating Your .env File](#creating-your-env-file)
3. [Azure Resource Configuration](#azure-resource-configuration)
4. [Local Development Settings](#local-development-settings)
5. [Environment-Specific Configurations](#environment-specific-configurations)
6. [Secure Secrets Management](#secure-secrets-management)
7. [Loading Environment Variables](#loading-environment-variables)
8. [Troubleshooting](#troubleshooting)
9. [Next Steps](#next-steps)

---

## Environment File Structure

### Standard Files

- **`.env`** - Your local configuration (NEVER commit to Git)
- **`.env.example`** - Template with placeholder values (safe to commit)
- **`.env.local`** - Alternative local configuration
- **`.env.development`** - Development environment settings
- **`.env.production`** - Production environment settings (use Azure Key Vault instead)

### Security Best Practices

```bash
# Always add to .gitignore
echo ".env" >> .gitignore
echo ".env.local" >> .gitignore
echo "*.env" >> .gitignore
```

---

## Creating Your .env File

### Step 1: Copy the Template

```bash
cp .env.example .env
```

### Step 2: Configure Azure Values

Open `.env` in your editor and replace placeholders with actual values from your AI Landing Zone deployment.

### Step 3: Verify Configuration

```bash
# Load and test environment variables
source .env  # Linux/macOS
# or
Get-Content .env | ForEach-Object { $env:($_ -split '=')[0] = ($_ -split '=',2)[1] }  # PowerShell
```

---

## Azure Resource Configuration

### Finding Your Azure Resource Values

**Method 1: Azure Portal**

1. Navigate to [Azure Portal](https://portal.azure.com)
2. Go to your Resource Group (e.g., `rg-ai-landing-zone-prod`)
3. Select each resource to find connection strings and endpoints

**Method 2: Azure CLI**

```bash
# Set your variables
RESOURCE_GROUP="rg-ai-landing-zone-prod"
SUBSCRIPTION_ID="your-subscription-id"

# AI Foundry endpoint
az cognitiveservices account show \
  --name <your-ai-foundry-name> \
  --resource-group $RESOURCE_GROUP \
  --query "properties.endpoint" -o tsv

# Storage Account connection string
az storage account show-connection-string \
  --name <your-storage-account> \
  --resource-group $RESOURCE_GROUP \
  --query "connectionString" -o tsv

# Cosmos DB endpoint and key
az cosmosdb show \
  --name <your-cosmos-account> \
  --resource-group $RESOURCE_GROUP \
  --query "documentEndpoint" -o tsv

az cosmosdb keys list \
  --name <your-cosmos-account> \
  --resource-group $RESOURCE_GROUP \
  --query "primaryMasterKey" -o tsv

# Application Insights connection string
az monitor app-insights component show \
  --app <your-app-insights> \
  --resource-group $RESOURCE_GROUP \
  --query "connectionString" -o tsv
```

### .env File Template Explained

```bash
# ============================================
# Azure Subscription and Resource Group
# ============================================
# Your Azure subscription ID (GUID format)
AZURE_SUBSCRIPTION_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx

# Resource group where AI Landing Zone is deployed
AZURE_RESOURCE_GROUP=rg-ai-landing-zone-prod

# Azure region for resources
AZURE_LOCATION=eastus

# ============================================
# Azure AI Foundry Configuration
# ============================================
# AI Foundry endpoint URL
# Find: Azure Portal → Cognitive Services → Overview → Endpoint
AZURE_AI_FOUNDRY_ENDPOINT=https://your-foundry.cognitiveservices.azure.com

# API Key (Primary or Secondary)
# Find: Azure Portal → Cognitive Services → Keys and Endpoint
AZURE_AI_FOUNDRY_API_KEY=your-32-character-api-key

# Resource ID (for managed identity scenarios)
AZURE_AI_FOUNDRY_RESOURCE_ID=/subscriptions/{subscription-id}/resourceGroups/{rg}/providers/Microsoft.CognitiveServices/accounts/{name}

# ============================================
# Model Deployment Configuration
# ============================================
# GPT-4o model deployment name
MODEL_DEPLOYMENT_NAME=gpt-4o

# Text embedding model deployment name
EMBEDDING_DEPLOYMENT_NAME=text-embedding-3-large

# Model API version
MODEL_API_VERSION=2024-02-01

# ============================================
# Azure Storage Account
# ============================================
# Storage account name
AZURE_STORAGE_ACCOUNT_NAME=staifoundryprod

# Connection string (includes account name and key)
# Find: Azure Portal → Storage Account → Access Keys → Connection String
AZURE_STORAGE_CONNECTION_STRING=DefaultEndpointsProtocol=https;AccountName=staifoundryprod;AccountKey=your-key;EndpointSuffix=core.windows.net

# Or use individual components
AZURE_STORAGE_ACCOUNT_KEY=your-storage-account-key
AZURE_STORAGE_BLOB_ENDPOINT=https://staifoundryprod.blob.core.windows.net
AZURE_STORAGE_DFS_ENDPOINT=https://staifoundryprod.dfs.core.windows.net

# Container name for agent data
AZURE_STORAGE_CONTAINER_NAME=agent-data

# ============================================
# Azure Cosmos DB
# ============================================
# Cosmos DB endpoint
# Find: Azure Portal → Cosmos DB → Overview → URI
AZURE_COSMOS_ENDPOINT=https://cosmos-aifoundry-prod.documents.azure.com:443/

# Cosmos DB primary key
# Find: Azure Portal → Cosmos DB → Keys → Primary Key
AZURE_COSMOS_KEY=your-cosmos-primary-key

# Database and container names
AZURE_COSMOS_DATABASE=ai-foundry-db
AZURE_COSMOS_CONTAINER=agent-conversations

# ============================================
# Azure AI Search
# ============================================
# AI Search endpoint
AZURE_SEARCH_ENDPOINT=https://srch-aifoundry-prod.search.windows.net

# Admin key
AZURE_SEARCH_API_KEY=your-search-admin-key

# Index name
AZURE_SEARCH_INDEX_NAME=agent-knowledge-base

# ============================================
# Azure Application Insights
# ============================================
# Connection string (preferred method)
# Find: Azure Portal → Application Insights → Overview → Connection String
AZURE_APP_INSIGHTS_CONNECTION_STRING=InstrumentationKey=xxx;IngestionEndpoint=https://eastus-1.in.applicationinsights.azure.com/;LiveEndpoint=https://eastus.livediagnostics.monitor.azure.com/

# Legacy instrumentation key (if needed)
AZURE_APP_INSIGHTS_INSTRUMENTATION_KEY=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx

# Application Insights resource ID
AZURE_APP_INSIGHTS_RESOURCE_ID=/subscriptions/{subscription-id}/resourceGroups/{rg}/providers/Microsoft.Insights/components/{name}

# ============================================
# Authentication Configuration
# ============================================
# Use managed identity (true) or API keys (false)
USE_MANAGED_IDENTITY=false

# Azure AD tenant ID (for managed identity)
AZURE_TENANT_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx

# Service principal credentials (if using service principal)
AZURE_CLIENT_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
AZURE_CLIENT_SECRET=your-client-secret

# ============================================
# Local Development Settings
# ============================================
# Enable local model execution with Foundry Local CLI
FOUNDRY_LOCAL_ENABLED=true

# Local model to use (when FOUNDRY_LOCAL_ENABLED=true)
LOCAL_MODEL_NAME=qwen2.5-0.5b

# Foundry Local port
FOUNDRY_LOCAL_PORT=8080

# ============================================
# Application Settings
# ============================================
# Logging level (DEBUG, INFO, WARNING, ERROR)
LOG_LEVEL=DEBUG

# Enable detailed tracing
ENABLE_TRACING=true

# Enable OpenTelemetry
ENABLE_OPENTELEMETRY=true

# Application port
APP_PORT=8000

# Environment name
ENVIRONMENT=development

# ============================================
# Agent Configuration
# ============================================
# Maximum tokens per request
MAX_TOKENS=4000

# Temperature for model responses (0.0 - 1.0)
TEMPERATURE=0.7

# Top-p sampling
TOP_P=0.95

# Conversation history limit
MAX_HISTORY_MESSAGES=20

# Enable streaming responses
ENABLE_STREAMING=true

# ============================================
# Feature Flags
# ============================================
# Enable multi-agent orchestration
ENABLE_MULTI_AGENT=true

# Enable function calling
ENABLE_FUNCTION_CALLING=true

# Enable RAG (Retrieval Augmented Generation)
ENABLE_RAG=true

# Enable agent evaluation
ENABLE_EVALUATION=true
```

---

## Local Development Settings

### Using Foundry Local CLI

When developing offline with Foundry Local:

```bash
# Enable local mode
FOUNDRY_LOCAL_ENABLED=true
LOCAL_MODEL_NAME=qwen2.5-0.5b
FOUNDRY_LOCAL_PORT=8080

# Disable cloud dependencies
ENABLE_TRACING=false
ENABLE_OPENTELEMETRY=false
```

### Switching to Azure AI Foundry

When testing against cloud resources:

```bash
# Disable local mode
FOUNDRY_LOCAL_ENABLED=false

# Enable cloud features
ENABLE_TRACING=true
ENABLE_OPENTELEMETRY=true

# Use actual Azure endpoints
AZURE_AI_FOUNDRY_ENDPOINT=https://your-foundry.cognitiveservices.azure.com
MODEL_DEPLOYMENT_NAME=gpt-4o
```

---

## Environment-Specific Configurations

### Development Environment (.env.development)

```bash
ENVIRONMENT=development
LOG_LEVEL=DEBUG
ENABLE_TRACING=true
FOUNDRY_LOCAL_ENABLED=true
LOCAL_MODEL_NAME=qwen2.5-0.5b
```

### Testing Environment (.env.test)

```bash
ENVIRONMENT=test
LOG_LEVEL=INFO
ENABLE_TRACING=true
FOUNDRY_LOCAL_ENABLED=false
# Use dedicated test resources
AZURE_COSMOS_CONTAINER=agent-test-conversations
AZURE_STORAGE_CONTAINER_NAME=agent-test-data
```

### Production Environment (.env.production)

⚠️ **DO NOT store production secrets in .env files!**

Use Azure Key Vault instead:

```bash
ENVIRONMENT=production
LOG_LEVEL=WARNING
USE_MANAGED_IDENTITY=true
ENABLE_TRACING=true

# Reference Key Vault secrets
AZURE_KEY_VAULT_NAME=kv-aifoundry-prod
# All sensitive values should come from Key Vault
```

---

## Secure Secrets Management

### Using Azure Key Vault (Recommended for Production)

**Step 1: Store Secrets in Key Vault**

```bash
# Set your Key Vault name
KEY_VAULT_NAME="kv-aifoundry-prod"

# Store secrets
az keyvault secret set \
  --vault-name $KEY_VAULT_NAME \
  --name "AzureAIFoundryApiKey" \
  --value "your-api-key"

az keyvault secret set \
  --vault-name $KEY_VAULT_NAME \
  --name "AzureCosmosKey" \
  --value "your-cosmos-key"
```

**Step 2: Retrieve Secrets in Code (Python)**

```python
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

# Initialize Key Vault client
credential = DefaultAzureCredential()
key_vault_name = os.environ["AZURE_KEY_VAULT_NAME"]
vault_url = f"https://{key_vault_name}.vault.azure.net"

secret_client = SecretClient(vault_url=vault_url, credential=credential)

# Retrieve secrets
ai_foundry_key = secret_client.get_secret("AzureAIFoundryApiKey").value
cosmos_key = secret_client.get_secret("AzureCosmosKey").value
```

**Step 3: Retrieve Secrets in Code (.NET)**

```csharp
using Azure.Identity;
using Azure.Security.KeyVault.Secrets;

// Initialize Key Vault client
var keyVaultName = Environment.GetEnvironmentVariable("AZURE_KEY_VAULT_NAME");
var vaultUri = new Uri($"https://{keyVaultName}.vault.azure.net");

var client = new SecretClient(vaultUri, new DefaultAzureCredential());

// Retrieve secrets
var aiFoundryKey = await client.GetSecretAsync("AzureAIFoundryApiKey");
var cosmosKey = await client.GetSecretAsync("AzureCosmosKey");
```

### Using Managed Identity

When running in Azure (App Service, Container Apps, etc.):

```bash
# Enable in .env
USE_MANAGED_IDENTITY=true

# No API keys needed - authentication via managed identity
# Remove or comment out:
# AZURE_AI_FOUNDRY_API_KEY=
# AZURE_COSMOS_KEY=
# AZURE_STORAGE_ACCOUNT_KEY=
```

---

## Loading Environment Variables

### Python (python-dotenv)

```python
from dotenv import load_dotenv
import os

# Load .env file
load_dotenv()

# Access variables
subscription_id = os.environ.get("AZURE_SUBSCRIPTION_ID")
ai_foundry_endpoint = os.environ.get("AZURE_AI_FOUNDRY_ENDPOINT")

# With default values
log_level = os.environ.get("LOG_LEVEL", "INFO")
```

### .NET (Configuration)

```csharp
using Microsoft.Extensions.Configuration;

// Build configuration
var configuration = new ConfigurationBuilder()
    .SetBasePath(Directory.GetCurrentDirectory())
    .AddJsonFile("appsettings.json", optional: true)
    .AddEnvironmentVariables()
    .AddUserSecrets<Program>() // For development
    .Build();

// Access variables
var subscriptionId = configuration["AZURE_SUBSCRIPTION_ID"];
var aiFoundryEndpoint = configuration["AZURE_AI_FOUNDRY_ENDPOINT"];
```

### Node.js (dotenv)

```javascript
require("dotenv").config();

// Access variables
const subscriptionId = process.env.AZURE_SUBSCRIPTION_ID;
const aiFoundryEndpoint = process.env.AZURE_AI_FOUNDRY_ENDPOINT;
```

### Bash Scripts

```bash
#!/bin/bash

# Load .env file
set -a
source .env
set +a

# Use variables
echo "Subscription: $AZURE_SUBSCRIPTION_ID"
echo "Endpoint: $AZURE_AI_FOUNDRY_ENDPOINT"
```

### PowerShell

```powershell
# Load .env file
Get-Content .env | ForEach-Object {
    if ($_ -notmatch '^\s*#' -and $_ -match '=') {
        $key, $value = $_ -split '=', 2
        [Environment]::SetEnvironmentVariable($key.Trim(), $value.Trim(), "Process")
    }
}

# Use variables
$subscriptionId = $env:AZURE_SUBSCRIPTION_ID
$aiFoundryEndpoint = $env:AZURE_AI_FOUNDRY_ENDPOINT
```

---

## Troubleshooting

### Issue 1: Environment Variables Not Loading

**Symptoms:** Variables are undefined or empty.

**Solutions:**

```python
# Python: Verify .env file location
import os
from pathlib import Path

print(f"Current directory: {os.getcwd()}")
print(f".env exists: {Path('.env').exists()}")

# Load with explicit path
load_dotenv(dotenv_path=Path('.') / '.env')
```

### Issue 2: Special Characters in Values

**Symptoms:** Values with spaces or special characters break.

**Solutions:**

```bash
# Wrap values in quotes
AZURE_AI_FOUNDRY_ENDPOINT="https://your-foundry.cognitiveservices.azure.com"
AZURE_STORAGE_CONNECTION_STRING="DefaultEndpointsProtocol=https;AccountName=..."

# Escape special characters
DATABASE_PASSWORD="my\$ecret\!pass"
```

### Issue 3: .env File Committed to Git

**Symptoms:** Secrets exposed in repository.

**Solutions:**

```bash
# Remove from Git (keep local copy)
git rm --cached .env

# Add to .gitignore
echo ".env" >> .gitignore
echo "*.env" >> .gitignore

# Commit changes
git add .gitignore
git commit -m "chore: Remove .env from version control"

# Rotate all exposed secrets immediately
# Update secrets in Azure Portal and Key Vault
```

### Issue 4: Connection Strings Invalid

**Symptoms:** Authentication or connection errors.

**Solutions:**

```bash
# Validate connection strings with Azure CLI

# Test Storage Account
az storage account show-connection-string \
  --name <your-storage-account> \
  --resource-group <your-rg> \
  --output table

# Test Cosmos DB
az cosmosdb check-name-exists --name <your-cosmos-account>

# Test AI Foundry endpoint
curl -I "https://your-foundry.cognitiveservices.azure.com"
```

---

## Next Steps

Now that your environment is configured, proceed to:

1. **[Debugging Guide](debugging-guide.md)** - Set up debugging workflows
2. **[Azure CLI Guide](azure-cli-guide.md)** - Authenticate and manage resources
3. **[Hello World Agent (Python)](../../samples/hello-world-python/README.md)** - Build your first agent
4. **[Hello World Agent (.NET)](../../samples/hello-world-dotnet/README.md)** - Build your first .NET agent
5. **[Key Vault Integration](../security/key-vault-integration.md)** - Secure production secrets

---

## Additional Resources

- [Azure Key Vault Documentation](https://learn.microsoft.com/en-us/azure/key-vault/)
- [Managed Identity Documentation](https://learn.microsoft.com/en-us/entra/identity/managed-identities-azure-resources/)
- [python-dotenv Documentation](https://github.com/theskumar/python-dotenv)
- [.NET Configuration Documentation](https://learn.microsoft.com/en-us/dotnet/core/extensions/configuration)
- [Azure AI Foundry Security Best Practices](https://learn.microsoft.com/en-us/azure/ai-foundry/security)

---

**Last Updated:** November 26, 2025  
**Feedback:** Report issues in the [AI Landing Zone repository](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues).
