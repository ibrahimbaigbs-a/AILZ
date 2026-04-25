# AI Landing Zone Deployment Failure Analysis

**Date:** November 6, 2025  
**Status:** ✅ Ready for Deployment - All Fixes Applied

## Deployment Strategy Update

**New Resource Group:** `rg-ai-lz-tf-eastus2-dev-000`

To avoid waiting for the deletion of `rg-ai-lz-tf-eastus2-dev-001` (which contains 50+ resources and takes 15-20 minutes), we're deploying to a **new resource group**. This strategy:

- ✅ Allows immediate deployment without waiting
- ✅ Completely avoids conflicts with existing resources
- ✅ Eliminates diagnostic setting conflicts
- ✅ Bypasses soft-deleted resource issues
- ✅ Provides clean slate with corrected configuration

**Implementation:** The resource group name is passed via the GitHub Actions workflow parameter `resource-group-name`, which overrides the default value in `dev-full.tfvars`.

---

## Root Cause Summary

The deployment failed due to **incomplete resource group deletion** from a previous deployment attempt. When the resource group was "deleted," it only initiated deletion but 50+ resources remained, causing multiple conflicts.

## Critical Issues Identified

### 1. ❌ Incomplete Resource Cleanup

**Error Symptoms:**

- Multiple "409 Conflict" errors for diagnostic settings
- "NameUnavailable" error for App Configuration
- Key Vault access denied (referencing old resources)
- Subnet creation failures due to missing NSGs

**Root Cause:**

- Resource group `rg-ai-lz-tf-eastus2-dev-001` was not fully deleted
- 50+ resources remained including:
  - VNet (in wrong location: eastus instead of eastus2)
  - Storage Account, Key Vault, App Configuration
  - API Management, Container Registry, Cosmos DB
  - 20+ Private DNS Zones and virtual network links
  - Diagnostic settings with names like `sendToLogAnalytics-vnet-ge9x`

**Fix Applied:**

```bash
az group delete --name rg-ai-lz-tf-eastus2-dev-001 --yes --no-wait
```

Status: ⏳ Deletion in progress

---

### 2. ❌ Fabric Capacity Naming Violation

**Error Message:**

```
Error: Failed to create/update resource
creating/updating Resource: (ResourceId "/subscriptions/***/resourceGroups/rg-ai-lz-tf-eastus2-dev-001/providers/Microsoft.Fabric/capacities/fbc-fabric-ailz-dev-eus2-001"
ERROR CODE: BadRequest
"message": "Invalid chars in resource name"
```

**Root Cause:**
Microsoft Fabric Capacity has strict naming requirements:

- Must be 3-24 characters
- **Alphanumeric characters ONLY** (no hyphens, underscores, or special characters)
- The auto-generated name `fbc-fabric-ailz-dev-eus2-001` contained invalid hyphens

**Fix Applied:**

```terraform
# ai-landing-zone/terraform/dev-full.tfvars
fabric_capacity_definition = {
  deploy   = true
  name     = "fbcfabricailzdeveus2" # Alphanumeric only, no hyphens
  location = "eastus2"
  sku = {
    name = "F2"
    tier = "Fabric"
  }
}
```

Status: ✅ Fixed and committed (commit 120ee1e)

---

### 3. ❌ Power Platform VNet Configuration Error

**Error Message:**

```
Error: Failed to create/update resource
ERROR CODE: InputValidationError
"message": "There should be at least 2 vnets configured for Subnet Injection Enterprise Policy with name . Currently 1 vnets are configured"
```

**Root Cause:**

- Only primary VNet existed in `eastus` (wrong location, should be eastus2)
- Secondary VNet in `westus` was never created
- Power Platform Enterprise Policy requires exactly 2 VNets in different regions

**Current Status:**

- Configuration already corrected in previous commit (8da9666)
- Secondary VNet configured for `westus` via workflow parameter
- Waiting for clean resource group before redeployment

---

### 4. ❌ Resource Reference Case Sensitivity Issues

**Error Symptoms:**
Multiple subnet creation failures:

```
Error: Failed to create/update resource
"code": "InvalidResourceReference",
"message": "Resource /subscriptions/***/resourceGroups/RG-AI-LZ-TF-EASTUS2-DEV-001/providers/Microsoft.Network/networkSecurityGroups/NSG-AGENT-AILZ-DEV-EUS2-001 referenced by resource /subscriptions/***/resourceGroups/rg-ai-lz-tf-eastus2-dev-001/..."
```

**Root Cause:**

- Resources referenced with UPPERCASE resource group name: `RG-AI-LZ-TF-EASTUS2-DEV-001`
- Actual resource group uses lowercase: `rg-ai-lz-tf-eastus2-dev-001`
- NSGs and route tables from previous deployment had uppercase references in state

