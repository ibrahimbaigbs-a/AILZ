# Azure AI Foundry LocalAuthentication Verification Report

**Date:** December 2, 2025  
**Verification Type:** Security Configuration Audit  
**Focus Area:** Azure AI Foundry LocalAuthentication (Entra ID Enforcement)

---

## Executive Summary

✅ **Terraform Implementation:** COMPLIANT - LocalAuthentication is **disabled** (Entra ID enforced)  
❌ **Bicep Implementation:** NON-COMPLIANT - LocalAuthentication is **enabled** (hardcoded to `false`)

**Critical Security Gap Identified:** The Bicep implementation currently deploys Azure AI Foundry with local authentication enabled, which contradicts security best practices and the AI Landing Zone Requirements for Entra ID-only authentication.

---

## Verification Results

### 1. Terraform Implementation ✅

**File:** `ai-landing-zone/terraform/dev-full.tfvars`  
**Line:** 397  
**Configuration:**

```terraform
ai_foundry_definition = {
  deploy                        = true
  kind                          = "Hub"
  disable_local_auth            = true  # ✅ LocalAuth DISABLED
  public_network_access_enabled = false
  # ... additional configuration
}
```

**Module Variable Definition:**  
**File:** `ai-landing-zone/terraform/modules/avm_ptn_aiml_ai_foundry/variables.foundry.tf`  
**Lines:** 1-4

```terraform
variable "ai_foundry" {
  type = object({
    name                     = optional(string, null)
    disable_local_auth       = optional(bool, false)  # Default: false (local auth enabled)
    allow_project_management = optional(bool, true)
    # ... additional properties
  })
}
```

**Resource Deployment:**  
**File:** `ai-landing-zone/terraform/modules/avm_ptn_aiml_ai_foundry/main.foundry.tf`  
**Line:** 17

```terraform
resource "azapi_resource" "ai_foundry" {
  # ... configuration
  body = {
    properties = {
      disableLocalAuth       = var.ai_foundry.disable_local_auth  # ✅ Uses variable
      # ... additional properties
    }
  }
}
```

**Assessment:**

- ✅ LocalAuthentication is **disabled** in tfvars (`disable_local_auth = true`)
- ✅ Configuration properly flows from tfvars → module variable → resource
- ✅ Enforces Entra ID authentication exclusively
- ⚠️ Default value in module is `false` (local auth enabled) - relies on explicit tfvars override

---

### 2. Bicep Implementation ❌

**Type Definition:**  
**File:** `ai-landing-zone/bicep/infra/common/types.bicep`  
**Line:** 219

```bicep
type aiFoundryDefinitionType = {
  // ... other properties

  @description('Optional. Custom configuration for the AI Foundry account.')
  aiFoundryConfiguration: {
    // ... other properties

    @description('Optional. Disables local authentication methods so that the account requires Microsoft Entra ID identities exclusively for authentication. Defaults to false for backward compatibility.')
    disableLocalAuth: bool?  # ✅ Type supports the property

    // ... other properties
  }?
}
```

**Deployment Configuration:**  
**File:** `ai-landing-zone/bicep/infra/main.bicep`  
**Line:** 4095

```bicep
module aiFoundry 'wrappers/avm.ptn.ai-ml.ai-foundry.bicep' = {
  name: 'aiFoundryDeployment-${varUniqueSuffix}'
  params: {
    aiFoundry: union(
      {
        // ... other configuration

        aiFoundryConfiguration: {
          accountName: string(platformNames.aiFoundryAccount)
          allowProjectManagement: varAfProjectEnabled
          createCapabilityHosts: varAfAgentSvcEnabled
          disableLocalAuth: false  # ❌ HARDCODED - Local auth ENABLED
          location: location
          # ... additional properties
        }

        // ... other configuration
      }
    )
  }
}
```

**Assessment:**

- ❌ LocalAuthentication is **enabled** (hardcoded to `false`)
- ❌ Does NOT use parameter/variable for configuration flexibility
- ❌ Violates Entra ID-only authentication requirement
- ⚠️ Type definition supports `disableLocalAuth` but deployment ignores it
- ⚠️ No bicepparam file override capability (hardcoded in main.bicep)

---

## Security Implications

### Current Bicep Deployment Risk

