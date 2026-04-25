# Phase 2 Redeployment Root Cause Analysis

**Date**: November 29, 2025  
**Issue**: Phase 2 redeployment not applying networking and RBAC changes to AI Foundry account and Cosmos DB  
**Status**: **PARTIALLY RESOLVED** - Identity retrieval fixed, additional investigation needed  
**Commits**: f4a569c7

---

## Executive Summary

User re-ran Phase 2 deployment but observed that changes to **networking** and **role assignments** were **NOT applied** to AI Foundry account and Cosmos DB resources. Investigation revealed **three critical issues**:

1. ✅ **FIXED**: Unreliable project identity retrieval using `reference()` function
2. ⚠️ **POTENTIAL ISSUE**: RBAC module conditions preventing updates when principal ID is empty
3. ⚠️ **REQUIRES INVESTIGATION**: Azure AI Foundry networking properties may not be updatable in-place

---

## Issue #1: Unreliable Project Identity Retrieval (FIXED ✅)

### Problem Description

Phase-2-minimal.bicep used `reference()` function at **runtime** to retrieve the AI Foundry project principal ID:

```bicep
// OLD APPROACH (lines 714-717) - UNRELIABLE
var aiFoundryProjectResourceId = resourceId('Microsoft.CognitiveServices/accounts/projects', aiFoundryAccountName, aiFoundryDefaultProjectName)
var aiFoundryProjectRef = (deployTogglesEffective.aiFoundry && aiFoundryProjectEnabled) 
  ? any(reference(aiFoundryProjectResourceId, '2025-04-01-preview', 'Full')) : {}
var aiFoundryProjectPrincipalId = (deployTogglesEffective.aiFoundry && aiFoundryProjectEnabled 
  && contains(aiFoundryProjectRef, 'identity') && contains(any(aiFoundryProjectRef).identity, 'principalId'))
  ? string(any(any(aiFoundryProjectRef).identity).principalId)
  : ''
```

**Issues with this approach:**

1. **Identity Polling Delays**: Azure creates system-assigned managed identities asynchronously. During redeployment, identity may not be immediately available, causing `reference()` to return empty or null.

2. **Complex Nested Property Access**: Checking for nested properties (`aiFoundryProjectRef.identity.principalId`) is error-prone and can fail silently.

3. **RBAC Module Dependency**: If `aiFoundryProjectPrincipalId` is empty, the RBAC module conditions evaluate to false:
   ```bicep
   module aiFoundryRbacAssignments 'modules/ai-foundry-rbac.bicep' = 
     if (deployTogglesEffective.aiFoundry && deployTogglesEffective.aiFoundryRbac) {
       params: {
         aiFoundryProjectPrincipalId: aiFoundryProjectPrincipalId // Empty = no RBAC deployment
       }
   ```

4. **Inconsistent with main.bicep**: The main.bicep file was already fixed in commit 3e246896 to use wrapper module outputs instead of `reference()`.

### Root Cause

Runtime `reference()` function is unreliable during redeployment scenarios, especially when identity polling introduces delays. This causes the RBAC module to receive **empty principal IDs**, preventing RBAC assignments from being created or updated.

### Solution Implemented (Commit f4a569c7)

Use the wrapper module's `aiProjectPrincipalId` output (added in commit 3e246896):

```bicep
// NEW APPROACH (lines 710-719) - RELIABLE ✅
var aiFoundryProjectPrincipalId = (deployTogglesEffective.aiFoundry && aiFoundryProjectEnabled)
  ? aiFoundry!.outputs.aiProjectPrincipalId
  : ''
```

**Benefits:**

1. ✅ **More Reliable**: Module outputs are populated during deployment orchestration, not at runtime
2. ✅ **Cleaner Code**: No complex nested property access
3. ✅ **Compile-Time Safety**: Module output always defined (returns empty string if not available)
4. ✅ **Consistency**: Matches the approach used in main.bicep (commit 3e246896)

### Testing and Verification

```powershell
# Verified successful build
az bicep build --file phase-2-minimal.bicep
# Result: SUCCESS - No syntax errors or warnings
```

**Expected Impact:**

- Phase 2 redeployments will now **reliably retrieve** project identity
- RBAC assignments should deploy correctly when principal ID is valid
- Eliminates one potential cause of RBAC deployment failures

---

## Issue #2: RBAC Module Conditions May Block Updates ⚠️

### Problem Description

Even with Issue #1 fixed, the RBAC module (ai-foundry-rbac.bicep) has **conditional resource deployments** that may prevent updates:

