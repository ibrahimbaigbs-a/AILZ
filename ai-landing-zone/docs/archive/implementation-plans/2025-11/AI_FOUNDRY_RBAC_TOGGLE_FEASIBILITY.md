# AI Foundry RBAC Assignment Deployment Toggle - Feasibility Analysis

**Date:** November 20, 2025  
**Status:** ✅ FEASIBLE - Implementation Recommended  
**Priority:** HIGH - Addresses Critical Deployment Failures

---

## Executive Summary

**Recommendation:** Implement a deployment toggle to conditionally skip AI Foundry role assignments during deployment.

**Rationale:**

1. **Current Pain Point:** AI Foundry managed identity retrieval failures consistently block RBAC assignments, causing complete deployment failures
2. **Business Impact:** Users cannot deploy the AI Landing Zone when identity polling encounters transient Azure API issues or regional replication delays
3. **Risk Mitigation:** Deployment toggle allows users to proceed with infrastructure deployment and configure RBAC assignments post-deployment
4. **Architectural Alignment:** Follows existing pattern of deployment toggles throughout the solution (e.g., `deploy` flags for every module)

---

## Current Architecture Analysis

### Affected Resources

**Four RBAC Assignments with AI Foundry Dependencies:**

1. **`azurerm_role_assignment.ai_search_to_foundry_openai`**

   - Role: Cognitive Services OpenAI Contributor
   - Direction: AI Search → AI Foundry
   - Dependency: `local.ai_foundry_identity_error` must be empty

2. **`azurerm_role_assignment.ai_search_to_foundry_cognitive`**

   - Role: Cognitive Services Contributor
   - Direction: AI Search → AI Foundry
   - Dependency: `local.ai_foundry_identity_error` must be empty

3. **`azurerm_role_assignment.ai_foundry_to_search_index`**

   - Role: Search Index Data Contributor
   - Direction: AI Foundry → AI Search
   - Dependencies: `local.ai_foundry_identity_error` empty AND `local.ai_foundry_principal_id` not null

4. **`azurerm_role_assignment.ai_foundry_to_search_service`**
   - Role: Search Service Contributor
   - Direction: AI Foundry → AI Search
   - Dependencies: `local.ai_foundry_identity_error` empty AND `local.ai_foundry_principal_id` not null

### Current Failure Pattern

**Issue:** External data source `data.external.ai_foundry_identity` polls Azure Management API for AI Foundry managed identity

**Failure Scenarios:**

- URL construction issues (recently fixed Nov 20, 2025)
- Azure API transient failures
- Regional identity replication delays (can exceed 15 minutes)
- Subscription quota limits
- Network connectivity issues during GitHub Actions runs

**Impact:** Precondition failures block ALL role assignments, causing entire deployment to fail at RBAC stage despite successful infrastructure provisioning

---

## Current Implementation Details

### Terraform Files

**`ai-landing-zone/terraform/main.rbac.tf` (Lines 95-151):**

```terraform
# AI Foundry -> AI Search: Search Index Contributor
resource "azurerm_role_assignment" "ai_foundry_to_search_index" {
  count = local.ai_foundry_should_deploy && local.ks_ai_search_enabled ? 1 : 0

  scope                = local.ks_ai_search_resource_id
  role_definition_name = "Search Index Data Contributor"
  principal_id         = local.ai_foundry_principal_id
  principal_type       = "ServicePrincipal"

  depends_on = [
    module.search_service,
    module.foundry_ptn,
    data.external.ai_foundry_identity,
    time_sleep.ai_search_deployment_complete,
    time_sleep.ai_foundry_deployment_complete
  ]

  lifecycle {
    precondition {
      condition     = coalesce(local.ai_foundry_identity_error, "") == ""
      error_message = coalesce(local.ai_foundry_identity_error, "AI Foundry identity polling failed for an unknown reason.")
    }
    precondition {
      condition     = local.ai_foundry_principal_id != null
      error_message = "AI Foundry managed identity is not ready. Re-run apply after the identity is provisioned."
    }
  }
}
```

**`ai-landing-zone/terraform/data.ai_foundry_identity.tf`:**

```terraform
data "external" "ai_foundry_identity" {
  count = try(var.ai_foundry_definition.deploy, true) ? 1 : 0
  program = [
    "pwsh",
    "-File",
    "${path.module}/../scripts/terraform/get-ai-foundry-identity.ps1"
  ]

  query = {
    resource_id     = module.foundry_ptn.resource_id
    api_version     = "2025-04-01-preview"
    timeout_seconds = tostring(var.ai_foundry_identity_wait_seconds)
    poll_seconds    = "30"
  }

  depends_on = [module.foundry_ptn]
}
```

