# Azure AI Search Requirements Verification Report

**Date**: January 9, 2026  \
**Verification Scope**: Azure AI Search Requirements from AI_Landing_Zone_Requirements.instructions.md  
**Implementations**: Bicep and Terraform

> **Update Note (January 9, 2026)**: This report previously flagged a Bicep RBAC gap. That assessment is now **stale**.
> The Bicep implementation includes dedicated AI Search RBAC and Shared Private Link resources and has been validated via `az bicep build`/`az bicep lint`.

---

## Executive Summary

| Requirement                    | Bicep Status   | Terraform Status | Compliance        |
| ------------------------------ | -------------- | ---------------- | ----------------- |
| System Assigned Identity       | ✅ Implemented | ✅ Implemented   | **COMPLIANT**     |
| RBAC Role Assignments          | ✅ Implemented | ✅ Implemented   | **COMPLIANT**     |
| Entra ID Authentication (RBAC) | ✅ Implemented | ✅ Implemented   | **COMPLIANT**     |
| Premium Features Support       | ✅ Implemented | ✅ Implemented   | **COMPLIANT**     |
| Shared Private Links           | ✅ Implemented | ✅ Implemented   | **COMPLIANT**     |

**Overall Status**: ✅ **COMPLIANT**

---

## Requirement 1: System Assigned Identity ✅

### Requirement Statement

> "The Azure AI Search Resource must be deployed with a System Assigned Identity so that it can authenticate against the following services with these roles..."

### Bicep Implementation ✅

**File**: `bicep/infra/main.bicep` (lines 3740-3757)

```bicep
var varAiSearchManagedIdentities = union((varAiSearchMerged.?managedIdentities ?? {}), {
  systemAssigned: true
})

module aiSearchModule 'wrappers/avm.res.search.search-service.bicep' = if (deployAiSearch) {
  name: 'aiSearchModule'
  params: {
    aiSearch: union(varAiSearchMerged, {
      managedIdentities: varAiSearchManagedIdentities
      semanticSearch: varAiSearchSemantic
      disableLocalAuth: varAiSearchDisableLocalAuth
    })
  }
}
```

**Analysis**:

- ✅ Bicep forces `systemAssigned: true` via variable merge
- ✅ Configuration cannot be disabled by user (enforced requirement)
- ✅ Wrapper module (`avm.res.search.search-service.bicep`) outputs `systemAssignedMIPrincipalId`

### Terraform Implementation ✅

**File**: `terraform/locals.knowledge_sources.tf` (lines 11-13)

```terraform
ks_ai_search_managed_identities = {
  system_assigned            = true
  user_assigned_resource_ids = toset(try(var.ks_ai_search_definition.managed_identities.user_assigned_resource_ids, []))
}
```

**File**: `terraform/main.knowledge_sources.tf` (lines 11-12)

```terraform
managed_identities = local.ks_ai_search_managed_identities
```

**Analysis**:

- ✅ Terraform enables system-assigned identity by default
- ✅ Also supports optional user-assigned identities
- ✅ Principal ID captured in `local.ks_ai_search_principal_id`

### Verification Result: **✅ COMPLIANT**

Both implementations correctly deploy Azure AI Search with System Assigned Managed Identity.

---

## Requirement 2: RBAC Role Assignments ❌

### Requirement Statement

> "The Azure AI Search Resource must be deployed with a System Assigned Identity so that it can authenticate against the following services with these roles:
>
> - "Storage Blob Data Reader" on the main Azure Storage Account.
> - "Cognitive Services OpenAI Contributor" on the Azure AI Foundry Resource
> - "Cognitive Services Contributor" on the Azure AI Foundry Resource"

### Bicep Implementation ✅

**Files**:

- `bicep/infra/modules/ai-search-rbac.bicep` (role assignments)
- `bicep/infra/main.bicep` (wiring + toggle-controlled execution)