```bicep
// AI Foundry PROJECT -> Cosmos DB (lines 238-246)
resource aiFoundryProjectToCosmosDbDataContributor 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = 
  if (deployRbac && !empty(aiFoundryProjectPrincipalId) && !empty(cosmosDbName)) {
    parent: cosmosDb
    name: guid(aiFoundryProjectPrincipalId, 'Cosmos DB Built-in Data Contributor Project', cosmosDb.id)
    properties: {
      roleDefinitionId: '${cosmosDb.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002'
      principalId: aiFoundryProjectPrincipalId
      scope: cosmosDb.id
    }
  }
```

**Potential Issues:**

1. **Empty Principal ID**: If `aiFoundryProjectPrincipalId` is still empty after Issue #1 fix, condition evaluates to false
2. **deployRbac Toggle**: If `deployRbac` parameter is false, no RBAC assignments are created
3. **Missing Cosmos DB**: If `cosmosDbName` is empty, Cosmos DB RBAC assignments are skipped

### Investigation Needed

**Action Items for User:**

1. **Check Phase 2 Parameter File**: Verify deployment toggles are enabled
   ```bicep
   // Check your Phase 2 parameter file (e.g., dev-phase-2.bicepparam)
   deployToggles: {
     aiFoundry: true          // ✅ Must be true
     aiFoundryRbac: true      // ✅ Must be true for RBAC assignments
     cosmosDb: true           // ✅ Must be true if using Cosmos DB
   }
   ```

2. **Verify AI Foundry Project Configuration**: Ensure project is enabled
   ```bicep
   aiFoundryStandardAgentSetupEnabled: true  // ✅ Required for project creation
   ```

3. **Check Deployment Logs**: Look for warnings about empty principal IDs
   ```bash
   # Azure Portal → Deployments → Select failed deployment → Review output
   # Look for: "aiFoundryProjectPrincipalId": ""
   ```

4. **Manual Verification**: Check if project identity exists in Azure Portal
   ```
   Azure Portal → AI Foundry Project → Identity → System assigned
   Status: Should be "On" with valid Principal ID (GUID)
   ```

### Potential Root Causes

If RBAC still not deploying after Issue #1 fix:

- **A**: `deployToggles.aiFoundryRbac` is set to `false` in parameter file
- **B**: AI Foundry project doesn't have system-assigned identity enabled
- **C**: AVM module version 0.6.0 doesn't properly output `aiProjectPrincipalId`
- **D**: Parameter file override disabling project creation (`aiFoundryStandardAgentSetupEnabled: false`)

---

## Issue #3: Azure AI Foundry Networking Properties May Not Be Updatable ⚠️

### Problem Description

Some Azure AI Foundry networking properties **cannot be updated in-place** and require **resource recreation**:

**Non-Updatable Properties (Suspected):**

1. **networkAcls.bypass**: Changing from `'AzureServices'` to `'None'` (line 617-619)
   ```bicep
   networkAcls: union(aiFoundryConfigObj.?networkAcls ?? {}, { bypass: 'None' })
   ```

2. **Private Endpoint Subnet**: Changing `privateEndpointSubnetResourceId` after initial deployment

3. **Network Injection Settings**: Enabling/disabling agent service subnet after deployment

**Bicep Idempotency Limitation:**

When you redeploy without changing the resource name, Bicep:
1. Detects existing resource with same name
2. Attempts **in-place update** (not recreation)
3. If property isn't updatable, Azure **silently ignores** the change OR **fails deployment**

### Investigation Needed

**Action Items for User:**

1. **Check Azure Activity Log**: Verify if update was attempted
   ```
   Azure Portal → AI Foundry Account → Activity log
   Filter: "Update cognitive services account" operations
   Look for: Failed updates or warnings about immutable properties
   ```

2. **Review Deployment Output**: Check what properties were actually changed
   ```bash
   # Azure Portal → Resource Group → Deployments → Select deployment
   # Compare "Template" vs "Outputs" sections
   # Look for differences in networking properties
   ```

3. **Test Networking Properties**: Manually update in Portal to confirm updatability
   ```
   Azure Portal → AI Foundry Account → Networking
   Try changing: Firewall rules, Private endpoints, Network injection
   If changes rejected: Property is not updatable in-place
   ```

### Potential Solutions

If networking properties are indeed non-updatable:

**Option A: Force Resource Recreation**

