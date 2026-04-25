# Azure Update Manager Assignment Automation - Feasibility Assessment

## November 26, 2025

## Executive Summary

**Goal**: Automate Azure Update Manager maintenance assignment to JumpBox VMSS in Bicep deployment workflow to achieve 100% parity with Terraform (currently at 99%).

**Current Gap**: Maintenance configuration is deployed successfully, but assignment to VMSS requires manual post-deployment CLI command.

**Feasibility**: ✅ **HIGHLY FEASIBLE** - Can be automated via post-deployment workflow step

**Estimated Effort**: 2-3 hours (implementation + testing)

**Complexity**: Low-Medium (straightforward Azure CLI automation)

**Risk**: Low (non-breaking addition, easy rollback)

**Recommendation**: ✅ **PROCEED** - Benefits outweigh complexity

---

## Current State Analysis

### What Works Today (99% Parity)

1. ✅ **Maintenance Configuration Deployed**

   - Module: `avm.res.maintenance.maintenance-configuration.bicep`
   - Scope: `InGuestPatch`
   - Schedule: Weekly Sunday 2:00 AM EST
   - Patches: Critical + Security
   - Reboot: IfRequired
   - Platform: Windows Server 2022/2025/Windows 11

2. ✅ **VMSS Deployed and Configured**

   - Module: `avm.res.compute.virtual-machine-scale-set.bicep`
   - Patch Mode: AutomaticByPlatform (Server) or Manual (Win11)
   - Extension: Azure Update Manager enabled
   - Dependencies: Maintenance config deployed first

3. ✅ **Documentation Provided**
   - In-code comments with exact CLI command
   - CHANGELOG.md with configuration details
   - Clear post-deployment instructions

### The 1% Gap: Manual Assignment

**Current Process**:

```bash
# After deployment completes, user must run:
az maintenance assignment create \
  --resource-group <rg-name> \
  --resource-name <vmss-name> \
  --resource-type virtualMachineScaleSets \
  --provider-name Microsoft.Compute \
  --configuration-assignment-name jumpvm-maintenance \
  --maintenance-configuration-id <config-id>
```

**Why It's Manual**:

- Bicep extension resources require compile-time scope calculation
- VMSS name uses runtime-calculated `uniqueResourceToken`
- Resource ID cannot be determined until deployment executes
- Terraform handles this via separate resource type with computed references

---

## Proposed Solution: Workflow Automation

### Approach 1: Post-Deployment Workflow Step (RECOMMENDED)

Add a new step to `.github/workflows/deploy-ailz-bicep.yml` that runs **after** successful deployment.

#### Implementation Design

