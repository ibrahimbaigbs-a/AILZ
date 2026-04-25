# Bot Service Workflow Validation Documentation

**Date:** November 18, 2025  
**Feature:** GitHub Actions Workflow Bot Service App ID Validation  
**Status:** ✅ IMPLEMENTED  
**Location:** `.github/workflows/deploy-ailz-terraform.yml`

---

## Overview

The GitHub Actions deployment workflow now includes **comprehensive Bot Service App ID validation** that runs BEFORE Terraform plan/apply. This validation provides an early fast-fail mechanism to catch App ID issues before Terraform execution, saving time and providing clear error messages.

## Validation Requirements

The workflow validation implements TWO critical checks:

1. **Requirement 1: App ID Existence** - Validates that the configured `msa_app_id` exists as a service principal in Microsoft Entra ID
2. **Requirement 2: Bot Service Conflict Detection** - Validates that the App ID is NOT already in use by an existing Azure Bot Service in the subscription

## When Validation Runs

**Trigger Conditions:**

- `TOGGLE_BOT_SERVICE == 'true'` (Bot Service deployment enabled in tfvars)
- Workflow action is `plan` OR `apply`
- Workflow step: "Validate Bot Service App ID (existence and conflict check)"
- **Runs AFTER:** Deployment toggles parsing step
- **Runs BEFORE:** Terraform plan/apply step

**Skipped When:**

- Bot Service toggle is disabled (`TOGGLE_BOT_SERVICE == 'false'`)
- No tfvars file provided
- No `msa_app_id` configured in tfvars
- Workflow action is other than `plan` or `apply`

---

## Implementation Details

### Step 1: Parse App ID from tfvars

```bash
# Extract msa_app_id using python-hcl2
BOT_APP_ID=$(python - <<'PYEOF'
import os
import hcl2

path = os.environ.get('TF_VAR_FILE_ABS')
try:
  with open(path, 'r', encoding='utf-8') as fp:
    data = hcl2.load(fp)

  bot_service = data.get('bot_service_definition') or {}
  app_id = bot_service.get('msa_app_id')

  if app_id:
    print(app_id)
except Exception:
  pass
PYEOF
)
```

**Why this approach:**

- Uses existing `python-hcl2` package already installed in workflow
- Safely handles missing or malformed tfvars files
- Extracts nested configuration: `bot_service_definition.msa_app_id`
- Gracefully returns empty if App ID not configured

---

### Step 2: Requirement 1 - Validate App ID Exists

```bash
# Query Microsoft Entra ID for service principal
SP_RESULT=$(az ad sp list --filter "appId eq '${BOT_APP_ID}'" --query '[].id' --output json 2>&1)
SP_EXIT_CODE=$?

# Check if query succeeded
if [ ${SP_EXIT_CODE} -ne 0 ]; then
  echo "❌ VALIDATION FAILED: Azure CLI query error"
  echo "   ${SP_RESULT}"
  exit 1
fi

# Count service principals found
SP_COUNT=$(echo "${SP_RESULT}" | jq '. | length' 2>/dev/null || echo "0")

# Fail if App ID doesn't exist
if [ "${SP_COUNT}" -eq 0 ]; then
  echo "❌ VALIDATION FAILED: App ID does not exist in tenant"
  # ... detailed error message and resolution steps ...
  exit 1
fi

# Success - App ID exists
SP_ID=$(echo "${SP_RESULT}" | jq -r '.[0]' 2>/dev/null)
echo "   ✅ App ID exists in tenant (Service Principal: ${SP_ID})"
```

**Validation Logic:**

1. **Azure CLI Query:** `az ad sp list --filter "appId eq '...'"` - OData filter for exact App ID match
2. **Error Handling:** Checks CLI exit code, fails if Azure query unsuccessful
3. **Result Parsing:** Uses `jq` to count service principals returned
4. **Existence Check:** Fails if zero service principals found (App ID missing)
5. **Success Path:** Extracts service principal ID and proceeds to conflict check

**Error Message (App ID Not Found):**