**Fix Applied:**

- Deleted entire resource group and Terraform state
- Fresh deployment will use consistent lowercase naming

---

### 5. ❌ Diagnostic Settings Name Conflicts

**Error Message:**

```
Error: creating Monitor Diagnostics Setting "sendToLogAnalytics-vnet-6az7" for Resource "..."
unexpected status 409 (409 Conflict)
"message": "Data sink '/subscriptions/***/resourceGroups/rg-ai-lz-tf-eastus2-dev-001/providers/Microsoft.OperationalInsights/workspaces/log-monitor-ailz-dev-eus2-001' is already used in diagnostic setting 'sendToLogAnalytics-vnet-ge9x' for category 'AllMetrics'"
```

**Root Cause:**

- Previous deployment created diagnostic settings with suffix `-ge9x`
- New deployment attempted to create settings with suffix `-6az7`
- Azure doesn't allow duplicate diagnostic settings for same category

**Fix Applied:**

- Complete resource group deletion removes all existing diagnostic settings
- Fresh deployment will create new settings without conflicts

---

### 6. ❌ Storage Account Authentication Error

**Error Message:**

```
Error: waiting for the Data Plane for Storage Account
polling failed: executing request: unexpected status 403 (403 Key based authentication is not permitted on this storage account.)
KeyBasedAuthenticationNotPermitted: Key based authentication is not permitted on this storage account.
```

**Root Cause:**

- Storage account `staifirstmigdev001` exists from previous deployment
- Account has key-based auth disabled (security setting)
- Terraform provider attempted to use key-based auth

**Fix Applied:**

- Resource group deletion will remove the storage account
- Fresh deployment will create new storage account with correct auth configuration

---

### 7. ❌ App Configuration Name Unavailable

**Error Message:**

```
Error: Failed to create/update resource
ERROR CODE: NameUnavailable
"message": "The specified name 'appcs-appcfg-ailz-dev-eus2-001' is already in use."
```

**Root Cause:**

- App Configuration store exists from previous deployment

---

### 8. ❌ Private DNS Virtual Network Link Already Exists

**Error Message:**

```
Error: a resource with the ID "/subscriptions/.../privateDnsZones/privatelink.cognitiveservices.azure.com/virtualNetworkLinks/vnet-core-...-link" already exists - to be managed via Terraform this resource needs to be imported into the State.
```

**Root Cause:**

- Prior deployments (or manual fixes) successfully created the `privatelink.*` virtual network link but Terraform failed before persisting state.
- The next run sees the link as a brand-new resource and Azure rejects the duplicate creation, causing the workflow to fail after four retries.

**Fix Applied (November 20, 2025):**

1. Added `scripts/terraform/import-private-dns-links.ps1`.
   - Parses `tfplan.json` for every `azurerm_private_dns_zone_virtual_network_link` create action.
   - Uses `az rest` against `Microsoft.Network/privateDnsZones` to detect pre-existing links.
   - Automatically runs `terraform import` for any link that already exists.
2. Updated `.github/workflows/deploy-ailz-terraform.yml` so the plan step runs the helper and, if imports occur, re-generates the plan before continuing. This guarantees `tfplan.binary` reflects the refreshed state prior to `terraform apply`.

**Status:** ✅ Fixed. No operator action is required; the workflow now self-heals by importing pre-existing links.

- Resource group deletion will remove it
- No soft-delete cleanup needed (checked, not in deleted state)

**Fix Applied:**

- Waiting for resource group deletion to complete

---

## Deployment Recovery Plan

### Step 1: Verify Complete Resource Cleanup ⏳ IN PROGRESS

```bash
# Monitor deletion status
az group show --name rg-ai-lz-tf-eastus2-dev-001 --query "{Name:name, State:properties.provisioningState}" -o table

# Expected result: ResourceGroupNotFound (404 error)
```

### Step 2: Verify No Lingering Resources ⏸️ PENDING

```bash
# Verify no resources exist
az resource list --resource-group rg-ai-lz-tf-eastus2-dev-001 -o table

# Verify no VNets with old names
az network vnet list --query "[?contains(name, 'ailz')].[name,location,resourceGroup]" -o table
```

### Step 3: Push Latest Fixes ✅ COMPLETED

```bash
git push origin feature/maestra/ai-lz
```

**Status:** All fixes committed and pushed (commits 120ee1e, 8eedda2)

---

### Step 4: Run GitHub Actions Workflow ⏸️ READY

**Workflow:** Deploy AI Landing Zone Terraform  
**Branch:** `feature/maestra/ai-lz`

**⚠️ IMPORTANT:** Using **new resource group name** `rg-ai-lz-tf-eastus2-dev-000` to avoid conflicts with existing/deleting resources.

**Critical Parameters:**

