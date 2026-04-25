# Terraform External Data Source Exit Code Fix

**Date:** 2025-06-01  
**Commit:** 787e9d3  
**Issue:** PowerShell validation script causing Terraform external data source failure  
**Status:** ✅ RESOLVED

---

## Problem Description

The Bot Service App ID validation script (`validate-bot-app-id.ps1`) was exiting with code 1 on errors, causing Terraform's external data source to fail without capturing JSON output.

### Error Encountered

```
Error: External Program Execution Failed

with data.external.bot_app_id_validation[0],
on main.bot_app_id_validation.tf line 39, in data "external" "bot_app_id_validation":

program = ["pwsh", "-File", "${path.module}/scripts/validate-bot-app-id.ps1", "-AppId", local.bot_app_id_to_validate]

Program: /usr/bin/pwsh
State: exit status 1

The program was executed, however it returned no additional error messaging.
```

### Root Cause

Terraform's `external` data source has a strict requirement:

> **The external program must ALWAYS exit with code 0**, even when reporting errors.
> Errors must be communicated through JSON output fields, not via exit codes.

The original script was using `exit 1` for error conditions, which caused Terraform to:

1. Detect the non-zero exit code
2. Immediately fail without parsing stdout
3. Display "no additional error messaging" to the user

This violated the contract of Terraform's external data source provider.

---

## Solution Implemented

### Changes Made

#### 1. PowerShell Script Exit Behavior (`validate-bot-app-id.ps1`)

**Before:**

```powershell
if (-not (Test-AzureCli)) {
    Write-JsonOutput -Exists $false -AppIdValue $AppId -ErrorMessage "Azure CLI not available"
    exit 1  # ❌ Breaks Terraform external data source
}
```

**After:**

```powershell
if (-not (Test-AzureCli)) {
    Write-JsonOutput -Exists $false -AppIdValue $AppId -ErrorMessage "Azure CLI not available"
    exit 0  # ✅ Always exit 0 - errors communicated via JSON
}
```

All exit points updated:

- Azure CLI availability check → `exit 0`
- Azure CLI authentication check → `exit 0`
- Azure CLI query failure → `exit 0`
- JSON parse errors → `exit 0`
- Unexpected errors (catch-all) → `exit 0`

#### 2. Terraform Validation Logic (`main.bot_app_id_validation.tf`)

Enhanced error detection to distinguish between:

1. **Validation Errors** (e.g., Azure CLI not authenticated)
2. **App ID Not Found** (App ID doesn't exist in tenant)

**New Error Detection:**

```hcl
locals {
  # Check if validation encountered an error
  bot_app_id_validation_has_error = local.bot_app_id_validation_should_run ? (
    try(data.external.bot_app_id_validation[0].result.error != "", false)
  ) : false

  # App ID existence check
  bot_app_id_validation_exists = local.bot_app_id_validation_should_run ? (
    try(data.external.bot_app_id_validation[0].result.exists == "true", false)
  ) : true
}
```

**Improved Precondition:**

```hcl
resource "terraform_data" "bot_app_id_validation" {
  lifecycle {
    precondition {
      # Block deployment if EITHER validation error OR App ID doesn't exist
      condition     = !local.bot_app_id_validation_has_error && local.bot_app_id_validation_exists
      error_message = local.bot_app_id_validation_error_message
    }
  }
}
```

**Error Messages:**

- **Validation Error:** Displays script error (e.g., "Not authenticated to Azure CLI")
- **App ID Not Found:** Displays comprehensive remediation steps with Azure Portal, Azure CLI, and PowerShell options

---

## JSON Output Contract

The validation script outputs JSON in this format:

### Success (App ID Exists)

```json
{
  "exists": "true",
  "app_id": "4103aadb-6967-4da9-8559-fe5ba1fb4f93",
  "error": ""
}
```

### Success (App ID Does Not Exist)

```json
{
  "exists": "false",
  "app_id": "4103aadb-6967-4da9-8559-fe5ba1fb4f93",
  "error": ""
}
```

### Validation Error (e.g., Not Authenticated)

```json
{
  "exists": "false",
  "app_id": "4103aadb-6967-4da9-8559-fe5ba1fb4f93",
  "error": "Not authenticated to Azure CLI. Run 'az login' to authenticate."
}
```

**All scenarios exit with code 0**, ensuring Terraform can parse the JSON and make decisions based on the data.

---

## Testing Strategy

### Local Testing

1. **Test with valid App ID:**

   ```bash
   pwsh -File scripts/validate-bot-app-id.ps1 -AppId "4103aadb-6967-4da9-8559-fe5ba1fb4f93"
   echo $LASTEXITCODE  # Should be 0
   ```

2. **Test without Azure CLI:**

   ```bash
   # Temporarily rename az command
   pwsh -File scripts/validate-bot-app-id.ps1 -AppId "test-guid"
   # Should exit 0 with error in JSON
   ```

3. **Test without authentication:**
   ```bash
   az logout
   pwsh -File scripts/validate-bot-app-id.ps1 -AppId "test-guid"
   # Should exit 0 with error in JSON
   az login
   ```

### CI/CD Testing

1. **Terraform Plan with Bot Service enabled:**

   - Workflow runs validation step first (bash + Azure CLI)
   - Terraform runs validation during plan (PowerShell + external data source)
   - Both layers should pass with valid App ID

2. **Expected Behavior:**
   - Valid App ID → Plan succeeds
   - Invalid App ID → Plan fails with clear error message
   - Azure CLI not authenticated → Plan fails with authentication error

---

## Documentation Updates

Updated script header documentation:

```powershell
.NOTES
    Exit Codes:
    - 0: Always (success or validation failure - results returned in JSON)
    - Script NEVER exits non-zero (Terraform external data source requirement)
```

---

## Benefits

1. ✅ **Terraform Compatibility:** Adheres to external data source requirements
2. ✅ **Clear Error Messages:** Users see meaningful errors instead of "no additional error messaging"
3. ✅ **Graceful Degradation:** Handles missing Azure CLI, authentication issues gracefully
4. ✅ **CI/CD Reliability:** Works consistently in GitHub Actions Linux environment
5. ✅ **Dual-Layer Validation:** Workflow validation + Terraform validation both functional

---

## Related Files

- `ai-landing-zone/terraform/scripts/validate-bot-app-id.ps1` - Validation script
- `ai-landing-zone/terraform/main.bot_app_id_validation.tf` - Terraform validation logic
- `.github/workflows/deploy-ailz-terraform.yml` - GitHub Actions workflow validation
- `ai-landing-zone/docs/BOT_SERVICE_WORKFLOW_VALIDATION_IMPLEMENTATION.md` - Workflow validation docs

---

## Lessons Learned

### Terraform External Data Source Requirements

1. **Exit Code 0 is Mandatory:** Non-zero exit codes cause immediate failure
2. **JSON Output Required:** Must output valid JSON to stdout before exit
3. **Error Field Convention:** Use dedicated error field for validation errors
4. **Output Buffering:** Ensure stdout is flushed before exit (PowerShell handles this automatically)

### Best Practices for External Scripts

1. **Always exit 0** in external data source scripts
2. **Communicate errors via JSON fields**, not exit codes
3. **Test in target environment** (Linux for GitHub Actions)
4. **Provide clear error messages** with remediation steps
5. **Document exit code behavior** in script headers

---

## Verification

Run the following to verify the fix:

```bash
cd ai-landing-zone/terraform
terraform init
terraform plan -var-file=dev-full.tfvars
```

Expected outcomes:

- ✅ External data source executes successfully
- ✅ If App ID is invalid, clear error message with remediation steps
- ✅ If Azure CLI not authenticated, clear authentication error
- ✅ If App ID is valid, plan proceeds to next validation steps

---

**Fix Status:** ✅ Complete and Committed (787e9d3)  
**Next Steps:** Monitor CI/CD deployment for successful validation execution