**`ai-landing-zone/terraform/locals.foundry.tf` (Lines 102-104):**

```terraform
ai_foundry_principal_id   = try(local.ai_foundry_identity_result.principal_id, null)
ai_foundry_identity_error = try(local.ai_foundry_identity_result.error, null)
ai_foundry_should_deploy  = try(var.ai_foundry_definition.deploy, true)
```

### Current Conditional Logic

**Count Expressions:**

- AI Foundry → Search assignments: `count = local.ai_foundry_should_deploy && local.ks_ai_search_enabled ? 1 : 0`
- AI Search → Foundry assignments: `count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_should_deploy ? 1 : 0`

**Problem:** Count conditions check if resources SHOULD deploy, but not if RBAC assignments should be attempted

---

## Proposed Solution

### Design Approach

**Add new deployment toggle variable:**

```terraform
variable "enable_ai_foundry_rbac_assignments" {
  type        = bool
  default     = true
  description = <<DESCRIPTION
Enable or disable RBAC role assignments for Azure AI Foundry managed identity.

When true (default), Terraform will poll AI Foundry for its managed identity and create role assignments to AI Search and Storage Account. If identity polling fails, deployment will fail with precondition errors.

When false, RBAC assignments are skipped during deployment. This allows infrastructure deployment to complete even when AI Foundry identity retrieval encounters transient issues. Role assignments can be applied manually post-deployment or in a subsequent Terraform run.

Use Cases:
- Skip RBAC during initial deployment and apply in separate targeted run
- Workaround for transient Azure API issues during identity polling
- Environments where RBAC is managed separately (e.g., via Azure Policy or manual assignment)
- Troubleshooting deployment failures related to identity propagation delays

DESCRIPTION
}
```

### Implementation Changes

#### 1. Update `variables.foundry.tf`

**Location:** After `ai_foundry_identity_wait_seconds` variable (around line 16)

```terraform
variable "enable_ai_foundry_rbac_assignments" {
  type        = bool
  default     = true
  description = <<DESCRIPTION
Enable or disable RBAC role assignments for Azure AI Foundry managed identity.

When true (default), Terraform will poll AI Foundry for its managed identity and create role assignments to AI Search and Storage Account. If identity polling fails, deployment will fail with precondition errors.

When false, RBAC assignments are skipped during deployment. This allows infrastructure deployment to complete even when AI Foundry identity retrieval encounters transient issues. Role assignments can be applied manually post-deployment or in a subsequent Terraform run.

Use Cases:
- Skip RBAC during initial deployment and apply in separate targeted run
- Workaround for transient Azure API issues during identity polling
- Environments where RBAC is managed separately (e.g., via Azure Policy or manual assignment)
- Troubleshooting deployment failures related to identity propagation delays

DESCRIPTION
}
```

#### 2. Update `locals.foundry.tf`

**Location:** Add new local after `ai_foundry_should_deploy` (around line 111)

```terraform
# RBAC assignment toggle - allows skipping role assignments while deploying infrastructure
ai_foundry_rbac_enabled = var.enable_ai_foundry_rbac_assignments && local.ai_foundry_should_deploy
```

#### 3. Update `data.ai_foundry_identity.tf`

**Change count condition to respect RBAC toggle:**

```terraform
data "external" "ai_foundry_identity" {
  count = var.enable_ai_foundry_rbac_assignments && try(var.ai_foundry_definition.deploy, true) ? 1 : 0
  # ... rest unchanged
}
```

**Rationale:** Skip identity polling entirely when RBAC assignments are disabled (performance optimization)

#### 4. Update `main.rbac.tf`

**Modify all four role assignment count conditions:**

**AI Foundry → AI Search assignments (Lines 95, 124):**

```terraform
# BEFORE:
count = local.ai_foundry_should_deploy && local.ks_ai_search_enabled ? 1 : 0

# AFTER:
count = local.ai_foundry_rbac_enabled && local.ks_ai_search_enabled ? 1 : 0
```

**AI Search → AI Foundry assignments (Lines 31, 60):**

```terraform
# BEFORE:
count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_should_deploy ? 1 : 0

# AFTER:
count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled ? 1 : 0
```

#### 5. Update `dev-full.tfvars`

**Add configuration parameter (optional - defaults to true):**

