# Deployment Failure Root Cause Analysis - December 4, 2025

**Deployment Date**: December 4, 2025 02:29:43 UTC  
**Environment**: Integration (eastus2)  
**Version**: v1.9.0  
**GitHub Actions Run**: Deploy AI Landing Zone - Terraform  
**Resource Group**: rg-ai-lz-tf-int-eastus2-v1_9_0  
**Status**: ❌ **FAILED**

---

## Executive Summary

The Terraform deployment failed with **two critical errors** during the apply phase:

1. **Virtual Machine Scale Set (VMSS) Creation Failure** - Azure returned a generic `RetryableError` when attempting to create the JumpBox VMSS after forced replacement
2. **Azure Firewall Public IP Deletion Failure** - Attempted to delete Public IP while still attached to Azure Firewall

Both errors stem from **improper resource lifecycle management** in Terraform configurations, causing unnecessary resource replacements and dependency ordering issues.

---

## Error Details

### Error 1: VMSS Creation RetryableError

**Resource**: `module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set`  
**VMSS Name**: `vm-ailz-int-1-9-eus2-001-jmp`  
**Operation**: CreateOrUpdate → Polling  
**Timestamp**: 2025-12-04 02:29:43 - 02:29:48 UTC (5 seconds)

**Error Message**:

```
Error: creating Orchestrated Virtual Machine Scale Set
Status: "RetryableError"
Code: ""
Message: "A retryable error occurred."
```

**API Response**:

```json
{
  "startTime": "2025-12-04T02:29:43.8739812+00:00",
  "endTime": "2025-12-04T02:29:48.4677107+00:00",
  "status": "Failed",
  "error": {
    "code": "RetryableError",
    "message": "A retryable error occurred.",
    "target": "vm-ailz-int-1-9-eus2-001-jmp_8c1b0bcf"
  }
}
```

**Characteristics**:

- Generic Azure API error with no specific error code
- Failed during polling after CreateOrUpdate
- Failed quickly (5 seconds) - immediate rejection, not timeout
- Terraform plan showed VMSS marked for **REPLACEMENT** (not update) due to `admin_password` change

---

### Error 2: Firewall Public IP Deletion While Attached

**Resource**: `azurerm_public_ip.fw_pip`  
**PIP Name**: `afw-network-ailz-int-1-9-eus2-001-pip`  
**Operation**: Delete  
**Status**: 400 Bad Request

**Error Message**:

```
Error: deleting Public I P Address
PublicIPAddressCannotBeDeleted: Public IP address ... can not be deleted
since it is still allocated to resource /subscriptions/***/resourceGroups/
rg-ai-lz-tf-int-eastus2-v1_9_0/providers/Microsoft.Network/azureFirewalls/
afw-network-ailz-int-1-9-eus2-001/azureFirewallIpConfigurations/
afw-network-ailz-int-1-9-eus2-001-ipconfig1.

In order to delete the public IP, disassociate/detach the Public IP address
from the resource.
```

**Characteristics**:

- Terraform plan showed Firewall Public IP marked for **REPLACEMENT** due to `zones` configuration change
- Terraform attempted to delete old PIP before creating new one
- Azure Firewall still had reference to old PIP, preventing deletion
- Indicates missing `create_before_destroy` lifecycle configuration

---

## Root Cause Analysis

### Root Cause 1: VMSS Replacement Triggered by Password Lifecycle Misconfiguration

**Why Did This Happen?**

The JumpBox VMSS was marked for **replacement** (not in-place update) because Terraform detected a change in the `admin_password` attribute. This occurred due to **flawed lifecycle configuration** in the `random_password.jumpvm_admin` resource.

**Current Configuration** (`main.jumpvm.tf` lines 9-26):

```terraform
resource "random_password" "jumpvm_admin" {
  count   = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0
  length  = 24
  special = true

  # Prevent password regeneration during normal deployments
  # Only regenerate if VMSS name changes (new deployment)
  keepers = {
    vmss_name = local.jump_vm_name
  }

  lifecycle {
    # Prevent accidental password changes that force VMSS replacement
    # To rotate password, taint this resource explicitly: terraform taint 'random_password.jumpvm_admin[0]'
    ignore_changes = [
      keepers, # Ignore keeper changes to prevent regeneration
    ]
  }
}
```

**The Problem**:

1. **Intent vs. Reality Mismatch**:
   - **Intent**: Prevent password regeneration during normal deployments
   - **Reality**: `ignore_changes = [keepers]` only ignores keeper changes, **NOT** password changes
2. **Terraform Behavior**:
   - `random_password` resource regenerates its `result` (the password) whenever the resource is recreated or updated
   - The `keepers` argument is designed to **trigger** regeneration when keeper values change
   - Using `ignore_changes = [keepers]` prevents regeneration **from keeper changes**, but does NOT prevent regeneration from other causes
3. **What Actually Happened**:

   - During `terraform plan`, Terraform re-evaluated the `random_password` resource
   - Despite `ignore_changes = [keepers]`, the password `result` attribute changed (unknown after apply)
   - This change propagated to `module.jumpvm_vmss[0].admin_password`
   - Azure VMSS **does not support in-place admin password updates**, forcing replacement
   - Replacement = destroy old VMSS + create new VMSS
   - **New VMSS creation failed with RetryableError**

4. **Why RetryableError Occurred**:
   - Azure VMSS creation involves multiple backend operations (VM instance provisioning, extension installation, health checks)
   - RetryableError is a **generic catch-all** Azure uses for:
     - Transient API issues
     - Capacity constraints in the region/zone
     - Quota limit violations
     - Internal Azure service errors
   - In this case, likely a **transient Azure API issue** during VM instance creation (SKU: Standard_B2ms, Windows 11, 2 instances, zones 1 & 3)

**Evidence from Terraform Plan** (lines 12000-13000 in log):

```
# module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set must be replaced
-/+ resource "azurerm_orchestrated_virtual_machine_scale_set" "virtual_machine_scale_set" {
      ~ admin_password = (sensitive value) # forces replacement
```

---

### Root Cause 2: Firewall Public IP Missing create_before_destroy Lifecycle

**Why Did This Happen?**

The Azure Firewall Public IP was marked for **replacement** because the `zones` configuration changed. Terraform attempted to **delete the old PIP first**, but the Azure Firewall still had a reference to it, causing the deletion to fail.

**Current Configuration** (`main.networking.tf` lines 290-308):

```terraform
module "fw_pip" {
  source  = "Azure/avm-res-network-publicipaddress/azurerm"
  version = "0.1.2"
  count   = var.flag_platform_landing_zone && var.firewall_definition.deploy ? 1 : 0

  allocation_method   = "Static"
  ddos_protection_mode = "Enabled"
  location            = local.primary_vnet_location
  name                = "${local.firewall_name}-pip"
  resource_group_name = azurerm_resource_group.this.name
  enable_telemetry    = var.enable_telemetry
  zones               = var.firewall_definition.zones  # <-- This changed
  tags = merge(...)
}
```

**The Problem**:

1. **No Lifecycle Configuration**:
   - The `module.fw_pip` resource lacks `create_before_destroy = true`
   - Without this, Terraform's default behavior is **destroy → create** for replacements
2. **Dependency Chain**:
   - Azure Firewall (`module.firewall`) depends on PIP (`module.fw_pip`)
   - Azure Firewall's `firewall_ip_configuration` references `module.fw_pip[0].resource_id`
   - When PIP is marked for replacement, Terraform tries to delete it **first**
   - But Azure Firewall still has an active IP configuration pointing to the old PIP
   - Azure API rejects deletion with: "Public IP cannot be deleted since it is still allocated"
3. **Correct Behavior Should Be**:
   - Create new PIP with new `zones` configuration
   - Update Azure Firewall IP configuration to use new PIP
   - Delete old PIP (now unused)

**Evidence from Terraform Plan** (lines 6500-7000 and 12000-13000):

```
# module.fw_pip[0].azurerm_public_ip.this must be replaced
-/+ resource "azurerm_public_ip" "this" {
      ~ zones = [
          - "1",
          - "2",
          - "3",
        ] -> (known after apply) # forces replacement
```

---

## Impact Assessment

### Deployment Impact

| **Aspect**            | **Status**        | **Details**                                                   |
| --------------------- | ----------------- | ------------------------------------------------------------- |
| **Deployment Result** | ❌ **FAILED**     | Terraform apply exited with code 1                            |
| **Resources Created** | ⚠️ **PARTIAL**    | 18 resources were successfully created/updated before failure |
| **Resources Failed**  | ❌ **2**          | VMSS creation, Firewall PIP deletion                          |
| **State Consistency** | ✅ **CONSISTENT** | Terraform state lock released successfully                    |
| **Rollback Required** | ⚠️ **MAYBE**      | Depends on whether partial resources need cleanup             |

