# Soft-Delete Naming Strategy for AI Landing Zone

## Problem Statement

Azure services with soft-delete and purge protection block resource names even after deletion:

- **App Configuration**: 30-90 day soft-delete retention + optional purge protection
- **Key Vault**: 7-90 day soft-delete retention + optional purge protection
- **APIM**: 30-day soft-delete retention (purge available via REST API for 48 hours)

## Current Status (as of 2025-11-07)

| Resource          | Current Name                    | Soft-Delete Status   | Purge Protection Until | Risk Level                                       |
| ----------------- | ------------------------------- | -------------------- | ---------------------- | ------------------------------------------------ |
| App Configuration | `appcs-appcfg-ailz-dev-eus2-v2` | ✅ Active (deployed) | 2025-11-13 (6 days)    | 🔴 **HIGH** - v2 will be blocked soon if deleted |
| Key Vault         | `kv-sec-ailz-dev-eus2-v2`       | ✅ Active (deployed) | 2026-02-04 (89 days)   | 🟡 **MEDIUM** - v2 safe for ~3 months            |
| APIM              | `apim-apim-ailz-dev-eus2-v2`    | ✅ Active (deployed) | N/A (purged v1)        | 🟢 **LOW** - Can purge again if needed           |

## Why v2 Suffix is NOT Permanent

The `v2` suffix works **only once**. If we delete these resources again:

1. They will be soft-deleted with the `v2` name
2. The `v2` name will be blocked for 7-90 days
3. We'll need a `v3` suffix (repeating the problem)

## Recommended Solutions (Priority Order)

### 🥇 Solution 1: Use Timestamp Suffix (Recommended for Dev/Test)

**Pros:**

- Guaranteed unique across all deployments
- Never conflicts with previous deployments
- Easy to identify deployment time from name

**Cons:**

- Resource names change on every deployment
- Terraform will destroy/recreate resources

**Implementation:**

```hcl
locals {
  deployment_timestamp = formatdate("YYYYMMDDhhmm", timestamp())

  app_config_name = "appcs-appcfg-ailz-dev-eus2-${local.deployment_timestamp}"
  key_vault_name  = "kv-ailz-dev-${local.deployment_timestamp}" # Max 24 chars
  apim_name       = "apim-ailz-dev-eus2-${local.deployment_timestamp}"
}
```

**Example Names:**

- `appcs-appcfg-ailz-dev-eus2-202511071430`
- `kv-ailz-dev-202511071430`
- `apim-ailz-dev-eus2-202511071430`

### 🥈 Solution 2: Use Random Suffix with Lifecycle (Recommended for Prod)

**Pros:**

- Stable resource names across deployments
- Only changes when explicitly needed
- Leverages existing `random_string` resource

**Cons:**

- Requires manual intervention to change suffix when conflicts occur

**Implementation:**

```hcl
# In main.tf
resource "random_string" "soft_delete_suffix" {
  length  = 6
  special = false
  upper   = false

  keepers = {
    # Change this value to force new suffix when encountering soft-delete conflicts
    suffix_version = "v1" # Change to "v2", "v3", etc. when needed
  }
}

# In locals
locals {
  app_config_name = "appcs-appcfg-ailz-dev-${random_string.soft_delete_suffix.result}"
  key_vault_name  = "kv-ailz-${random_string.soft_delete_suffix.result}"
  apim_name       = "apim-ailz-dev-${random_string.soft_delete_suffix.result}"
}
```

**Example Names:**

- `appcs-appcfg-ailz-dev-a8k2m9`
- `kv-ailz-a8k2m9`
- `apim-ailz-dev-a8k2m9`

### 🥉 Solution 3: Incremental Version Suffix (Current Approach)

**Pros:**

- Human-readable progression (v1, v2, v3)
- Simple to understand and track

**Cons:**

- ❌ **Requires manual updates** when conflicts occur
- ❌ Not automated - easy to forget
- ❌ Will fail eventually (v2 already at risk)

**Current Implementation:**

```hcl
# In dev-full.tfvars (CURRENT - TEMPORARY)
genai_app_configuration_definition = {
  name = "appcs-appcfg-ailz-dev-eus2-v2" # ⚠️ Will be blocked if deleted again
}

genai_key_vault_definition = {
  name = "kv-sec-ailz-dev-eus2-v2" # ⚠️ Will be blocked if deleted again
}

apim_definition = {
  name = "apim-apim-ailz-dev-eus2-v2" # ⚠️ Will be blocked if deleted again
}
```

**Next Steps When Conflict Occurs:**

1. Update to `v3` suffix
2. Then `v4`, `v5`, etc. (not sustainable)

### 🏆 Solution 4: Hybrid Approach (Best for Production)

Use **CAF naming with random suffix** but allow **explicit override** when needed:

**Implementation:**

```hcl
# In locals
locals {
  # Default: Use CAF naming + random suffix
  default_app_config_name = "appcs-appcfg-${local.caf_unique_seed}-${random_string.name_suffix.result}"
  default_key_vault_name  = "kv-sec-${local.caf_unique_seed}-${random_string.name_suffix.result}"
  default_apim_name       = "apim-${local.caf_unique_seed}-${random_string.name_suffix.result}"

  # Allow explicit override via tfvars (for soft-delete recovery)
  app_config_name = coalesce(
    try(var.genai_app_configuration_definition.name, null),
    local.default_app_config_name
  )

  key_vault_name = coalesce(
    try(var.genai_key_vault_definition.name, null),
    local.default_key_vault_name
  )

  apim_name = coalesce(
    try(var.apim_definition.name, null),
    local.default_apim_name
  )
}
```