```
❌ VALIDATION FAILED: App ID does not exist in tenant

   The configured msa_app_id '12345678-1234-1234-1234-123456789012' does not exist as a service principal
   in the current Microsoft Entra ID tenant.

   Resolution Steps:
   1. Create app registration:
      az ad app create --display-name 'ai-lz-bot-app-<resource-group-name>' --sign-in-audience 'AzureADMyOrg'
   2. Create service principal:
      az ad sp create --id '12345678-1234-1234-1234-123456789012'
   3. Update tfvars with the correct App ID
   4. Re-run the workflow
```

---

### Step 3: Requirement 2 - Validate No Bot Service Conflict

```bash
# Query all bot services in subscription
BOT_SERVICES=$(az rest --method get \
  --url "https://management.azure.com/subscriptions/${ARM_SUBSCRIPTION_ID}/providers/Microsoft.BotService/botServices?api-version=2022-09-15" \
  --query "value[?properties.msaAppId=='${BOT_APP_ID}'].[name,id,properties.msaAppId]" \
  --output json 2>&1)
BOT_EXIT_CODE=$?

# Check if query succeeded
if [ ${BOT_EXIT_CODE} -ne 0 ]; then
  echo "⚠️  Could not query existing Bot Services (may not have permissions)"
  echo "   Proceeding with caution - Terraform will catch conflicts during apply"
else
  # Count bot services using this App ID
  BOT_COUNT=$(echo "${BOT_SERVICES}" | jq '. | length' 2>/dev/null || echo "0")

  # Fail if App ID is already in use
  if [ "${BOT_COUNT}" -gt 0 ]; then
    echo "❌ VALIDATION FAILED: App ID is already in use by existing Bot Service(s)"
    echo ""
    echo "   The App ID '${BOT_APP_ID}' is already registered to the following Bot Service(s):"
    echo "${BOT_SERVICES}" | jq -r '.[] | "   - Bot: \(.[0])\n     Resource ID: \(.[1])"' 2>/dev/null || echo "${BOT_SERVICES}"
    # ... detailed resolution steps ...
    exit 1
  fi

  echo "   ✅ App ID is available (not in use by any existing Bot Service)"
fi
```

**Validation Logic:**

1. **Azure REST API:** `GET /subscriptions/.../Microsoft.BotService/botServices?api-version=2022-09-15`
2. **JMESPath Filter:** `value[?properties.msaAppId=='${BOT_APP_ID}']` - filters by exact App ID match
3. **Result Format:** Returns `[name, id, properties.msaAppId]` for each conflicting bot
4. **Error Handling:** If query fails (permissions), warns but continues (Terraform will catch conflicts)
5. **Conflict Check:** Fails if any bot services found using the same App ID
6. **Success Path:** No conflicts found, App ID is available for new bot

**Error Message (App ID Conflict):**

```
❌ VALIDATION FAILED: App ID is already in use by existing Bot Service(s)

   The App ID '12345678-1234-1234-1234-123456789012' is already registered to the following Bot Service(s):
   - Bot: existing-bot-dev
     Resource ID: /subscriptions/abc123.../resourceGroups/rg-dev/providers/Microsoft.BotService/botServices/existing-bot-dev

   Resolution Steps:
   1. If you intend to use the existing bot, update your tfvars:
      bot_service_definition.existing_resource_id = "/subscriptions/abc123.../resourceGroups/rg-dev/providers/Microsoft.BotService/botServices/existing-bot-dev"
      bot_service_definition.deploy = false

   2. If you need a new bot, create a new App ID:
      az ad app create --display-name 'ai-lz-bot-app-new' --sign-in-audience 'AzureADMyOrg'
      az ad sp create --id '<new-app-id>'
      # Update tfvars with new App ID
```

---

## Validation Flow Diagram