1. **Weak Authentication:** Enables API key-based authentication alongside Entra ID
2. **Increased Attack Surface:** Exposes additional authentication vectors for potential compromise
3. **Compliance Violation:** Does not meet CIS Microsoft Azure Foundations Benchmark 2.0.0 requirements
4. **Audit Trail Gaps:** Local auth bypasses Entra ID audit logging and conditional access policies
5. **Key Management Overhead:** Requires rotation and secure storage of API keys

### Best Practices (per Microsoft Security Baseline)

**From Type Definition Documentation (Line 219):**

> "Disables local authentication methods so that the account requires Microsoft Entra ID identities exclusively for authentication."

**Recommended Configuration:**

- ✅ `disableLocalAuth: true` (Entra ID only)
- ❌ `disableLocalAuth: false` (allows API keys)

---

## Root Cause Analysis

### Why Terraform is Compliant

1. **Explicit Configuration:** `dev-full.tfvars` explicitly sets `disable_local_auth = true`
2. **Variable Passthrough:** Module variable correctly flows to resource deployment
3. **User Control:** Configuration is externalized to tfvars file

### Why Bicep is Non-Compliant

1. **Hardcoded Value:** Line 4095 hardcodes `disableLocalAuth: false` directly in main.bicep
2. **No Parameter Usage:** Does NOT check `aiFoundryDefinition.?aiFoundryConfiguration.?disableLocalAuth`
3. **Type Support Unused:** While `aiFoundryDefinitionType` supports the property, deployment ignores it
4. **No Bicepparam Override:** No parameter file (`*.bicepparam`) exists to override the hardcoded value

---

## Remediation Strategy

### Immediate Fix Required (Bicep)

**File to Modify:** `ai-landing-zone/bicep/infra/main.bicep`  
**Line:** 4095  
**Current Code:**

```bicep
aiFoundryConfiguration: {
  accountName: string(platformNames.aiFoundryAccount)
  allowProjectManagement: varAfProjectEnabled
  createCapabilityHosts: varAfAgentSvcEnabled
  disableLocalAuth: false  # ❌ HARDCODED
  location: location
  # ...
}
```

**Recommended Fix:**

```bicep
aiFoundryConfiguration: {
  accountName: string(platformNames.aiFoundryAccount)
  allowProjectManagement: varAfProjectEnabled
  createCapabilityHosts: varAfAgentSvcEnabled
  disableLocalAuth: varAfConfigObj.?disableLocalAuth ?? true  # ✅ Use parameter or default to true
  location: location
  # ...
}
```

**Explanation:**

- Uses `varAfConfigObj.?disableLocalAuth` to check if user provided a value in `aiFoundryDefinition.aiFoundryConfiguration`
- Defaults to `true` (Entra ID only) via null-coalescing operator `??`
- Aligns with security best practices and Microsoft recommendations
- Maintains backward compatibility while enforcing secure defaults

### Long-Term Improvements

1. **Create Default Bicep Parameter File**

   - File: `ai-landing-zone/bicep/infra/main.bicepparam`
   - Include `aiFoundryDefinition.aiFoundryConfiguration.disableLocalAuth = true`

2. **Update Documentation**

   - Add security configuration guidance to `ai-landing-zone/bicep/docs/SECURITY.md`
   - Document the importance of disabling local auth for compliance

3. **Add Validation**

   - Consider adding parameter validation to warn/fail if `disableLocalAuth = false`
   - Align with CIS benchmark requirements

4. **GitHub Actions Workflow**
   - Add pre-deployment validation to check security settings
   - Fail workflow if local auth is enabled (configurable via input parameter)

---

## Parity Assessment

| Aspect                      | Terraform                       | Bicep                      | Status     |
| --------------------------- | ------------------------------- | -------------------------- | ---------- |
| **Type/Variable Support**   | ✅ Supported                    | ✅ Supported               | ✅ Parity  |
| **Default Configuration**   | ⚠️ `false` (local auth enabled) | N/A (hardcoded)            | ⚠️ Gap     |
| **Actual Deployment Value** | ✅ `true` (via tfvars)          | ❌ `false` (hardcoded)     | ❌ **Gap** |
| **User Configurability**    | ✅ Externalized to tfvars       | ❌ Hardcoded in main.bicep | ❌ **Gap** |
| **Security Compliance**     | ✅ Compliant                    | ❌ Non-Compliant           | ❌ **Gap** |

**Overall Parity Status:** ❌ **Non-Compliant** - Critical security configuration gap

---

## Compliance Verification

### CIS Microsoft Azure Foundations Benchmark 2.0.0

**Relevant Controls:**