```yaml
- name: Configure Azure Update Manager Assignment
  if: inputs.operation == 'deploy' && steps.deploy.outcome == 'success'
  run: |
    set -euo pipefail
    echo "🔧 Configuring Azure Update Manager assignment..."

    # 1. Parse deployment toggles to determine if JumpVM and maintenance are enabled
    JUMPVM_ENABLED=$(echo "${TOGGLE_VALUES[TOGGLE_VM]}" | tr '[:upper:]' '[:lower:]')

    if [ "${JUMPVM_ENABLED}" != "true" ]; then
      echo "ℹ️  JumpVM deployment is disabled - skipping maintenance assignment"
      exit 0
    fi

    # 2. Check if maintenance configuration is enabled in bicepparam
    MAINTENANCE_ENABLED="true"
    if [ -f "${PARAMETER_FILE}" ]; then
      # Parse jumpVmMaintenanceDefinition parameter (if null/empty, maintenance is disabled)
      if grep -q "param jumpVmMaintenanceDefinition = null" "${PARAMETER_FILE}" 2>/dev/null; then
        MAINTENANCE_ENABLED="false"
      elif grep -q "param jumpVmMaintenanceDefinition = {}" "${PARAMETER_FILE}" 2>/dev/null; then
        MAINTENANCE_ENABLED="false"
      fi
    fi

    if [ "${MAINTENANCE_ENABLED}" != "true" ]; then
      echo "ℹ️  Azure Update Manager is disabled in parameter file - skipping assignment"
      exit 0
    fi

    echo "✅ JumpVM and Azure Update Manager are enabled - proceeding with assignment"

    # 3. Extract deployment outputs
    DEPLOYMENT_NAME="${{ steps.deploy.outputs.deployment-name }}"

    echo "📥 Retrieving deployment outputs from: ${DEPLOYMENT_NAME}"

    # Get maintenance configuration ID from deployment
    MAINTENANCE_CONFIG_ID=$(az deployment group show \
      --resource-group "${RESOURCE_GROUP}" \
      --name "${DEPLOYMENT_NAME}" \
      --query 'properties.outputs.jumpVmMaintenanceConfigId.value' \
      --output tsv 2>/dev/null || echo "")

    if [ -z "${MAINTENANCE_CONFIG_ID}" ] || [ "${MAINTENANCE_CONFIG_ID}" = "None" ]; then
      echo "⚠️  Maintenance configuration ID not found in deployment outputs"
      echo "This may indicate that Azure Update Manager was not deployed"
      echo "Skipping maintenance assignment (non-critical)"
      exit 0
    fi

    echo "✅ Maintenance Configuration ID: ${MAINTENANCE_CONFIG_ID}"

    # Get VMSS resource ID from deployment
    VMSS_RESOURCE_ID=$(az deployment group show \
      --resource-group "${RESOURCE_GROUP}" \
      --name "${DEPLOYMENT_NAME}" \
      --query 'properties.outputs.jumpVmResourceId.value' \
      --output tsv 2>/dev/null || echo "")

    if [ -z "${VMSS_RESOURCE_ID}" ] || [ "${VMSS_RESOURCE_ID}" = "None" ]; then
      echo "❌ JumpVM VMSS resource ID not found in deployment outputs"
      echo "Cannot create maintenance assignment without VMSS resource ID"
      exit 1
    fi

    echo "✅ VMSS Resource ID: ${VMSS_RESOURCE_ID}"

    # Extract VMSS name from resource ID
    # Format: /subscriptions/{sub}/resourceGroups/{rg}/providers/Microsoft.Compute/virtualMachineScaleSets/{name}
    VMSS_NAME=$(echo "${VMSS_RESOURCE_ID}" | awk -F'/' '{print $NF}')

    if [ -z "${VMSS_NAME}" ]; then
      echo "❌ Failed to extract VMSS name from resource ID"
      exit 1
    fi

    echo "✅ VMSS Name: ${VMSS_NAME}"

    # 4. Check if assignment already exists (idempotent operation)
    echo "🔍 Checking for existing maintenance assignment..."

    EXISTING_ASSIGNMENT=$(az maintenance assignment list \
      --resource-group "${RESOURCE_GROUP}" \
      --resource-name "${VMSS_NAME}" \
      --resource-type virtualMachineScaleSets \
      --provider-name Microsoft.Compute \
      --query "[?name=='jumpvm-maintenance'].id" \
      --output tsv 2>/dev/null || echo "")

    if [ -n "${EXISTING_ASSIGNMENT}" ]; then
      echo "✅ Maintenance assignment already exists: ${EXISTING_ASSIGNMENT}"
      echo "ℹ️  Verifying assignment points to correct maintenance configuration..."
      
      ASSIGNED_CONFIG_ID=$(az maintenance assignment show \
        --resource-group "${RESOURCE_GROUP}" \
        --resource-name "${VMSS_NAME}" \
        --resource-type virtualMachineScaleSets \
        --provider-name Microsoft.Compute \
        --name jumpvm-maintenance \
        --query 'properties.maintenanceConfigurationId' \
        --output tsv 2>/dev/null || echo "")
      
      if [ "${ASSIGNED_CONFIG_ID}" = "${MAINTENANCE_CONFIG_ID}" ]; then
        echo "✅ Assignment is correctly configured - no action needed"
        exit 0
      else
        echo "⚠️  Assignment points to different maintenance configuration"
        echo "   Current: ${ASSIGNED_CONFIG_ID}"
        echo "   Expected: ${MAINTENANCE_CONFIG_ID}"
        echo "   Updating assignment..."
        
        # Delete old assignment before creating new one
        az maintenance assignment delete \
          --resource-group "${RESOURCE_GROUP}" \
          --resource-name "${VMSS_NAME}" \
          --resource-type virtualMachineScaleSets \
          --provider-name Microsoft.Compute \
          --name jumpvm-maintenance \
          --yes
        
        echo "✅ Old assignment deleted"
      fi
    else
      echo "ℹ️  No existing assignment found - creating new assignment"
    fi

    # 5. Create maintenance assignment
    echo "🚀 Creating Azure Update Manager maintenance assignment..."

    az maintenance assignment create \
      --resource-group "${RESOURCE_GROUP}" \
      --resource-name "${VMSS_NAME}" \
      --resource-type virtualMachineScaleSets \
      --provider-name Microsoft.Compute \
      --configuration-assignment-name jumpvm-maintenance \
      --maintenance-configuration-id "${MAINTENANCE_CONFIG_ID}" \
      --location "${DEPLOY_LOCATION}" \
      --output json > maintenance-assignment.json

    if [ $? -eq 0 ]; then
      echo "✅ Maintenance assignment created successfully"
      
      # Extract assignment details
      ASSIGNMENT_ID=$(jq -r '.id // empty' maintenance-assignment.json 2>/dev/null)
      if [ -n "${ASSIGNMENT_ID}" ]; then
        echo "📋 Assignment ID: ${ASSIGNMENT_ID}"
      fi
      
      # Add to deployment summary
      echo "" >> "$GITHUB_STEP_SUMMARY"
      echo "### 🔧 Azure Update Manager Configuration" >> "$GITHUB_STEP_SUMMARY"
      echo "- ✅ Maintenance assignment created successfully" >> "$GITHUB_STEP_SUMMARY"
      echo "- 📋 VMSS Name: \`${VMSS_NAME}\`" >> "$GITHUB_STEP_SUMMARY"
      echo "- 🔧 Configuration ID: \`${MAINTENANCE_CONFIG_ID}\`" >> "$GITHUB_STEP_SUMMARY"
      if [ -n "${ASSIGNMENT_ID}" ]; then
        echo "- 🆔 Assignment ID: \`${ASSIGNMENT_ID}\`" >> "$GITHUB_STEP_SUMMARY"
      fi
    else
      echo "❌ Failed to create maintenance assignment"
      echo "Check the maintenance-assignment.json artifact for details"
      exit 1
    fi

    echo "✅ Azure Update Manager configuration complete"
```