```
┌──────────────────────────────────────────────────────────────────┐
│            GitHub Actions Workflow Validation Flow               │
├──────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ Step: Parse Deployment Toggles                          │    │
│  │ → Sets TOGGLE_BOT_SERVICE env variable                  │    │
│  └─────────────────────────────────────────────────────────┘    │
│                           ↓                                      │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ Step: Validate Bot Service App ID                       │    │
│  │ Condition: TOGGLE_BOT_SERVICE == 'true'                 │    │
│  └─────────────────────────────────────────────────────────┘    │
│                           ↓                                      │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ Check 1: Parse msa_app_id from tfvars                   │    │
│  │ → Uses python-hcl2 to extract App ID                    │    │
│  └─────────────────────────────────────────────────────────┘    │
│                           ↓                                      │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ Check 2: Validate App ID Exists                         │    │
│  │ → Query: az ad sp list --filter "appId eq '...'"        │    │
│  │ → FAIL if SP_COUNT == 0 (App ID not found)              │    │
│  │ → SUCCESS if SP_COUNT > 0 (App ID exists)               │    │
│  └─────────────────────────────────────────────────────────┘    │
│                           ↓                                      │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ Check 3: Validate No Bot Service Conflict               │    │
│  │ → Query: az rest GET /botServices?api-version=2022-09-15│    │
│  │ → Filter: properties.msaAppId == '...'                  │    │
│  │ → FAIL if BOT_COUNT > 0 (App ID in use)                 │    │
│  │ → SUCCESS if BOT_COUNT == 0 (App ID available)          │    │
│  └─────────────────────────────────────────────────────────┘    │
│                           ↓                                      │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ Validation Complete ✅                                   │    │
│  │ → Proceed to Terraform Plan/Apply                       │    │
│  └─────────────────────────────────────────────────────────┘    │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
```

---

## Permissions Required

The validation requires the following Azure permissions:

### Microsoft Entra ID (Azure AD)

- **Permission:** `Directory.Read.All` (or equivalent)
- **Used For:** Query service principals by App ID
- **Azure CLI Command:** `az ad sp list --filter "..."`
- **Granted Via:** User/service principal running the workflow must have read access to directory

### Azure Bot Service

- **Permission:** `Microsoft.BotService/botServices/read` (Reader role on subscription)
- **Used For:** List bot services and filter by msaAppId
- **Azure REST API:** `GET /subscriptions/.../providers/Microsoft.BotService/botServices`
- **Granted Via:** Azure role assignment (Reader, Contributor, or custom role)

**Note:** If Bot Service permissions are missing, validation warns but continues. Terraform will catch conflicts during apply.

---

## Success vs. Failure Scenarios

### ✅ Success Scenario

```
🔍 Validating Bot Service App ID configuration...
📋 Validating App ID: 12345678-1234-1234-1234-123456789012
   → Checking if App ID exists in Microsoft Entra ID...
   ✅ App ID exists in tenant (Service Principal: abcdef12-3456-7890-abcd-ef1234567890)
   → Checking if App ID is already in use by existing Bot Service...
   ✅ App ID is available (not in use by any existing Bot Service)

✅ Bot Service App ID validation passed
```

**Result:** Workflow continues to Terraform plan/apply step

---

### ❌ Failure Scenario 1: App ID Not Found

```
🔍 Validating Bot Service App ID configuration...
📋 Validating App ID: 12345678-1234-1234-1234-123456789012
   → Checking if App ID exists in Microsoft Entra ID...
❌ VALIDATION FAILED: App ID does not exist in tenant

   The configured msa_app_id '12345678-1234-1234-1234-123456789012' does not exist as a service principal
   in the current Microsoft Entra ID tenant.

   Resolution Steps:
   1. Create app registration:
      az ad app create --display-name 'ai-lz-bot-app-dev' --sign-in-audience 'AzureADMyOrg'
   2. Create service principal:
      az ad sp create --id '12345678-1234-1234-1234-123456789012'
   3. Update tfvars with the correct App ID
   4. Re-run the workflow
```

**Result:** Workflow FAILS with exit code 1, Terraform does not execute

---

### ❌ Failure Scenario 2: App ID Conflict