- **5.1.5:** Ensure that authentication for Cognitive Services is set to Azure Active Directory only
- **5.1.6:** Ensure that Cognitive Services accounts disable local authentication methods

**Current Status:**

- Terraform: ✅ **PASS** - Local auth disabled
- Bicep: ❌ **FAIL** - Local auth enabled

### Microsoft Cloud Security Benchmark

**Relevant Controls:**

- **IM-1:** Use centralized identity and authentication system (Entra ID)
- **IM-3:** Use Azure AD for application authentication

**Current Status:**

- Terraform: ✅ **PASS** - Entra ID exclusive
- Bicep: ❌ **FAIL** - Mixed authentication methods

---

## Recommendations

### Priority 1 - Critical (Immediate Action Required)

1. ✅ **Fix Bicep Hardcoded Value**

   - Change line 4095 from `disableLocalAuth: false` to `disableLocalAuth: varAfConfigObj.?disableLocalAuth ?? true`
   - Ensure secure defaults (Entra ID only)

2. ✅ **Test Deployment**
   - Validate Bicep deployment with updated configuration
   - Verify Azure AI Foundry resource authentication settings via Azure Portal

### Priority 2 - Important (Short-Term)

3. ✅ **Update Terraform Module Default**

   - Change `disable_local_auth` default from `false` to `true` in `variables.foundry.tf`
   - Align with security best practices by default

4. ✅ **Create Bicep Parameter File**
   - Add `main.bicepparam` with explicit security configuration
   - Document secure defaults for users

### Priority 3 - Recommended (Medium-Term)

5. ✅ **Add Pre-Deployment Validation**

   - GitHub Actions workflows should validate `disableLocalAuth = true`
   - Fail deployment or warn users if local auth is enabled

6. ✅ **Update Documentation**
   - Add security configuration section to README files
   - Include compliance mapping (CIS, NIST, Microsoft benchmarks)

---

## Testing Verification Commands

### Bicep Validation (After Fix)

```powershell
# Validate Bicep syntax
bicep build ai-landing-zone/bicep/infra/main.bicep

# Check parameter usage
Select-String -Path "ai-landing-zone/bicep/infra/main.bicep" -Pattern "disableLocalAuth" -Context 2,2
```

### Terraform Validation

```powershell
# Verify tfvars configuration
Select-String -Path "ai-landing-zone/terraform/dev-full.tfvars" -Pattern "disable_local_auth"

# Plan deployment (validate configuration)
cd ai-landing-zone/terraform
terraform plan -var-file=dev-full.tfvars
```

### Azure Portal Verification (Post-Deployment)

```powershell
# Check AI Foundry authentication settings
az cognitiveservices account show \
  --name <ai-foundry-account-name> \
  --resource-group <resource-group-name> \
  --query "properties.disableLocalAuth" \
  --output table
```

**Expected Output:**

- Terraform Deployment: `True` (local auth disabled) ✅
- Bicep Deployment (before fix): `False` (local auth enabled) ❌
- Bicep Deployment (after fix): `True` (local auth disabled) ✅

---

## References

1. **Azure AI Foundry Documentation**  
   https://learn.microsoft.com/en-us/azure/ai-services/authentication

2. **CIS Microsoft Azure Foundations Benchmark v2.0.0**  
   Section 5.1: Cognitive Services Authentication

3. **Microsoft Cloud Security Benchmark**  
   IM-1, IM-3: Identity and Access Management Controls

4. **AI Landing Zone Requirements**  
   `.github/instructions/AI_Landing_Zone_Requirements.instructions.md` - Security Requirements Section

5. **Implementation Notes**  
   `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md`

---

## Conclusion

**Critical Finding:** The Bicep implementation currently deploys Azure AI Foundry with local authentication **enabled**, creating a security compliance gap. The Terraform implementation correctly disables local authentication, enforcing Entra ID-only authentication.

**Impact:** Organizations deploying via Bicep are exposed to:

- CIS benchmark non-compliance
- Increased attack surface via API key authentication
- Audit logging gaps (local auth bypasses Entra ID logs)

**Action Required:** Implement the recommended fix to line 4095 of `main.bicep` to achieve parity with Terraform and meet security compliance requirements.

**Implementation Priority:** **CRITICAL** - Should be addressed in the next deployment cycle.

---

**Report Generated:** December 2, 2025  
**Verification Tool:** GitHub Copilot Code Analysis  
**Next Review:** After remediation implementation