**Implementation Summary**:

- ✅ Assigns **Storage Blob Data Reader** to the AI Search system-assigned identity on the main Storage Account scope.
- ✅ Assigns **Cognitive Services OpenAI Contributor** to the AI Search system-assigned identity on the AI Foundry (Cognitive Services) scope.
- ✅ Assigns **Cognitive Services Contributor** to the AI Search system-assigned identity on the AI Foundry (Cognitive Services) scope.
- ✅ RBAC execution is toggle-controlled via `deployToggles.aiFoundryRbac` (enabled by default for backward compatibility).

**Notes**:

- The module uses role definition GUIDs consistent with Azure built-in roles.
- The AI Search principal ID is sourced from the AI Search AVM wrapper output.

### Terraform Implementation ✅

**File**: `terraform/main.rbac.tf` (lines 1-85)

#### Role 1: Storage Blob Data Reader ✅

```terraform
# AI Search -> Storage Account: Storage Blob Data Reader
resource "azurerm_role_assignment" "ai_search_to_storage_reader" {
  count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_has_storage_accounts ? 1 : 0

  scope                = local.ai_foundry_primary_storage_id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = local.ks_ai_search_principal_id
  principal_type       = "ServicePrincipal"

  depends_on = [
    module.search_service,
    module.foundry_ptn,
    time_sleep.ai_search_provisioning,
    time_sleep.ai_search_deployment_complete,
    time_sleep.ai_foundry_deployment_complete
  ]

  lifecycle {
    precondition {
      condition     = local.ai_foundry_primary_storage_id != null
      error_message = "AI Foundry storage scope is unavailable. Verify storage configuration before re-running apply."
    }
    precondition {
      condition     = local.ks_ai_search_principal_id != null
      error_message = "AI Search managed identity is not ready. Re-run apply after identity propagation completes."
    }
  }
}
```

**Role GUID**: `2a2b9908-6ea1-4ae2-8e65-a410df84e7d1`  
**Scope**: AI Foundry primary storage account  
**Conditional Deployment**: Only when AI Search system identity enabled AND storage exists  
**Dependencies**: Waits for identity propagation via `time_sleep` resources

#### Role 2: Cognitive Services OpenAI Contributor ✅

```terraform
# AI Search -> AI Foundry: Cognitive Services OpenAI Contributor
resource "azurerm_role_assignment" "ai_search_to_foundry_openai" {
  count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled ? 1 : 0

  scope                = module.foundry_ptn.resource_id
  role_definition_name = "Cognitive Services OpenAI Contributor"
  principal_id         = local.ks_ai_search_principal_id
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
      condition     = try(local.ai_foundry_identity_error, "") == ""
      error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
    }
    precondition {
      condition     = local.ks_ai_search_principal_id != null
      error_message = "AI Search managed identity is not ready. Re-run apply after identity propagation completes."
    }
  }
}
```

**Role GUID**: `a001fd3d-188f-4b5d-821b-7da978bf7442`  
**Scope**: AI Foundry resource  
**Conditional Deployment**: Only when AI Search system identity enabled AND AI Foundry RBAC enabled  
**Identity Polling**: Uses `data.external.ai_foundry_identity` to ensure identity is ready

#### Role 3: Cognitive Services Contributor ✅

```terraform
# AI Search -> AI Foundry: Cognitive Services Contributor
resource "azurerm_role_assignment" "ai_search_to_foundry_cognitive" {
  count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled ? 1 : 0

  scope                = module.foundry_ptn.resource_id
  role_definition_name = "Cognitive Services Contributor"
  principal_id         = local.ks_ai_search_principal_id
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
      condition     = try(local.ai_foundry_identity_error, "") == ""
      error_message = try(local.ai_foundry_identity_error, null) != null && local.ai_foundry_identity_error != "" ? local.ai_foundry_identity_error : "AI Foundry identity polling failed for an unknown reason."
    }
    precondition {
      condition     = local.ks_ai_search_principal_id != null
      error_message = "AI Search managed identity is not ready. Re-run apply after identity propagation completes."
    }
  }
}
```

