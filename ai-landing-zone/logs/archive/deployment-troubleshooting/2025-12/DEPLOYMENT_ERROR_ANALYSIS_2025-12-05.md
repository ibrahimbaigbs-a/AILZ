# Deployment Error Analysis - December 5, 2025

**Analysis Date:** December 5, 2025  
**Environment:** Integration (eastus2)  
**Version:** v1.9.2  
**Resource Group:** rg-ai-lz-tf-int-eastus2-v1_9_2  
**Status:** ❌ **FAILED - Two Critical Errors**

---

## Executive Summary

The Terraform deployment failed with **two interconnected errors**:

1. **NSG Association State Conflict** - Existing subnet-NSG associations not imported into Terraform state
2. **AAD Login Extension Failure** - JumpBox VMSS failed to join Entra ID (Status Code: -2145648526)

**Root Cause:** The NSG association import logic in the workflow is using **OUTDATED resource naming** (v1_9_1 instead of v1_9_2), causing imports to fail. This prevents proper NSG rule application BEFORE VM provisioning, resulting in AAD extension failure due to missing connectivity to Entra ID endpoints.

**Critical Finding:** The workflow's hardcoded subnet names don't match the actual deployment version, breaking incremental deployment capabilities.

---

## Error #1: NSG Association State Conflict (PRIMARY BLOCKER)

### Error Message

```
Error: An association between "/subscriptions/***/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_9_2/providers/Microsoft.Network/virtualNetworks/vnet-core-ailz-int-1-9-2-eus2-001/subnets/snet-jumpbox-ailz-int-1-9-2-eus2-001" and "/subscriptions/***/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_9_2/providers/Microsoft.Network/networkSecurityGroups/snet-jumpbox-ailz-int-1-9-2-eus2-001-nsg" already exists - to be managed via Terraform this association needs to be imported into the State.
```

### Root Cause Analysis

**The Problem:**

Workflow step "Import Existing NSG Associations" (lines 2481-2560) uses **HARDCODED subnet names** from v1.9.1:

```bash
declare -a ASSOCIATIONS=(
  "JumpBoxSubnet:snet-jumpbox-ailz-int-1-9-1-eus2-001"        # ❌ WRONG VERSION
  "DevOpsBuildSubnet:snet-devops-agents-ailz-int-1-9-1-eus2-001"
  "PowerPlatformSubnet:snet-powerplatform-ailz-int-1-9-1-eus2-001"
  "W365Subnet:snet-w365-ailz-int-1-9-1-eus2-001"
)
```

**Actual Deployment:**

- Resource Group: `rg-ai-lz-tf-int-eastus2-v1_9_2`
- VNet Name: `vnet-core-ailz-int-1-9-2-eus2-001` (contains **1-9-2**)
- Subnet Name: `snet-jumpbox-ailz-int-1-9-2-eus2-001` (contains **1-9-2**)

**Why This Breaks:**

1. Workflow queries Azure for subnet with **v1.9.1 naming**
2. Subnet doesn't exist (it's v1.9.2), so `az network vnet subnet show` returns empty
3. Workflow skips import: "No existing NSG association for JumpBoxSubnet, will be created by Terraform"
4. Terraform attempts to CREATE association that already exists
5. Azure rejects with "AlreadyExists" error

### Impact

- **Blocking:** Prevents incremental deployments from working
- **Cascading:** NSG rules not applied → VM networking broken → AAD extension fails
- **Reproducibility:** 100% failure rate on any deployment version mismatch

---

## Error #2: AAD Login Extension Failure (SECONDARY - Caused by Error #1)

### Error Message

```
VM has reported a failure when processing extension 'AADLoginForWindows'
(publisher 'Microsoft.Azure.ActiveDirectory' and type 'AADLoginForWindows').
Error message: 'AAD Join failed with status code: -2145648526.
Device successfully unjoined from Azure AD.'
```

### Root Cause Analysis

**AAD Join Error Code -2145648526** indicates:

