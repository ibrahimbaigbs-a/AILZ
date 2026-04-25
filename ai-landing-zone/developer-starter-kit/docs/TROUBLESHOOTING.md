# Azure AI Foundry Developer Starter Kit - Troubleshooting Guide

**Version:** 1.1  
**Last Updated:** February 4, 2026  
**Estimated Reading Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Table of Contents

- [Installation Issues](#installation-issues)
- [Authentication and Access](#authentication-and-access)
- [Deployment Failures](#deployment-failures)
- [Runtime Errors](#runtime-errors)
- [Network and Connectivity](#network-and-connectivity)
- [Performance Issues](#performance-issues)
- [Cost and Resource Management](#cost-and-resource-management)
- [Getting Additional Help](#getting-additional-help)

---

## 🔧 Installation Issues

### Issue: Microsoft Agent Framework Installation Fails

**Symptoms:**

```bash
ERROR: Could not find a version that satisfies the requirement agent-framework-azure-ai
```

**Root Cause:** Missing `--pre` flag for pre-release package

**✅ Solution:**

```bash
# Python - MUST include --pre flag
pip install agent-framework-azure-ai --pre

# .NET - MUST include --prerelease flag
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease
```

💡 **Behind the scenes:** The Agent Framework is currently in preview, so the `--pre` flag is required to access pre-release versions.

---

### Issue: Azure CLI Not Recognized

**Symptoms:**

```bash
'az' is not recognized as an internal or external command
```

**Root Cause:** Azure CLI not installed or not in system PATH

**✅ Solution (Windows):**

```powershell
# Install via winget
winget install -e --id Microsoft.AzureCLI

# Restart terminal after installation
```

**✅ Solution (macOS):**

```bash
# Install via Homebrew
brew update && brew install azure-cli
```

**✅ Solution (Linux):**

```bash
# Install via apt (Ubuntu/Debian)
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
```

**Verification:**

```bash
az --version
# Should output version 2.50.0 or higher
```

---

### Issue: Terraform Command Not Found

**Symptoms:**

```bash
terraform: command not found
```

**✅ Solution (Windows):**

```powershell
winget install -e --id Hashicorp.Terraform
```

**✅ Solution (macOS):**

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
```

**✅ Solution (Linux):**

```bash
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform
```

---

## 🔐 Authentication and Access

### Issue: Azure CLI Login Fails

**Symptoms:**

```bash
ERROR: AADSTS50076: Due to a configuration change made by your administrator...
```

**Root Cause:** Multi-factor authentication (MFA) required or conditional access policy

**✅ Solution:**

```bash
# Use device code flow for browser-based authentication
az login --use-device-code

# Follow the URL and enter the code displayed
```

**Alternative:**

```bash
# Use service principal for automated scenarios
az login --service-principal \
  --username $AZURE_CLIENT_ID \
  --password $AZURE_CLIENT_SECRET \
  --tenant $AZURE_TENANT_ID
```

---

### Issue: "Insufficient Permissions" During Deployment

**Symptoms:**

```
ERROR: The client '...' with object id '...' does not have authorization to perform action 'Microsoft.Resources/deployments/write'
```

**Root Cause:** User account lacks necessary Azure RBAC roles

**✅ Solution:**

You need at minimum **Contributor** role on the target subscription or resource group.

**Check your current roles:**

```bash
az role assignment list --assignee $(az ad signed-in-user show --query id -o tsv)
```

**Request access from your Azure administrator:**

- **Subscription level:** Contributor or Owner
- **Resource Group level:** Contributor (minimum)

💡 **Behind the scenes:** Azure uses Role-Based Access Control (RBAC) to manage who can create and modify resources.

---

### Issue: AI Foundry API Key Invalid or Expired

**Symptoms:**

```python
AuthenticationError: Invalid API key provided
```

**✅ Solution:**

**Step 1: Verify endpoint and key in .env file**

```bash
# Check .env file exists and has correct format
cat .env

# Should contain:
AZURE_AI_FOUNDRY_ENDPOINT=https://your-foundry.openai.azure.com/
AZURE_AI_FOUNDRY_KEY=abc123...
```

**Step 2: Regenerate API key if needed**

```bash
# List your Cognitive Services accounts
az cognitiveservices account list --query "[].{Name:name, ResourceGroup:resourceGroup}" -o table

# Get keys
az cognitiveservices account keys list \
  --name your-ai-foundry-name \
  --resource-group your-rg-name
```

**Step 3: Update .env file with new key**

---

## 🚀 Deployment Failures

### Issue: Embedding Model Not Available in Region

**Symptoms:**

```
⚠️  WARNING: Embedding model text-embedding-3-large may not be available
This is non-blocking - deployment will skip if unavailable
```

**Root Cause:** The `text-embedding-3-large` model has limited regional availability

**✅ Solution Option 1: Choose a Supported Region**

**Recommended regions for text-embedding-3-large:**

- `eastus`
- `westus`
- `northeurope`
- `westeurope`
- `southcentralus`

**Update your deployment:**

```bash
# GitHub Actions workflow input
location: eastus  # Change to supported region
```

**✅ Solution Option 2: Use a Different Embedding Model**

Update `ai_model_deployments` in your configuration to use a different model like `text-embedding-ada-002` which has broader regional availability.

**Verify model availability before deployment:**

```bash
az cognitiveservices account list-models \
  --location eastus \
  --query "[?name=='text-embedding-3-large'].name" -o tsv
```

---

### Issue: RBAC Role Assignment Failures (Identity Polling Timeout)

**Symptoms:**

```
Error: AI Foundry identity polling failed. Managed identity not ready after 1000 seconds.
```

**Root Cause:** Azure AI Foundry managed identity propagation delay or transient API issues

**✅ Solution Option 1: Disable RBAC During Initial Deployment**

**Terraform:**

```hcl
# In your .tfvars file
enable_ai_foundry_rbac_assignments = false
```

**Bicep:**

```bicep
# In your .bicepparam file
aiFoundryRbac: false
```

Then deploy infrastructure successfully and apply RBAC in a subsequent run or manually.

**✅ Solution Option 2: Increase Wait Time**

```bash
# Set environment variable before deployment
export TF_VAR_ai_foundry_identity_wait_seconds=1500  # 25 minutes
```

**✅ Solution Option 3: Manual RBAC Configuration**

After deployment completes, assign roles manually:

```bash
# Get AI Foundry principal ID
AI_FOUNDRY_PRINCIPAL=$(az cognitiveservices account show \
  --name your-ai-foundry-name \
  --resource-group your-rg-name \
  --query identity.principalId -o tsv)

# Get AI Search resource ID
AI_SEARCH_ID=$(az search service show \
  --name your-search-name \
  --resource-group your-rg-name \
  --query id -o tsv)

# Assign Search Index Data Contributor role
az role assignment create \
  --role "Search Index Data Contributor" \
  --assignee $AI_FOUNDRY_PRINCIPAL \
  --scope $AI_SEARCH_ID
```

💡 **Behind the scenes:** Azure takes time to propagate newly created managed identities across the platform (usually 2-10 minutes, sometimes longer during peak times).

---

### Issue: Private DNS Zone Already Exists in Different Resource Group

**Symptoms:**

```
ERROR: A Private DNS zone 'privatelink.openai.azure.com' already exists in resource group 'networking-rg'
```

**Root Cause:** DNS zone conflict when zone exists in different resource group than deployment target

**✅ Solution:**

The AI Landing Zone deployment automation **automatically imports** existing Private DNS zones. This error should not occur in current version.

**If it does occur:**

**Option 1: Let automation handle it** (Recommended)

- Re-run deployment - automation includes cross-resource-group DNS zone conflict detection

**Option 2: Delete existing DNS zone** (Only if unused)

```bash
az network private-dns zone delete \
  --name privatelink.openai.azure.com \
  --resource-group networking-rg
```

**Option 3: Manually link existing zone to VNet**

```bash
az network private-dns link vnet create \
  --name my-vnet-link \
  --registration-enabled false \
  --resource-group networking-rg \
  --virtual-network /subscriptions/.../my-vnet \
  --zone-name privatelink.openai.azure.com
```

---

### Issue: JumpBox VM SKU Not Available in Region

**Symptoms:**

```
ERROR: SKU Standard_D4s_v3 NOT available in eastus2
```

**Root Cause:** Azure VM SKU capacity restrictions in target region

**✅ Solution: Choose an Alternative SKU**

**Recommended SKUs with broad availability:**

- `Standard_D2s_v3` (2 vCPU, 8 GB RAM) - Budget option
- `Standard_D4s_v5` (4 vCPU, 16 GB RAM) - Recommended
- `Standard_E4s_v3` (4 vCPU, 32 GB RAM) - Memory-optimized

**Update GitHub Actions workflow input:**

```yaml
jumpbox-vm-sku: Standard_D4s_v5 # Change to available SKU
```

**Verify SKU availability:**

```bash
az vm list-skus --location eastus --resource-type virtualMachines \
  --query "[?name=='Standard_D4s_v5']" -o table
```

---

## 🐛 Runtime Errors

### Issue: Agent Function Calling Fails

**Symptoms:**

```python
ERROR: Function 'get_weather' execution failed: KeyError 'location'
```

**Root Cause:** Function parameters not correctly defined or passed

**✅ Solution: Verify Function Schema**

```python
# ❌ INCORRECT - Missing parameter definition
def get_weather(location):
    return {"temperature": 72}

# ✅ CORRECT - Properly annotated function
from typing import TypedDict

class WeatherParams(TypedDict):
    location: str
    units: str  # 'celsius' or 'fahrenheit'

def get_weather(location: str, units: str = "celsius") -> dict:
    """Get current weather for a location.

    Args:
        location: City name or zip code
        units: Temperature units (celsius or fahrenheit)

    Returns:
        Dictionary with temperature, conditions, humidity
    """
    # Implementation
    return {"temperature": 72, "conditions": "sunny"}
```

💡 **Behind the scenes:** The Agent Framework uses function signatures and docstrings to generate tool schemas for the AI model.

---

### Issue: Rate Limiting / 429 Errors

**Symptoms:**

```
RateLimitError: Rate limit reached for model gpt-4o in region eastus
```

**Root Cause:** Exceeded Azure OpenAI tokens-per-minute (TPM) or requests-per-minute (RPM) quota

**✅ Solution Option 1: Implement Retry Logic with Exponential Backoff**

```python
from tenacity import retry, wait_exponential, stop_after_attempt

@retry(
    wait=wait_exponential(multiplier=1, min=4, max=60),
    stop=stop_after_attempt(5)
)
def call_agent_with_retry(prompt):
    return agent.execute(prompt)
```

**✅ Solution Option 2: Request Quota Increase**

```bash
# View current quotas
az cognitiveservices account list-usage \
  --name your-ai-foundry-name \
  --resource-group your-rg-name
```

Then request increase via Azure Portal Support → New support request → Quota increase.

**✅ Solution Option 3: Use Multiple Regions**

Deploy AI Foundry instances in multiple regions and implement load balancing.

---

### Issue: Cosmos DB Throttling (429 Errors)

**Symptoms:**

```
RequestRateTooLargeException: Request rate is too large
```

**Root Cause:** Exceeded provisioned RU/s (Request Units per second) for Cosmos DB

**✅ Solution Option 1: Enable Autoscale**

```bash
az cosmosdb sql container update \
  --account-name your-cosmosdb-account \
  --database-name your-db \
  --name your-container \
  --resource-group your-rg \
  --max-throughput 4000  # Autoscale up to 4000 RU/s
```

**✅ Solution Option 2: Increase Manual Throughput**

```bash
az cosmosdb sql container throughput update \
  --account-name your-cosmosdb-account \
  --database-name your-db \
  --name your-container \
  --resource-group your-rg \
  --throughput 1000  # Increase from default 400
```

---

## 🌐 Network and Connectivity

### Issue: Cannot Connect to Private Endpoint from Local Machine

**Symptoms:**

```
ConnectionError: Failed to resolve host: your-storage.blob.core.windows.net
```

**Root Cause:** Private endpoints resolve to private IPs that are not accessible from public internet

**✅ Solution Option 1: Use VPN or ExpressRoute**

Connect to Azure VNet via:

- Azure VPN Gateway (site-to-site or point-to-site)
- Azure ExpressRoute (dedicated connection)

**✅ Solution Option 2: Use JumpBox VM**

1. Deploy JumpBox VM (included in AI Landing Zone)
2. Connect via Azure Bastion
3. Access private endpoints from within the VM

**✅ Solution Option 3: Enable Public Access Temporarily**

```bash
# ONLY for development/testing
az storage account update \
  --name your-storage-account \
  --resource-group your-rg \
  --public-network-access Enabled
```

⚠️ **Warning:** Re-enable private-only access before production deployment.

---

### Issue: DNS Resolution Failures for Private Endpoints

**Symptoms:**

```
nslookup your-storage.privatelink.blob.core.windows.net
# Returns: Non-existent domain
```

**Root Cause:** Private DNS zone not linked to VNet or A records missing

**✅ Solution: Verify DNS Configuration**

**Step 1: Check Private DNS zone exists**

```bash
az network private-dns zone list --query "[].name" -o tsv
```

**Step 2: Verify VNet link exists**

```bash
az network private-dns link vnet list \
  --zone-name privatelink.blob.core.windows.net \
  --resource-group your-rg \
  --query "[].{Name:name, VNet:virtualNetwork.id}" -o table
```

**Step 3: Verify A record registration**

```bash
az network private-dns record-set a list \
  --zone-name privatelink.blob.core.windows.net \
  --resource-group your-rg
```

**If missing, the deployment automation should re-create these. Re-run deployment or contact support.**

---

## ⚡ Performance Issues

### Issue: Slow Agent Response Times

**Symptoms:**

- Agent takes >30 seconds to respond
- High latency between function calls

**Possible Causes and Solutions:**

**✅ Solution 1: Optimize Prompt Length**

```python
# ❌ AVOID: Sending entire 50-page document
prompt = f"Analyze this document: {entire_document}"

# ✅ BETTER: Use embeddings and semantic search
# 1. Chunk document
# 2. Create embeddings
# 3. Use Azure AI Search to retrieve relevant chunks
# 4. Send only relevant chunks in prompt
```

**✅ Solution 2: Use Streaming Responses**

```python
# Enable streaming for faster perceived performance
agent_config = {
    "stream": True,  # Stream tokens as they're generated
    "temperature": 0.7
}

for chunk in agent.execute_stream(prompt):
    print(chunk, end="", flush=True)
```

**✅ Solution 3: Choose Faster Models**

| Model         | Speed       | Cost      | Use Case                  |
| ------------- | ----------- | --------- | ------------------------- |
| `gpt-4o-mini` | ⚡⚡⚡ Fast | $ Low     | Development, simple tasks |
| `gpt-4o`      | ⚡⚡ Medium | $$ Medium | Production, balanced      |
| `gpt-5.1`     | ⚡ Slower   | $$$ High  | Complex reasoning         |

**✅ Solution 4: Implement Caching**

```python
from functools import lru_cache
from datetime import timedelta

@lru_cache(maxsize=100)
def get_cached_embedding(text: str):
    return embeddings_client.create(input=text)

# Cache expires after 1 hour
```

---

## 💰 Cost and Resource Management

### Issue: Unexpected High Costs

**Symptoms:**

- Azure bill higher than expected
- Token usage exceeding quotas

**✅ Solution 1: Monitor Token Usage**

```python
import tiktoken

def count_tokens(text: str, model: str = "gpt-4o") -> int:
    encoding = tiktoken.encoding_for_model(model)
    return len(encoding.encode(text))

# Before each API call
prompt_tokens = count_tokens(prompt)
print(f"Estimated cost: ${prompt_tokens * 0.00005:.4f}")  # gpt-4o input pricing
```

**✅ Solution 2: Set Budget Alerts**

```bash
# Create budget alert via Azure CLI
az consumption budget create \
  --amount 100 \
  --budget-name ai-agents-monthly \
  --category cost \
  --time-grain monthly \
  --start-date 2025-12-01 \
  --resource-group your-rg
```

**✅ Solution 3: Use Lower-Cost Models for Development**

```python
# Development
model = "gpt-4o-mini"  # $0.00015 per 1K tokens

# Production (after testing)
model = "gpt-4o"  # $0.00500 per 1K tokens
```

---

## 🆘 Getting Additional Help

### Check Documentation

1. [Developer Starter Kit README](README.md)
2. [Microsoft Agent Framework Guides](docs/microsoft-agent-framework/)
3. [Azure AI Foundry Official Docs](https://learn.microsoft.com/azure/ai-foundry/)

### Community Support

- **GitHub Discussions:** [Ask questions and share solutions](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/discussions)
- **Azure Forums:** [Microsoft Q&A](https://learn.microsoft.com/answers/tags/133/azure-ai-foundry)

### Report Bugs

- **GitHub Issues:** [Report bugs or request features](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues)

### Enterprise Support

- **Azure Support Plans:** [Create a support ticket](https://portal.azure.com/#blade/Microsoft_Azure_Support/HelpAndSupportBlade)
- **Microsoft Unified Support:** For enterprise customers with support contracts

---

## 📊 Diagnostic Checklist

Before seeking help, collect this information:

- [ ] Azure region you're deploying to
- [ ] IaC tool (Bicep or Terraform)
- [ ] Deployment method (GitHub Actions, local CLI)
- [ ] Full error message and stack trace
- [ ] Deployment logs (GitHub Actions run ID)
- [ ] Azure subscription ID (sanitized)
- [ ] Resource group name
- [ ] Module/resource that failed

**Collect deployment logs:**

```bash
# Terraform
terraform plan > plan.log 2>&1
terraform apply > apply.log 2>&1

# Bicep
az deployment group create ... > deployment.log 2>&1
```

---

**Still stuck?** [Open an issue](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues) with the diagnostic information above.