**Benefits:**

- Uses random suffix by default (avoids conflicts automatically)
- Allows explicit name override when needed (for migration from v2)
- Balances automation with control

## Migration Plan from v2 to Permanent Solution

### Option A: Keep v2 Until Conflict (Lazy Migration)

**Timeline:** Until next soft-delete conflict occurs

**Steps:**

1. Continue using v2 names
2. When conflict occurs (after deleting v2 resources):
   - Update to v3 suffix in tfvars
   - OR migrate to Solution 2 (Random Suffix)
3. Document in comments when v2 was deleted and purge date

**Risks:**

- App Configuration v2 purge protection expires **2025-11-13** (6 days!)
- If deleted after that, v2 will be blocked again

### Option B: Migrate to Random Suffix Now (Proactive Migration)

**Timeline:** Next deployment

**Steps:**

1. Remove explicit `name` fields from tfvars:
   ```hcl
   # Remove these lines:
   # name = "appcs-appcfg-ailz-dev-eus2-v2"
   # name = "kv-sec-ailz-dev-eus2-v2"
   # name = "apim-apim-ailz-dev-eus2-v2"
   ```
2. Let Terraform use CAF naming + random suffix
3. Terraform will destroy v2 resources and create new ones
4. **CRITICAL:** Export/backup data before migration:
   - App Configuration: Export all key-values
   - Key Vault: Backup all secrets/keys/certs
   - APIM: Export APIs/policies

**Risks:**

- Downtime during resource recreation
- Data loss if backups not performed

### Option C: Implement Hybrid Solution (Recommended)

**Timeline:** Next terraform apply

**Steps:**

1. Add `random_string.soft_delete_suffix` resource
2. Update locals to use hybrid approach (Solution 4)
3. Keep v2 names in tfvars for current deployment
4. When ready to migrate, remove explicit names from tfvars
5. Terraform will use random suffix automatically

**Benefits:**

- No immediate impact
- Smooth migration path
- Future-proof against soft-delete conflicts

## Purge Commands (For Reference)

### App Configuration

```bash
# List soft-deleted stores
az appconfig list-deleted --query "[].{Name:name, Location:location, ScheduledPurgeDate:scheduledPurgeDate}"

# Purge deleted store (requires purge protection to be expired)
az appconfig purge --name "appcs-appcfg-ailz-dev-eus2-v2" --location "eastus2"
```

### Key Vault

```bash
# List soft-deleted vaults
az keyvault list-deleted --query "[].{Name:name, Location:properties.location, ScheduledPurgeDate:properties.scheduledPurgeDate}"

# Purge deleted vault (requires purge protection to be expired)
az keyvault purge --name "kv-sec-ailz-dev-eus2-v2" --location "eastus2"
```

### API Management

```bash
# List soft-deleted services
az rest --method get --url "https://management.azure.com/subscriptions/{subscription-id}/providers/Microsoft.ApiManagement/deletedservices?api-version=2023-05-01-preview"

# Purge deleted service (available for 48 hours after deletion)
az rest --method delete --url "https://management.azure.com/subscriptions/{subscription-id}/providers/Microsoft.ApiManagement/deletedservices/apim-apim-ailz-dev-eus2-v2?api-version=2023-05-01-preview&location=eastus2"
```

## Recommendation for This Project

**For Dev/Test Environment (current):**

- ✅ Keep v2 suffix for now (already committed and working)
- ✅ Add monitoring alert for App Config purge date (2025-11-13)
- ✅ Document v3 migration plan in runbook
- ⏰ Before 2025-11-13: Decide on permanent solution

**For Production Environment (future):**

- ✅ Implement Solution 4 (Hybrid Approach)
- ✅ Use random suffix by default
- ✅ Only use explicit names for emergency recovery
- ✅ Automate purge checks in CI/CD

## Monitoring and Alerts

Add to deployment workflow:

```bash
# Check if soft-deleted resources will conflict
DELETED_APPCONFIG=$(az appconfig list-deleted --query "[?name=='appcs-appcfg-ailz-dev-eus2-v2'].scheduledPurgeDate" -o tsv)
if [ -n "$DELETED_APPCONFIG" ]; then
  echo "⚠️ WARNING: App Configuration name 'appcs-appcfg-ailz-dev-eus2-v2' is soft-deleted until $DELETED_APPCONFIG"
  echo "❌ Deployment will fail if using this name. Update to v3 or use random suffix."
  exit 1
fi
```

## Conclusion

The v2 suffix is a **tactical workaround**, not a strategic solution. Choose the appropriate long-term strategy based on environment:

| Environment | Recommended Solution         | Rationale                                         |
| ----------- | ---------------------------- | ------------------------------------------------- |
| Dev/Test    | Solution 1 (Timestamp)       | Frequent deployments, name stability not critical |
| Staging     | Solution 2 (Random + Keeper) | Balance stability with conflict avoidance         |
| Production  | Solution 4 (Hybrid)          | Stable names + emergency override capability      |

**Action Required:** Before **2025-11-13**, either:

1. Migrate to permanent solution, OR
2. Update App Configuration to v3 suffix
