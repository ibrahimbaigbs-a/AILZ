# Azure Key Vault Integration for MCP Secrets

**Version:** 1.0  
**Last Updated:** December 4, 2025  
**Estimated Reading Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Table of Contents

- [Overview](#overview)
- [Glossary of Terms](#glossary-of-terms)
- [Why Key Vault Integration?](#why-key-vault-integration)
- [Architecture](#architecture)
- [How Secrets Are Stored](#how-secrets-are-stored)
- [Retrieving Secrets in Your Agent](#retrieving-secrets-in-your-agent)
- [Local Development](#local-development)
- [RBAC Model](#rbac-model)
- [Migration Guide](#migration-guide)
- [Best Practices](#best-practices)
- [Troubleshooting](#troubleshooting)
- [Next Steps](#next-steps)

---

## Overview

The Azure AI Foundry Developer Starter Kit automatically integrates **Azure Key Vault** to securely store and manage MCP (Model Context Protocol) authentication secrets. This eliminates the need for plaintext secrets in environment variables, configuration files, or code.

### What is Key Vault Integration?

**In Simple Terms:** Instead of storing your GitHub Personal Access Token, Azure DevOps PAT, or SQL connection strings as plain text in `.env` files, they are stored in Azure Key Vault. Your agent retrieves them at runtime using **managed identity** authentication (no passwords needed).

### Key Benefits

- ✅ **No Plaintext Secrets** - Secrets never appear in code, environment variables, or logs
- ✅ **Automatic Secret Storage** - GitHub workflow stores secrets in Key Vault during deployment
- ✅ **Managed Identity Authentication** - Agents authenticate via Azure AD (no credentials in code)
- ✅ **Audit Logging** - All secret access logged to Application Insights for compliance
- ✅ **Private Networking** - Key Vault accessible only via AI Landing Zone VNet (optional)
- ✅ **Secret Recovery** - Soft delete with 90-day retention for accidental deletion recovery

---

## 📚 Glossary of Terms

| Term                                 | Definition                                                                                                                   |
| ------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------- |
| **Azure Key Vault**                  | Azure service for securely storing and managing secrets, keys, and certificates with RBAC and audit logging                  |
| **Managed Identity**                 | Azure AD identity that allows resources to authenticate to Azure services without credentials in code                        |
| **RBAC (Role-Based Access Control)** | Azure authorization system that grants permissions based on roles (e.g., Key Vault Secrets User)                             |
| **Secret**                           | Sensitive configuration value (passwords, API keys, connection strings) stored encrypted in Key Vault                        |
| **DefaultAzureCredential**           | SDK class that automatically discovers and uses the best available authentication method (managed identity, Azure CLI, etc.) |
| **Soft Delete**                      | Key Vault feature that retains deleted secrets for 90 days, allowing recovery before permanent deletion                      |
| **Purge Protection**                 | Security feature preventing permanent deletion of secrets for compliance requirements                                        |
| **Private Endpoint**                 | Network interface that connects Azure resources privately within a VNet, blocking public internet access                     |

---

## Why Key Vault Integration?

### The Problem with Plaintext Secrets

**Before Key Vault Integration (❌ NOT RECOMMENDED):**

```dotenv
# .env file (INSECURE - plaintext secret exposed)
GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
AZURE_DEVOPS_PAT=xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

**Issues:**

- 🚨 Secrets exposed in files, logs, and error messages
- 🚨 No audit trail of who accessed secrets
- 🚨 Difficult to rotate secrets (must update all files)
- 🚨 Violates CIS Azure Foundations Benchmark and compliance requirements

### The Solution: Azure Key Vault

**After Key Vault Integration (✅ RECOMMENDED):**

```dotenv
# .env.mcp file (SECURE - references only, no values)
KEY_VAULT_URI=https://kv-myproject-dev.vault.azure.net
GITHUB_TOKEN_SECRET_NAME=GITHUB-TOKEN
```

```python
# agent.py (retrieve secret at runtime via managed identity)
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

credential = DefaultAzureCredential()
client = SecretClient(vault_url=os.getenv("KEY_VAULT_URI"), credential=credential)
github_token = client.get_secret("GITHUB-TOKEN").value  # Securely retrieved!
```

**Benefits:**

- ✅ No plaintext secrets anywhere in the codebase
- ✅ Complete audit log of all secret access (Application Insights)
- ✅ Centralized secret rotation (update once in Key Vault)
- ✅ Meets CIS Azure Foundations Benchmark 8.x compliance

---

## Architecture

### Key Vault Deployment Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                   AI Landing Zone VNet                          │
│                                                                 │
│  ┌─────────────────┐         ┌──────────────────┐             │
│  │  Container Apps │────────▶│   Key Vault      │             │
│  │  (Your Agent)   │         │  Private Endpoint│             │
│  │  Managed Identity│         │  (VNet-Only)     │             │
│  └─────────────────┘         └──────────────────┘             │
│         │                              │                        │
│         │                              │                        │
│         │ RBAC: Key Vault Secrets User │ Diagnostic Logs       │
│         │ (Read-Only Access)           │                        │
│         │                              ▼                        │
│         │                    ┌──────────────────┐              │
│         └───────────────────▶│ Application      │              │
│                               │ Insights         │              │
│                               │ (Audit Logs)     │              │
│                               └──────────────────┘              │
└────────────────────────────────────────────────────────────────┘
         ▲
         │
         │ Secure Access (VPN/Bastion)
         │
  ┌──────────────┐
  │  Developer   │
  │  (Security   │
  │   Group)     │
  │  RBAC: Key   │
  │  Vault Secrets│
  │  Officer     │
  └──────────────┘
```

### Components

1. **Azure Key Vault** - Stores MCP authentication secrets (GitHub tokens, Azure DevOps PATs, etc.)
2. **Private Endpoint** - Enables VNet-only access (no public internet exposure)
3. **Agent Managed Identity** - Authenticates to Key Vault without credentials
4. **Application Insights** - Logs all Key Vault operations for audit compliance
5. **Security Group** - Manages secrets via Azure Portal or CLI

---

## How Secrets Are Stored

### Automatic Secret Storage During Deployment

The GitHub Actions workflow (`deploy-new-project-bicep.yml`) automatically stores MCP authentication secrets in Key Vault:

#### Step 1: Provide Secrets via Workflow Inputs

When deploying a new project, provide secrets as workflow inputs:

```yaml
# GitHub Actions workflow dispatch inputs
github_token: "ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
azure_devops_pat: "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
sql_server_connection_string: "Server=myserver.database.windows.net;Database=mydb;..."
terraform_cloud_token: "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
```

#### Step 2: Workflow Stores Secrets in Key Vault

The `store-mcp-secrets` job runs after infrastructure deployment:

```yaml
store-mcp-secrets:
  needs: [deploy-infrastructure]
  steps:
    - name: Store MCP Secrets
      run: |
        # Store GitHub token
        az keyvault secret set \
          --vault-name "kv-myproject-dev" \
          --name "GITHUB-TOKEN" \
          --value "${{ inputs.github_token }}"

        # Store Azure DevOps PAT
        az keyvault secret set \
          --vault-name "kv-myproject-dev" \
          --name "AZURE-DEVOPS-PAT" \
          --value "${{ inputs.azure_devops_pat }}"
```

#### Step 3: Secrets Stored Securely

Secrets are stored in Key Vault with:

- **Encryption at Rest:** Azure-managed keys (or customer-managed keys with Premium SKU)
- **Soft Delete:** 90-day retention for recovery
- **Audit Logs:** All operations logged to Application Insights
- **RBAC:** Only authorized identities can access

### Secret Naming Conventions

| MCP Server      | Secret Name in Key Vault       | Environment Variable                                                    |
| --------------- | ------------------------------ | ----------------------------------------------------------------------- |
| GitHub          | `GITHUB-TOKEN`                 | `GITHUB_TOKEN_SECRET_NAME=GITHUB-TOKEN`                                 |
| Azure DevOps    | `AZURE-DEVOPS-PAT`             | `AZURE_DEVOPS_PAT_SECRET_NAME=AZURE-DEVOPS-PAT`                         |
| SQL Server      | `SQL-SERVER-CONNECTION-STRING` | `SQL_SERVER_CONNECTION_STRING_SECRET_NAME=SQL-SERVER-CONNECTION-STRING` |
| Terraform Cloud | `TERRAFORM-CLOUD-TOKEN`        | `TERRAFORM_CLOUD_TOKEN_SECRET_NAME=TERRAFORM-CLOUD-TOKEN`               |

**Naming Convention:** Use **UPPERCASE-WITH-HYPHENS** for Key Vault secret names (e.g., `GITHUB-TOKEN`, not `github_token`).

---

## Retrieving Secrets in Your Agent

### Python Example

```python
"""
Retrieve MCP authentication secrets from Azure Key Vault
"""
import os
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

def get_secret_from_keyvault(secret_name: str) -> str:
    """Retrieve secret from Azure Key Vault using managed identity.

    Args:
        secret_name: Name of the secret in Key Vault (e.g., 'GITHUB-TOKEN')

    Returns:
        Secret value from Key Vault

    Raises:
        Exception: If Key Vault is unreachable or secret not found
    """
    try:
        # Get Key Vault URI from environment
        key_vault_uri = os.getenv('KEY_VAULT_URI')
        if not key_vault_uri:
            raise ValueError("KEY_VAULT_URI environment variable not set")

        # Initialize Key Vault client with managed identity
        credential = DefaultAzureCredential()
        client = SecretClient(vault_url=key_vault_uri, credential=credential)

        # Retrieve secret
        print(f"Retrieving secret '{secret_name}' from Key Vault...")
        secret = client.get_secret(secret_name)
        print(f"✅ Successfully retrieved secret '{secret_name}'")

        return secret.value

    except Exception as e:
        print(f"❌ Failed to retrieve secret '{secret_name}': {e}")
        print("💡 For local development, ensure you're connected via VPN/Bastion")
        raise

# Example usage in agent
github_token_secret_name = os.getenv('GITHUB_TOKEN_SECRET_NAME', 'GITHUB-TOKEN')
github_token = get_secret_from_keyvault(github_token_secret_name)

# Use github_token for MCP server authentication
print(f"GitHub token retrieved: {github_token[:5]}...")  # Mask secret in logs
```

### .NET Example

```csharp
using System;
using System.Threading.Tasks;
using Azure.Identity;
using Azure.Security.KeyVault.Secrets;

/// <summary>
/// Retrieve MCP authentication secrets from Azure Key Vault
/// </summary>
public class KeyVaultHelper
{
    /// <summary>
    /// Retrieve secret from Azure Key Vault using managed identity.
    /// </summary>
    /// <param name="secretName">Name of the secret in Key Vault (e.g., "GITHUB-TOKEN")</param>
    /// <param name="keyVaultUri">Key Vault URI from environment variable</param>
    /// <returns>Secret value from Key Vault</returns>
    public static async Task<string> GetSecretFromKeyVault(string secretName, string keyVaultUri)
    {
        try
        {
            if (string.IsNullOrEmpty(keyVaultUri))
            {
                throw new InvalidOperationException("KEY_VAULT_URI environment variable not set");
            }

            // Initialize Key Vault client with managed identity
            var credential = new DefaultAzureCredential();
            var client = new SecretClient(new Uri(keyVaultUri), credential);

            // Retrieve secret
            Console.WriteLine($"Retrieving secret '{secretName}' from Key Vault...");
            var secret = await client.GetSecretAsync(secretName);
            Console.WriteLine($"✅ Successfully retrieved secret '{secretName}'");

            return secret.Value.Value;
        }
        catch (Exception ex)
        {
            Console.WriteLine($"❌ Failed to retrieve secret '{secretName}': {ex.Message}");
            Console.WriteLine("💡 For local development, ensure you're connected via VPN/Bastin");
            throw;
        }
    }
}

// Example usage in agent
var keyVaultUri = Environment.GetEnvironmentVariable("KEY_VAULT_URI");
var githubTokenSecretName = Environment.GetEnvironmentVariable("GITHUB_TOKEN_SECRET_NAME") ?? "GITHUB-TOKEN";
var githubToken = await KeyVaultHelper.GetSecretFromKeyVault(githubTokenSecretName, keyVaultUri);

// Use githubToken for MCP server authentication
Console.WriteLine($"GitHub token retrieved: {githubToken.Substring(0, Math.Min(5, githubToken.Length))}...");
```

### Node.js Example

```typescript
/**
 * Retrieve MCP authentication secrets from Azure Key Vault
 */
import { DefaultAzureCredential } from "@azure/identity";
import { SecretClient } from "@azure/keyvault-secrets";

/**
 * Retrieve secret from Azure Key Vault using managed identity.
 * @param secretName - Name of the secret in Key Vault (e.g., 'GITHUB-TOKEN')
 * @returns Secret value from Key Vault
 */
async function getSecretFromKeyVault(secretName: string): Promise<string> {
  try {
    const keyVaultUri = process.env.KEY_VAULT_URI;
    if (!keyVaultUri) {
      throw new Error("KEY_VAULT_URI environment variable not set");
    }

    // Initialize Key Vault client with managed identity
    const credential = new DefaultAzureCredential();
    const client = new SecretClient(keyVaultUri, credential);

    // Retrieve secret
    console.log(`Retrieving secret '${secretName}' from Key Vault...`);
    const secret = await client.getSecret(secretName);
    console.log(`✅ Successfully retrieved secret '${secretName}'`);

    return secret.value!;
  } catch (error) {
    console.error(
      `❌ Failed to retrieve secret '${secretName}': ${error.message}`
    );
    console.warn(
      "💡 For local development, ensure you're connected via VPN/Bastion"
    );
    throw error;
  }
}

// Example usage in agent
const githubTokenSecretName =
  process.env.GITHUB_TOKEN_SECRET_NAME || "GITHUB-TOKEN";
const githubToken = await getSecretFromKeyVault(githubTokenSecretName);

// Use githubToken for MCP server authentication
console.log(`GitHub token retrieved: ${githubToken.substring(0, 5)}...`);
```

### Best Practices for Secret Retrieval

1. **Cache Secrets in Memory** (with expiration)

   ```python
   from datetime import datetime, timedelta

   class SecretCache:
       def __init__(self, ttl_minutes=60):
           self.cache = {}
           self.ttl = timedelta(minutes=ttl_minutes)

       def get_secret(self, secret_name):
           if secret_name in self.cache:
               value, timestamp = self.cache[secret_name]
               if datetime.now() - timestamp < self.ttl:
                   return value  # Return cached value

           # Retrieve from Key Vault and cache
           value = get_secret_from_keyvault(secret_name)
           self.cache[secret_name] = (value, datetime.now())
           return value
   ```

2. **Mask Secrets in Logs**

   ```python
   # ❌ BAD - exposes full secret
   print(f"GitHub token: {github_token}")

   # ✅ GOOD - masks secret
   print(f"GitHub token: {github_token[:5]}...")
   ```

3. **Handle Errors Gracefully**
   ```python
   try:
       github_token = get_secret_from_keyvault("GITHUB-TOKEN")
   except Exception as e:
       logger.warning(f"Optional: GitHub token not available: {e}")
       # Continue with degraded functionality (e.g., skip GitHub MCP)
   ```

---

## Local Development

When developing agents locally, you need to access Key Vault from your development machine. The AI Landing Zone uses **private endpoints**, so direct public internet access is blocked.

### Option 1: Azure Bastion (Recommended for Windows 365/JumpBox)

If you're using Windows 365 Cloud PC or JumpBox VM within the AI Landing Zone VNet:

1. **Connect via Azure Bastion:**

   ```bash
   # No special configuration needed - you're already in the VNet!
   ```

2. **Run agent as usual:**
   ```bash
   python agent.py  # Key Vault accessible via private endpoint
   ```

### Option 2: VPN Connection to AI Landing Zone VNet

If you're developing from your local machine:

1. **Configure Point-to-Site VPN:**

   - Follow [Azure VPN Gateway P2S Configuration](https://learn.microsoft.com/azure/vpn-gateway/point-to-site-about)
   - Connect to AI Landing Zone VNet

2. **Run agent with VPN connected:**
   ```bash
   python agent.py  # Key Vault accessible via VPN tunnel
   ```

### Option 3: Local Docker with Stub Secrets (No VNet Access)

For offline development or when VNet access is unavailable:

1. **Create local `.env.local` file with stub secrets:**

   ```dotenv
   # .env.local (local development only - NOT committed to repo)
   GITHUB_PERSONAL_ACCESS_TOKEN=ghp_local_stub_token_for_testing
   AZURE_DEVOPS_PAT=local_stub_pat_for_testing
   ```

2. **Update agent code to fallback to local secrets:**

   ```python
   import os
   from dotenv import load_dotenv

   # Try Key Vault first, fallback to local .env
   try:
       github_token = get_secret_from_keyvault("GITHUB-TOKEN")
   except Exception as e:
       print("⚠️ Key Vault unreachable, using local .env.local for development")
       load_dotenv('.env.local')
       github_token = os.getenv('GITHUB_PERSONAL_ACCESS_TOKEN')
   ```

3. **Add `.env.local` to `.gitignore`:**
   ```gitignore
   # Never commit local development secrets!
   .env.local
   ```

### Azure CLI Authentication for Local Development

When using Option 1 or Option 2, authenticate via Azure CLI:

```bash
# Login to Azure (opens browser)
az login

# Set subscription
az account set --subscription "your-subscription-id"

# Verify Key Vault access
az keyvault secret show --vault-name "kv-myproject-dev" --name "GITHUB-TOKEN"
```

**How It Works:** `DefaultAzureCredential` automatically uses your Azure CLI credentials when running locally.

---

## RBAC Model

### Role Assignments

The Key Vault integration uses two RBAC roles:

| Role                          | Assigned To                 | Permissions                          | Use Case                               |
| ----------------------------- | --------------------------- | ------------------------------------ | -------------------------------------- |
| **Key Vault Secrets Officer** | Security Group (Developers) | Create, Update, Delete, List secrets | Manage secrets via Azure Portal or CLI |
| **Key Vault Secrets User**    | Agent Managed Identity      | Get, List secrets (read-only)        | Retrieve secrets at runtime            |

### Security Group (Secrets Officer)

**Purpose:** Developers manage MCP authentication secrets via Azure Portal or Azure CLI.

**Permissions:**

- ✅ Create new secrets
- ✅ Update existing secrets
- ✅ Delete secrets (soft delete, recoverable for 90 days)
- ✅ List all secrets
- ❌ Cannot purge secrets permanently (unless purge protection disabled)

**How to add users to security group:**

```bash
# Get security group object ID
SECURITY_GROUP_ID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# Add user to security group
az ad group member add \
  --group "$SECURITY_GROUP_ID" \
  --member-id "user-object-id"
```

### Agent Managed Identity (Secrets User)

**Purpose:** Agents retrieve secrets at runtime without storing credentials in code.

**Permissions:**

- ✅ Get secret value
- ✅ List secret names
- ❌ Cannot create, update, or delete secrets

**How it works:**

1. Agent deployed to Azure Container Apps with **system-assigned managed identity**
2. Managed identity automatically assigned **Key Vault Secrets User** role during deployment
3. Agent uses `DefaultAzureCredential()` to authenticate (no passwords/keys needed)

### Verifying RBAC Permissions

```bash
# List all role assignments on Key Vault
KEY_VAULT_ID="/subscriptions/.../resourceGroups/.../providers/Microsoft.KeyVault/vaults/kv-myproject-dev"

az role assignment list --scope "$KEY_VAULT_ID" \
  --query "[?roleDefinitionName=='Key Vault Secrets Officer' || roleDefinitionName=='Key Vault Secrets User']"
```

Expected output:

```json
[
  {
    "roleDefinitionName": "Key Vault Secrets Officer",
    "principalName": "AI-Foundry-Developers",
    "principalType": "Group"
  },
  {
    "roleDefinitionName": "Key Vault Secrets User",
    "principalName": "mcp-github-myproject-dev",
    "principalType": "ServicePrincipal" // Managed identity
  }
]
```

---

## Migration Guide

### Migrating from Plaintext .env Files to Key Vault

**Scenario:** You have existing agents using plaintext secrets in `.env` files and want to migrate to Key Vault.

#### Step 1: Identify Plaintext Secrets

Review your `.env` file and identify all secrets:

```dotenv
# OLD .env file (plaintext secrets)
GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
AZURE_DEVOPS_PAT=xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
SQL_CONNECTION_STRING=Server=myserver.database.windows.net;Database=mydb;User=admin;Password=xxxxx;
```

#### Step 2: Store Secrets in Key Vault

Use Azure CLI or workflow to store secrets:

```bash
# Store GitHub token
az keyvault secret set \
  --vault-name "kv-myproject-dev" \
  --name "GITHUB-TOKEN" \
  --value "ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"

# Store Azure DevOps PAT
az keyvault secret set \
  --vault-name "kv-myproject-dev" \
  --name "AZURE-DEVOPS-PAT" \
  --value "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"

# Store SQL connection string
az keyvault secret set \
  --vault-name "kv-myproject-dev" \
  --name "SQL-SERVER-CONNECTION-STRING" \
  --value "Server=myserver.database.windows.net;Database=mydb;User=admin;Password=xxxxx;"
```

#### Step 3: Update .env File with References

Replace plaintext secrets with Key Vault references:

```dotenv
# NEW .env.mcp file (Key Vault references only)
KEY_VAULT_URI=https://kv-myproject-dev.vault.azure.net
KEY_VAULT_NAME=kv-myproject-dev

# Secret names (not values!)
GITHUB_TOKEN_SECRET_NAME=GITHUB-TOKEN
AZURE_DEVOPS_PAT_SECRET_NAME=AZURE-DEVOPS-PAT
SQL_SERVER_CONNECTION_STRING_SECRET_NAME=SQL-SERVER-CONNECTION-STRING
```

#### Step 4: Update Agent Code

**Before (Plaintext):**

```python
import os
from dotenv import load_dotenv

load_dotenv('.env')
github_token = os.getenv('GITHUB_PERSONAL_ACCESS_TOKEN')  # ❌ Plaintext
```

**After (Key Vault):**

```python
import os
from dotenv import load_dotenv
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

load_dotenv('.env.mcp')

# Retrieve from Key Vault
credential = DefaultAzureCredential()
client = SecretClient(vault_url=os.getenv('KEY_VAULT_URI'), credential=credential)
github_token_secret_name = os.getenv('GITHUB_TOKEN_SECRET_NAME', 'GITHUB-TOKEN')
github_token = client.get_secret(github_token_secret_name).value  # ✅ Secure
```

#### Step 5: Test Migration

1. **Test locally** (via VPN/Bastion or with local `.env.local` fallback)
2. **Deploy to dev environment** and verify secret retrieval works
3. **Delete plaintext `.env` file** (or move to `.env.backup` temporarily)
4. **Verify no plaintext secrets in code** using `gitleaks` or `truffleHog`

#### Step 6: Secret Rotation Best Practices

After migration, establish secret rotation schedule:

```bash
# Rotate GitHub token (example: every 90 days)
NEW_GITHUB_TOKEN="ghp_new_token_xxxxxxxxxxxxxxxxxxxxxxxxxxxx"

# Update in Key Vault
az keyvault secret set \
  --vault-name "kv-myproject-dev" \
  --name "GITHUB-TOKEN" \
  --value "$NEW_GITHUB_TOKEN"

# No agent code changes needed! Next restart picks up new secret automatically.
```

---

## Best Practices

### 1. Secret Naming Conventions

✅ **DO:**

- Use `UPPERCASE-WITH-HYPHENS` for Key Vault secret names
- Examples: `GITHUB-TOKEN`, `AZURE-DEVOPS-PAT`, `SQL-SERVER-CONNECTION-STRING`

❌ **DON'T:**

- Use lowercase or underscores: `github_token`, `azure-devops-pat`
- Embed environment in name: `GITHUB-TOKEN-DEV` (use separate Key Vaults per environment instead)

### 2. Secret Rotation

**Recommended Rotation Schedule:**

| Secret Type                  | Rotation Frequency | Automation                                              |
| ---------------------------- | ------------------ | ------------------------------------------------------- |
| GitHub Personal Access Token | 90 days            | Manual (GitHub doesn't support auto-rotation)           |
| Azure DevOps PAT             | 90 days            | Manual (Azure DevOps doesn't support auto-rotation)     |
| SQL Connection String        | 180 days           | Use Azure Managed Identity instead (no rotation needed) |
| API Keys                     | 60 days            | Check if provider supports auto-rotation                |

**How to Rotate:**

```bash
# 1. Generate new secret (GitHub, Azure DevOps portal, etc.)
NEW_SECRET="new_secret_value_xxxxx"

# 2. Update in Key Vault (creates new version, keeps old versions)
az keyvault secret set \
  --vault-name "kv-myproject-dev" \
  --name "GITHUB-TOKEN" \
  --value "$NEW_SECRET"

# 3. Restart agent to pick up new secret
az containerapp revision restart \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev"
```

### 3. Audit Logging and Monitoring

**Enable Diagnostic Settings** (automatically configured during deployment):

```bash
# Verify diagnostic settings
az monitor diagnostic-settings list \
  --resource "/subscriptions/.../providers/Microsoft.KeyVault/vaults/kv-myproject-dev"
```

**Query Audit Logs in Application Insights:**

```kusto
// All Key Vault operations (last 24 hours)
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.KEYVAULT"
| where TimeGenerated > ago(24h)
| project TimeGenerated, OperationName, CallerIPAddress, identity_claim_appid_g, ResultType
| order by TimeGenerated desc
```

**Set Up Alerts:**

```bash
# Alert on failed Key Vault access attempts
az monitor metrics alert create \
  --name "KeyVault-Failed-Access-Alert" \
  --resource-group "rg-myproject-dev" \
  --scopes "/subscriptions/.../providers/Microsoft.KeyVault/vaults/kv-myproject-dev" \
  --condition "total Availability < 95" \
  --description "Alert when Key Vault availability drops below 95%"
```

### 4. Access Reviews

**Monthly Access Review Checklist:**

- [ ] Review all RBAC role assignments on Key Vault
- [ ] Remove unused service principals (decommissioned agents)
- [ ] Verify security group members are current employees
- [ ] Check for any public network access (should be disabled with private endpoints)
- [ ] Review soft-deleted secrets (recover or purge)

```bash
# List all role assignments
az role assignment list \
  --scope "/subscriptions/.../providers/Microsoft.KeyVault/vaults/kv-myproject-dev" \
  --output table

# List soft-deleted secrets
az keyvault secret list-deleted --vault-name "kv-myproject-dev"
```

### 5. Cost Optimization

**Key Vault Pricing (as of December 2025):**

| SKU      | Secret Operations           | HSM-Backed Keys | Monthly Cost (Estimate)                 |
| -------- | --------------------------- | --------------- | --------------------------------------- |
| Standard | $0.03 per 10,000 operations | ❌ No           | $0.03/month (9 secrets, 1000 ops/month) |
| Premium  | $0.03 per 10,000 operations | ✅ Yes          | $1.00/month per key + operations        |

**Cost Optimization Tips:**

1. **Cache secrets in memory** (avoid repeated Key Vault calls)

   - Cache for 60 minutes (balance freshness vs. cost)
   - Refresh on 401 Unauthorized errors (secret rotated)

2. **Use Standard SKU for dev/test** (Premium only for production compliance requirements)

3. **Batch secret retrieval** (retrieve multiple secrets in one connection)
   ```python
   # Retrieve all secrets at agent startup (1 connection)
   secrets = {
       "github": client.get_secret("GITHUB-TOKEN").value,
       "azure_devops": client.get_secret("AZURE-DEVOPS-PAT").value,
       "sql": client.get_secret("SQL-SERVER-CONNECTION-STRING").value
   }
   ```

---

## Troubleshooting

### Common Issues and Solutions

#### Issue 1: "Access Denied" when retrieving secret

**Error:**

```
Azure.RequestFailedException: The user, group or application 'appid=xxx' does not have secrets get permission
```

**Root Cause:** Managed identity not assigned Key Vault Secrets User role.

**Solution:**

```bash
# Get agent managed identity principal ID
PRINCIPAL_ID=$(az containerapp show \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev" \
  --query "identity.principalId" -o tsv)

# Assign Key Vault Secrets User role
az role assignment create \
  --role "Key Vault Secrets User" \
  --assignee "$PRINCIPAL_ID" \
  --scope "/subscriptions/.../providers/Microsoft.KeyVault/vaults/kv-myproject-dev"

# Wait 5-10 minutes for RBAC propagation
sleep 300

# Restart agent
az containerapp revision restart \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev"
```

#### Issue 2: DNS resolution failure (private endpoint)

**Error:**

```
gaierror: [Errno -2] Name or service not known: kv-myproject-dev.vault.azure.net
```

**Root Cause:** Private DNS zone not configured or agent not in VNet.

**Solution:**

```bash
# Verify Private DNS zone exists
az network private-dns zone show \
  --resource-group "rg-myproject-dev" \
  --name "privatelink.vaultcore.azure.net"

# Verify VNet link
az network private-dns link vnet list \
  --resource-group "rg-myproject-dev" \
  --zone-name "privatelink.vaultcore.azure.net"

# Test DNS resolution from Container App
az containerapp exec \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev" \
  --command "nslookup kv-myproject-dev.vault.azure.net"

# Expected: Should resolve to private IP (10.x.x.x)
```

#### Issue 3: "Secret not found" error

**Error:**

```
Azure.RequestFailedException: A secret with (name/id) GITHUB-TOKEN was not found
```

**Root Cause:** Secret name mismatch or secret not yet stored in Key Vault.

**Solution:**

```bash
# List all secrets
az keyvault secret list --vault-name "kv-myproject-dev" --query "[].name" -o tsv

# Verify secret name exactly matches (case-sensitive!)
# Correct: GITHUB-TOKEN
# Incorrect: github-token, Github-Token, GITHUB_TOKEN

# Store missing secret
az keyvault secret set \
  --vault-name "kv-myproject-dev" \
  --name "GITHUB-TOKEN" \
  --value "ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
```

#### Issue 4: Local development - "DefaultAzureCredential failed to retrieve token"

**Error:**

```
azure.identity.CredentialUnavailableError: DefaultAzureCredential failed to retrieve a token from the included credentials
```

**Root Cause:** Not authenticated via Azure CLI or not connected to VNet.

**Solution:**

```bash
# Option 1: Authenticate via Azure CLI
az login
az account set --subscription "your-subscription-id"

# Option 2: Use local .env.local fallback (see Local Development section)
# Create .env.local with stub secrets for offline testing
```

#### Issue 5: "Soft deleted vault with the same name already exists"

**Error:**

```
Code: VaultAlreadyExists
Message: Soft deleted vault with the same name exists
```

**Root Cause:** Key Vault was recently deleted (soft delete enabled, 90-day retention).

**Solution:**

```bash
# Option 1: Recover soft-deleted vault
az keyvault recover --name "kv-myproject-dev"

# Option 2: Purge soft-deleted vault (PERMANENT - use with caution!)
az keyvault purge --name "kv-myproject-dev"

# Option 3: Use different Key Vault name
# Update projectName in workflow to generate new name
```

### Debugging Commands

```bash
# Test Key Vault connectivity
az keyvault secret list --vault-name "kv-myproject-dev"

# Get secret value (for debugging only - don't log in production!)
az keyvault secret show --vault-name "kv-myproject-dev" --name "GITHUB-TOKEN" --query "value"

# Check RBAC permissions
az role assignment list \
  --scope "/subscriptions/.../providers/Microsoft.KeyVault/vaults/kv-myproject-dev" \
  --assignee "your-user-object-id-or-principal-id"

# View Key Vault diagnostic logs
az monitor diagnostic-settings show \
  --resource "/subscriptions/.../providers/Microsoft.KeyVault/vaults/kv-myproject-dev" \
  --name "key-vault-diagnostics"
```

---

## Next Steps

### 1. Verify Key Vault Integration

✅ **Checklist:**

- [ ] Key Vault deployed with private endpoint
- [ ] MCP authentication secrets stored in Key Vault
- [ ] Agent retrieves secrets successfully via managed identity
- [ ] No plaintext secrets in code or `.env` files
- [ ] RBAC roles assigned correctly (Secrets Officer + Secrets User)
- [ ] Diagnostic logs flowing to Application Insights

### 2. Implement Secret Rotation

- [ ] Document secret rotation schedule (90 days for tokens, 180 days for passwords)
- [ ] Set calendar reminders for rotation
- [ ] Test rotation process in dev environment
- [ ] Update runbooks with rotation procedures

### 3. Set Up Monitoring and Alerts

- [ ] Create Azure Monitor alert for Key Vault failed access attempts
- [ ] Query Application Insights logs for audit compliance
- [ ] Review audit logs monthly
- [ ] Document incident response procedures

### 4. Advanced Security (Optional)

- [ ] Enable customer-managed keys (CMK) with Premium SKU
- [ ] Configure Key Vault firewall rules (in addition to private endpoint)
- [ ] Implement secret versioning and rollback procedures
- [ ] Set up Azure Policy for Key Vault compliance enforcement

---

## Resources

### Official Microsoft Documentation

- **[Azure Key Vault Overview](https://learn.microsoft.com/azure/key-vault/general/overview)** - Core concepts and architecture
- **[Managed Identities](https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/overview)** - Authentication without credentials
- **[DefaultAzureCredential](https://learn.microsoft.com/dotnet/api/azure.identity.defaultazurecredential)** - SDK authentication patterns
- **[Key Vault RBAC](https://learn.microsoft.com/azure/key-vault/general/rbac-guide)** - Role-based access control guide

### Developer Starter Kit Documentation

- **[Private Networking Guide](../networking/PRIVATE_NETWORKING.md)** - VNet integration and private endpoints
- **[MCP Configuration](../MCP_CONFIGURATION.md)** - MCP server setup and authentication
- **[Troubleshooting Guide](../troubleshooting/TROUBLESHOOTING.md)** - Common issues and solutions
- **[Security Red Teaming](../SECURITY_RED_TEAMING.md)** - Security testing and validation

### SDK Documentation

- **[Python: azure-keyvault-secrets](https://learn.microsoft.com/python/api/overview/azure/keyvault-secrets-readme)** - Python SDK reference
- **[.NET: Azure.Security.KeyVault.Secrets](https://learn.microsoft.com/dotnet/api/azure.security.keyvault.secrets)** - .NET SDK reference
- **[Node.js: @azure/keyvault-secrets](https://learn.microsoft.com/javascript/api/@azure/keyvault-secrets)** - Node.js SDK reference

### Compliance and Best Practices

- **[CIS Azure Foundations Benchmark](https://www.cisecurity.org/benchmark/azure)** - Security baseline
- **[Microsoft Cloud Security Benchmark](https://learn.microsoft.com/security/benchmark/azure/)** - Cloud security guidance
- **[Azure Security Best Practices](https://learn.microsoft.com/azure/security/fundamentals/best-practices-and-patterns)** - Security patterns

---

**Questions or Issues?** See [Troubleshooting Guide](../troubleshooting/TROUBLESHOOTING.md) or open an issue in the repository.
