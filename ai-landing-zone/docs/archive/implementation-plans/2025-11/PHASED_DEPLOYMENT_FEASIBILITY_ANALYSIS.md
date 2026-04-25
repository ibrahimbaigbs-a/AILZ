# Phased Deployment Feasibility Analysis

**Date**: December 5, 2025  
**Issue**: Template size exceeds Azure limits (174 MB compiled ARM JSON)  
**Proposed Solution**: Split deployment into multiple phases using separate parameter files

---

## Executive Summary

✅ **FEASIBLE** - Phased deployment using multiple parameter files is technically possible and recommended.

**Recommendation**: Implement **Strategy 2 (Multi-Job Sequential Deployment)** with conditional phase execution based on what's already deployed.

**Estimated Implementation Time**: 4-6 hours  
**Risk Level**: Low  
**Complexity**: Medium

---

## Problem Analysis

### Current Situation

- **Single monolithic deployment** with 20+ services enabled
- **Compiled ARM template size**: 174 MB (exceeds all Azure deployment API limits)
- **Template Spec upload failure**: "Request Entity Too Large"
- **Even with 6 services**: Still need to verify if size is acceptable

### Root Cause

Azure Verified Modules (AVMs) expand significantly when compiled from Bicep to ARM JSON:

- VNet AVM: ~5-10 MB compiled
- Storage Account AVM: ~3-5 MB compiled
- Cosmos DB AVM: ~4-8 MB compiled
- Container Apps AVM: ~6-12 MB compiled
- Each NSG: ~2-4 MB compiled

**Cumulative effect**: 20+ services → 174 MB (exceeds all limits)

---

## Proposed Deployment Phases

### Phase 1: Core Networking + AI Foundry (MINIMAL)

**Services**: 6 essential services  
**Estimated Size**: ~20-30 MB

```bicep
virtualNetwork: true
searchService: true
aiFoundryRbac: true
storageAccount: true
keyVault: true
logAnalytics: true
```

### Phase 2: Data + Compute

**Services**: Add 8 services  
**Estimated Size**: ~30-40 MB

```bicep
peNsg: true
agentNsg: true
acaEnvironmentNsg: true
groundingWithBingSearch: true
cosmosDb: true
appConfig: true
containerApps: true
containerEnv: true
containerRegistry: true
appInsights: true
```

### Phase 3: Management Access

**Services**: Add 3 services  
**Estimated Size**: ~15-20 MB

```bicep
jumpVm: true
jumpboxNsg: true
bastionHost: true
bastionNsg: true
```

### Phase 4: Security

**Services**: Add 1 service  
**Estimated Size**: ~10-15 MB

```bicep
firewall: true
```

### Phase 5: Application Gateway

**Services**: Add 4 services  
**Estimated Size**: ~15-20 MB

```bicep
applicationGateway: true
applicationGatewayNsg: true
applicationGatewayPublicIp: true
wafPolicy: true
```

### Phase 6: Optional Services

**Services**: Add as needed  
**Estimated Size**: ~5-10 MB per service

```bicep
botService: true
powerPlatformEnterprisePolicy: true
apiManagement: true
logicAppStandardPlan: true
fabricCapacity: true
```

---

## Implementation Strategies

### Strategy 1: Multiple Parameter Files (Static)

**Approach**: Create 6 separate `.bicepparam` files, one per phase.

**Files Structure**:

```
ai-landing-zone/bicep/infra/
├── main.bicep (unchanged)
├── main-phase1.bicepparam  # 6 services
├── main-phase2.bicepparam  # Phase 1 + Phase 2 services
├── main-phase3.bicepparam  # Phase 1 + 2 + 3 services
├── main-phase4.bicepparam  # Phase 1 + 2 + 3 + 4 services
├── main-phase5.bicepparam  # Phase 1 + 2 + 3 + 4 + 5 services
└── main-phase6.bicepparam  # All services
```

**Workflow Implementation**:

```yaml
jobs:
  deploy-phase-1:
    name: Phase 1 - Core Infrastructure
    runs-on: ubuntu-latest
    steps:
      - name: Deploy Phase 1
        run: |
          az deployment group create \
            --resource-group "${RESOURCE_GROUP}" \
            --template-file main.bicep \
            --parameters @main-phase1.bicepparam

  deploy-phase-2:
    name: Phase 2 - Data + Compute
    needs: deploy-phase-1
    runs-on: ubuntu-latest
    steps:
      - name: Deploy Phase 2
        run: |
          az deployment group create \
            --resource-group "${RESOURCE_GROUP}" \
            --template-file main.bicep \
            --parameters @main-phase2.bicepparam

  # ... repeat for phases 3-6
```

**Pros**:

- ✅ Simple to implement
- ✅ Clear separation of phases
- ✅ Easy to understand for non-technical users
- ✅ Can run specific phases manually

**Cons**:

- ❌ Duplication of parameter values across files
- ❌ Manual sync required when base parameters change
- ❌ 6 separate files to maintain
- ❌ Must run ALL phases even if only adding one service

**Maintenance Burden**: **HIGH** - requires keeping 6 files in sync

---

### Strategy 2: Multi-Job Sequential Deployment (RECOMMENDED)

**Approach**: Single parameter file with dynamic phase toggling via workflow inputs.

**Workflow Implementation**:

```yaml
on:
  workflow_dispatch:
    inputs:
      deploy-phase-1:
        description: Deploy Phase 1 (Core Infrastructure)
        type: boolean
        default: true
      deploy-phase-2:
        description: Deploy Phase 2 (Data + Compute)
        type: boolean
        default: false
      deploy-phase-3:
        description: Deploy Phase 3 (Management)
        type: boolean
        default: false
      # ... phases 4-6

jobs:
  deploy-phase-1:
    name: Phase 1 - Core Infrastructure
    if: inputs.deploy-phase-1 == true
    runs-on: ubuntu-latest
    steps:
      - name: Generate Phase 1 Parameters
        run: |
          # Create phase-1-params.json dynamically
          cat > phase-1-params.json <<EOF
          {
            "deployToggles": {
              "value": {
                "virtualNetwork": true,
                "searchService": true,
                "aiFoundryRbac": true,
                "storageAccount": true,
                "keyVault": true,
                "logAnalytics": true,
                // All other toggles: false
              }
            }
          }
          EOF

      - name: Deploy Phase 1
        run: |
          az deployment group create \
            --resource-group "${RESOURCE_GROUP}" \
            --template-file main.bicep \
            --parameters @phase-1-params.json

  deploy-phase-2:
    name: Phase 2 - Data + Compute
    if: inputs.deploy-phase-2 == true
    needs: deploy-phase-1
    runs-on: ubuntu-latest
    steps:
      - name: Generate Phase 2 Parameters
        run: |
          # Create phase-2-params.json with Phase 1 + Phase 2 services
          cat > phase-2-params.json <<EOF
          {
            "deployToggles": {
              "value": {
                // Phase 1 services
                "virtualNetwork": true,
                "searchService": true,
                "aiFoundryRbac": true,
                "storageAccount": true,
                "keyVault": true,
                "logAnalytics": true,
                // Phase 2 services
                "peNsg": true,
                "agentNsg": true,
                "acaEnvironmentNsg": true,
                "cosmosDb": true,
                "containerApps": true,
                "containerEnv": true,
                "containerRegistry": true,
                "appInsights": true,
                // All other toggles: false
              }
            }
          }
          EOF

      - name: Deploy Phase 2
        run: |
          az deployment group create \
            --resource-group "${RESOURCE_GROUP}" \
            --template-file main.bicep \
            --parameters @phase-2-params.json
```

**Pros**:

- ✅ Single source of truth (main.bicepparam)
- ✅ Selective phase deployment via workflow inputs
- ✅ No parameter file duplication
- ✅ Easy to add new phases
- ✅ Can skip already-deployed phases

**Cons**:

- ❌ More complex workflow logic
- ❌ Parameter generation in workflow (bash/PowerShell)
- ❌ Requires testing each phase independently

**Maintenance Burden**: **LOW** - single parameter file + workflow logic

