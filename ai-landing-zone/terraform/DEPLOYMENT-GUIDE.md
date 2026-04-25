# AI Landing Zone - Terraform Deployment Guide

> **Version**: 1.9.4 | **Last Updated**: February 4, 2026 | **Estimated Setup Time**: 45-90 minutes | **Difficulty**: ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

| Term | Definition |
|------|------------|
| **tfvars** | Terraform variable files containing deployment configuration values |
| **Soft-Delete** | Azure feature that retains deleted resources for recovery (30-90 days) |
| **State File** | Terraform file tracking real-world resources and their configuration |
| **Managed Identity** | Azure identity service for secure resource-to-resource authentication |
| **RBAC Propagation** | Time delay for Azure role assignments to become effective |
| **Suffix Rotation** | Changing version suffixes to generate new resource names |

---

## Table of Contents

1. [Identity Propagation Wait Controls](#identity-propagation-wait-controls)
2. [Preventing Soft-Delete Resource Conflicts](#preventing-soft-delete-resource-conflicts)
3. [Recovery Strategies](#recovery-strategies-use-only-when-conflicts-occur)
4. [Troubleshooting](#troubleshooting)
5. [Next Steps](#next-steps)

---

## Identity Propagation Wait Controls

Azure AI Foundry and Azure AI Search occasionally require additional time for their managed identities to finish provisioning. The Terraform workflow now exposes two ways to tune these waits without editing module code:

### ⚙️ Option 1: Workflow Input (GitHub Actions)

Pass a JSON payload when running the GitHub Actions workflow:

```json
{
  "waitOverrides": {
    "aiFoundryIdentitySeconds": 900,
    "aiSearchIdentitySeconds": 480
  }
}
```

Each value must be a positive integer (in seconds). The workflow automatically forwards these values as `-var` overrides so they take precedence over tfvars files. The same JSON payload also keeps the existing emergency `replaceResources` escape hatch (see Strategy 1 below) through the `"replaceResources": []` array.

### ⚙️ Option 2: Terraform Variables (Local/CLI)

Set `ai_foundry_identity_wait_seconds` and `ai_search_identity_wait_seconds` in your tfvars file or via `-var` CLI arguments when running Terraform locally:

```hcl
ai_foundry_identity_wait_seconds = 900
ai_search_identity_wait_seconds  = 480
```

💡 **Behind the scenes:** These variables default to 900s and 480s respectively. The AI Foundry value controls a resilient polling script (`scripts/terraform/get-ai-foundry-identity.ps1`) that queries Azure via `az rest` until the hub's principal ID becomes available, so you can safely raise the number when regions experience longer propagation delays.

---

## Preventing Soft-Delete Resource Conflicts

### ✅ Recommended: Random Suffix Version Rotation (Preventive)

**Use this approach for all routine deployments to avoid conflicts entirely.**

Before each deployment, increment the suffix version in your tfvars file:

```hcl
# In dev-full.tfvars
soft_delete_suffix_version = "v4"  # Increment from v3
```

**How it works:**

- Generates new random suffixes for all soft-delete resources (Key Vault, App Configuration, API Management)
- Prevents naming conflicts with soft-deleted resources from previous deployments
- Uses Terraform's `random_string` keeper pattern to force regeneration
- Only recreates resources that use the suffix (~3-5 resources, typically)
- Preserves all other infrastructure (networking, compute, storage, etc.)

**When to increment:**

| Scenario | Action |
|----------|--------|
| ✅ Before each major deployment cycle | Increment version |
| ✅ After any failed deployment | Increment version |
| ✅ Quarterly as preventive maintenance | Increment version |
| ✅ When deploying to a fresh resource group | Use `v1` |

**Benefits:**

- **Zero manual intervention**: Just change one version number
- **No resource address knowledge required**: No need to know Terraform module paths
- **Fast**: Only recreates ~3-5 soft-delete resources (5-10 minutes)
- **Safe**: Preserves all other infrastructure
- **Proactive**: Prevents conflicts before they happen

**Example workflow:**

```powershell
# 1. Edit dev-full.tfvars
# Change: soft_delete_suffix_version = "v3"
# To:     soft_delete_suffix_version = "v4"

# 2. Deploy via GitHub Actions or locally
terraform plan -var-file="dev-full.tfvars"
terraform apply -var-file="dev-full.tfvars"

# Done! New suffixes generated, no conflicts.
```

---

## Recovery Strategies (Use Only When Conflicts Occur)

### Strategy 1: Targeted Resource Replacement (Recovery Tool)

**Use this only when a deployment fails with a soft-delete conflict error.**

When encountering soft-delete conflicts, use Terraform's `-replace` option via the GitHub Actions workflow:

**Via GitHub Actions (Recommended):**

1. Navigate to: Actions → Deploy AI Landing Zone Terraform → Run workflow
2. Set `advanced-options-json` to `{"replaceResources": ["<terraform-address>"]}` using the resource address from the error message
3. Example: `{"replaceResources": ["module.avm_res_keyvault_vault.azurerm_key_vault.this"]}`
4. Run the workflow with action: `apply`

**Via Local Terraform:**

```powershell
# Identify the conflicting resource from error message
# Example error: Key Vault "kv-ailz-dev-eus2-abc123" conflicts with soft-deleted vault

# Replace only the specific soft-delete resource
terraform apply -replace="module.avm_res_keyvault_vault.azurerm_key_vault.this" -var-file="dev-full.tfvars"

# Or for App Configuration
terraform apply -replace="module.app_configuration[0].azurerm_app_configuration.this" -var-file="dev-full.tfvars"

# Or for API Management (takes 30-45 minutes)
terraform apply -replace="module.apim[0].azurerm_api_management.this" -var-file="dev-full.tfvars"
```

**Benefits:**

- Only recreates the conflicting resource
- Preserves all other infrastructure
- Generates new random suffix automatically
- Faster than full resource group deletion (5 min vs 60 min)

**When to use:**

- ❌ Not for routine deployments (use suffix rotation instead)
- ✅ When deployment fails with soft-delete conflict error
- ✅ When you want to replace just one or two specific resources
- ✅ When state is clean and you need surgical fix

### Strategy 2: Manual Purge (Fast but Destructive)

**Use only for development/test environments when you need immediate redeployment.**

If you need immediate redeployment with the same names and cannot wait for soft-delete retention periods:

```powershell
# Purge soft-deleted Key Vault (requires Key Vault Contributor + permissions)
az keyvault purge --name kv-ailz-dev-eus2-abc123 --location eastus2

# Purge soft-deleted App Configuration
az appconfig delete --name appcs-appcfg-ailz-dev-eus2-abc123 --resource-group <rg-name> --yes
# Then purge from soft-delete
az appconfig purge --name appcs-appcfg-ailz-dev-eus2-abc123 --location eastus2

# Purge soft-deleted API Management
az apim deletedservice purge --service-name apim-ailz-dev-eus2-abc123 --location eastus2
```

**⚠️ Warning:**

- Purging permanently destroys data and is **irreversible**
- Only use for dev/test environments
- Not recommended for production
- Prefer suffix rotation for safety

**When to use:**

- ✅ Development/test environments only
- ✅ When you have proper permissions
- ✅ When you need the exact same resource names immediately
- ❌ Never use in production

### Strategy 3: Clean State Reset (Nuclear Option)

**Use only when state is corrupted or you need to start completely fresh.**

When Terraform state is corrupted, out of sync, or you need to deploy to a completely clean environment:

```powershell
# 1. Backup existing state
Copy-Item terraform.tfstate "terraform.tfstate.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"

# 2. Remove state files
Remove-Item terraform.tfstate, terraform.tfstate.*.backup

# 3. Delete resource group completely
az group delete --name rg-ai-lz-tf-eastus2-dev-000 --yes --no-wait

# 4. Monitor deletion (wait for completion)
az group show --name rg-ai-lz-tf-eastus2-dev-000
# When this returns "ResourceGroupNotFound", deletion is complete

# 5. Initialize fresh state
terraform init

# 6. Deploy fresh (increment suffix version first!)
# Edit dev-full.tfvars: soft_delete_suffix_version = "v4"
terraform apply -var-file="dev-full.tfvars"
```

**Timeline:** 30-60 minutes (RG deletion + full deployment)

**When to use:**

- ✅ Terraform state is corrupted or lost
- ✅ Multiple orphaned resources from failed deployments
- ✅ Starting completely fresh in new environment
- ❌ Not for routine deployments (extremely slow)
- ❌ Not for single resource conflicts (use Strategy 1 instead)

---

## Deployment Workflow Decision Tree

```
┌─────────────────────────────────────────────────────────────┐
│ Are you doing a routine deployment?                         │
└─────────────────────────────────────────────────────────────┘
                         │
                         ├─ YES → Use Suffix Rotation (Preventive)
                         │        1. Edit dev-full.tfvars
                         │        2. Increment: soft_delete_suffix_version = "v4"
                         │        3. Deploy normally
                         │        ✅ Zero conflicts, ~5-10 minutes
                         │
                         └─ NO → Did deployment fail with conflict error?
                                  │
                                  ├─ YES → Is state clean?
                                  │        │
                                  │        ├─ YES → Use Strategy 1: terraform apply -replace
                                  │        │        ✅ Surgical fix, ~5 minutes
                                  │        │
                                  │        └─ NO → Use Strategy 3: Clean State Reset
                                  │                 ⚠️ Nuclear option, ~60 minutes
                                  │
                                  └─ NO → Need exact same names immediately?
                                           │
                                           ├─ YES → Use Strategy 2: Manual Purge
                                           │        ⚠️ Dev/test only, irreversible
                                           │
                                           └─ NO → Use Suffix Rotation
                                                    ✅ Safe, preventive approach
```

---

## Best Practices

### For Routine Deployments (Recommended Workflow)

1. **Always increment suffix version** before deploying:

   ```hcl
   # dev-full.tfvars
   soft_delete_suffix_version = "v4"  # v3 → v4 → v5 → ...
   ```

2. **Use GitHub Actions workflow** for consistency:

   - Navigate to: Actions → Deploy AI Landing Zone Terraform
   - Select environment: `dev`
   - Set action: `apply`
   - Leave `replace-resources` empty (normal deployment)

3. **Monitor deployment** for any unexpected changes:
   - Review plan output before applying
   - Expected: 3-5 resources replaced (soft-delete resources only)
   - All other resources: no changes

### For Recovery Scenarios

1. **Document the error**: Copy the full error message including resource addresses
2. **Check state health**: Run `terraform state list` to verify state is intact
3. **Choose strategy**: Use decision tree above to select appropriate recovery method
4. **Backup state**: Always backup before destructive operations
5. **Test in dev**: Validate recovery approach in dev before applying to production

### For Production Deployments

1. **Never use manual purge**: Data loss is irreversible
2. **Always use suffix rotation**: Preventive approach eliminates downtime
3. **Plan in advance**: Increment suffix version in PR before merge
4. **Maintain version history**: Track which suffix versions are deployed where

## Common Resource Addresses for -replace

| Resource Type       | Terraform Address                                            |
| ------------------- | ------------------------------------------------------------ |
| Key Vault (GenAI)   | `module.avm_res_keyvault_vault.azurerm_key_vault.this`       |
| Key Vault (Foundry) | `module.foundry_ptn.key_vault[0].azurerm_key_vault.this`     |
| App Configuration   | `module.app_configuration[0].azurerm_app_configuration.this` |
| API Management      | `module.apim[0].azurerm_api_management.this`                 |
| Cosmos DB           | `module.cosmosdb[0].azurerm_cosmosdb_account.this`           |
| Storage Account     | `module.storage_account[0].azurerm_storage_account.this`     |

## Troubleshooting

### Error: "Resource not found in state"

**Solution:** The resource was never created or state is out of sync. Use `terraform state list` to find the correct address.

### Error: "Cannot replace resource with dependencies"

**Solution:** Use `-replace` with `-target` to replace dependent resources together:

```powershell
terraform apply -replace="module.X" -target="module.X" -target="module.Y" -var-file="dev-full.tfvars"
```

### Diagnostic Settings Conflicts

**Solution:** These are created by AVM modules with random suffixes. If conflicts occur after `-replace`, the orphaned diagnostic settings will be overwritten automatically.

---

## 🔧 Troubleshooting

### Common Issues and Quick Fixes

| Issue | Symptom | Quick Fix |
|-------|---------|-----------|
| **Soft-delete conflict** | "Resource exists in soft-deleted state" | Increment `soft_delete_suffix_version` |
| **State lock error** | "Error acquiring state lock" | Wait for other operations or use `terraform force-unlock` |
| **RBAC propagation delay** | "Principal not found" | Increase `ai_foundry_identity_wait_seconds` |
| **Private DNS conflict** | "DNS zone already exists" | Provide existing zone IDs in tfvars |
| **SKU unavailable** | "SKU not available in region" | Check [Azure SKU availability](https://aka.ms/azurelimits) |
| **Authentication failed** | "AADSTS..." errors | Run `az login` again |

### ❌ Error: "Resource not found in state"

**Symptom:** Terraform can't find a resource when using `-replace`

**Solution:**
```bash
# List all resources in state
terraform state list

# Search for the correct address
terraform state list | grep <partial-name>
```

### ❌ Error: "Cannot replace resource with dependencies"

**Symptom:** Terraform refuses to replace a resource due to dependent resources

**Solution:**
```powershell
terraform apply -replace="module.X" -target="module.X" -target="module.Y" -var-file="dev-full.tfvars"
```

### ❌ Error: State Lock Acquisition Failed

**Symptom:** "Error acquiring the state lock"

**Solution:**
1. Wait for other Terraform operations to complete
2. Check for orphaned locks in Azure Storage
3. If confirmed safe, use force unlock:
```bash
terraform force-unlock <LOCK_ID>
```

⚠️ **Warning:** Only use force-unlock if you're certain no other operations are running.

### 💡 Getting Help

1. **Check workflow logs**: Review GitHub Actions logs for detailed error messages
2. **Search issues**: [GitHub Issues](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues)
3. **Review state**: Run `terraform state list` to verify state health

---

## 📚 Next Steps

After successfully deploying the AI Landing Zone:

| Goal | Resource |
|------|----------|
| 🎯 Deploy your first AI project | [Developer Starter Kit](../developer-starter-kit/README.md) |
| 🔐 Review security configuration | [Security Guide](../docs/Security.md) |
| 📊 Set up monitoring dashboards | [Monitoring Guide](../docs/Monitoring.md) |
| 💰 Optimize deployment costs | [Cost Optimization](../docs/Cost-Optimization.md) |
| 🌐 Configure advanced networking | [Networking Guide](../docs/Networking.md) |
| 🤖 Add Bot Service integration | [Bot Service User Guide](../docs/BOT_SERVICE_USER_GUIDE.md) |

---

## 📎 Resources

| Resource | Description |
|----------|-------------|
| [README](./README.md) | Terraform implementation overview |
| [Backend Configuration](./docs/BACKEND_CONFIGURATION.md) | State file backend setup |
| [Bicep Implementation](../bicep/README.md) | Bicep version with 100% parity |
| [Workflow Comparison](../logs/WORKFLOW_BEHAVIORAL_COMPARISON_2025-11-28.md) | Bicep vs Terraform automation differences |
| [Azure AI Foundry](https://learn.microsoft.com/azure/ai-studio/) | Official Microsoft documentation |
