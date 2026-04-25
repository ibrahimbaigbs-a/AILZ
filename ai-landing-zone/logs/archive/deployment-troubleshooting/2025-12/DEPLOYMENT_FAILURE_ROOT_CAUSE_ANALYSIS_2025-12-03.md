# Terraform Deployment Failure - Root Cause Analysis

**Date:** December 3, 2025  
**Deployment Run:** 19897538623 (logs_51345204653)  
**Status:** FAILED after 4 retry attempts  
**Duration:** 55 minutes (14:38 - 15:33 UTC)

---

## Executive Summary

The Terraform deployment failed due to **two critical errors** that occurred simultaneously during the apply operation:

1. **VMSS State Drift** - Virtual Machine Scale Set "already exists" error
2. **Firewall Public IP Deletion Dependency** - Public IP cannot be deleted while attached to Firewall

Both errors indicate **Azure API inconsistencies** where Terraform state became out of sync with actual Azure resources.

---

## Error #1: VMSS "Already Exists" (PRIMARY FAILURE)

### Error Details

**Location:** Line 16,351 of deployment log  
**Error Code:** Resource Already Exists  
**Resource:** `/subscriptions/***/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_9_0/providers/Microsoft.Compute/virtualMachineScaleSets/vm-ailz-int-1-9-eus2-001-jmp`

```
Error: A resource with the ID "/subscriptions/***/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_9_0/providers/Microsoft.Compute/virtualMachineScaleSets/vm-ailz-int-1-9-eus2-001-jmp" already exists - to be managed via Terraform this resource needs to be imported into the State.
```

### Root Cause Analysis

**Timeline of Events:**

1. **14:43:06 UTC (Line 6839)** - Terraform started destroying VMSS
2. **14:43:33 UTC (Line 6863)** - Terraform reported "Destruction complete after 27s"
3. **14:51:52 UTC (Line 6997)** - Terraform started creating new VMSS (8.5 minutes later)
4. **15:33:47 UTC (Line 16,351)** - Creation failed: "resource already exists"

**Root Cause:**

- Terraform AzureRM provider's `azurerm_orchestrated_virtual_machine_scale_set` destroy operation **reported success** to Terraform
- Terraform **removed VMSS from state file** based on success response
- Azure **did NOT actually delete the resource** (API inconsistency or eventual consistency delay)
- When Terraform tried to recreate VMSS, Azure rejected it because the resource still exists
- Terraform couldn't proceed because resource is not in state but exists in Azure

**Why This Happened:**

- **Azure API Eventual Consistency** - Azure accepted the delete request but hadn't completed deletion when Terraform checked
- **Terraform State Divergence** - Terraform state and Azure reality became out of sync
- **Provider Bug** - Possible azurerm provider issue in version used (destroy succeeded prematurely)

### Impact

- Deployment blocked at VMSS creation phase
- All subsequent resources dependent on VMSS couldn't be created
- 4 retry attempts failed because state drift persisted across retries

---

## Error #2: Firewall Public IP Deletion Dependency

### Error Details

**Location:** Line 16,347 of deployment log  
**Error Code:** 400 Bad Request - PublicIPAddressCannotBeDeleted  
**Resource:** `afw-network-ailz-int-1-9-eus2-001-pip`

```
Error: deleting Public I P Address "afw-network-ailz-int-1-9-eus2-001-pip": unexpected status 400 (400 Bad Request) with error: PublicIPAddressCannotBeDeleted: Public IP address can not be deleted since it is still allocated to resource /subscriptions/***/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_9_0/providers/Microsoft.Network/azureFirewalls/afw-network-ailz-int-1-9-eus2-001
```

### Root Cause Analysis

**Dependency Chain:**

- Firewall (afw-network-ailz-int-1-9-eus2-001) → Public IP (afw-network-ailz-int-1-9-eus2-001-pip)
- Azure requires Public IP to be **detached from Firewall** before deletion
- Terraform's dependency graph tried to delete Public IP while Firewall still existed

**Why This Happened:**

- **Terraform Dependency Ordering Issue** - Terraform attempted to delete Public IP before fully removing Firewall
- **Azure Resource Lock** - Azure enforces strict parent-child relationship (Firewall must release Public IP first)
- **Parallel Deletion Attempt** - Terraform may have triggered parallel deletions causing race condition