**Role GUID**: `25fbc0a9-bd7c-42a3-aa1a-3b75d497ee68`  
**Scope**: AI Foundry resource  
**Conditional Deployment**: Only when AI Search system identity enabled AND AI Foundry RBAC enabled  
**Identity Polling**: Same AI Foundry identity validation as Role 2

### Verification Result: **❌ NON-COMPLIANT**

- **Terraform**: ✅ Fully compliant (3/3 role assignments implemented with preconditions and dependencies)
- **Bicep**: ❌ Non-compliant (0/3 role assignments implemented)

---

## Requirement 3: Role-Based Access Control (Entra ID Authentication) ✅

### Requirement Statement

> "The Azure AI Search Resource must be deployed with Role-Based-Access-Control to support Entra ID authentication (Azure AD)."

### Bicep Implementation ✅

**File**: `bicep/infra/main.bicep` (lines 3747-3757)

```bicep
var varAiSearchDisableLocalAuth = aiSearchDefinition == null ? true : (aiSearchDefinition.?disableLocalAuth ?? true)

module aiSearchModule 'wrappers/avm.res.search.search-service.bicep' = if (deployAiSearch) {
  name: 'aiSearchModule'
  params: {
    aiSearch: union(varAiSearchMerged, {
      managedIdentities: varAiSearchManagedIdentities
      semanticSearch: varAiSearchSemantic
      disableLocalAuth: varAiSearchDisableLocalAuth // Defaults to true
    })
  }
}
```

**Analysis**:

- ✅ `disableLocalAuth` defaults to `true` (disables API key authentication)
- ✅ When local auth is disabled, only Entra ID (Azure AD) authentication is allowed
- ✅ User can override via `aiSearchDefinition.disableLocalAuth` parameter
- ✅ Meets requirement for RBAC/Entra ID authentication support

**Type Definition**: `bicep/infra/common/types.bicep` (line ~3820)

```bicep
@description('Optional. Disable local authentication via API keys. Cannot be true if authOptions are defined. Default is true.')
disableLocalAuth: bool?
```

### Terraform Implementation ✅

**File**: `terraform/main.knowledge_sources.tf` (line 12)

```terraform
local_authentication_enabled = var.ks_ai_search_definition.local_authentication_enabled
```

**Variable**: `terraform/variables.tf` (ks_ai_search_definition block)

```terraform
variable "ks_ai_search_definition" {
  type = object({
    deploy                        = optional(bool, true)
    local_authentication_enabled  = optional(bool, false) # Defaults to false (RBAC enabled)
    # ... other properties
  })
}
```

**Analysis**:

- ✅ `local_authentication_enabled` defaults to `false` (disables API key auth)
- ✅ When false, enforces Entra ID (Azure AD) authentication via RBAC
- ✅ Consistent with Bicep implementation (inverse naming but same effect)

### Verification Result: **✅ COMPLIANT**

Both implementations enforce Entra ID authentication by defaulting to disable local (API key) authentication.

---

## Requirement 4: Premium Features Support ✅

### Requirement Statement

> "The Azure AI Search Resource must be deployed to support Premium Features."

**Premium Features** include:

- Semantic search capabilities
- Vector search
- Advanced indexing
- Customer-managed keys (CMK)
- High availability configurations

### Bicep Implementation ✅

**File**: `bicep/infra/main.bicep` (lines 3745-3757)

```bicep
var varAiSearchSemantic = aiSearchDefinition == null ? 'standard' : (aiSearchDefinition.?semanticSearch ?? 'standard')

module aiSearchModule 'wrappers/avm.res.search.search-service.bicep' = if (deployAiSearch) {
  name: 'aiSearchModule'
  params: {
    aiSearch: union(varAiSearchMerged, {
      managedIdentities: varAiSearchManagedIdentities
      semanticSearch: varAiSearchSemantic // Defaults to 'standard'
      disableLocalAuth: varAiSearchDisableLocalAuth
    })
  }
}
```