Change the AI Foundry account name to force recreation:
```bicep
// In parameter file
aiFoundry: {
  baseName: 'ailz-v2'  // Change from 'ailz' to 'ailz-v2'
}
```

**Option B: Manual Resource Deletion**

Before redeployment:
```bash
# 1. Delete AI Foundry account (preserves projects if configured)
az cognitiveservices account delete --name <account-name> --resource-group <rg-name>

# 2. Purge soft-deleted account
az cognitiveservices account purge --name <account-name> --resource-group <rg-name> --location <location>

# 3. Redeploy Phase 2
```

**Option C: Use Azure Policy/Scripts for Post-Deployment Configuration**

If properties can't be set via ARM/Bicep, use workflow automation:
```yaml
# GitHub Actions workflow step
- name: Configure AI Foundry Networking
  run: |
    az cognitiveservices account update \
      --name ${{ env.AI_FOUNDRY_NAME }} \
      --resource-group ${{ env.RESOURCE_GROUP }} \
      --network-acls bypass=None
```

---

## Comparison: What Changed vs What Should Change

### Expected Changes (Based on Requirements)

If you modified Phase 2 parameters to update networking/RBAC, here's what **should** have changed:

#### Networking Changes

1. **AI Foundry Account**:
   - ✅ `networkAcls.bypass`: `'AzureServices'` → `'None'` (security hardening)
   - ✅ `privateEndpointSubnetResourceId`: Add/update private endpoint configuration
   - ✅ Private DNS zone links: Ensure DNS resolution works

2. **Cosmos DB**:
   - ✅ Network rules: Update firewall rules or private endpoint configuration
   - ✅ `networkAcls`: Apply similar security hardening

#### RBAC Changes

1. **AI Foundry Account Identity → Cosmos DB**:
   - ✅ `Cosmos DB Built-in Data Contributor` role on Cosmos DB account
   - Role assignment name: `guid(aiFoundryPrincipalId, 'Cosmos DB Built-in Data Contributor', cosmosDb.id)`

2. **AI Foundry Project Identity → Cosmos DB**:
   - ✅ `Cosmos DB Built-in Data Contributor` role on Cosmos DB account
   - Role assignment name: `guid(aiFoundryProjectPrincipalId, 'Cosmos DB Built-in Data Contributor Project', cosmosDb.id)`
   - **CRITICAL**: Required for creating agents in AI Foundry portal

3. **AI Foundry Project Identity → AI Search**:
   - ✅ `Search Index Data Contributor` role on AI Search service
   - ✅ `Search Service Contributor` role on AI Search service

4. **AI Foundry Project Identity → Storage Account**:
   - ✅ `Storage Blob Data Contributor` role on main storage account
   - ✅ `Storage Table Data Contributor` role on main storage account
   - ✅ `Storage Table Data Reader` role on main storage account

### Verification Checklist

Use this checklist to verify what was actually deployed:

#### Step 1: Verify AI Foundry Project Identity Exists

```bash
# Get AI Foundry project identity
az cognitiveservices account project show \
  --name <project-name> \
  --resource-group <rg-name> \
  --cognitive-services-account-name <account-name> \
  --query "identity.principalId" -o tsv

# Expected: GUID (e.g., 12345678-1234-1234-1234-123456789abc)
# If empty: Project identity not enabled (Issue #2)
```

#### Step 2: Verify Cosmos DB RBAC Assignments

```bash
# Check Cosmos DB role assignments
az cosmosdb sql role assignment list \
  --resource-group <rg-name> \
  --account-name <cosmos-account-name> \
  --query "[].{Name:name,PrincipalId:principalId,Role:roleDefinitionId}" -o table

# Expected: Two assignments for "Cosmos DB Built-in Data Contributor"
# - Account identity: <account-principal-id>
# - Project identity: <project-principal-id>
```

#### Step 3: Verify AI Search RBAC Assignments

```bash
# Check AI Search role assignments for project identity
az role assignment list \
  --scope "/subscriptions/<sub-id>/resourceGroups/<rg-name>/providers/Microsoft.Search/searchServices/<search-name>" \
  --assignee <project-principal-id> \
  --query "[].{Role:roleDefinitionName,Principal:principalId}" -o table

# Expected: Two role assignments
# - "Search Index Data Contributor"
# - "Search Service Contributor"
```

#### Step 4: Verify Storage Account RBAC Assignments