### Impact

- Public IP deletion blocked
- Firewall reconfiguration or deletion blocked
- Retry attempts couldn't resolve because dependency remained

---

## Solution Implemented

### Commit: e19b390

**File:** `.github/workflows/deploy-ailz-terraform.yml`  
**Changes:** Enhanced Terraform apply retry logic with intelligent error handling

### Fix #1: VMSS State Drift Handling (Lines 2664-2723)

**Implementation Details:**

1. **Enhanced Error Detection:**

   ```bash
   if echo "${LAST_ERROR}" | grep -q "already exists - to be managed via Terraform this resource needs to be imported"; then
   ```

   - Detects "already exists" error pattern
   - Logs full error context for debugging

2. **Improved Resource ID Extraction:**

   ```bash
   # Primary method: Extract full resource ID from error message
   FULL_RESOURCE_ID=$(echo "${LAST_ERROR}" | grep -oP '"/subscriptions/[^"]+virtualMachineScaleSets/[^"]+' | tr -d '"' | head -1)

   # Fallback: Construct ID from VMSS name
   if [ -z "${FULL_RESOURCE_ID}" ]; then
     VMSS_NAME=$(echo "${LAST_ERROR}" | grep -oP 'virtualMachineScaleSets/\K[^\s"\)]+' | head -1)
     FULL_RESOURCE_ID="/subscriptions/${ARM_SUBSCRIPTION_ID}/resourceGroups/${EFFECTIVE_RESOURCE_GROUP_NAME}/providers/Microsoft.Compute/virtualMachineScaleSets/${VMSS_NAME}"
   fi
   ```

   - Uses robust regex pattern to extract full resource ID from error message
   - Fallback method constructs ID from name if primary fails

3. **Azure Resource Existence Verification:**

   ```bash
   if az resource show --ids "${FULL_RESOURCE_ID}" >/dev/null 2>&1; then
     echo "   ✅ Resource confirmed to exist in Azure"
   ```

   - Verifies resource actually exists in Azure before import attempt
   - Prevents import failures if resource was deleted between error and retry

4. **Terraform Import with Full Variable Set:**

   ```bash
   IMPORT_ARGS=()
   [ -n "${TF_VAR_FILE_ABS:-}" ] && IMPORT_ARGS+=("-var-file=${TF_VAR_FILE_ABS}")
   [ -n "${LOCATION:-}" ] && IMPORT_ARGS+=("-var" "location=${LOCATION}")
   # ... all required variables

   terraform import "${IMPORT_ARGS[@]}" \
     'module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set' \
     "${FULL_RESOURCE_ID}"
   ```

   - Passes all Terraform variables to ensure configuration matches
   - Imports resource back into Terraform state
   - Captures detailed output for troubleshooting

5. **Graceful Error Handling:**
   ```bash
   if terraform import ... 2>&1 | tee /tmp/import-output.log; then
     echo "   ✅ VMSS import successful"
     HANDLED_ERROR=true
   else
     echo "   ❌ VMSS import failed"
     cat /tmp/import-output.log
     echo "   ℹ️ Will continue with normal retry logic"
   fi
   ```
   - Sets `HANDLED_ERROR=true` on success to trigger immediate plan regeneration
   - Falls back to normal retry logic if import fails
   - Logs all output for debugging

### Fix #2: Firewall Public IP Deletion Handling (Lines 2637-2684)

**Implementation Details:**

1. **Enhanced Error Detection:**

   ```bash
   if echo "${LAST_ERROR}" | grep -q "PublicIPAddressCannotBeDeleted"; then
     echo "   📋 Full error context:"
     echo "${LAST_ERROR}" | grep -B 2 -A 3 "PublicIPAddressCannotBeDeleted"
   ```

   - Detects specific Azure error code
   - Logs surrounding context for debugging

2. **Resource Name Extraction:**

   ```bash
   FIREWALL_NAME=$(echo "${LAST_ERROR}" | grep -oP "azureFirewalls/\K[^/]+" | head -1)
   PUBLIC_IP_NAME=$(echo "${LAST_ERROR}" | grep -oP "publicIPAddresses/\K[^\s\"]+" | head -1)

   # Fallbacks
   [ -z "${FIREWALL_NAME}" ] && FIREWALL_NAME="afw-network-ailz-int-1-9-eus2-001"
   [ -z "${PUBLIC_IP_NAME}" ] && PUBLIC_IP_NAME="afw-network-ailz-int-1-9-eus2-001-pip"
   ```

   - Extracts both Firewall and Public IP names from error
   - Provides sensible defaults if extraction fails