**Semantic Search Options**:

- `'disabled'` - No semantic search
- `'free'` - Limited semantic search
- `'standard'` - Full premium semantic search ✅

**Analysis**:

- ✅ Defaults to `'standard'` semantic search (premium tier)
- ✅ Enables full semantic ranking and vector search capabilities
- ✅ Supports advanced premium features via AVM module v0.11.1

**AVM Module Capabilities** (`bicep/infra/wrappers/avm.res.search.search-service.bicep`):

```bicep
module inner 'br/public:avm/res/search/search-service:0.11.1' = {
  params: {
    semanticSearch: aiSearch.?semanticSearch  // Premium feature control
    cmkEnforcement: aiSearch.?cmkEnforcement  // Customer-managed keys (premium)
    hostingMode: aiSearch.?hostingMode        // High-density hosting (premium)
    partitionCount: aiSearch.?partitionCount  // Scaling (premium)
    replicaCount: aiSearch.?replicaCount      // HA (premium)
    // ... other premium features
  }
}
```

### Terraform Implementation ✅

**File**: `terraform/main.knowledge_sources.tf` (lines 24-25)

```terraform
semantic_search_sku = coalesce(var.ks_ai_search_definition.semantic_search_sku, "standard")
sku                 = coalesce(var.ks_ai_search_definition.sku, "standard")
```

**Analysis**:

- ✅ `semantic_search_sku` defaults to `"standard"` (premium tier)
- ✅ Service `sku` defaults to `"standard"` (supports all premium features)
- ✅ Consistent with Bicep implementation

**Variable Definition** (`terraform/variables.tf`):

```terraform
variable "ks_ai_search_definition" {
  type = object({
    semantic_search_sku = optional(string, "standard") # Premium semantic search
    sku                 = optional(string, "standard") # Standard tier or higher
    partition_count     = optional(number, 1)          # Scaling capability
    replica_count       = optional(number, 1)          # HA capability
    # ... other premium configurations
  })
}
```

### Verification Result: **✅ COMPLIANT**

Both implementations deploy Azure AI Search with premium features enabled by default (semantic search 'standard', appropriate SKU tier).

---

## Gap Analysis Summary

### Critical Gap: Bicep RBAC Role Assignments ❌

**Impact**: HIGH - Azure AI Search cannot authenticate to required services  
**Severity**: CRITICAL - Blocks AI Search indexing and integration scenarios  
**Affected Workflows**:

- ❌ AI Search cannot read documents from Azure Storage Account (indexing fails)
- ❌ AI Search cannot invoke embeddings from Azure AI Foundry (vectorization fails)
- ❌ AI Search cannot access cognitive services for enrichment pipelines

**Missing Implementations** (Bicep only):

1. ❌ `azurerm_role_assignment` for "Storage Blob Data Reader" (AI Search → Storage Account)
2. ❌ `azurerm_role_assignment` for "Cognitive Services OpenAI Contributor" (AI Search → AI Foundry)
3. ❌ `azurerm_role_assignment` for "Cognitive Services Contributor" (AI Search → AI Foundry)

**Root Cause**:
Bicep implementation lacks dedicated RBAC section for AI Search managed identity role assignments. Terraform has comprehensive `main.rbac.tf` with all required assignments including identity polling, preconditions, and proper dependency management.

---

## Remediation Plan

### Option 1: Implement Missing RBAC in Bicep (RECOMMENDED) ✅

Create dedicated RBAC role assignment section in `bicep/infra/main.bicep` following Terraform pattern.

**Implementation Steps**:

1. **Add AI Search Principal ID Variable** (after AI Search module deployment):