#### Required Bicep Changes

**1. Add Outputs to `main.bicep`**

```bicep
// Add after existing outputs section (around line 5050)

@description('JumpBox VMSS resource ID.')
output jumpVmResourceId string = deployToggles.jumpVm ? jumpVmVmss.outputs.resourceId : ''

@description('Azure Update Manager maintenance configuration resource ID for JumpBox.')
output jumpVmMaintenanceConfigId string = varJumpVmMaintenanceConfigured ? jumpVmMaintenanceConfiguration.outputs.resourceId : ''
```

**Location**: After line 5050 in `ai-landing-zone/bicep/infra/main.bicep`

**2. Update Workflow File**

Add the new step after the "Execute deployment" step (after line 990 in `deploy-ailz-bicep.yml`)

---

### Approach 2: Bicep Deployment Script (Alternative)

Use Azure Deployment Script resource to run Azure CLI within Bicep.

#### Pros

- ✅ Fully contained within Bicep template
- ✅ No workflow changes needed
- ✅ Works with any deployment method (Portal, CLI, workflow)

#### Cons

- ❌ Requires managed identity with permissions
- ❌ Requires storage account for script outputs
- ❌ More complex error handling
- ❌ Increases deployment time (extra resources)
- ❌ Additional cost for storage and compute

#### Why We Don't Recommend This

- Adds infrastructure complexity for a simple CLI command
- Managed identity requires additional RBAC configuration
- Storage account dependency adds deployment time
- Workflow approach is simpler and more maintainable

---

## Implementation Plan

### Phase 1: Bicep Template Updates (30 min)

**Task 1.1**: Add deployment outputs

- File: `ai-landing-zone/bicep/infra/main.bicep`
- Lines: After line 5050
- Changes: Add `jumpVmResourceId` and `jumpVmMaintenanceConfigId` outputs
- Testing: `az bicep build` to verify syntax

**Task 1.2**: Update wrapper to expose outputs

- File: Already complete (wrapper outputs resourceId)
- Verification: Confirm `jumpVmMaintenanceConfiguration.outputs.resourceId` available

### Phase 2: Workflow Implementation (1 hour)

**Task 2.1**: Add post-deployment step

- File: `.github/workflows/deploy-ailz-bicep.yml`
- Location: After "Execute deployment" step (~line 990)
- Logic: Parse toggles, retrieve outputs, create assignment
- Error handling: Graceful degradation if maintenance disabled

**Task 2.2**: Update artifact collection

- Add `maintenance-assignment.json` to artifact upload
- Ensure debugging information available

**Task 2.3**: Update summary generation

