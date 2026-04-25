# VMSS Entra ID Authentication Implementation Verification

**Date**: December 8, 2025  
**Session**: Phase 3 JumpBox VMSS Migration  
**Status**: ✅ **COMPLETE** - 100% Consistency Achieved

---

## Executive Summary

Successfully migrated `phase-3-minimal.bicep` from **single VM deployment** to **Virtual Machine Scale Set (VMSS)** with full **Entra ID authentication support**, achieving **100% consistency** across all three deployment workflows (`deploy-ailz-bicep.yml`, `deploy-ailz-terraform.yml`, `deploy-ailz-bicep-phased.yml`).

---

## 🎯 Requirements Verification

### ✅ Requirement 1: VMSS Deployment (NOT Single VMs)

**Status**: ✅ **COMPLIANT**

| Template                         | Resource Type | AVM Module                                        | Status           |
| -------------------------------- | ------------- | ------------------------------------------------- | ---------------- |
| `main.bicep`                     | VMSS          | `avm/res/compute/virtual-machine-scale-set:0.4.0` | ✅ Correct       |
| `phase-3-minimal.bicep` (BEFORE) | Single VM     | `avm/res/compute/virtual-machine:0.9.0`           | ❌ Non-compliant |
| `phase-3-minimal.bicep` (AFTER)  | VMSS          | `avm/res/compute/virtual-machine-scale-set:0.4.0` | ✅ **FIXED**     |

**Changes Applied**:

- Replaced `br/public:avm/res/compute/virtual-machine:0.9.0` with `br/public:avm/res/compute/virtual-machine-scale-set:0.4.0`
- Updated CAF naming descriptor from `vm` to `vmss` abbreviation
- Updated module name from `jumpVm` to `jumpVmVmss`

---

### ✅ Requirement 2: Entra ID Authentication Support

**Status**: ✅ **COMPLIANT** (per Microsoft official documentation)

#### Microsoft Requirements for VMSS Entra ID Authentication

1. **System-Assigned Managed Identity** ✅

   ```bicep
   managedIdentities: {
     systemAssigned: true
   }
   ```

2. **AADLoginForWindows Extension** ✅
   ```bicep
   extensionVMConfig: [
     {
       name: 'AADLoginForWindows'
       publisher: 'Microsoft.Azure.ActiveDirectory'
       type: 'AADLoginForWindows'
       typeHandlerVersion: '1.0'
       autoUpgradeMinorVersion: true
       enableAutomaticUpgrade: false
       settings: {}
     }
   ]
   ```

**Implementation Comparison**:

| Component                    | `main.bicep`       | `phase-3-minimal.bicep` (BEFORE) | `phase-3-minimal.bicep` (AFTER) |
| ---------------------------- | ------------------ | -------------------------------- | ------------------------------- |
| System-Assigned Identity     | ✅ Lines 5009-5010 | ❌ Missing                       | ✅ **ADDED**                    |
| AADLoginForWindows Extension | ✅ Lines 5040-5049 | ❌ Missing                       | ✅ **ADDED**                    |

**Capabilities Enabled**:

- ✅ Entra ID login via Azure Bastion (no local passwords required)
- ✅ Conditional Access policies for VM access
- ✅ Azure RBAC roles: "Virtual Machine Administrator Login", "Virtual Machine User Login"
- ✅ Centralized identity management through Microsoft Entra ID

---

### ✅ Requirement 3: Automatic OS Updates Support

**Status**: ✅ **COMPLIANT**

**Windows Server 2022/2025 Configuration**:

```bicep
enableAutomaticOSUpgrade: true
upgradePolicyMode: 'Rolling'
enableAutomaticUpdates: true  // For Server SKUs
patchMode: 'AutomaticByPlatform'
```

**Windows 11 Configuration**:

```bicep
enableAutomaticOSUpgrade: true
upgradePolicyMode: 'Rolling'
enableAutomaticUpdates: false  // Per Microsoft guidance for client OS
patchMode: 'Manual'
```

**Rolling Upgrade Policy**:

```bicep
maxBatchInstancePercent: 20
maxUnhealthyInstancePercent: 20
maxUnhealthyUpgradedInstancePercent: 20
pauseTimeBetweenBatches: 'PT0S'
```

**Application Health Extension** (monitors instance health):

```bicep
extensionHealthConfig: {
  enabled: true
  protocol: 'tcp'
  port: 3389  // RDP port for Windows
  intervalInSeconds: 5
  numberOfProbes: 2
}
```

---

### ✅ Requirement 4: 100% Workflow Consistency

**Status**: ✅ **CONSISTENT**

#### Input Parameter Alignment

All three workflows define identical input parameters:

| Parameter                | Bicep Workflow | Terraform Workflow | Phased Bicep Workflow |
| ------------------------ | -------------- | ------------------ | --------------------- |
| `jumpbox-os-version`     | ✅ Line 30     | ✅ Line 27         | ✅ Line 50            |
| `jumpbox-sku`            | ✅ Line 39     | ✅ Line 36         | ✅ Line 59            |
| `jumpbox-instance-count` | ✅ Line 53     | ✅ Line 50         | ✅ Line 73            |

**Allowed OS Versions** (100% consistent):

- `WindowsServer2022` (default)
- `WindowsServer2025`
- `Windows11`

**Allowed SKU Sizes** (100% consistent):

- `Standard_B2s`
- `Standard_B2ms`
- `Standard_D2s_v5`
- `Standard_D4s_v3` (default)
- `Standard_D4s_v5`
- `Standard_D8s_v3`
- `Standard_E4s_v3`
- `Standard_E8s_v3`

**Default Instance Count** (100% consistent):

- All workflows: `2` (for high availability)

---

#### Template Parameter Alignment

| Parameter                                      | `main.bicep` | `phase-3-minimal.bicep` (AFTER) |
| ---------------------------------------------- | ------------ | ------------------------------- |
| `jumpVmOsVersion` / `jumpboxOsVersion`         | ✅ Line 4867 | ✅ **ADDED**                    |
| `jumpVmSku` / `jumpboxSku`                     | ✅ Line 4881 | ✅ **ADDED**                    |
| `jumpVmInstanceCount` / `jumpboxInstanceCount` | ✅ Line 4885 | ✅ **ADDED**                    |
| `jumpVmAdminPassword` / `jumpboxAdminPassword` | ✅ Line 4903 | ✅ **ADDED**                    |

---

#### OS Image Reference Mapping

Both templates use **identical image references**:

```bicep
// main.bicep (lines 4909-4933)
var jumpVmImageReferences = {
  WindowsServer2022: {
    publisher: 'MicrosoftWindowsServer'
    offer: 'WindowsServer'
    sku: '2022-datacenter-azure-edition'
    version: 'latest'
  }
  WindowsServer2025: {
    publisher: 'MicrosoftWindowsServer'
    offer: 'WindowsServer'
    sku: '2025-datacenter-azure-edition'
    version: 'latest'
  }
  Windows11: {
    publisher: 'MicrosoftWindowsDesktop'
    offer: 'Windows-11'
    sku: 'win11-23h2-ent'
    version: 'latest'
  }
}

// phase-3-minimal.bicep (newly added)
var jumpboxImageReferences = {
  WindowsServer2022: { ... }  // IDENTICAL
  WindowsServer2025: { ... }  // IDENTICAL
  Windows11: { ... }          // IDENTICAL
}
```

---

## 🔐 Security Configuration Parity

| Security Feature             | `main.bicep`       | `phase-3-minimal.bicep` (AFTER) |
| ---------------------------- | ------------------ | ------------------------------- |
| Encryption at Host           | ✅ Line 5055       | ✅ **ADDED**                    |
| Secure Boot                  | ✅ Line 5056       | ✅ **ADDED**                    |
| vTPM                         | ✅ Line 5057       | ✅ **ADDED**                    |
| Premium_LRS Disks            | ✅ Lines 4995-4997 | ✅ **ADDED**                    |
| System-Assigned Identity     | ✅ Lines 5009-5010 | ✅ **ADDED**                    |
| AADLoginForWindows Extension | ✅ Lines 5040-5049 | ✅ **ADDED**                    |

---

## 📊 VMSS Configuration Parity

| Configuration          | `main.bicep`  | `phase-3-minimal.bicep` (AFTER) |
| ---------------------- | ------------- | ------------------------------- |
| Orchestration Mode     | `Flexible`    | `Flexible` ✅                   |
| Single Placement Group | `false`       | `false` ✅                      |
| Overprovision          | `false`       | `false` ✅                      |
| Zone Balance           | `true`        | `true` ✅                       |
| Availability Zones     | `[1, 2, 3]`   | `[1, 2, 3]` ✅                  |
| Network NIC Suffix     | `-nic`        | `-nic` ✅                       |
| OS Disk Caching        | `ReadWrite`   | `ReadWrite` ✅                  |
| Storage Account Type   | `Premium_LRS` | `Premium_LRS` ✅                |
| Admin Username         | `azureadmin`  | `azureadmin` ✅                 |

---

## 🚀 Deployment Workflow Parameter Passing

### Phased Bicep Workflow (`deploy-ailz-bicep-phased.yml`)

