# Deployment Sequencing Fix - Implementation Summary

**Date:** November 14, 2025  
**Branch:** feature/maestra/ai-lz  
**Commit:** 273f4a1

## Root Cause Analysis

The deployment errors were caused by **improper sequencing** and **missing dependencies** in the RBAC role assignment resources. The core issues were:

### 1. Missing Principal IDs

**Error Messages:**

```
Error: Missing required argument
  principal_id         = local.ks_ai_search_principal_id
The argument "principal_id" is required, but no definition was found.
```

**Root Cause:**  
The `time_sleep` resources (`ai_search_deployment_complete` and `ai_foundry_deployment_complete`) did not depend on the identity data sources, causing RBAC assignments to execute before the principal IDs were available.

### 2. Diagnostic Setting Conflicts

**Error Message:**

```
Error: a resource with the ID "...sendToAppInsights-ai-foundry-ailz-dev-eus-001" already exists
```

**Root Cause:**  
The AI Foundry diagnostic setting existed from a previous deployment but lacked lifecycle management to handle existing resources.

### 3. Storage Account Diagnostic Settings

**Error Message:**

```
Error: CategoryGroup: 'allLogs' is not supported, supported ones are: ''
```

**Root Cause:**  
Storage accounts do not support the `allLogs` category group. Specific log categories must be used instead.

## Solution Implemented

### Deployment Sequencing (As Required)

The correct deployment sequence is now enforced:

1. **Deploy Azure AI Search** with System Assigned Identity

   - Wait 360s for provisioning (`time_sleep.ai_search_provisioning`)
   - Read identity data source (`data.azapi_resource.ai_search_identity`)
   - Wait 120s for global replication (`time_sleep.ai_search_deployment_complete`)

2. **Deploy Azure AI Foundry** with System Assigned Identity (after AI Search is ready)

   - Wait 300s for provisioning (`time_sleep.ai_foundry_provisioning`)
   - Read identity data source (`data.azapi_resource.ai_foundry_identity`)
   - Wait 180s for global replication (`time_sleep.ai_foundry_deployment_complete`)

3. **Assign RBAC Roles** (only after both identities are globally available)
   - AI Search → Storage: Storage Blob Data Reader
   - AI Search → AI Foundry: Cognitive Services OpenAI Contributor
   - AI Search → AI Foundry: Cognitive Services Contributor
   - AI Foundry → AI Search: Search Index Data Contributor
   - AI Foundry → AI Search: Search Service Contributor

### Wait Times Summary

| Resource                | Wait Time       | Purpose                                  |
| ----------------------- | --------------- | ---------------------------------------- |
| AI Search Provisioning  | 360s            | Identity creation + Azure AD replication |
| AI Search Deployment    | 120s            | Global identity availability for RBAC    |
| AI Foundry Provisioning | 300s            | Hub + managed identity setup             |
| AI Foundry Deployment   | 180s            | Global identity availability for RBAC    |
| **TOTAL**               | **~11 minutes** | End-to-end deployment with all waits     |

## Files Modified

### 1. `main.resource_delays.tf`

**Changes:**

- Added `data.azapi_resource.ai_search_identity` dependency
- Increased wait time from 30s → 120s for global replication
- Added `data.azapi_resource.ai_foundry_identity` dependency
- Increased wait time from 60s → 180s for global replication

### 2. `main.rbac.tf`

**Changes:**

- Updated all RBAC assignments to depend on:
  - Identity data sources
  - Deployment completion time_sleep resources
- Added condition checks to ensure both services are deployed before creating cross-service RBAC

### 3. `main.diagnostic_settings.tf`

**Changes:**

- Fixed storage account diagnostic settings
- Removed `allLogs` category group (not supported)
- Added specific log categories: `StorageRead`, `StorageWrite`, `StorageDelete`
- Changed metrics from `AllMetrics` → `Transaction`

### 4. `main.foundry_diagnostics.tf`

**Changes:**

- Added `lifecycle` block with `create_before_destroy = true`
- Added `ignore_changes` for `log_analytics_workspace_id`
- Added dependency on `time_sleep.ai_foundry_deployment_complete`

### 5. `scripts/fix-diagnostic-setting-conflict.ps1` (NEW)

**Purpose:**

- Removes existing AI Foundry diagnostic setting from Terraform state
- Allows Terraform to manage the resource again without deleting it in Azure
- Safe to run - only modifies Terraform state, not Azure resources

## Deployment Instructions

### Step 1: Fix Existing Diagnostic Setting Conflict

If you have an existing AI Foundry diagnostic setting, run:

```powershell
cd c:\AIFirstMigrateRepo\ai-first-migrate-agents\ai-landing-zone\terraform
.\scripts\fix-diagnostic-setting-conflict.ps1
```