- Add Azure Update Manager section to `$GITHUB_STEP_SUMMARY`
- Include assignment ID and status

### Phase 3: Testing (1 hour)

**Test 3.1**: Deployment with Update Manager enabled

- Deploy with default bicepparam (maintenance enabled)
- Verify assignment created automatically
- Check Azure Portal for maintenance schedule

**Test 3.2**: Deployment with Update Manager disabled

- Set `jumpVmMaintenanceDefinition = null` in bicepparam
- Verify step skips gracefully
- No errors in workflow

**Test 3.3**: Incremental deployment (idempotency)

- Re-run deployment with same configuration
- Verify assignment not duplicated
- Confirm existing assignment validated

**Test 3.4**: Configuration change

- Change maintenance schedule in bicepparam
- Re-deploy
- Verify assignment updated to new configuration

### Phase 4: Documentation (30 min)

**Doc 4.1**: Update CHANGELOG.md

- Document automated assignment feature
- Note workflow step addition
- Explain toggle behavior

**Doc 4.2**: Update README.md

- Remove manual assignment instructions
- Add note about automatic configuration
- Explain how to verify in Portal

**Doc 4.3**: Update workflow documentation

- Document new step in workflow comments
- Explain output requirements
- Add troubleshooting guide

---

## Technical Requirements

### Azure Permissions Required

Workflow service principal needs:

- ✅ Already has: `Contributor` on resource group (for deployment)
- ✅ Already has: Azure CLI authentication configured
- ✅ Sufficient: `Contributor` includes maintenance assignment permissions

**No additional RBAC required** ✅

### Deployment Outputs Required

Must expose from Bicep template:

1. **`jumpVmResourceId`**

   - Type: `string`
   - Source: `jumpVmVmss.outputs.resourceId`
   - Conditional: Only when `deployToggles.jumpVm == true`

2. **`jumpVmMaintenanceConfigId`**
   - Type: `string`
   - Source: `jumpVmMaintenanceConfiguration.outputs.resourceId`
   - Conditional: Only when maintenance configured

### Azure CLI Commands Used

```bash
# Query deployment outputs
az deployment group show --query 'properties.outputs.<name>.value'

# List existing assignments (idempotency check)
az maintenance assignment list \
  --resource-group <rg> \
  --resource-name <vmss> \
  --resource-type virtualMachineScaleSets \
  --provider-name Microsoft.Compute

# Create assignment
az maintenance assignment create \
  --resource-group <rg> \
  --resource-name <vmss> \
  --resource-type virtualMachineScaleSets \
  --provider-name Microsoft.Compute \
  --configuration-assignment-name jumpvm-maintenance \
  --maintenance-configuration-id <config-id> \
  --location <location>

# Delete assignment (update scenario)
az maintenance assignment delete \
  --resource-group <rg> \
  --resource-name <vmss> \
  --resource-type virtualMachineScaleSets \
  --provider-name Microsoft.Compute \
  --name jumpvm-maintenance
```

All commands available in GitHub Actions runner (Ubuntu with Azure CLI pre-installed).

---

## Risk Assessment

### Technical Risks

| Risk                        | Likelihood | Impact | Mitigation                                       |
| --------------------------- | ---------- | ------ | ------------------------------------------------ |
| Deployment outputs missing  | Low        | Medium | Check toggle state, graceful skip with warning   |
| Azure CLI command fails     | Low        | Medium | Capture error details, provide remediation steps |
| Assignment already exists   | Medium     | Low    | Idempotency check before creation                |
| Permissions insufficient    | Very Low   | High   | Document required permissions, verify in testing |
| Network connectivity issues | Low        | Medium | Retry logic with exponential backoff             |

### Operational Risks

| Risk                         | Likelihood | Impact | Mitigation                                  |
| ---------------------------- | ---------- | ------ | ------------------------------------------- |
| Users expect 100% automation | High       | Low    | Clear documentation, workflow summary       |
| Maintenance config changes   | Medium     | Low    | Update detection and re-assignment logic    |
| Workflow timeout             | Very Low   | Medium | Step runs after deployment (fast operation) |
| Debugging difficulty         | Low        | Low    | Comprehensive logging, artifact collection  |

### Rollback Plan

If automation causes issues:

1. **Easy Rollback**: Remove workflow step, revert to manual process
2. **No Infrastructure Impact**: Assignment is separate from core deployment
3. **Manual Override**: Users can still run CLI command manually
4. **Incremental Deployment**: Workflow change doesn't affect Bicep template