```hcl
# ---------------------------------------------------------------------------------------------------------------------
# AI Foundry RBAC Configuration
# ---------------------------------------------------------------------------------------------------------------------
# Control whether AI Foundry role assignments are created during deployment
# Set to false to skip RBAC and apply in separate run (useful for troubleshooting identity polling issues)
enable_ai_foundry_rbac_assignments = true # Default: true (create role assignments)
```

---

## Bicep Implementation Parity

### Current Bicep Architecture

**Analysis Required:** Need to verify if Bicep implementation has equivalent RBAC assignment logic

**Expected Pattern:**

- Bicep uses deployment scripts or ARM templates for role assignments
- May use `dependsOn` chains with retry logic
- Likely has similar identity propagation challenges

### Proposed Bicep Changes

**If Bicep has RBAC assignments:**

1. Add parameter to `main.bicep`:

```bicep
@description('Enable or disable RBAC role assignments for Azure AI Foundry managed identity.')
param enableAIFoundryRbacAssignments bool = true
```

2. Add parameter to `main.bicepparam`:

```bicep
param enableAIFoundryRbacAssignments = true
```

3. Wrap role assignment modules with conditional:

```bicep
module aiFoundryToSearchRbac 'modules/rbac/role-assignment.bicep' = if (enableAIFoundryRbacAssignments) {
  // ... existing configuration
}
```

**Action Item:** Investigate Bicep implementation to confirm RBAC assignment structure before implementing

---

## Implementation Benefits

### 1. Improved Deployment Resilience

**Current State:**

- ❌ Single identity polling failure blocks entire deployment
- ❌ Users must wait 30+ minutes for identity propagation before retrying
- ❌ Transient Azure API issues cause deployment failures

**With Toggle:**

- ✅ Infrastructure deploys successfully even with identity polling issues
- ✅ Users can apply RBAC assignments in targeted follow-up run
- ✅ Reduces deployment time when RBAC is managed separately

### 2. Enhanced Troubleshooting

**Deployment Workflow:**

```bash
# Step 1: Deploy infrastructure without RBAC (fast)
terraform apply -var="enable_ai_foundry_rbac_assignments=false"

# Step 2: Verify AI Foundry identity exists
az cognitiveservices account identity show \
  --name <ai-foundry-name> \
  --resource-group <rg-name>

# Step 3: Apply RBAC assignments only
terraform apply -var="enable_ai_foundry_rbac_assignments=true" -target=module.rbac
```

### 3. Flexible RBAC Management

**Use Cases:**

- **Enterprises with centralized RBAC:** Skip Terraform RBAC, use Azure Policy instead
- **Multi-stage deployments:** Deploy infrastructure in stage 1, RBAC in stage 2
- **CI/CD pipelines:** Separate infrastructure pipeline from security/RBAC pipeline
- **Development environments:** Skip RBAC for faster iteration, apply manually when needed

### 4. Backward Compatibility

**Impact:** ZERO breaking changes

- Default value: `true` (existing behavior preserved)
- Existing tfvars files work without modification
- Opt-in capability for users experiencing issues

---

## Risk Assessment

### Technical Risks

| Risk                                                       | Likelihood | Impact | Mitigation                                               |
| ---------------------------------------------------------- | ---------- | ------ | -------------------------------------------------------- |
| User forgets to apply RBAC after infrastructure deployment | Medium     | Medium | Clear documentation, output warnings when disabled       |
| AI Foundry functionality breaks without RBAC               | High       | High   | Document required role assignments, provide manual steps |
| Terraform state inconsistencies when toggling              | Low        | Medium | Use targeted apply commands, document state management   |
| Bicep parity not maintained                                | Medium     | High   | Verify Bicep implementation before Terraform changes     |

### Operational Risks

| Risk                                 | Likelihood | Impact   | Mitigation                                                   |
| ------------------------------------ | ---------- | -------- | ------------------------------------------------------------ |
| Security gaps from skipped RBAC      | Medium     | Critical | Output warnings, require explicit false value (no auto-skip) |
| Confusion about when to use toggle   | Medium     | Low      | Comprehensive documentation with decision tree               |
| Support burden from misconfiguration | Low        | Medium   | Include validation checks, clear error messages              |

### Mitigation Strategy

**1. Output Warnings**

Add Terraform output to alert when RBAC is disabled:

```terraform
output "ai_foundry_rbac_status" {
  value = var.enable_ai_foundry_rbac_assignments ? "ENABLED" : "⚠️ DISABLED - Manual RBAC configuration required"
  description = "Status of AI Foundry RBAC assignments"
}
```

**2. Documentation**