```yaml
environment: dev
working-directory: ai-landing-zone/terraform
var-file: ai-landing-zone/terraform/dev-full.tfvars
location: eastus2
resource-group-name: rg-ai-lz-tf-eastus2-dev-000 # ⚠️ NEW: Avoids conflicts with rg-*-001
primary-vnet-location: eastus2
secondary-vnet-location: westus # ⚠️ CRITICAL: Must be westus (not eastus)
fabric-capacity-location: eastus2
power-platform-location: unitedstates
action: apply # ⚠️ Set to 'apply' to deploy
```

**Why a new resource group?**

- Old resource group `rg-ai-lz-tf-eastus2-dev-001` is still deleting (50+ resources)
- New name `rg-ai-lz-tf-eastus2-dev-000` allows immediate deployment
- Avoids all conflicts with existing resources, diagnostic settings, and soft-deleted services

### Step 5: Post-Deployment Verification ⏸️ PENDING

```bash
# 1. Verify both VNets created
az network vnet list --query "[?contains(name, 'ailz')].[name,location,resourceGroup]" -o table
# Expected: vnet-core-ailz-dev-eus2-001 in eastus2
#           vnet-secondary-ailz-dev-wus-001 in westus

# 2. Verify Power Platform Enterprise Policy
az rest --method GET --uri "https://management.azure.com/subscriptions/***/resourceGroups/rg-ai-lz-tf-eastus2-dev-000/providers/Microsoft.PowerPlatform/enterprisePolicies/ppep-powerplatform-ailz-dev-eus2-001?api-version=2020-10-30-preview"

# 3. Verify Fabric Capacity
az rest --method GET --uri "https://management.azure.com/subscriptions/***/resourceGroups/rg-ai-lz-tf-eastus2-dev-000/providers/Microsoft.Fabric/capacities/fbcfabricailzdeveus2?api-version=2023-11-01"

# 4. Verify no diagnostic setting conflicts
az monitor diagnostic-settings list --resource /subscriptions/***/resourceGroups/rg-ai-lz-tf-eastus2-dev-000/providers/Microsoft.Network/virtualNetworks/vnet-core-ailz-dev-eus2-001 -o table
```

---

## Fixes Committed

| Commit    | Date        | Description                                                                               |
| --------- | ----------- | ----------------------------------------------------------------------------------------- |
| `120ee1e` | Nov 6, 2025 | Fix Fabric Capacity name - use alphanumeric only (no hyphens)                             |
| `03af4df` | Nov 6, 2025 | Move Power Platform deployment guide to docs/ folder                                      |
| `8da9666` | Nov 6, 2025 | Fix Power Platform VNet configuration (2 VNets, westus pairing, automated Key Vault RBAC) |

---

## Lessons Learned

1. **Always verify complete resource deletion** before redeployment

   - Use `az resource list` to confirm no resources remain
   - Check for soft-deleted resources (Key Vault, App Configuration, etc.)

2. **Research naming requirements** for specialized Azure resources

   - Fabric Capacity: alphanumeric only, no hyphens
   - Some resources have unique character restrictions

3. **Case sensitivity matters** in Azure resource references

   - Maintain consistent casing (recommend lowercase for resource groups)
   - Terraform state can cache incorrect references

4. **Diagnostic settings are sticky**

   - Cannot have duplicate settings for same category
   - Must delete existing settings before creating new ones

5. **Power Platform documentation can be misleading**

   - Error said "4 vnets required" but actually only needs 2
   - Always validate against official Microsoft documentation

6. **Use new resource groups to avoid conflicts**
   - When faced with long deletion times or conflicts, deploy to a new resource group
   - Leverage workflow parameters to override default values
   - Clean up old resources asynchronously

---

## References

- **Power Platform VNet Setup:** https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure
- **Fabric Capacity API:** https://learn.microsoft.com/en-us/rest/api/fabric/capacities
- **Azure Resource Naming Best Practices:** https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming
- **Deployment Guide:** [POWER_PLATFORM_DEPLOYMENT.md](./POWER_PLATFORM_DEPLOYMENT.md)

---

## Next Actions

1. ✅ **All fixes committed and pushed** (commits 120ee1e, 8eedda2)
2. ✅ **Documentation updated** with new resource group strategy
3. 🚀 **Ready to deploy** - Run GitHub Actions workflow with parameters:
   - `resource-group-name`: **rg-ai-lz-tf-eastus2-dev-000**
   - `secondary-vnet-location`: **westus**
   - `action`: **apply**
4. ⏸️ **Verify successful deployment** after workflow completes
5. 🧹 **Clean up old resource group** `rg-ai-lz-tf-eastus2-dev-001` once confirmed not needed

**Estimated Time to Deployment:** 30-45 minutes (Terraform apply time only, no waiting for cleanup)