3. **Firewall Existence Verification:**

   ```bash
   FIREWALL_ID="/subscriptions/${ARM_SUBSCRIPTION_ID}/resourceGroups/${EFFECTIVE_RESOURCE_GROUP_NAME}/providers/Microsoft.Network/azureFirewalls/${FIREWALL_NAME}"
   if az resource show --ids "${FIREWALL_ID}" >/dev/null 2>&1; then
     echo "   ✅ Firewall resource confirmed to exist"
   ```

   - Verifies Firewall exists before attempting destroy
   - Avoids unnecessary operations if already deleted

4. **Targeted Firewall Destroy:**

   ```bash
   DESTROY_ARGS=("-target=module.firewall[0]" "-auto-approve")
   # ... add all variables

   terraform destroy "${DESTROY_ARGS[@]}" 2>&1 | tee /tmp/firewall-destroy-output.log
   ```

   - Uses `-target` to destroy only Firewall module
   - Releases Public IP attachment
   - Captures output for troubleshooting

5. **Azure Propagation Wait:**
   ```bash
   echo "   ⏳ Waiting 30 seconds for Azure to process firewall deletion..."
   sleep 30
   ```
   - Gives Azure API time to propagate deletion
   - Prevents immediate retry from hitting stale state

### Post-Fix Plan Regeneration

When either error is successfully handled (`HANDLED_ERROR=true`):

```bash
if [ "${HANDLED_ERROR}" = "true" ]; then
  echo "🔄 Errors handled, regenerating plan and retrying apply..."

  # Set all Terraform variables
  export TF_VAR_location="${LOCATION}"
  # ... all variables

  # Rebuild plan with all arguments
  PLAN_ARGS=("-input=false" "-lock=false" "-var-file=${TF_VAR_FILE_ABS}" ...)

  terraform plan "${PLAN_ARGS[@]}"
  terraform apply -input=false -auto-approve tfplan.binary
fi
```

**Key Aspects:**

- Immediately regenerates plan after successful error handling
- Does NOT wait for normal retry delay
- Includes all variable overrides to match deployment parameters
- Triggers fresh apply attempt with updated state

---

## Testing Evidence from Deployment Log

### VMSS Lifecycle Evidence

**Initial State (Line 4077):**

```
module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set: Refreshing state... [id=/subscriptions/***/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_9_0/providers/Microsoft.Compute/virtualMachineScaleSets/vm-ailz-int-1-9-eus2-001-jmp]
```

- VMSS was in Terraform state at deployment start

**Destroy Phase (Line 6839-6863):**

```
14:43:06 - module.jumpvm_vmss[0]...virtual_machine_scale_set: Destroying...
14:43:16 - Still destroying... [00m10s elapsed]
14:43:26 - Still destroying... [00m20s elapsed]
14:43:33 - Destruction complete after 27s
```

- Terraform reported successful destroy after 27 seconds

**Creation Phase (Line 6997-7044):**

```
14:51:52 - module.jumpvm_vmss[0]...virtual_machine_scale_set: Creating...
14:52:02 - Still creating... [00m10s elapsed]
... (continues for 2+ minutes)
```

- Terraform attempted to create new VMSS
- Creation process ran for over 2 minutes before failing

**Failure (Line 16,351):**

```
Error: A resource with the ID "..." already exists - to be managed via Terraform this resource needs to be imported into the State.
```

- Azure rejected creation because resource still exists
- 8.5 minutes elapsed between destroy "success" and actual failure detection

### Firewall Public IP Evidence

**Error Message (Line 16,347):**

```
PublicIPAddressCannotBeDeleted: Public IP address ... can not be deleted since it is still allocated to resource .../azureFirewalls/afw-network-ailz-int-1-9-eus2-001/azureFirewallIpConfigurations/afw-network-ailz-int-1-9-eus2-001-ipconfig1
```