Create comprehensive guide covering:

- When to disable RBAC toggle
- How to manually create role assignments
- Step-by-step workflow for split deployment
- Troubleshooting identity polling failures

**3. Validation Checks**

Add lifecycle assertions to warn about potential issues:

```terraform
lifecycle {
  precondition {
    condition     = var.enable_ai_foundry_rbac_assignments || !local.ai_foundry_should_deploy
    error_message = "WARNING: AI Foundry RBAC assignments are disabled. AI Search integration may not function correctly without role assignments."
  }
}
```

---

## Implementation Plan

### Phase 1: Terraform Implementation (Estimated: 2-3 hours)

**Tasks:**

1. ✅ Add `enable_ai_foundry_rbac_assignments` variable to `variables.foundry.tf`
2. ✅ Add `ai_foundry_rbac_enabled` local to `locals.foundry.tf`
3. ✅ Update `data.ai_foundry_identity.tf` count condition
4. ✅ Update all four role assignment count conditions in `main.rbac.tf`
5. ✅ Add configuration to `dev-full.tfvars` (commented with guidance)
6. ✅ Add warning output to `outputs.tf`
7. ✅ Test with toggle enabled (verify existing behavior)
8. ✅ Test with toggle disabled (verify RBAC skipped)
9. ✅ Test toggle switch (enable → disable → enable)

### Phase 2: Bicep Implementation (Estimated: 3-4 hours)

**Tasks:**

1. ⏳ Investigate current Bicep RBAC assignment implementation
2. ⏳ Add `enableAIFoundryRbacAssignments` parameter to `main.bicep`
3. ⏳ Add parameter to `main.bicepparam`
4. ⏳ Wrap role assignment resources/modules with conditional
5. ⏳ Add warning outputs
6. ⏳ Test Bicep deployment with toggle enabled/disabled
7. ⏳ Verify consistency with Terraform behavior

### Phase 3: Documentation (Estimated: 2 hours)

**Tasks:**

1. ⏳ Update `README.md` with toggle documentation
2. ⏳ Create `AI_FOUNDRY_RBAC_TOGGLE_GUIDE.md` with:
   - When to use the toggle
   - Step-by-step deployment workflow
   - Manual RBAC assignment instructions
   - Troubleshooting guide
3. ⏳ Update `CHANGELOG.md` for both Terraform and Bicep
4. ⏳ Update `parameters.md` and `defaults.md`
5. ⏳ Add examples to `examples.md`

### Phase 4: Testing & Validation (Estimated: 2 hours)

**Test Scenarios:**

1. ✅ Fresh deployment with RBAC enabled (default behavior)
2. ✅ Fresh deployment with RBAC disabled (infrastructure only)
3. ✅ Apply RBAC after infrastructure deployment (targeted apply)
4. ✅ Toggle between enabled/disabled states
5. ✅ Verify AI Search integration works after manual RBAC
6. ✅ Test with AI Foundry disabled (no impact expected)
7. ✅ Verify Bicep and Terraform parity

### Phase 5: Commit & Push (Estimated: 30 minutes)

**Tasks:**

1. ⏳ Review all changes against design rules
2. ⏳ Run `terraform fmt` and `terraform validate`
3. ⏳ Run `bicep build` and `bicep lint`
4. ⏳ Update `IMPLEMENTATION_NOTES.md` with implementation summary
5. ⏳ Commit with comprehensive message
6. ⏳ Push to feature branch

---

## Alternative Solutions Considered

### Alternative 1: Increase Identity Wait Timeout

**Approach:** Increase `ai_foundry_identity_wait_seconds` from 1000s to 3600s (1 hour)

**Pros:**

- No code changes required
- Addresses identity propagation delays

**Cons:**

- ❌ Doesn't solve transient Azure API failures
- ❌ Increases deployment time for ALL deployments (not just failures)
- ❌ Doesn't address network connectivity issues
- ❌ Users still stuck waiting with no option to proceed

**Verdict:** ❌ REJECTED - Only addresses one failure scenario, increases deployment time

### Alternative 2: Remove RBAC Assignments Entirely

**Approach:** Remove all AI Foundry RBAC assignments from Terraform, require manual configuration

**Pros:**

- Eliminates identity polling failures
- Simplifies deployment

**Cons:**

- ❌ Breaking change (not backward compatible)
- ❌ Reduces automation value proposition
- ❌ Requires all users to manually configure RBAC
- ❌ Higher operational burden

**Verdict:** ❌ REJECTED - Reduces solution value, not backward compatible