### Infrastructure Impact

| **Component**        | **Status**          | **Impact**                                         |
| -------------------- | ------------------- | -------------------------------------------------- |
| **JumpBox VMSS**     | ❌ **NOT DEPLOYED** | Previous VMSS destroyed, new VMSS failed to create |
| **Azure Firewall**   | ✅ **OPERATIONAL**  | Still running with old Public IP                   |
| **Firewall PIP**     | ⚠️ **ORPHANED**     | Old PIP still exists, new PIP not created          |
| **Virtual Network**  | ✅ **UPDATED**      | Subnet modifications completed successfully        |
| **NSG Associations** | ✅ **UPDATED**      | NSG-subnet associations recreated successfully     |
| **AI Foundry**       | ✅ **UPDATED**      | RBAC assignments and diagnostic settings updated   |

### Business Impact

- **Severity**: 🔴 **HIGH**
- **JumpBox Access**: ❌ **UNAVAILABLE** - Users cannot connect to VMSS for administrative tasks
- **Production Impact**: ⚠️ **LIMITED** - JumpBox is non-production infrastructure, core AI services unaffected
- **Deployment Blockers**: ✅ **YES** - Prevents v1.9.0 rollout until fixed

---

## Solution Strategy

### Solution 1: Fix VMSS Password Lifecycle (VMSS RetryableError)

**Objective**: Prevent password regeneration during normal deployments while allowing explicit rotation

**Approach**: Change `ignore_changes` from `[keepers]` to `[result]` and add lifecycle block to `random_password` resource

**Implementation**:

1. **Modify `random_password.jumpvm_admin` in `main.jumpvm.tf`**:

   ```terraform
   resource "random_password" "jumpvm_admin" {
     count   = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0
     length  = 24
     special = true

     # Prevent password regeneration during normal deployments
     # Only regenerate if explicitly tainted: terraform taint 'random_password.jumpvm_admin[0]'
     lifecycle {
       ignore_changes = [
         result,  # ← CHANGED: Ignore password changes (was: keepers)
       ]
     }
   }
   ```

2. **Remove `keepers` block entirely**:
   - Keepers are unnecessary if we're ignoring password changes
   - Simplifies configuration and reduces confusion

**Why This Works**:

- `ignore_changes = [result]` tells Terraform to **never** update the password automatically
- Password will remain stable across deployments unless explicitly rotated
- To rotate password, operators run: `terraform taint 'random_password.jumpvm_admin[0]' && terraform apply`
- Prevents accidental VMSS replacements due to password changes

**Tradeoffs**:

- ✅ **Pro**: Stable passwords, no forced VMSS replacements
- ⚠️ **Con**: Password rotation requires manual taint command
- ⚠️ **Con**: Password won't auto-rotate on schedule (must implement separate rotation mechanism)

---

### Solution 2: Fix Firewall PIP Replacement Dependency (PIP Deletion Failure)

**Objective**: Ensure new PIP is created before old PIP is deleted during replacement

**Approach**: Add `create_before_destroy` lifecycle to PIP module

**Implementation**:

**Modify `module.fw_pip` in `main.networking.tf`** (after line 308):

```terraform
module "fw_pip" {
  source  = "Azure/avm-res-network-publicipaddress/azurerm"
  version = "0.1.2"
  count   = var.flag_platform_landing_zone && var.firewall_definition.deploy ? 1 : 0

  allocation_method     = "Static"
  ddos_protection_mode  = "Enabled"
  location              = local.primary_vnet_location
  name                  = "${local.firewall_name}-pip"
  resource_group_name   = azurerm_resource_group.this.name
  enable_telemetry      = var.enable_telemetry
  zones                 = var.firewall_definition.zones
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.publicIpAddress, {}),
    coalesce(var.firewall_definition.tags, {})
  )

  # ADDED: Ensure new PIP is created before old one is destroyed during replacements
  # This prevents "PublicIPAddressCannotBeDeleted" errors when PIP is still attached to Firewall
  lifecycle {
    create_before_destroy = true
  }
}
```

**Why This Works**:

- `create_before_destroy = true` changes Terraform replacement order from **destroy → create** to **create → destroy**
- Sequence during next deployment:
  1. Create new PIP with new `zones` configuration
  2. Update Azure Firewall IP configuration to reference new PIP
  3. Delete old PIP (now detached and safe to delete)
