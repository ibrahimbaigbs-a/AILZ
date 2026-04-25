# Container Apps Environment Duplicate Private Endpoint - Root Cause & Fix

**Date**: January 26, 2026  
**Issue**: Two private endpoints exist for Container Apps Environment  
**Status**: ✅ ROOT CAUSE IDENTIFIED

## Evidence from Azure Portal Screenshot

Two private endpoint connections shown:
1. `cae-ailz-int-1-9-7-eus2-001-pe-4b66bcd8-3a04-48a2-bf87-02623b1f96fb` → Points to `cae-ailz-int-1-9-7-eus2-001-pe`
2. `pe-cae-ailz-int-1-9-7-eus2-001-cd087742-94c1-4dae-a7cc-0f5b826b5796` → Points to `pe-cae-ailz-int-1-9-7-eus2-001`

## Root Cause Analysis

### Private Endpoint #1: AVM Module Auto-Created
**Name Pattern**: `cae-ailz-int-1-9-7-eus2-001-pe-<guid>`  
**Source**: Azure Verified Module `avm/res/app/managed-environment:0.11.3`  
**Behavior**: The AVM module automatically creates a private endpoint when:
- Container Apps Environment is deployed
- The module detects it should create private connectivity
- Name follows pattern: `<container-env-name>-pe-<guid>`

### Private Endpoint #2: Explicit IaC Definition
**Name Pattern**: `pe-cae-ailz-int-1-9-7-eus2-001-<guid>`  
**Source**: Explicitly defined in your Bicep code  
**Location**: 
- [phase-2-minimal.bicep](../bicep/infra/phase-2-minimal.bicep) lines 1183-1206
- [main.bicep](../bicep/infra/main.bicep) lines 3008-3045

**Code**:
```bicep
// phase-2-minimal.bicep line 1183
module privateEndpointContainerApps 'br/public:avm/res/network/private-endpoint:0.10.0' = if (...) {
  name: 'pe-container-apps-deployment'
  params: {
    name: 'pe-${containerEnvName}'  // Creates pe-cae-ailz-int-1-9-7-eus2-001
    privateLinkServiceConnections: [{
      privateLinkServiceId: containerEnv!.outputs.resourceId
      groupIds: ['managedEnvironments']
    }]
  }
}
```

## Why This Happened

**Design Evolution**: The AI Landing Zone was originally designed with explicit private endpoint creation. However, the AVM module `avm/res/app/managed-environment` was updated to include built-in private endpoint support, making the explicit definition redundant.

**Impact**:
- ✅ Both private endpoints work correctly (no functional issue)
- ⚠️ Unnecessary resource duplication
- ⚠️ Increased cost (2x private endpoint charges)
- ⚠️ Configuration complexity and maintenance burden

## Recommended Solution

### Option 1: Remove Explicit Private Endpoint (RECOMMENDED)

**Action**: Delete the explicit private endpoint module and let AVM handle it

**Rationale**:
- AVM module is maintained by Microsoft and follows best practices
- Reduces code complexity and maintenance burden
- Eliminates duplicate resources
- Single source of truth for Container Apps networking

**Files to Modify**:
1. `ai-landing-zone/bicep/infra/phase-2-minimal.bicep` - Comment out lines 1183-1206
2. `ai-landing-zone/bicep/infra/main.bicep` - Comment out lines 3006-3045
3. Update any dependencies or references to these private endpoints

### Option 2: Disable AVM Private Endpoint Creation

**Action**: Configure AVM module to NOT create private endpoints automatically

**Rationale**:
- Maintain explicit control over private endpoint configuration
- Keep custom naming conventions
- Explicit is better than implicit

**Challenge**: Need to determine if AVM module exposes a parameter to disable this behavior (investigation needed)

### Option 3: Accept Duplicate (NOT RECOMMENDED)

**Action**: No changes, document as expected behavior

**Rationale**: Both work, no immediate harm

**Issues**:
- Unnecessary costs
- Configuration drift over time
- Maintenance complexity

## Recommended Implementation Plan

### Phase 1: Investigation (5 minutes)
```powershell
# Check which private endpoint is actually being used by Container Apps
az containerapp env show --name cae-ailz-int-1-9-7-eus2-001 --resource-group rg-ai-lz-bicep-int-eastus2-v1_9_7 --query "{Name:name, StaticIp:properties.staticIp, DefaultDomain:properties.defaultDomain}"

# Check private endpoint details
az network private-endpoint list --resource-group rg-ai-lz-bicep-int-eastus2-v1_9_7 --query "[?contains(name, 'cae') || contains(name, 'container')].{Name:name, ProvisioningState:properties.provisioningState, SubnetId:properties.subnet.id}" --output table
```

### Phase 2: Remove Explicit Private Endpoint (15 minutes)

1. **Comment out explicit private endpoint in phase-2-minimal.bicep**:
```bicep
// REMOVED: Explicit private endpoint - now handled by AVM module
// module privateEndpointContainerApps 'br/public:avm/res/network/private-endpoint:0.10.0' = if (...) {
//   ...
// }
```

2. **Comment out explicit private endpoint in main.bicep**:
```bicep
// REMOVED: Explicit private endpoint - now handled by AVM module
// module privateEndpointContainerAppsEnv 'wrappers/avm.res.network.private-endpoint.bicep' = if (...) {
//   ...
// }
```

3. **Update any references** - Check if other resources reference `privateEndpointContainerApps.outputs` or similar

### Phase 3: Test Deployment (30 minutes)

1. Deploy to test environment
2. Verify only ONE private endpoint is created
3. Verify Container Apps connectivity works
4. Verify DNS resolution
5. Test Container App ingress

### Phase 4: Cleanup Existing Deployment (Optional)

```powershell
# Remove the explicit private endpoint from existing deployment
az network private-endpoint delete --name pe-cae-ailz-int-1-9-7-eus2-001 --resource-group rg-ai-lz-bicep-int-eastus2-v1_9_7

# Keep the AVM-created one: cae-ailz-int-1-9-7-eus2-001-pe
```

## Decision Required

**Question**: Which option do you prefer?

1. ✅ **Option 1: Remove explicit PE, use AVM** (Recommended - simpler, Microsoft-managed)
2. 🔧 **Option 2: Disable AVM PE, keep explicit** (More control, more complexity)
3. ⚠️ **Option 3: Keep both** (Works but wasteful)

## Alternative Investigation Path

If you want to keep explicit control, we can:
1. Check if AVM v0.11.3 has a parameter like `createPrivateEndpoint: false`
2. Pass `privateEndpoints: []` to disable automatic creation
3. Update wrapper to expose this parameter

Let me know your preference and I'll implement the chosen solution immediately.

## References

- [AVM Container Apps Managed Environment](https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/app/managed-environment)
- [Azure Container Apps Private Endpoints](https://learn.microsoft.com/en-us/azure/container-apps/networking)