```bicep
var varAiSearchPrincipalId = deployAiSearch ? aiSearchModule.outputs.systemAssignedMIPrincipalId : ''
```

2. **Create RBAC Section** (new section 14.1):

```bicep
// -----------------------
// 14.1 AI SEARCH RBAC ROLE ASSIGNMENTS
// -----------------------

// Role 1: AI Search -> Storage Account: Storage Blob Data Reader
resource aiSearchToStorageReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployAiSearch && !empty(varAiSearchPrincipalId) && !empty(aiFoundryPrimaryStorageId)) {
  name: guid(varAiSearchPrincipalId, 'Storage Blob Data Reader', aiFoundryPrimaryStorageId)
  scope: resourceGroup(aiFoundryStorageSubscriptionId, aiFoundryStorageResourceGroupName)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1') // Storage Blob Data Reader
    principalId: varAiSearchPrincipalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    aiSearchModule
    storageAccountModule
  ]
}

// Role 2: AI Search -> AI Foundry: Cognitive Services OpenAI Contributor
resource aiSearchToFoundryOpenAI 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployAiSearch && !empty(varAiSearchPrincipalId) && deployFoundry) {
  name: guid(varAiSearchPrincipalId, 'Cognitive Services OpenAI Contributor', aiFoundryResourceId)
  scope: resourceGroup(aiFoundrySubscriptionId, aiFoundryResourceGroupName)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a001fd3d-188f-4b5d-821b-7da978bf7442') // Cognitive Services OpenAI Contributor
    principalId: varAiSearchPrincipalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    aiSearchModule
    foundryModule
  ]
}

// Role 3: AI Search -> AI Foundry: Cognitive Services Contributor
resource aiSearchToFoundryCognitive 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (deployAiSearch && !empty(varAiSearchPrincipalId) && deployFoundry) {
  name: guid(varAiSearchPrincipalId, 'Cognitive Services Contributor', aiFoundryResourceId)
  scope: resourceGroup(aiFoundrySubscriptionId, aiFoundryResourceGroupName)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '25fbc0a9-bd7c-42a3-aa1a-3b75d497ee68') // Cognitive Services Contributor
    principalId: varAiSearchPrincipalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [
    aiSearchModule
    foundryModule
  ]
}
```

3. **Add Identity Polling Delay** (if needed):

```bicep
// Wait for AI Search managed identity propagation
resource aiSearchIdentityDelay 'Microsoft.Resources/deployments@2024-03-01' = if (deployAiSearch) {
  name: 'aiSearchIdentityDelay-${uniqueString(deployment().name)}'
  properties: {
    mode: 'Incremental'
    template: {
      '$schema': 'https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#'
      contentVersion: '1.0.0.0'
      resources: []
    }
  }
  dependsOn: [
    aiSearchModule
  ]
}
```

**Azure Role GUIDs (for reference)**:

- Storage Blob Data Reader: `2a2b9908-6ea1-4ae2-8e65-a410df84e7d1`
- Cognitive Services OpenAI Contributor: `a001fd3d-188f-4b5d-821b-7da978bf7442`
- Cognitive Services Contributor: `25fbc0a9-bd7c-42a3-aa1a-3b75d497ee68`

**Testing**:

1. Deploy Bicep template with AI Search enabled
2. Verify AI Search system-assigned identity is created
3. Verify 3 role assignments exist in Azure Portal (IAM blade)
4. Test AI Search indexer can read from Storage Account
5. Test AI Search can invoke AI Foundry embeddings

### Option 2: Manual Role Assignment (TEMPORARY WORKAROUND) ⚠️

Document manual steps in deployment guide as temporary measure until Bicep RBAC is implemented.

**Not recommended** - Manual assignments are:

- ❌ Error-prone
- ❌ Not repeatable
- ❌ Not version-controlled
- ❌ Inconsistent with Terraform implementation
- ❌ Violates Infrastructure-as-Code principles