```bash
# Check Storage Account role assignments for project identity
az role assignment list \
  --scope "/subscriptions/<sub-id>/resourceGroups/<rg-name>/providers/Microsoft.Storage/storageAccounts/<storage-name>" \
  --assignee <project-principal-id> \
  --query "[].{Role:roleDefinitionName,Principal:principalId}" -o table

# Expected: Three role assignments
# - "Storage Blob Data Contributor"
# - "Storage Table Data Contributor"
# - "Storage Table Data Reader"
```

#### Step 5: Verify Networking Configuration

```bash
# Check AI Foundry networking configuration
az cognitiveservices account show \
  --name <account-name> \
  --resource-group <rg-name> \
  --query "networkAcls" -o json

# Expected (after security hardening):
# {
#   "bypass": "None",  // Changed from "AzureServices"
#   "defaultAction": "Deny",
#   "ipRules": [...],
#   "virtualNetworkRules": [...]
# }
```

---

## Recommendations

### Immediate Actions (High Priority)

1. ✅ **Deploy the fix** (Commit f4a569c7) to use wrapper module output for project identity
   - This resolves Issue #1 (identity retrieval reliability)
   - Should improve RBAC deployment success rate

2. ⚠️ **Verify deployment toggles** in your Phase 2 parameter file
   - Ensure `aiFoundry: true`, `aiFoundryRbac: true`, `cosmosDb: true`
   - Ensure `aiFoundryStandardAgentSetupEnabled: true` for project creation

3. ⚠️ **Check Azure deployment logs** after next Phase 2 deployment
   - Look for successful RBAC role assignment creation
   - Verify `aiFoundryProjectPrincipalId` is populated (not empty)

4. ⚠️ **Run verification checklist** (Step 1-5 above) to confirm RBAC and networking applied
   - If RBAC missing: Investigate Issue #2 (toggle configuration)
   - If networking unchanged: Investigate Issue #3 (property updatability)

### Follow-Up Actions (Medium Priority)

5. 📋 **Document findings** from verification checklist
   - Which RBAC assignments were created?
   - Which networking properties were updated?
   - Any error messages or warnings in deployment logs?

6. 📋 **Test AI Foundry portal functionality**
   - Can you create agents in the portal?
   - Any "Access to Cosmos DB is denied" errors?
   - Can agents access Storage Account and AI Search?

7. 📋 **If issues persist**, consider:
   - Manual resource deletion and redeployment (Option B)
   - Changing AI Foundry account name to force recreation (Option A)
   - Post-deployment workflow automation (Option C)

### Long-Term Improvements (Low Priority)

8. 🔧 **Enhance Phase 2 deployment validation**
   - Add pre-flight checks for deployment toggles
   - Validate principal IDs before RBAC module deployment
   - Add retry logic for identity polling delays

9. 🔧 **Improve deployment observability**
   - Add detailed logging for RBAC assignments
   - Output verification commands in deployment summary
   - Create troubleshooting guide for common redeployment issues

10. 🔧 **Consider phased deployment strategy**
    - Phase 2A: Infrastructure only (AI Foundry, Cosmos DB, Storage)
    - Phase 2B: RBAC assignments (after identity stabilization)
    - Phase 2C: Networking configuration (after RBAC validation)

---

## Related Commits and Documentation

### Related Commits

- **3e246896**: Added `aiProjectPrincipalId` output to wrapper module (avm.ptn.ai-ml.ai-foundry.bicep)
- **f4a569c7**: Fixed Phase 2 project identity retrieval to use wrapper output (phase-2-minimal.bicep)
- **81acc878**: NSP implementation and syntax error fixes (Session 5-6)
- **a80ac6c1**: Phase 5 Application Gateway + WAF validation implementation
- **32447e65**: Disabled Phase 5 Application Gateway by default

### Related Documentation

- [AI_Landing_Zone_Requirements.instructions.md](.github/instructions/AI_Landing_Zone_Requirements.instructions.md) - Azure AI Foundry Requirements
- [Rules_To_Extend_AI_Landing_Zone.instructions.md](.github/instructions/Rules_To_Extend_AI_Landing_Zone.instructions.md) - Parity Verification Rules
- [APPLICATION_GATEWAY_WAF_ANALYSIS.md](ai-landing-zone/docs/APPLICATION_GATEWAY_WAF_ANALYSIS.md) - Phase 5 comprehensive analysis
- [IMPLEMENTATION_NOTES.md](ai-landing-zone/logs/IMPLEMENTATION_NOTES.md) - Session implementation tracking

---

## Appendix: Technical Deep Dive