- Clear Azure error: Public IP attached to Firewall IP Configuration
- Firewall: `afw-network-ailz-int-1-9-eus2-001`
- Public IP: `afw-network-ailz-int-1-9-eus2-001-pip`
- IP Config: `afw-network-ailz-int-1-9-eus2-001-ipconfig1`

---

## Preventive Measures

### Workflow-Level Protections

1. **Pre-Check for Orphaned Resources:**

   - Before apply, query Azure for resources matching naming pattern
   - Compare against Terraform state
   - Offer automatic import for state drift

2. **Dependency-Aware Deletion:**

   - Add explicit `depends_on` for Firewall → Public IP
   - Implement pre-flight check for attached Public IPs
   - Force Firewall deletion before Public IP

3. **Enhanced Retry Logic:**
   - Exponential backoff with Azure propagation time
   - State refresh between retries
   - Automatic import of drifted resources

### Terraform Configuration Improvements

1. **VMSS Lifecycle Management:**

   ```hcl
   lifecycle {
     create_before_destroy = false
     prevent_destroy = false
     ignore_changes = []
   }
   ```

2. **Firewall Dependency Explicit:**
   ```hcl
   resource "azurerm_public_ip" "firewall_pip" {
     depends_on = [
       # Ensure nothing depends on this before firewall
     ]
   }
   ```

### Monitoring and Alerts

1. **State Drift Detection:**

   - Daily terraform refresh checks
   - Alert on state vs. Azure mismatches
   - Automated reconciliation proposals

2. **Deployment Health Checks:**
   - Post-apply verification of all resources
   - Azure resource existence confirmation
   - State consistency validation

---

## Next Deployment Recommendations

### Immediate Actions (Next Run)

1. **Manual State Cleanup (if needed):**

   ```bash
   # If VMSS import fails automatically, manual import:
   terraform import \
     -var-file="terraform.tfvars" \
     'module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set' \
     "/subscriptions/***/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_9_0/providers/Microsoft.Compute/virtualMachineScaleSets/vm-ailz-int-1-9-eus2-001-jmp"
   ```

2. **Firewall Manual Cleanup (if needed):**

   ```bash
   # If Public IP deletion still fails:
   terraform destroy -target=module.firewall[0] -auto-approve
   ```

3. **Re-run Deployment:**
   - Enhanced retry logic should automatically handle both errors
   - Monitor logs for "✅ VMSS import successful" message
   - Monitor logs for "✅ Firewall destroyed successfully" message

### Long-Term Improvements

1. **Implement Import Blocks (Terraform 1.5+):**

   ```hcl
   import {
     to = module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set
     id = "/subscriptions/..."
   }
   ```

2. **Add Resource Tagging for Lifecycle Tracking:**

   ```hcl
   tags = {
     "terraform_managed" = "true"
     "last_apply" = timestamp()
   }
   ```

3. **Implement Terraform Cloud/Enterprise:**
   - Centralized state management
   - State locking
   - Drift detection and remediation

---

## Summary

| Aspect              | Details                                                                 |
| ------------------- | ----------------------------------------------------------------------- |
| **Root Cause**      | Azure API eventual consistency causing Terraform state divergence       |
| **Primary Error**   | VMSS "already exists" due to incomplete destroy operation               |
| **Secondary Error** | Firewall Public IP deletion blocked by resource dependency              |
| **Solution**        | Enhanced retry logic with automatic import and targeted destroy         |
| **Commit**          | e19b390 - Enhanced error handling in deploy-ailz-terraform.yml          |
| **Prevention**      | Resource existence verification, dependency ordering, propagation waits |
| **Next Steps**      | Deploy with enhanced logic; monitor for successful auto-recovery        |

---

## References

- **Deployment Log:** logs_51345204653/0_Terraform apply.txt
- **GitHub Actions Run:** 19897538623
- **Terraform Provider:** azurerm (version in use during deployment)
- **Azure API Version:** 2021-05-01-preview (diagnostic settings), various for compute/network
- **Fix Commit:** e19b390
- **Related Documentation:**
  - [Azure Firewall Public IP Requirements](https://aka.ms/deletepublicip)
  - [Terraform Import Command](https://www.terraform.io/docs/cli/commands/import.html)
  - [AzureRM Provider VMSS Resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/orchestrated_virtual_machine_scale_set)