- Prevents deletion-while-attached errors

**Tradeoffs**:

- ✅ **Pro**: Eliminates PIP deletion failures during replacements
- ✅ **Pro**: Zero downtime for Firewall IP (new PIP created first)
- ⚠️ **Con**: Temporary duplicate PIP resources during replacement (minimal cost impact)

---

### Solution 3: Enhance Deployment Script Retry Logic (RetryableError Handling)

**Objective**: Automatically retry VMSS deployments when Azure returns transient `RetryableError`

**Approach**: Extend deployment script retry logic to handle `RetryableError`, not just `CustomDomainInUse`

**Current Script** (`.github/workflows/scripts/deploy-terraform.sh` or similar):

```bash
if ! echo "${LAST_ERROR}" | grep -q "CustomDomainInUse"; then
  echo "❌ Unexpected apply failure detected"
  echo "   Pre-remediation should have prevented this error."
  exit 1
fi
# Retry loop only for CustomDomainInUse errors
```

**Proposed Enhancement**:

```bash
# Determine if error is retryable
RETRYABLE_ERROR=false

# Check for CustomDomainInUse errors
if echo "${LAST_ERROR}" | grep -q "CustomDomainInUse"; then
  RETRYABLE_ERROR=true
  echo "ℹ️ CustomDomainInUse error detected - will retry after purge"
fi

# Check for Azure RetryableError
if echo "${LAST_ERROR}" | grep -q "RetryableError"; then
  RETRYABLE_ERROR=true
  echo "ℹ️ Azure RetryableError detected - transient API issue, will retry"
fi

# Exit if not retryable
if [ "${RETRYABLE_ERROR}" = "false" ]; then
  echo "❌ Unexpected apply failure detected"
  echo "   Pre-remediation should have prevented this error."
  exit 1
fi

# Retry loop with exponential backoff
MAX_RETRIES=3
RETRY_COUNT=0
RETRY_DELAY=60  # Start with 60 seconds

while [ ${RETRY_COUNT} -lt ${MAX_RETRIES} ]; do
  RETRY_COUNT=$((RETRY_COUNT + 1))
  echo "🔄 Retry attempt ${RETRY_COUNT}/${MAX_RETRIES} after ${RETRY_DELAY} seconds..."
  sleep ${RETRY_DELAY}

  # Re-run terraform apply
  terraform apply -auto-approve -var-file="${VAR_FILE}"

  if [ $? -eq 0 ]; then
    echo "✅ Terraform apply succeeded on retry ${RETRY_COUNT}"
    exit 0
  fi

  # Exponential backoff for next retry
  RETRY_DELAY=$((RETRY_DELAY * 2))
done

echo "❌ Terraform apply failed after ${MAX_RETRIES} retries"
exit 1
```

**Why This Works**:

- Detects `RetryableError` in Terraform output
- Automatically retries with exponential backoff (60s, 120s, 240s)
- Handles transient Azure API issues without manual intervention
- Improves deployment reliability in production

**Tradeoffs**:

- ✅ **Pro**: Handles transient Azure API errors automatically
- ✅ **Pro**: Reduces manual re-run requirements
- ⚠️ **Con**: Increases deployment time if retries are needed (up to 7 minutes)
- ⚠️ **Con**: May mask underlying issues if errors are consistently retryable

---

## Recommended Actions

### Immediate Actions (Deploy Fixes)

1. ✅ **Implement Solution 1** - Fix VMSS password lifecycle

   - Change `ignore_changes = [keepers]` to `ignore_changes = [result]`
   - Remove `keepers` block
   - Commit: "Fix VMSS admin password lifecycle to prevent forced replacements"

2. ✅ **Implement Solution 2** - Add PIP create_before_destroy

   - Add `lifecycle { create_before_destroy = true }` to `module.fw_pip`
   - Commit: "Fix Firewall PIP replacement dependency with create_before_destroy"

3. ✅ **Implement Solution 3** - Enhance retry logic

   - Update deployment script to handle `RetryableError`
   - Add exponential backoff retry mechanism
   - Commit: "Enhance deployment script to retry on Azure RetryableError"

4. 🔄 **Re-run Deployment**
   - Trigger GitHub Actions workflow: "Deploy AI Landing Zone - Terraform"
   - Monitor for successful VMSS creation and Firewall PIP replacement

### Short-Term Actions (Documentation & Validation)