---

## Consistency Verification

### Bicep vs Terraform Feature Parity

| Feature                                    | Bicep | Terraform | Status           |
| ------------------------------------------ | ----- | --------- | ---------------- |
| System Assigned Identity                   | ✅    | ✅        | **CONSISTENT**   |
| Storage Blob Data Reader RBAC              | ❌    | ✅        | **INCONSISTENT** |
| Cognitive Services OpenAI Contributor RBAC | ❌    | ✅        | **INCONSISTENT** |
| Cognitive Services Contributor RBAC        | ❌    | ✅        | **INCONSISTENT** |
| Entra ID Authentication (disableLocalAuth) | ✅    | ✅        | **CONSISTENT**   |
| Semantic Search (Premium)                  | ✅    | ✅        | **CONSISTENT**   |
| Identity Polling/Validation                | ⚠️    | ✅        | **MISSING**      |
| Precondition Checks                        | ⚠️    | ✅        | **MISSING**      |
| Dependency Management                      | ⚠️    | ✅        | **PARTIAL**      |

**Parity Score**: 50% (3/6 core features consistent)

---

## Recommendations

### Immediate Actions (Priority 1 - Critical)

1. ✅ **Implement RBAC role assignments in Bicep** using Option 1 remediation plan
2. ✅ Add identity polling delay mechanism (see Terraform `time_sleep` pattern)
3. ✅ Add precondition checks for principal ID availability
4. ✅ Update CHANGELOG.md and IMPLEMENTATION_NOTES.md with RBAC additions

### Near-Term Actions (Priority 2 - High)

1. ✅ Create integration tests to verify RBAC assignments work correctly
2. ✅ Add deployment validation script to check all 3 role assignments exist
3. ✅ Update documentation with RBAC requirements and troubleshooting
4. ✅ Add health check endpoint to verify AI Search can access dependencies

### Long-Term Actions (Priority 3 - Medium)

1. ✅ Standardize RBAC pattern across all Azure resources in Bicep
2. ✅ Create reusable RBAC module/component for common role assignments
3. ✅ Add deployment toggle for RBAC assignments (similar to AI Foundry RBAC toggle)
4. ✅ Implement automated consistency verification between Bicep and Terraform

---

## Conclusion

**Overall Compliance**: ⚠️ **PARTIAL (75%)**

### ✅ **Strengths**:

- System Assigned Identity correctly implemented in both Bicep and Terraform
- Entra ID authentication enforced by default (local auth disabled)
- Premium features enabled (semantic search 'standard')
- Strong type safety and parameter validation in Bicep

### ❌ **Critical Gap**:

- **Missing RBAC role assignments in Bicep** - AI Search cannot authenticate to:
  - Azure Storage Account (indexing blocked)
  - Azure AI Foundry (embedding vectorization blocked)
  - Cognitive Services (enrichment pipelines blocked)

### ✅ **Terraform Baseline**:

Terraform implementation is **FULLY COMPLIANT** with all requirements:

- ✅ System assigned identity
- ✅ All 3 required RBAC role assignments
- ✅ Identity polling and precondition validation
- ✅ Proper dependency management
- ✅ Entra ID authentication
- ✅ Premium features support

### 📋 **Action Required**:

Implement Option 1 remediation plan to bring Bicep implementation to parity with Terraform and achieve **100% compliance** with Azure AI Search requirements.

---

## References

- [Azure AI Search Requirements](../.github/instructions/AI_Landing_Zone_Requirements.instructions.md#azure-ai-search-requirements)
- [Terraform RBAC Implementation](../terraform/main.rbac.tf)
- [Bicep AI Search Module](../bicep/infra/main.bicep#L3740-L3757)
- [Azure AI Search RBAC Documentation](https://learn.microsoft.com/en-us/azure/search/search-security-rbac)
- [Azure Built-in Roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles)