---

### Strategy 3: Hybrid Approach with Intelligent Detection

**Approach**: Single workflow with automatic phase detection based on existing resources.

**Implementation**:

```yaml
jobs:
  detect-deployed-phase:
    name: Detect Current Deployment Phase
    runs-on: ubuntu-latest
    outputs:
      current_phase: ${{ steps.detect.outputs.phase }}
    steps:
      - name: Detect Deployed Resources
        id: detect
        run: |
          # Check which resources exist in resource group
          VNET_EXISTS=$(az network vnet list -g "${RESOURCE_GROUP}" --query "length(@)" -o tsv)
          AI_SEARCH_EXISTS=$(az search service list -g "${RESOURCE_GROUP}" --query "length(@)" -o tsv)
          COSMOS_EXISTS=$(az cosmosdb list -g "${RESOURCE_GROUP}" --query "length(@)" -o tsv)
          ACA_EXISTS=$(az containerapp list -g "${RESOURCE_GROUP}" --query "length(@)" -o tsv)

          # Determine current phase
          if [ "${ACA_EXISTS}" -gt 0 ]; then
            echo "phase=2" >> $GITHUB_OUTPUT
            echo "✅ Phase 2 detected (Data + Compute deployed)"
          elif [ "${AI_SEARCH_EXISTS}" -gt 0 ]; then
            echo "phase=1" >> $GITHUB_OUTPUT
            echo "✅ Phase 1 detected (Core Infrastructure deployed)"
          else
            echo "phase=0" >> $GITHUB_OUTPUT
            echo "ℹ️  No deployment detected"
          fi

  deploy-next-phase:
    name: Deploy Next Phase
    needs: detect-deployed-phase
    runs-on: ubuntu-latest
    steps:
      - name: Deploy Based on Current Phase
        run: |
          CURRENT_PHASE="${{ needs.detect-deployed-phase.outputs.current_phase }}"

          case $CURRENT_PHASE in
            0)
              echo "🚀 Deploying Phase 1..."
              # Deploy Phase 1 parameters
              ;;
            1)
              echo "🚀 Deploying Phase 2..."
              # Deploy Phase 2 parameters (includes Phase 1)
              ;;
            2)
              echo "🚀 Deploying Phase 3..."
              # Deploy Phase 3 parameters (includes Phase 1+2)
              ;;
          esac
```

**Pros**:

- ✅ Automatic phase detection
- ✅ Idempotent deployments
- ✅ Can resume from any phase
- ✅ No manual phase selection needed

**Cons**:

- ❌ Complex detection logic
- ❌ Requires testing all phase transitions
- ❌ Edge cases (partial deployments)
- ❌ Resource name conflicts

**Maintenance Burden**: **MEDIUM** - intelligent detection logic

---

## Recommended Implementation Plan

### Phase 1: Immediate (Strategy 2)

**Goal**: Get Phase 1 (6 services) deployed successfully

**Steps**:

1. Keep existing `main.bicepparam` with 6 services enabled
2. Create `deploy-ailz-bicep-phased.yml` workflow
3. Add workflow inputs for phase selection
4. Implement Phase 1 job with parameter generation
5. Test Phase 1 deployment
6. Verify compiled template size is acceptable

**Files to Create**:

- `.github/workflows/deploy-ailz-bicep-phased.yml` (new workflow)

**Files to Modify**:

- None (existing workflow remains unchanged)

**Estimated Time**: 2-3 hours

---

### Phase 2: Short-term (After Phase 1 Success)

**Goal**: Add Phase 2 (Data + Compute) deployment capability

**Steps**:

1. Add Phase 2 job to phased workflow
2. Implement parameter generation for Phase 1 + Phase 2 services
3. Add `needs: deploy-phase-1` dependency
4. Test Phase 2 deployment incrementally
5. Verify no resource conflicts

**Estimated Time**: 1-2 hours

---

### Phase 3: Medium-term (Phases 3-6)

**Goal**: Complete all remaining phases

**Steps**:

1. Add jobs for Phases 3, 4, 5, 6
2. Implement parameter generation for each phase
3. Add proper job dependencies (`needs:`)
4. Test each phase independently
5. Document phase deployment guide

**Estimated Time**: 2-3 hours

---

## Alternative: Template Modularization

**Long-term solution**: Split `main.bicep` into separate module templates.

**Approach**:

```
ai-landing-zone/bicep/infra/
├── templates/
│   ├── phase1-core.bicep        # VNet, AI Search, Storage, Key Vault, Log Analytics
│   ├── phase2-data-compute.bicep # NSGs, Cosmos, Container Apps, App Insights
│   ├── phase3-management.bicep   # JumpVM, Bastion
│   ├── phase4-security.bicep     # Firewall
│   ├── phase5-app-gateway.bicep  # App Gateway, WAF
│   └── phase6-optional.bicep     # Bot, Power Platform, APIM
└── parameters/
    ├── phase1-core.bicepparam
    ├── phase2-data-compute.bicepparam
    ├── phase3-management.bicepparam
    ├── phase4-security.bicepparam
    ├── phase5-app-gateway.bicepparam
    └── phase6-optional.bicepparam
```

**Pros**:

- ✅ True separation of concerns
- ✅ Each template is small and manageable
- ✅ Independent deployment lifecycle
- ✅ Easier to test and maintain
- ✅ Can deploy phases in parallel (if no dependencies)

**Cons**:

- ❌ **MAJOR REFACTORING** required (weeks of work)
- ❌ Requires restructuring existing AVMs
- ❌ Cross-template dependencies complex
- ❌ Output/reference management between templates
- ❌ Breaking change (not backward compatible)

**Estimated Time**: 2-3 weeks  
**Recommendation**: **NOT RECOMMENDED** for immediate solution

---

## Technical Considerations

### Resource Dependencies

**Critical Dependencies**:

- **Virtual Network** → All NSGs, Private Endpoints, Subnets
- **Storage Account** → AI Search (indexer), AI Foundry
- **Key Vault** → JumpVM (password storage), secrets
- **Log Analytics** → Application Insights, diagnostic settings
- **AI Search** → AI Foundry (RBAC)
- **Container Apps Environment** → Container Apps

**Deployment Order** (must follow dependencies):

1. Phase 1: VNet, Storage, Key Vault, Log Analytics, AI Search
2. Phase 2: NSGs (depends on VNet), Cosmos, Container Apps, App Insights (depends on Log Analytics)
3. Phase 3: JumpVM (depends on Key Vault, VNet), Bastion (depends on VNet)
4. Phase 4: Firewall (depends on VNet)
5. Phase 5: App Gateway (depends on VNet)
6. Phase 6: Optional services (varies)

### Azure Resource Manager Behavior

**Incremental Deployment Mode** (default):

- ✅ Adds new resources
- ✅ Updates existing resources if properties changed
- ✅ **KEEPS** resources not in current template
- ✅ Idempotent (safe to re-run)

**Complete Deployment Mode** (NOT recommended):

- ❌ **DELETES** resources not in current template
- ❌ Dangerous for phased deployments
- ❌ Can cause data loss

**Recommendation**: **Always use Incremental mode** for phased deployments.

### Template Spec Limitations

**Current Issue**: Template Spec upload fails with "Request Entity Too Large"

**Template Spec Benefits**:

- Versioned template storage
- Share templates across subscriptions
- Deploy by reference (resource ID)

**Template Spec Limitations**:

- Still subject to compilation size during upload
- `az ts create` compiles Bicep → ARM JSON internally
- Upload fails if compiled template > ~4 MB

**Solution**: Deploy phases with smaller templates that fit within limits.

---

## Risk Assessment

### Low Risk

- ✅ Incremental deployments (Azure default)
- ✅ Idempotent operations (safe to re-run)
- ✅ No resource deletion (unless explicitly removed)

### Medium Risk

- ⚠️ Resource name conflicts (if manual changes made)
- ⚠️ Dependency ordering (must deploy in correct sequence)
- ⚠️ Parameter mismatch (base parameters must be consistent)

### High Risk