```
🔍 Validating Bot Service App ID configuration...
📋 Validating App ID: 12345678-1234-1234-1234-123456789012
   → Checking if App ID exists in Microsoft Entra ID...
   ✅ App ID exists in tenant (Service Principal: abcdef12-3456-7890-abcd-ef1234567890)
   → Checking if App ID is already in use by existing Bot Service...
❌ VALIDATION FAILED: App ID is already in use by existing Bot Service(s)

   The App ID '12345678-1234-1234-1234-123456789012' is already registered to the following Bot Service(s):
   - Bot: existing-bot-dev
     Resource ID: /subscriptions/abc123.../resourceGroups/rg-dev/providers/Microsoft.BotService/botServices/existing-bot-dev

   Resolution Steps:
   1. If you intend to use the existing bot, update your tfvars:
      bot_service_definition.existing_resource_id = "/subscriptions/abc123.../resourceGroups/rg-dev/providers/Microsoft.BotService/botServices/existing-bot-dev"
      bot_service_definition.deploy = false

   2. If you need a new bot, create a new App ID:
      az ad app create --display-name 'ai-lz-bot-app-new' --sign-in-audience 'AzureADMyOrg'
      az ad sp create --id '<new-app-id>'
      # Update tfvars with new App ID
```

**Result:** Workflow FAILS with exit code 1, Terraform does not execute

---

## Comparison with Terraform Validation

### Workflow Validation (Layer 1)

- **Scope:** CI/CD pipelines only
- **When:** Before Terraform plan/apply
- **Checks:** App ID exists + Bot Service conflict
- **Benefit:** Fast-fail, saves Terraform execution time
- **Limitation:** Does not run for local development

### Terraform Validation (Layer 2)

- **Scope:** Local development + CI/CD
- **When:** During Terraform plan/apply
- **Checks:** App ID exists only
- **Benefit:** Works everywhere (local + CI/CD)
- **Limitation:** Runs after workflow parsing (slower fail)

**Combined Coverage:**

- Local development: Terraform validation catches App ID existence issues
- CI/CD deployment: Workflow validation catches both existence AND conflicts early
- Belt-and-suspenders approach ensures comprehensive coverage

---

## Troubleshooting

### Issue: "Could not query existing Bot Services"

**Cause:** Missing permissions to read Bot Service resources

**Resolution:**

1. Verify service principal/user has `Reader` role on subscription
2. Verify Microsoft.BotService resource provider is registered
3. Check Azure RBAC assignments: `az role assignment list --assignee <sp-id>`

**Impact:** Validation warns but continues. Terraform will catch conflicts during apply.

---

### Issue: "No tfvars file found"

**Cause:** `TF_VAR_FILE_ABS` environment variable not set or file missing

**Resolution:**

1. Verify workflow input `tfvars_file` is provided
2. Check "Resolve tfvars file path" step completed successfully
3. Verify tfvars file exists in repository

**Impact:** Validation skips gracefully. Manual verification required.

---

### Issue: "No Bot Service App ID configured"

**Cause:** `bot_service_definition.msa_app_id` not set in tfvars

**Resolution:**

1. Update tfvars file with `msa_app_id` value
2. Create app registration first (see Quick Start guide)
3. Ensure tfvars syntax is correct (valid HCL2)

**Impact:** Validation skips gracefully. Terraform will fail later if Bot Service deployment enabled.

---

## References

- **Implementation File:** `.github/workflows/deploy-ailz-terraform.yml` (lines 473-590)
- **Related Documentation:** `BOT_SERVICE_AUTOMATION_IMPLEMENTATION_PLAN.md`
- **Terraform Validation:** `ai-landing-zone/terraform/main.bot_app_id_validation.tf`
- **PowerShell Script:** `ai-landing-zone/terraform/scripts/validate-bot-app-id.ps1`
- **Azure Bot Service API:** https://learn.microsoft.com/en-us/rest/api/botservice/
- **Microsoft Entra App Registrations:** https://learn.microsoft.com/en-us/entra/identity-platform/quickstart-register-app