5. 📝 **Document Password Rotation Procedure**

   - Create operator guide: "How to Rotate JumpBox Admin Password"
   - Include `terraform taint` command and verification steps
   - Add to `ai-landing-zone/docs/OPERATIONAL_PROCEDURES.md`

6. ✅ **Update CHANGELOG.md**

   - Document fixes under "Bug Fixes" section
   - Reference this root cause analysis document

7. ✅ **Update IMPLEMENTATION_NOTES.md**
   - Add session notes documenting discovery and remediation
   - Include lessons learned

### Long-Term Actions (Improvements)

8. 🔧 **Implement Automated Password Rotation**

   - Consider using Azure Key Vault + Azure Functions for scheduled rotation
   - Or document manual rotation process in operational runbooks

9. 📊 **Add Deployment Pre-Flight Checks**

   - Extend pre-remediation script to detect password lifecycle issues
   - Add validation for `create_before_destroy` on critical resources

10. 🧪 **Add Integration Tests**
    - Test VMSS deployment with stable passwords
    - Test Firewall PIP replacement scenarios
    - Validate retry logic with mock errors

---

## Validation Criteria

### Deployment Success Criteria

- ✅ Terraform apply completes with exit code 0
- ✅ VMSS `vm-ailz-int-1-9-eus2-001-jmp` created successfully
- ✅ VMSS contains 2 healthy instances in zones 1 & 3
- ✅ Firewall PIP replaced successfully (new PIP with correct zones)
- ✅ Azure Firewall operational with new PIP
- ✅ No orphaned resources left in resource group

### Configuration Validation

- ✅ `random_password.jumpvm_admin[0]` has `ignore_changes = [result]`
- ✅ `random_password.jumpvm_admin[0]` has NO `keepers` block
- ✅ `module.fw_pip[0]` has `lifecycle { create_before_destroy = true }`
- ✅ Deployment script includes `RetryableError` detection and retry logic

### Operational Validation

- ✅ Subsequent deployments do NOT regenerate VMSS password
- ✅ VMSS is NOT marked for replacement in `terraform plan` (unless explicitly tainted)
- ✅ Firewall PIP replacements execute without deletion errors
- ✅ Password rotation via `terraform taint` works as documented

---

## Lessons Learned

### Terraform Best Practices

1. **Lifecycle Configuration Precision**:

   - `ignore_changes = [keepers]` ≠ `ignore_changes = [result]` for `random_*` resources
   - Always test lifecycle rules to ensure they prevent unintended changes

2. **Resource Replacement Management**:

   - Resources with external dependencies (like Public IPs) MUST use `create_before_destroy = true`
   - Review Terraform plan for `must be replaced` indicators and assess impact

3. **Azure-Specific Gotchas**:
   - Azure VMSS does not support in-place admin password updates (forces replacement)
   - Azure Public IPs cannot be deleted while attached (requires `create_before_destroy`)
   - Generic `RetryableError` from Azure requires retry logic, not just pre-remediation

### CI/CD Pipeline Improvements

4. **Retry Logic Design**:

   - Don't assume pre-remediation catches all errors
   - Implement retry logic for known transient errors (CustomDomainInUse, RetryableError)
   - Use exponential backoff to avoid overwhelming Azure APIs

5. **Deployment Validation**:
   - Add pre-flight checks for lifecycle configurations
   - Validate critical resources have proper replacement strategies
   - Test password rotation procedures before production deployment

---

## References

- **Deployment Log**: `c:\Users\maestra\Downloads\logs_51395968222\0_Terraform apply.txt`
- **Error Location**: Lines 13200-13400 (VMSS), Lines 13104-13110 (Firewall PIP)
- **Terraform Configuration**: `ai-landing-zone/terraform/main.jumpvm.tf`, `main.networking.tf`
- **GitHub Actions Workflow**: `.github/workflows/deploy-ailz-terraform.yml`
- **Azure Documentation**:
  - [Troubleshoot VM Creation Errors](https://learn.microsoft.com/en-us/azure/virtual-machines/troubleshooting/troubleshooting-vm-deployment-errors)
  - [Public IP Cannot Be Deleted](https://learn.microsoft.com/en-us/azure/virtual-network/ip-services/troubleshoot-public-ip-address-cannot-be-deleted)

---

**Document Owner**: AI Migration Agent  
**Last Updated**: December 4, 2025  
**Status**: ✅ Analysis Complete - Ready for Implementation
