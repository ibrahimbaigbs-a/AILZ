# Consistency Audit Report - January 28, 2026

## Session Summary

**Session Date**: January 28, 2026  
**Branch**: `feature/maestra/migrate-ailz-to-new-repo`  
**Focus**: Phase 3 Deployment Fixes (VM SKU Availability & Workflow Input Limits)

---

## Commits Made Today

| # | Commit Hash | Time (UTC+1) | Description | Files Changed |
|---|-------------|--------------|-------------|---------------|
| 1 | `c5b0bb2` | 00:08:30 | fix(phase-2): ensure agent subnet has Microsoft.App/environments delegation | 1 file (+99 lines) |
| 2 | `e28e242` | 00:20:50 | fix(phase-3): add Standard_B4ms SKU option for JumpBox and Build VM | 1 file (+2 lines) |
| 3 | `d969127` | 00:26:21 | fix(workflow): reduce workflow_dispatch inputs to 25 (GitHub limit) | 1 file (+7/-17 lines) |

---

## Detailed Change Analysis

### Commit 1: Agent Subnet Delegation Fix (c5b0bb2)

**Problem**: Phase 2 deployment failed with:
```
CapabilityHost cannot be created with a customer subnet that is not delegated to Microsoft.App/environments
```

**Root Cause**: The agent subnet created in Phase 1 may not have the required `Microsoft.App/environments` delegation for AI Foundry Agent Service if:
1. VNet was created before delegation was added to the template
2. A prior rerun skipped VNet redeployment to preserve route tables
3. The AVM VNet module didn't apply the delegation

**Fix Applied**:
- Added pre-deployment step "Ensure Agent Subnet Has Microsoft.App/environments Delegation" before Phase 2 deployment
- Step detects the agent subnet in the VNet
- Checks if delegation already exists
- Adds `Microsoft.App/environments` delegation if missing
- Provides manual remediation guidance on failure

**Lines Added**: +99 lines in `.github/workflows/deploy-ailz-bicep-phased.yml`

---

### Commit 2: VM SKU Availability Fix (e28e242)

**Problem**: Phase 3 deployment failed with:
```
SkuNotAvailable - The requested VM size for resource 'Standard_B2ms' is currently not available in location 'uksouth'
```

**Affected Resources**:
- JumpBox VMSS deployment
- Build VM VMSS deployment

**Investigation**:
| SKU | UK South Status |
|-----|-----------------|
| `Standard_B2ms` | ❌ Capacity restricted |
| `Standard_B4ms` | ✅ Available |
| `Standard_D4s_v3` (default) | ✅ Available |

**Fix Applied**:
- Added `Standard_B4ms` to JumpBox SKU dropdown options (line ~138)
- Added `Standard_B4ms` to Build VM SKU dropdown options (line ~165)

**Lines Added**: +2 lines in `.github/workflows/deploy-ailz-bicep-phased.yml`

---

### Commit 3: Workflow Input Consolidation (d969127)

**Problem**: After adding SKU options, GitHub rejected the workflow with:
```
you may only define up to 25 'inputs' for a 'workflow_dispatch' event
```

**Root Cause**: Workflow had 26 inputs (1 over GitHub's limit of 25)

**Fix Applied**:
Consolidated 3 GitHub Runner inputs into 1:

**Before (3 inputs - 26 total)**:
```yaml
buildvm-enable-github-runner:
  type: boolean
  default: false
buildvm-github-owner:
  type: string
  default: ''
buildvm-github-repo:
  type: string
  default: ''
```

**After (1 input - 25 total)**:
```yaml
buildvm-github-runner:
  description: '🏃 GitHub Runner Config - Format: "owner/repo" to enable self-hosted runner. Leave empty to disable.'
  type: string
  default: ''
```

**Updated References**:
- Step condition: `if: inputs.buildvm-github-runner != ''`
- Deployment parameters:
  ```yaml
  --parameters buildVmEnableGitHubRunner=${{ inputs.buildvm-github-runner != '' }} \
  --parameters buildVmGitHubOwner="$(echo '${{ inputs.buildvm-github-runner }}' | cut -d'/' -f1)" \
  --parameters buildVmGitHubRepo="$(echo '${{ inputs.buildvm-github-runner }}' | cut -d'/' -f2-)" \
  ```

**Lines Changed**: +7/-17 lines in `.github/workflows/deploy-ailz-bicep-phased.yml`

---

## Bicep-Terraform Parity Status

### Changes Made Today

| Category | Bicep Status | Terraform Status | Parity |
|----------|--------------|------------------|--------|
| Agent Subnet Delegation | ✅ Workflow automation | N/A (Bicep-only workflow) | N/A |
| VM SKU Options | ✅ `Standard_B4ms` added | N/A (Bicep-only workflow) | N/A |
| Workflow Input Limit | ✅ 25 inputs (compliant) | N/A (Bicep-only workflow) | N/A |

**Note**: All three fixes today apply exclusively to the Bicep phased deployment workflow (`deploy-ailz-bicep-phased.yml`). The Terraform workflow (`deploy-ailz-terraform.yml`) uses a different approach and is not directly affected by these changes.

---

## Workflow Input Inventory

### Current Input Count: 25 (Compliant with GitHub Limit)

**Input Categories**:
1. **Operation & Phases** (6 inputs): operation, deploy-phase-1 through deploy-phase-6
2. **Environment & Naming** (2 inputs): location, resource-group
3. **Security** (2 inputs): security-group-object-id, bot-msa-app-id
4. **JumpBox Configuration** (3 inputs): jumpbox-enable, jumpbox-sku, jumpbox-os
5. **Build VM Configuration** (3 inputs): buildvm-enable, buildvm-sku, buildvm-github-runner
6. **Optional Services** (9 inputs): Various deployment toggles

---

## Issues Resolved

| Issue | Status | Commit |
|-------|--------|--------|
| Phase 2: Agent subnet delegation missing | ✅ Resolved | `c5b0bb2` |
| Phase 3: `Standard_B2ms` unavailable in UK South | ✅ Resolved | `e28e242` |
| Workflow validation: 26 inputs exceeds GitHub limit | ✅ Resolved | `d969127` |

---

## Recommended Next Steps

1. **Re-run Phase 3 Deployment**
   - Select `Standard_B4ms` or keep default `Standard_D4s_v3` for both JumpBox and Build VM
   - Both SKUs verified available in UK South

2. **GitHub Runner Usage** (if needed)
   - To enable: Set `buildvm-github-runner` to `myorg/myrepo`
   - To disable: Leave empty (default)

3. **Continue Phase 4-6 Deployment**
   - Phase 4: Networking (Firewall, Route Tables)
   - Phase 5: AI Foundry
   - Phase 6: API Management, Bot Service

---

## Verification Checklist

- [x] All changes committed to branch `feature/maestra/migrate-ailz-to-new-repo`
- [x] All changes pushed to remote repository
- [x] Workflow has exactly 25 inputs (within GitHub limit)
- [x] `Standard_B4ms` verified available in UK South via `az vm list-skus`
- [x] `Standard_D4s_v3` (default) verified available in UK South
- [x] Agent subnet delegation step added before Phase 2 deployment
- [x] No uncommitted changes in working directory

---

## Session Statistics

| Metric | Value |
|--------|-------|
| Commits Made | 3 |
| Files Modified | 1 (`deploy-ailz-bicep-phased.yml`) |
| Lines Added | +108 |
| Lines Removed | -17 |
| Net Change | +91 lines |

---

**Report Generated**: January 28, 2026  
**Report Author**: GitHub Copilot (Automated Consistency Audit)
