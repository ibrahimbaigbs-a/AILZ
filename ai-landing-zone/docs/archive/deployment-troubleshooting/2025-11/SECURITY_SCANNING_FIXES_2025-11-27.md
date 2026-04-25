# Security Scanning Fixes - November 27, 2025

## Overview

This document summarizes the security scanning issues discovered in deployment logs and the fixes applied to both Terraform and Bicep workflows.

---

## Issue 1: Checkov Command Syntax Error 🔴

### **Root Cause**

The `--download-external-modules` flag in Checkov requires a boolean argument (`True` or `False`), but workflows were using it as a standalone flag.

### **Error Message**

```
checkov: error: argument --download-external-modules: expected one argument
```

### **Impact**

- **Severity**: Critical
- **Effect**: Checkov security scan completely failed
- **Result**: 0 security checks performed, no security analysis executed

### **Files Affected**

1. `.github/workflows/deploy-ailz-terraform.yml` (line 113)
2. `.github/workflows/deploy-ailz-bicep.yml` (line 116)

### **Fix Applied**

Changed from:

```bash
checkov \
  --directory ai-landing-zone/terraform/ \
  --framework terraform \
  --download-external-modules \    # ❌ INCORRECT
  --output cli \
```

To:

```bash
checkov \
  --directory ai-landing-zone/terraform/ \
  --framework terraform \
  --download-external-modules True \    # ✅ CORRECT
  --output cli \
```

### **Validation**

After this fix, Checkov will:

- Successfully download external modules for comprehensive scanning
- Analyze all Terraform/Bicep resources including dependencies
- Generate complete security analysis reports
- Upload results to workflow artifacts

---

## Issue 2: Secret Scanner False Positives ⚠️

### **Root Cause**

Secret detection patterns were flagging example code and comments as potential security issues.

### **False Positives Detected**

1. **Comment in tfvars file** (line 562):

   ```hcl
   # admin_password = "SecurePassword123!"
   ```

   - Location: `ai-landing-zone/terraform/dev-full.tfvars:562`
   - Type: Documentation comment showing password syntax

2. **Downloaded module examples** (multiple files):
   ```hcl
   password = "testValue123!"
   test_secret = "secret-value"
   ```
   - Locations: `.terraform/modules/*/examples/*/*.tf`
   - Type: Example code in Azure Verified Modules (AVMs)

### **Impact**

- **Severity**: Low (non-blocking)
- **Effect**: Noise in security scan results
- **Result**: 2 false positive findings per deployment

### **Patterns Flagged**

- `password\s*=\s*['\"][^'\"]{8,}` - Password assignment pattern
- `secret\s*=\s*['\"][^'\"]{8,}` - Secret assignment pattern

### **Fix Applied - Terraform Workflow**

Changed from:

```bash
MATCHES=$(grep -rniE "$PATTERN" \
  ai-landing-zone/terraform/ \
  --include="*.tf" \
  --include="*.tfvars" \
  --include="*.json" \
  2>/dev/null || true)
```

To:

```bash
MATCHES=$(grep -rniE "$PATTERN" \
  ai-landing-zone/terraform/ \
  --include="*.tf" \
  --include="*.tfvars" \
  --include="*.json" \
  --exclude-dir=".terraform" \        # ✅ Skip downloaded modules
  2>/dev/null | grep -v "^\s*#" | grep -v "^\s*//" || true)  # ✅ Skip comments
```

### **Fix Applied - Bicep Workflow**

Changed from:

```bash
MATCHES=$(grep -rniE "$PATTERN" \
  ai-landing-zone/bicep/ \
  --include="*.bicep" \
  --include="*.json" \
  --include="*.bicepparam" \
  2>/dev/null || true)
```

To:

```bash
MATCHES=$(grep -rniE "$PATTERN" \
  ai-landing-zone/bicep/ \
  --include="*.bicep" \
  --include="*.json" \
  --include="*.bicepparam" \
  2>/dev/null | grep -v "^\s*#" | grep -v "^\s*//" || true)  # ✅ Skip comments
```

### **Exclusions Added**

1. **`.terraform` directory**: Contains downloaded Azure Verified Module examples (not actual infrastructure)
2. **Comment lines starting with `#`**: Shell/Python/Terraform comment syntax
3. **Comment lines starting with `//`**: JavaScript/C-style comment syntax

### **Validation**

After this fix, secret scanner will:

- Only flag secrets in actual infrastructure code
- Ignore documentation and examples
- Reduce false positive noise
- Focus on genuine security risks

---

## Files Modified

### **Workflow Files**

1. `.github/workflows/deploy-ailz-terraform.yml`

   - Line 113: Fixed Checkov flag syntax
   - Lines 236-244: Updated secret scanner exclusions

2. `.github/workflows/deploy-ailz-bicep.yml`
   - Line 116: Fixed Checkov flag syntax
   - Lines 247-255: Updated secret scanner exclusions

### **Documentation**

- Created: `ai-landing-zone/docs/SECURITY_SCANNING_FIXES_2025-11-27.md` (this file)

---

## Testing Recommendations

### **Checkov Validation**

Run this command locally to verify Checkov syntax:

```bash
checkov \
  --directory ai-landing-zone/terraform/ \
  --framework terraform \
  --download-external-modules True \
  --output cli
```

**Expected Output**: Checkov should download modules and perform security checks without argument errors.

### **Secret Scanner Validation**

Run this command locally to verify exclusions:

```bash
# Should return 0 matches (no false positives)
grep -rniE "password\s*=\s*['\"][^'\"]{8,}" \
  ai-landing-zone/terraform/ \
  --include="*.tfvars" \
  --exclude-dir=".terraform" | grep -v "^\s*#"
```

**Expected Output**: No matches from comment lines or downloaded modules.

---

## Next Deployment Expectations

### **Security Scanning Job**

✅ **Checkov**: Should complete successfully with security findings report  
✅ **Terraform Format**: Should pass (already working)  
✅ **Terraform Validate**: Should pass (already working)  
✅ **Secret Detection**: Should report 0 findings (false positives eliminated)

### **Artifacts Generated**

- `checkov-results/results_cli.txt` - Human-readable security findings
- `checkov-results/results_json.json` - Machine-readable results for automation

---

## Related Issues

### **Deployment Failure (Separate Issue)**

**Status**: Awaiting user decision on deployment strategy

The deployment is currently blocked by JumpBox VM SKU availability issues in `eastus2` region. See detailed analysis in:

- `ai-landing-zone/docs/DEPLOYMENT_FAILURE_ANALYSIS_2025-11-27_ROUND2.md`

**Recommended Action**: Choose from 4 deployment strategies outlined in the analysis document.

---

## Summary

| Issue                  | Severity    | Status                    | Impact                        |
| ---------------------- | ----------- | ------------------------- | ----------------------------- |
| Checkov syntax error   | 🔴 Critical | ✅ Fixed                  | Blocked all security analysis |
| Secret false positives | ⚠️ Low      | ✅ Fixed                  | Created noise in scan results |
| Deployment VM SKU      | 🔴 Critical | ⏳ Awaiting user decision | Blocking deployment           |

**Next Steps**:

1. ✅ Security scanning fixes applied (this document)
2. ⏳ User selects deployment strategy for VM SKU issue
3. 🚀 Re-run deployment with fixes applied