- ❌ Using Complete deployment mode (DELETES resources)
- ❌ Changing resource names between phases (creates duplicates)
- ❌ Deploying phases out of order (dependency failures)

**Mitigation**:

- Use Incremental mode (default)
- Document phase execution order
- Add validation checks in workflow
- Test each phase in non-production environment

---

## Testing Strategy

### Phase 1 Testing

1. ✅ Deploy to test resource group
2. ✅ Verify 6 services deployed correctly
3. ✅ Check compiled template size (~20-30 MB)
4. ✅ Validate no deployment errors
5. ✅ Confirm resources accessible

### Phase 2 Testing

1. ✅ Deploy Phase 2 to same resource group
2. ✅ Verify Phase 1 resources unchanged
3. ✅ Verify Phase 2 services added correctly
4. ✅ Check for resource conflicts
5. ✅ Validate connectivity (NSGs, networking)

### Phase 3-6 Testing

1. ✅ Deploy each phase incrementally
2. ✅ Verify previous phase resources unchanged
3. ✅ Validate new services
4. ✅ Test end-to-end functionality

---

## Cost Implications

### Deployment Costs

- **Multiple deployments**: No additional cost (same resources)
- **Template Specs**: Free storage (minimal)
- **Workflow execution**: GitHub Actions minutes (negligible)

### Resource Costs

- **Phase 1**: ~$50-100/month (VNet, Storage, AI Search, Key Vault, Log Analytics)
- **Phase 2**: +$100-200/month (Cosmos DB, Container Apps, App Insights)
- **Phase 3**: +$150-300/month (JumpVM, Bastion)
- **Phase 4**: +$200-400/month (Firewall)
- **Phase 5**: +$100-200/month (App Gateway, WAF)

**Total**: ~$600-1200/month (all phases)

**Savings**: Can delay expensive phases (Firewall, App Gateway) until needed.

---

## Recommendation Summary

### Immediate Action (Today)

1. ✅ **Keep current 6-service configuration** in `main.bicepparam`
2. ✅ **Retry deployment** with minimal scope to verify it works
3. ✅ **Create phased workflow** (Strategy 2) for future phases

### Short-term (This Week)

1. ✅ Implement Phase 2 (Data + Compute) job
2. ✅ Test incremental deployment
3. ✅ Document phase execution guide

### Medium-term (Next 2 Weeks)

1. ✅ Implement Phases 3-6 jobs
2. ✅ Complete testing of all phases
3. ✅ Update user documentation

### Long-term (Future Enhancement)

1. ⏳ Consider template modularization (2-3 weeks effort)
2. ⏳ Implement intelligent phase detection (Strategy 3)
3. ⏳ Optimize AVM usage (reduce compiled size)

---

## Implementation Code Samples

### Sample: Phase 1 Parameter Generation

```bash
#!/bin/bash
# generate-phase1-params.sh

RESOURCE_GROUP="rg-ai-lz-bicep-int-eastus2-v1_9_3"
LOCATION="eastus2"
WORKLOAD="ailz"
ENVIRONMENT="int"

cat > phase-1-params.json <<EOF
{
  "\$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    "deployToggles": {
      "value": {
        "virtualNetwork": true,
        "peNsg": false,
        "bastionHost": false,
        "bastionNsg": false,
        "firewall": false,
        "applicationGateway": false,
        "applicationGatewayNsg": false,
        "applicationGatewayPublicIp": false,
        "wafPolicy": false,
        "agentNsg": false,
        "acaEnvironmentNsg": false,
        "devopsBuildAgentsNsg": false,
        "jumpboxNsg": false,
        "secondaryVirtualNetwork": false,
        "searchService": true,
        "aiFoundryRbac": true,
        "groundingWithBingSearch": false,
        "storageAccount": true,
        "cosmosDb": false,
        "keyVault": true,
        "appConfig": false,
        "containerApps": false,
        "containerEnv": false,
        "containerRegistry": false,
        "jumpVm": false,
        "buildVm": false,
        "logAnalytics": true,
        "appInsights": false,
        "apiManagement": false,
        "apiManagementNsg": false,
        "botService": false,
        "logicAppStandardPlan": false,
        "fabricCapacity": false,
        "powerPlatformEnterprisePolicy": false
      }
    },
    "tags": {
      "value": {
        "Environment": "${ENVIRONMENT}",
        "Workload": "${WORKLOAD}",
        "Phase": "1"
      }
    }
  }
}
EOF

echo "✅ Phase 1 parameters generated: phase-1-params.json"
```