1. **Network Connectivity Issues** - Cannot reach Entra ID endpoints

   - login.microsoftonline.com
   - graph.microsoft.com
   - management.azure.com

2. **NSG Rules Blocking Required Traffic**

   - Outbound HTTPS to AzureActiveDirectory service tag
   - Azure Resource Manager endpoints
   - Azure Active Directory endpoints

3. **DNS Resolution Failures**
   - Cannot resolve Entra ID FQDNs
   - Missing DNS forwarders or private DNS zones

**Why This Happened:**

Error #1 (NSG association failure) prevented proper NSG rule application. Without correct NSG rules:

- VMs cannot reach Entra ID authentication endpoints
- AADLoginForWindows extension cannot complete domain join
- VMSS provisioning fails with VMExtensionProvisioningError

**Validation Findings:**

The workflow step "Validate Entra ID Join Prerequisites" (lines 2557-2630) runs successfully but checks the WRONG things:

```bash
# ✅ Checks service principal permissions (Microsoft Graph API)
# ✅ Checks connectivity from GitHub Actions runner
# ❌ DOES NOT check VM subnet connectivity
# ❌ DOES NOT check NSG rules for AzureActiveDirectory service tag
# ❌ DOES NOT verify DNS resolution from VM perspective
```

**This validation is insufficient** - it validates the deployment SERVICE PRINCIPAL, not the TARGET VMs.

---

## Bicep vs Terraform Incremental Deployment Analysis

### Key Differences

| Feature                    | Bicep                                    | Terraform                                  | Winner       |
| -------------------------- | ---------------------------------------- | ------------------------------------------ | ------------ |
| **Deployment Mode**        | Incremental (default)                    | Declarative state-based                    | ✅ Bicep     |
| **Resource Replacement**   | Automatic detection, only when necessary | Explicit via lifecycle rules               | ✅ Bicep     |
| **State Management**       | Azure-managed (no state file)            | Backend storage state file                 | ✅ Bicep     |
| **NSG Associations**       | Automatic import/reconciliation          | Manual import required                     | ✅ Bicep     |
| **Error Recovery**         | Resume from failure point                | Must fix state manually                    | ✅ Bicep     |
| **Password Rotation**      | Doesn't force VMSS replacement           | Forces VMSS replacement (Azure limitation) | ⚖️ Tie       |
| **Parallel Operations**    | Azure ARM orchestrates                   | Terraform parallelizes (can cause 409s)    | ✅ Bicep     |
| **Large Template Support** | May hit API size limits                  | No size limits                             | ✅ Terraform |

### Bicep Advantages for Incremental Deployments

1. **True Incremental Mode**

   - Azure Resource Manager compares desired state vs. actual state
   - Only creates/updates resources that changed
   - Automatically handles existing resources (no import needed)

2. **No State File Management**

   - Azure maintains authoritative state in resource metadata
   - No risk of state file corruption or drift
   - No backend storage configuration required

3. **Better Error Recovery**

   - Can re-run deployment after fixing errors
   - Azure remembers which resources succeeded
   - No manual state manipulation needed

4. **Automatic NSG Association Handling**

   - Bicep doesn't require explicit `azurerm_subnet_network_security_group_association` resources
   - NSG associations defined inline within subnet definitions
   - No import step needed for existing associations

5. **Orchestration-Aware**
   - Azure ARM understands resource dependencies
   - Serializes operations on related resources automatically
   - Eliminates 409 Conflict errors from parallel updates

### Terraform Advantages

1. **Provider Ecosystem**

   - Can manage non-Azure resources (GitHub, DNS providers, etc.)
   - Not locked into Azure ecosystem

2. **Template Size**

   - No API size limits (Bicep can hit limits with large templates)
   - Better for very large deployments

3. **State Inspection**
   - Can query state for resource details
   - Better debugging capabilities

### Terraform Disadvantages (Current Issues)

1. **Manual Import Required**

   - Must import existing resources explicitly
   - Workflow automation breaks on version changes
   - Requires accurate resource naming