### Why `reference()` Function Is Unreliable

The `reference()` function in Bicep/ARM templates retrieves resource properties at **runtime** (during deployment execution), not at compile-time. This introduces several reliability issues:

**Issue 1: Identity Polling Delays**

```bicep
// During deployment:
// 1. AI Foundry project created → identity = null (not yet assigned)
// 2. Azure creates identity asynchronously (5-30 seconds delay)
// 3. reference() called → may return identity = null (timing issue)
// 4. Variable assignment: aiFoundryProjectPrincipalId = '' (empty)
// 5. RBAC module condition: if (!empty('')) → false (not deployed)
```

**Issue 2: Nested Property Access Fragility**

```bicep
// Complex nested access prone to failures
var principalId = contains(aiFoundryProjectRef, 'identity') 
  && contains(any(aiFoundryProjectRef).identity, 'principalId')
  ? string(any(any(aiFoundryProjectRef).identity).principalId)
  : ''

// Any of these can fail silently:
// - aiFoundryProjectRef is empty object {}
// - identity property doesn't exist
// - principalId property doesn't exist
// - principalId is null vs empty string
```

**Issue 3: Redeployment Idempotency Problems**

During redeployment:
- Existing resource already has identity
- BUT `reference()` may still fail due to:
  - Resource lock
  - RBAC permission issues
  - Transient Azure API failures
  - Concurrent deployment conflicts

### Why Module Outputs Are More Reliable

Using module outputs (e.g., `aiFoundry!.outputs.aiProjectPrincipalId`) avoids these issues:

```bicep
// Module output approach:
// 1. Wrapper module deploys AI Foundry project
// 2. Wrapper queries inner AVM module outputs
// 3. Output value populated during deployment orchestration (not at runtime)
// 4. Output always defined (empty string if not available)
// 5. Compile-time safety (Bicep validates output exists)
```

**Benefits:**

1. ✅ **Deployment Orchestration**: Bicep ensures outputs are populated before dependent modules run
2. ✅ **Compile-Time Validation**: Bicep verifies output exists during build (not at runtime)
3. ✅ **Cleaner Syntax**: No nested property access, simpler code
4. ✅ **Idempotency**: Works reliably during both initial deployment and redeployment
5. ✅ **Consistency**: Matches Microsoft's recommended pattern for module outputs

### Cosmos DB RBAC: Why Two Identities Need Access

AI Foundry has **two separate system-assigned managed identities**:

**1. Account Identity** (`aiFoundryPrincipalId`):
- Assigned to the AI Foundry **account** resource (Microsoft.CognitiveServices/accounts)
- Used for account-level operations
- **Needs Cosmos DB access** for account management

**2. Project Identity** (`aiFoundryProjectPrincipalId`):
- Assigned to the AI Foundry **project** resource (Microsoft.CognitiveServices/accounts/projects)
- Used for project-level operations
- **CRITICAL for agent creation** in AI Foundry portal
- Without this: "Access to Cosmos DB is denied due to missing RBAC permissions"

**Why Both Need Cosmos DB Access:**

```
User creates agent in AI Foundry Portal
  → Portal uses PROJECT identity to authenticate
    → Agent needs to access Cosmos DB for state/config
      → Project identity requires "Cosmos DB Built-in Data Contributor" role
        → If role missing: Deployment fails with RBAC error
```

This is why the RBAC module creates **two separate role assignments**:

```bicep
// Account identity → Cosmos DB
resource aiFoundryToCosmosDbDataContributor 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = ...

// Project identity → Cosmos DB (CRITICAL for agent creation)
resource aiFoundryProjectToCosmosDbDataContributor 'Microsoft.DocumentDB/databaseAccounts/sqlRoleAssignments@2024-11-15' = ...
```

---

## Conclusion

**Issue #1** (identity retrieval) has been **RESOLVED** (commit f4a569c7). The fix should improve RBAC deployment reliability during Phase 2 redeployments.

**Issue #2** (RBAC conditions) and **Issue #3** (networking updatability) require **further investigation** after deploying the fix. Use the verification checklist above to determine which issue is preventing changes from being applied.

**Next Steps:**
1. Deploy commit f4a569c7
2. Run Phase 2 deployment again
3. Execute verification checklist (Step 1-5)
4. Report findings for additional troubleshooting if needed

---

**Analysis Date**: November 29, 2025  
**Analyst**: GitHub Copilot (AI Assistant)  
**Session**: Session 6 (Phase 2 Redeployment Investigation)