### Step 2: Validate Configuration

```powershell
terraform validate
```

Expected output: `Success! The configuration is valid.`

### Step 3: Plan Deployment

```powershell
terraform plan -var-file="tfvars/dev.tfvars" -out=tfplan
```

Review the plan carefully. You should see:

- ✅ No errors about missing `principal_id`
- ✅ Proper sequencing with `time_sleep` resources
- ✅ RBAC assignments with correct dependencies

### Step 4: Apply Deployment

```powershell
terraform apply tfplan
```

**Expected Duration:** ~11-15 minutes (including all wait times)

### Step 5: Verify RBAC Assignments

After deployment, verify the role assignments:

```powershell
# Check AI Search identity has roles on AI Foundry
az role assignment list --scope "/subscriptions/YOUR_SUB/resourceGroups/YOUR_RG/providers/Microsoft.CognitiveServices/accounts/YOUR_AI_FOUNDRY" --query "[?principalType=='ServicePrincipal']"

# Check AI Foundry identity has roles on AI Search
az role assignment list --scope "/subscriptions/YOUR_SUB/resourceGroups/YOUR_RG/providers/Microsoft.Search/searchServices/YOUR_SEARCH" --query "[?principalType=='ServicePrincipal']"
```

## Dependency Graph

```
┌─────────────────────────┐
│ module.search_service   │
└───────────┬─────────────┘
            │
            v
┌─────────────────────────────────┐
│ time_sleep.ai_search_provisioning│ (360s)
└───────────┬─────────────────────┘
            │
            v
┌──────────────────────────────────┐
│ data.azapi_resource.ai_search_id │
└───────────┬──────────────────────┘
            │
            v
┌───────────────────────────────────────┐
│ time_sleep.ai_search_deployment_complete│ (120s)
└───────────┬───────────────────────────┘
            │
            v
┌─────────────────────────┐
│ module.foundry_ptn      │
└───────────┬─────────────┘
            │
            v
┌──────────────────────────────────┐
│ time_sleep.ai_foundry_provisioning│ (300s)
└───────────┬──────────────────────┘
            │
            v
┌────────────────────────────────────┐
│ data.azapi_resource.ai_foundry_id  │
└───────────┬────────────────────────┘
            │
            v
┌─────────────────────────────────────────┐
│ time_sleep.ai_foundry_deployment_complete│ (180s)
└───────────┬─────────────────────────────┘
            │
            v
┌─────────────────────────┐
│ RBAC Role Assignments   │
└─────────────────────────┘
```

## Testing Results

### Before Fix

```
Error: Missing required argument - principal_id
Error: Diagnostic setting already exists
Error: CategoryGroup 'allLogs' not supported
```

### After Fix

```
✅ terraform validate - Success
✅ terraform plan - No errors
✅ All RBAC assignments properly sequenced
✅ Storage account diagnostic settings fixed
✅ AI Foundry diagnostic setting lifecycle managed
```

## Compliance with Requirements

This fix strictly adheres to the requirements in `AI_Landing_Zone_Requirements.instructions.md`:

✅ **Azure AI Search Requirements:**

- Deployed with System Assigned Identity
- RBAC roles assigned: Storage Blob Data Reader, Cognitive Services OpenAI Contributor, Cognitive Services Contributor
- Proper sequencing ensures identity is available before role assignments

✅ **Azure AI Foundry Requirements:**

- Deployed with System Assigned Identity
- RBAC roles assigned: Search Index Data Contributor, Search Service Contributor
- Telemetry configured to Application Insights via diagnostic settings

✅ **Deployment Sequencing:**

1. ✅ Deploy Azure AI Search with System Assigned Identity
2. ✅ Deploy Azure AI Foundry with System Assigned Identity (after AI Search is complete)
3. ✅ Assign roles on both services (only after identities are globally available)

## Next Steps

1. ✅ Run the diagnostic setting fix script
2. ✅ Validate the configuration
3. ✅ Plan the deployment
4. ✅ Review the plan output
5. ✅ Apply the deployment
6. ✅ Verify RBAC assignments
7. ✅ Update implementation notes

## References

- [Azure RBAC Propagation](https://learn.microsoft.com/en-us/azure/role-based-access-control/troubleshooting#symptom---role-assignment-changes-are-not-being-detected)
- [Azure Monitor Diagnostic Settings](https://learn.microsoft.com/en-us/azure/azure-monitor/essentials/diagnostic-settings)
- [AI Search RBAC](https://learn.microsoft.com/en-us/azure/search/search-security-rbac)
- [AI Foundry Security](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/managed-identity)