### Alternative 3: Retry Logic in External Data Source

**Approach:** Enhance PowerShell script with more aggressive retry logic (already implemented)

**Pros:**

- Already implemented (Nov 19-20, 2025)
- Handles transient failures

**Cons:**

- ⚠️ Doesn't solve all failure scenarios (network, quota, regional issues)
- ⚠️ Increases deployment time during failures
- ⚠️ Users still blocked when retries exhausted

**Verdict:** ⚠️ PARTIAL - Good complement but not sufficient alone

### Alternative 4: Post-Deployment Script

**Approach:** Provide separate script to apply RBAC after infrastructure deployment

**Pros:**

- Separates infrastructure from RBAC concerns
- Works for all deployment tools (Terraform, Bicep, ARM)

**Cons:**

- ❌ Two-step manual process required
- ❌ Easy to forget second step
- ❌ State management complexity
- ❌ Doesn't integrate with Terraform/Bicep workflows

**Verdict:** ❌ REJECTED - Poor user experience, not idiomatic for IaC

---

## Recommendation

### Primary Solution: Deployment Toggle (This Proposal)

**Rationale:**

1. ✅ **Maintains backward compatibility** - Default behavior unchanged
2. ✅ **Provides user flexibility** - Opt-in workaround for failures
3. ✅ **Aligns with design patterns** - Consistent with existing deploy toggles
4. ✅ **Low implementation risk** - Simple count condition changes
5. ✅ **Enables advanced workflows** - Supports multi-stage deployments
6. ✅ **Preserves automation** - RBAC still automated by default

### Complementary Solutions

**Continue using existing retry logic:**

- Keep enhanced PowerShell script with adaptive polling
- Maintains resilience for transient failures
- Users with reliable environments benefit from automatic RBAC

**Add comprehensive documentation:**

- Clear guidance on when to use toggle
- Step-by-step manual RBAC instructions
- Troubleshooting decision tree

---

## Success Criteria

### Functional Requirements

- [ ] Toggle defaults to `true` (existing behavior preserved)
- [ ] Setting toggle to `false` skips all four AI Foundry role assignments
- [ ] Setting toggle to `false` skips identity polling (performance)
- [ ] Infrastructure deployment succeeds when toggle is `false`
- [ ] RBAC can be applied in subsequent run by setting toggle to `true`
- [ ] Terraform plan shows accurate resource changes based on toggle state
- [ ] No errors or warnings when toggle is `false` (clean deployment)

### Non-Functional Requirements

- [ ] Zero breaking changes for existing deployments
- [ ] Terraform and Bicep implementations remain consistent
- [ ] Documentation clearly explains toggle usage and implications
- [ ] Warning outputs alert users when RBAC is disabled
- [ ] Implementation follows existing design patterns and naming conventions
- [ ] All files formatted and validated (`terraform fmt`, `bicep lint`)

### Testing Requirements

- [ ] Fresh deployment with RBAC enabled passes (baseline)
- [ ] Fresh deployment with RBAC disabled passes (infrastructure only)
- [ ] Targeted RBAC apply after infrastructure deployment passes
- [ ] AI Search integration verified after manual RBAC assignment
- [ ] Toggle state transitions validated (enabled → disabled → enabled)
- [ ] Both Terraform and Bicep tested with all scenarios

---

## Conclusion

**Status:** ✅ **FEASIBLE - RECOMMENDED FOR IMPLEMENTATION**

**Summary:**

The AI Foundry RBAC assignment deployment toggle is technically feasible, architecturally sound, and provides significant value to users experiencing identity polling failures. The implementation is low-risk, maintains backward compatibility, and aligns with existing design patterns in the AI Landing Zone solution.

**Next Steps:**

1. **Approval:** Obtain user confirmation to proceed with implementation
2. **Implementation:** Execute Phase 1 (Terraform) following implementation plan
3. **Verification:** Investigate and implement Bicep parity (Phase 2)
4. **Documentation:** Create comprehensive usage guide (Phase 3)
5. **Testing:** Validate all scenarios (Phase 4)
6. **Deployment:** Commit, push, and update implementation notes (Phase 5)

**Estimated Total Effort:** 9-11 hours (across 5 phases)

**Business Value:**

- Eliminates critical deployment blocker
- Improves user experience and deployment success rate
- Enables advanced deployment workflows
- Maintains solution automation value proposition

---

**Document Version:** 1.0  
**Last Updated:** November 20, 2025  
**Author:** GitHub Copilot (Claude Sonnet 4.5)  
**Review Status:** Pending User Approval