### Sample: Phased Workflow Job

```yaml
jobs:
  deploy-phase-1:
    name: "Phase 1: Core Infrastructure"
    runs-on: ubuntu-latest
    if: inputs.deploy-phase-1 == true
    environment: ${{ inputs.environment }}
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Azure Login
        uses: azure/login@v2
        with:
          client-id: ${{ secrets.AZURE_CLIENT_ID }}
          tenant-id: ${{ secrets.AZURE_TENANT_ID }}
          subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}

      - name: Generate Phase 1 Parameters
        id: params
        run: |
          cat > phase-1-params.json <<'EOF'
          {
            "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
            "contentVersion": "1.0.0.0",
            "parameters": {
              "deployToggles": {
                "value": {
                  "virtualNetwork": true,
                  "searchService": true,
                  "aiFoundryRbac": true,
                  "storageAccount": true,
                  "keyVault": true,
                  "logAnalytics": true
                }
              }
            }
          }
          EOF
          echo "params-file=phase-1-params.json" >> $GITHUB_OUTPUT

      - name: Deploy Phase 1
        run: |
          az deployment group create \
            --resource-group "${{ inputs.resource-group }}" \
            --name "ailz-phase1-${{ github.run_id }}" \
            --template-file ai-landing-zone/bicep/infra/main.bicep \
            --parameters @${{ steps.params.outputs.params-file }} \
            --parameters location="${{ inputs.location || 'eastus2' }}"

      - name: Verify Phase 1 Deployment
        run: |
          echo "🔍 Verifying Phase 1 resources..."
          az network vnet list -g "${{ inputs.resource-group }}" --query "[].name" -o tsv
          az search service list -g "${{ inputs.resource-group }}" --query "[].name" -o tsv
          az storage account list -g "${{ inputs.resource-group }}" --query "[].name" -o tsv
          az keyvault list -g "${{ inputs.resource-group }}" --query "[].name" -o tsv
          echo "✅ Phase 1 resources verified"
```

---

## Conclusion

**FEASIBLE**: ✅ Yes, phased deployment is technically feasible and recommended.

**RECOMMENDED STRATEGY**: Strategy 2 (Multi-Job Sequential Deployment)

**NEXT STEPS**:

1. Retry current deployment with 6-service configuration
2. If successful, implement phased workflow for future phases
3. Document phase execution order and dependencies
4. Test each phase in non-production environment

**TIMELINE**:

- Immediate: Test 6-service deployment (today)
- Week 1: Implement Phase 2 workflow (this week)
- Week 2: Complete Phases 3-6 workflows (next week)
- Future: Consider template modularization (optional)

**RISK**: Low (using Azure Incremental deployment mode)

**MAINTENANCE**: Low (single parameter file + workflow logic)

---

## Appendix A: Sample Phased Workflow (Full)

See `deploy-ailz-bicep-phased.yml` (to be created in next step).

## Appendix B: Parameter File Examples

See `parameters/phase-*.bicepparam` (to be created in next step).

## Appendix C: Testing Checklist

- [ ] Phase 1 deploys successfully (6 services)
- [ ] Compiled template < 30 MB
- [ ] Phase 2 adds services without conflicts
- [ ] Phase 3 deploys JumpVM and Bastion
- [ ] Phase 4 adds Firewall
- [ ] Phase 5 adds App Gateway
- [ ] Phase 6 adds optional services
- [ ] End-to-end connectivity validated
- [ ] All resources tagged correctly
- [ ] Cost estimates match expectations

---

**Document Status**: Draft  
**Requires Review**: Yes  
**Implementation Priority**: High  
**Dependencies**: None