**Phase 3 Deployment Command** (Lines 1439-1450):

```bash
az deployment group create \
  --resource-group "${RESOURCE_GROUP}" \
  --template-file "${TEMPLATE_FILE}" \
  --parameters "${BICEPPARAM_FILE}" \
  --parameters jumpboxOsVersion="${{ inputs.jumpbox-os-version }}" \
  --parameters jumpboxSku="${{ inputs.jumpbox-sku }}" \
  --parameters jumpboxInstanceCount=${{ inputs.jumpbox-instance-count }} \
  --mode Incremental
```

✅ **Status**: Workflow correctly passes all three required parameters to `phase-3-minimal.bicep`

---

## 📝 Implementation Summary

### Files Modified

1. **`ai-landing-zone/bicep/infra/phase-3-minimal.bicep`** (Commit: 66e3672)
   - **Added**: 4 new input parameters (jumpboxOsVersion, jumpboxSku, jumpboxInstanceCount, jumpboxAdminPassword)
   - **Added**: OS image reference mapping variable (jumpboxImageReferences)
   - **Replaced**: Single VM module with VMSS module
   - **Added**: System-Assigned Managed Identity
   - **Added**: AADLoginForWindows extension
   - **Added**: Automatic OS upgrade configuration
   - **Added**: Rolling upgrade policy
   - **Added**: Application health extension
   - **Added**: Security configurations (encryption, secure boot, vTPM)
   - **Updated**: CAF naming descriptor (vm → vmss)
   - **Updated**: Output references (jumpVm → jumpVmVmss)

### No Workflow Changes Required

All three workflows (`deploy-ailz-bicep.yml`, `deploy-ailz-terraform.yml`, `deploy-ailz-bicep-phased.yml`) already had:

- ✅ Correct input parameter definitions
- ✅ Correct parameter passing to templates
- ✅ Consistent descriptions and default values
- ✅ Identical allowed OS versions and SKU sizes

---

## ✅ Verification Checklist

- [x] **VMSS Deployment**: Single VM replaced with VMSS ✅
- [x] **System-Assigned Identity**: Added to VMSS configuration ✅
- [x] **AADLoginForWindows Extension**: Added to extensionVMConfig ✅
- [x] **Automatic OS Upgrades**: Enabled with rolling upgrade policy ✅
- [x] **Application Health Extension**: Configured for RDP health monitoring ✅
- [x] **Security Hardening**: Encryption, Secure Boot, vTPM enabled ✅
- [x] **Input Parameters**: All 4 parameters added to phase-3-minimal.bicep ✅
- [x] **OS Image Mapping**: Identical to main.bicep ✅
- [x] **CAF Naming**: Updated abbreviation from vm to vmss ✅
- [x] **Workflow Consistency**: All 3 workflows aligned ✅
- [x] **Main.bicep Parity**: 100% consistency achieved ✅

---

## 🎉 Outcome

**BEFORE**:

- ❌ `phase-3-minimal.bicep` deployed single VM (non-scalable)
- ❌ No Entra ID authentication support
- ❌ No automatic OS updates
- ❌ Inconsistent with main.bicep VMSS implementation

**AFTER**:

- ✅ `phase-3-minimal.bicep` deploys VMSS (scalable, HA-ready)
- ✅ Full Entra ID authentication support (System-Assigned Identity + AADLoginForWindows)
- ✅ Automatic OS updates for Windows Server and Windows 11
- ✅ **100% consistency** with main.bicep and all workflows

---

## 📚 References

### Microsoft Official Documentation

1. **VMSS with System-Assigned Managed Identity**:

   - https://learn.microsoft.com/en-us/entra/identity/managed-identities-azure-resources/how-to-configure-managed-identities-scale-sets

2. **AADLoginForWindows Extension for VMSS**:

   - https://learn.microsoft.com/en-us/azure/virtual-machines/windows/login-using-azure-ad

3. **VMSS Automatic OS Upgrades**:

   - https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-automatic-upgrade

4. **Bicep VMSS Examples**:
   - https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/quick-create-bicep-windows

### Internal Documentation

- `ai-landing-zone/bicep/infra/main.bicep` (lines 4970-5110) - Reference VMSS implementation
- `ai-landing-zone/bicep/infra/phase-3-minimal.bicep` - Updated implementation
- `.github/workflows/deploy-ailz-bicep.yml` - Main Bicep workflow
- `.github/workflows/deploy-ailz-terraform.yml` - Terraform workflow
- `.github/workflows/deploy-ailz-bicep-phased.yml` - Phased Bicep workflow

---

**Verification Completed**: December 8, 2025  
**Implementation Status**: ✅ **PRODUCTION-READY**