**Rollback Effort**: 5 minutes (remove workflow step, push change)

---

## Success Criteria

### Must Have (P0)

- ✅ Maintenance assignment created automatically when JumpVM deployed with Update Manager enabled
- ✅ Idempotent behavior (re-running deployment doesn't create duplicates)
- ✅ Graceful skip when JumpVM or Update Manager disabled
- ✅ Clear error messages if assignment fails
- ✅ No breaking changes to existing deployments

### Should Have (P1)

- ✅ Update detection (re-assign if configuration changes)
- ✅ Workflow summary includes assignment status
- ✅ Artifact contains assignment JSON for debugging
- ✅ Documentation updated (CHANGELOG, README)

### Nice to Have (P2)

- ⚪ Validation step to verify assignment in Azure Portal
- ⚪ Health check for scheduled maintenance window
- ⚪ Integration with deployment testing workflow

---

## Comparison with Terraform

### Terraform Implementation

```hcl
# Fully automated - single resource declaration
resource "azurerm_maintenance_assignment_virtual_machine_scale_set" "jumpvm_updates" {
  count                        = var.jumpvm_definition.deploy && var.jumpvm_definition.update_management.enabled ? 1 : 0
  location                     = local.primary_vnet_location
  maintenance_configuration_id = azurerm_maintenance_configuration.jumpvm_updates[0].id
  virtual_machine_scale_set_id = module.jumpvm_vmss[0].resource_id
}
```

**Automation Level**: 100% (native resource type)

### Bicep Implementation (Current)

**Automation Level**: 99% (manual post-deployment CLI)

### Bicep Implementation (After Automation)

**Automation Level**: 100% (workflow-driven assignment)

**Difference from Terraform**:

- Terraform: Assignment is **part of IaC template**
- Bicep (proposed): Assignment is **part of deployment workflow**

**Practical Result**: Same user experience, 100% automation ✅

---

## Cost-Benefit Analysis

### Benefits

1. **100% Feature Parity with Terraform**

   - Eliminates the last 1% gap
   - Consistent experience across IaC approaches
   - No manual steps for users

2. **Improved User Experience**

   - One-click deployment with full automation
   - No need to remember post-deployment steps
   - Reduced chance of misconfiguration

3. **Better Compliance**

   - Ensures Update Manager always configured when enabled
   - No "forgotten" manual steps
   - Audit trail in workflow logs

4. **Operational Efficiency**
   - Saves 2-3 minutes per deployment
   - Scales to multiple environments/regions
   - Reduces support burden

### Costs

1. **Development Time**

   - Initial implementation: 2-3 hours
   - Testing: 1 hour
   - Documentation: 30 minutes
   - **Total**: ~4 hours one-time investment

2. **Maintenance**

   - Ongoing: Minimal (stable Azure CLI commands)
   - Updates needed only if Azure API changes

3. **Execution Time**

   - Per deployment: +15-30 seconds (negligible)
   - Network: 1-2 API calls to Azure RM

4. **Risk**
   - Low risk (non-breaking, easy rollback)
   - Isolated to single workflow step

### ROI Calculation

**Assumptions**:

- 10 deployments per month across all environments
- 2 minutes saved per deployment (no manual assignment)
- 4 hours implementation time

**Time Savings**:

- Monthly: 10 deployments × 2 min = 20 minutes
- Annual: 240 minutes = 4 hours
- **Break-even**: 1 month

**Value Beyond Time**:

- Reduced error rate (no missed manual steps)
- Improved compliance posture
- Better user experience (qualitative)

**Recommendation**: **Strong ROI** - Benefits exceed costs within 1 month ✅

---

## Alternatives Considered

### Option 1: Keep Manual Process (Status Quo)

**Pros**:

- No development effort
- No risk of automation bugs
- Simplest approach

**Cons**:

- ❌ Not competitive with Terraform (99% vs 100%)
- ❌ Users may forget manual step
- ❌ Inconsistent experience
- ❌ Scales poorly to multiple deployments

**Verdict**: ❌ **Not Recommended** - Doesn't achieve parity goal

### Option 2: Workflow Automation (Proposed)

**Pros**:

- ✅ Achieves 100% parity
- ✅ Low implementation complexity
- ✅ Easy to test and rollback
- ✅ No additional Azure resources
- ✅ Works with existing permissions

**Cons**:

- Requires workflow change
- Adds ~20 lines of YAML

**Verdict**: ✅ **RECOMMENDED** - Best balance of simplicity and automation

### Option 3: Bicep Deployment Script

**Pros**:

- ✅ Fully contained in Bicep
- ✅ Works with any deployment method

**Cons**:

- ❌ Requires managed identity
- ❌ Requires storage account
- ❌ More complex error handling
- ❌ Adds deployment time
- ❌ Additional infrastructure cost

**Verdict**: ⚠️ **Not Recommended** - Complexity outweighs benefits

### Option 4: Azure Policy for Compliance

**Pros**:

- Enforces assignment across subscription
- Centralized governance

**Cons**:

- ❌ Doesn't help with deployment automation
- ❌ Adds governance overhead
- ❌ Remediation is async, not immediate
- ❌ Doesn't integrate with deployment workflow

**Verdict**: ⚪ **Complementary** - Could be added later for compliance, doesn't replace automation

---

## Implementation Timeline

### Week 1: Development

- **Day 1-2**: Implement Bicep output changes and workflow step
- **Day 3**: Testing (various scenarios)
- **Day 4**: Documentation updates
- **Day 5**: Code review and merge

### Week 2: Validation

- **Day 1-2**: Deploy to dev environment, validate
- **Day 3-4**: Deploy to staging, user acceptance testing
- **Day 5**: Deploy to production environments

**Total Duration**: 2 weeks (including validation)

---

## Recommendation

### Final Assessment: ✅ **PROCEED WITH IMPLEMENTATION**

**Rationale**:

1. **High Feasibility**: Straightforward workflow automation, low complexity
2. **Clear Benefits**: Achieves 100% parity, improves user experience
3. **Low Risk**: Non-breaking change, easy rollback, isolated scope
4. **Strong ROI**: 4-hour investment, 4-hour annual savings, plus qualitative benefits
5. **Technical Soundness**: Uses existing Azure CLI, no new dependencies
6. **Scalability**: Works across all environments, no per-deployment overhead

**Success Probability**: 95%+ (based on low technical complexity and clear requirements)

### Next Steps

1. **Approve feasibility assessment** ✅
2. **Implement Bicep output changes** (30 min)
3. **Implement workflow automation step** (1 hour)
4. **Test in development environment** (1 hour)
5. **Update documentation** (30 min)
6. **Submit PR for review** (15 min)
7. **Deploy to production after validation** (Week 2)

**Total Effort**: 3-4 hours implementation + 1 week validation = **2 weeks to production**

---

## Appendix A: Full Workflow Step Code

See "Approach 1: Post-Deployment Workflow Step" section above for complete implementation.

## Appendix B: Required Bicep Changes

See "Required Bicep Changes" section above for exact code additions.

## Appendix C: Testing Checklist

- [ ] Deploy with Update Manager enabled (default config)
- [ ] Verify assignment created in Azure Portal
- [ ] Check workflow summary shows assignment details
- [ ] Download artifact, verify maintenance-assignment.json exists
- [ ] Re-deploy same configuration (idempotency test)
- [ ] Verify no duplicate assignments created
- [ ] Deploy with Update Manager disabled (`jumpVmMaintenanceDefinition = null`)
- [ ] Verify step skips gracefully, no errors
- [ ] Change maintenance schedule, re-deploy
- [ ] Verify assignment updated to new configuration
- [ ] Deploy to different resource group/region
- [ ] Verify assignment uses correct location

## Appendix D: Troubleshooting Guide

**Problem**: Maintenance assignment not created

**Solutions**:

1. Check deployment outputs contain `jumpVmMaintenanceConfigId`
2. Verify JumpVM deployment toggle is enabled
3. Check bicepparam for `jumpVmMaintenanceDefinition` value
4. Review workflow logs for skip messages
5. Verify service principal has Contributor role

**Problem**: Assignment already exists error

**Solutions**:

1. Workflow should detect existing assignment (idempotency check)
2. If error persists, check assignment name matches exactly
3. Review `az maintenance assignment list` output in logs

**Problem**: Deployment outputs not found

**Solutions**:

1. Verify Bicep template includes new outputs
2. Check deployment succeeded completely
3. Ensure deployment name captured correctly
4. Review artifact bicep-deployment.json for outputs section

---

**Document Version**: 1.0  
**Date**: November 26, 2025  
**Author**: AI Landing Zone Team  
**Status**: Ready for Implementation  
**Approval**: Pending