2. **State File Complexity**

   - Backend configuration (storage account, container, access key)
   - State locking issues (409 errors from concurrent operations)
   - State drift requires manual resolution

3. **Replacement-Heavy**

   - Many changes force resource replacement
   - Password changes force VMSS replacement
   - Increased risk of RetryableError

4. **409 Conflict Prone**
   - Terraform's parallel execution conflicts with Azure's resource locking
   - NSG updates on related subnets cause "AnotherOperationInProgress" errors
   - Requires manual serialization via `depends_on`

---

## Recommendations

### Immediate Fix (Terraform)

**Fix workflow import logic to be version-agnostic:**

```bash
# Instead of hardcoded names, derive from environment variables
RG="${EFFECTIVE_RESOURCE_GROUP_NAME}"
VNET_NAME=$(az network vnet list -g "$RG" --query "[0].name" -o tsv)

# Discover actual subnet names dynamically
JUMPBOX_SUBNET=$(az network vnet subnet list -g "$RG" --vnet-name "$VNET_NAME" \
  --query "[?contains(name, 'jumpbox')].name" -o tsv)
```

### Short-Term Recommendation

**Switch to Bicep for incremental deployments:**

1. **Better suited for incremental scenarios**

   - No state file management
   - Automatic resource reconciliation
   - Built-in error recovery

2. **Lower operational overhead**

   - No backend storage configuration
   - No import step required
   - No state drift issues

3. **More reliable**
   - Azure ARM handles orchestration
   - Fewer 409 Conflict errors
   - Better resource replacement logic

### Long-Term Strategy

**Use Bicep as primary deployment method:**

1. Run Bicep for standard deployments
2. Maintain Terraform for multi-cloud scenarios (if needed)
3. Keep both implementations in sync for flexibility

**Terraform Use Cases:**

- Multi-cloud deployments
- Non-Azure resource management
- Advanced state manipulation scenarios

**Bicep Use Cases:**

- Pure Azure deployments (AI Landing Zone)
- Incremental updates
- Error recovery scenarios

---

## Remediation Steps

### Option 1: Fix Terraform (Complex)

1. Update workflow import logic to be version-agnostic
2. Add dynamic subnet name discovery
3. Enhance AAD validation to check VM subnet connectivity
4. Add NSG rule verification step
5. Implement retry logic for 409 Conflicts

**Complexity:** High (5-6 workflow changes)  
**Risk:** Medium (may introduce new issues)  
**Timeline:** 2-3 hours

### Option 2: Switch to Bicep (Recommended)

1. Verify Bicep parameter file matches Terraform configuration
2. Run Bicep deployment in 'validate' mode
3. Execute Bicep deployment
4. Monitor for errors (should be minimal)

**Complexity:** Low (parameter file verification only)  
**Risk:** Low (Bicep handles incremental naturally)  
**Timeline:** 30-45 minutes

---

## Decision Matrix

| Criteria                    | Terraform (Fixed) | Bicep       | Recommendation      |
| --------------------------- | ----------------- | ----------- | ------------------- |
| **Incremental Reliability** | Medium            | High        | ✅ Bicep            |
| **State Management**        | Complex           | None needed | ✅ Bicep            |
| **Error Recovery**          | Manual            | Automatic   | ✅ Bicep            |
| **Implementation Effort**   | High              | Low         | ✅ Bicep            |
| **Long-Term Maintenance**   | Medium            | Low         | ✅ Bicep            |
| **Multi-Cloud Support**     | Yes               | No          | ⚖️ Depends on needs |

**Recommendation:** **Use Bicep (#file:deploy-ailz-bicep.yml) for this deployment.**

---

## Next Steps

1. **Immediate:** Switch to Bicep workflow for incremental deployment
2. **Short-term:** Verify Bicep parameter file alignment with Terraform tfvars
3. **Medium-term:** Fix Terraform workflow for future multi-cloud scenarios
4. **Long-term:** Document deployment strategy (Bicep primary, Terraform secondary)
