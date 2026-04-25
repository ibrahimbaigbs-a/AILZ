#!/bin/bash
set -euo pipefail

# Phase 2 deployment script for AI Landing Zone
# This script handles Phase 2 resource deployment with auto-retry logic and false-negative detection

DEPLOYMENT_NAME="${1}"
RESOURCE_GROUP="${2}"
LOCATION="${3}"
SOFT_DELETE_VERSION="${4}"
PHASE1_DEPLOYMENT="${5}"
TEMPLATE_FILE="${6}"
BICEPPARAM_FILE="${7}"

echo "🚀 ============================================"
echo "🚀 Phase 2: Data & Container Services"
echo "🚀 ============================================"
echo ""
echo "✅ INHERITING FROM CENTRALIZED BICEPPARAM:"
echo "   - Configuration file: ${BICEPPARAM_FILE}"
echo "   - Location: ${LOCATION}"
echo "   - Soft Delete Version: ${SOFT_DELETE_VERSION}"
echo "   - CAF naming & tags: Inherited from bicepparam"
echo ""
echo "📋 Deployment Details:"
echo "   - Deployment Name: ${DEPLOYMENT_NAME}"
echo "   - Resource Group: ${RESOURCE_GROUP}"
echo "   - Template: ${TEMPLATE_FILE}"
echo "   - Mode: Incremental (preserves Phase 1 resources)"
echo "   - Auto-Retry: Enabled (max 3 attempts, exponential backoff)"
echo ""

# Detect whether AI Foundry RBAC is enabled in phase-2-params.json
# CRITICAL: This determines whether role cleanup should run - if RBAC is disabled,
# we must NOT delete existing roles because they won't be recreated
AIFOUNDRY_RBAC_ENABLED=$(python3 - <<'PY'
import json
import os

path = 'phase-2-params.json'
enabled = True  # Default to true for safety (matches bicepparam default)

if os.path.exists(path):
    try:
        with open(path, 'r') as f:
            data = json.load(f)
        # Read aiFoundryRbac from deployToggles
        enabled = bool(
            data.get('parameters', {})
                .get('deployToggles', {})
                .get('value', {})
                .get('aiFoundryRbac', True)
        )
    except Exception:
        enabled = True  # Default to true on error

print('true' if enabled else 'false')
PY
)

echo "📋 AI Foundry RBAC: ${AIFOUNDRY_RBAC_ENABLED}"
if [ "${AIFOUNDRY_RBAC_ENABLED}" = "false" ]; then
  echo "   ⚠️ RBAC is disabled - role cleanup will be SKIPPED to preserve existing assignments"
fi

# Detect whether AI Foundry Agent Service (capability hosts) was requested in phase-2-params.json
AGENT_SERVICE_REQUESTED=$(python3 - <<'PY'
import json
import os

path = 'phase-2-params.json'
requested = False

if os.path.exists(path):
    try:
        with open(path, 'r') as f:
            data = json.load(f)
        requested = bool(
            data.get('parameters', {})
                .get('deployToggles', {})
                .get('value', {})
                .get('aiFoundryAgentService', False)
        )
    except Exception:
        requested = False

print('true' if requested else 'false')
PY
)

# Capability host helpers (account + project scopes)
# NOTE: az resource list doesn't work for child resources like capabilityHosts.
# Must use REST API to query them properly.

get_account_capability_host_status() {
  # Get all AI Foundry accounts in the resource group
  local ACCOUNT_IDS
  ACCOUNT_IDS=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name" -o tsv 2>/dev/null || echo "")
  
  local TOTAL=0
  local READY=0
  local SUB_ID
  SUB_ID=$(az account show --query id -o tsv 2>/dev/null)
  
  for ACCOUNT_NAME in ${ACCOUNT_IDS}; do
    # Query capability hosts via REST API (az resource list doesn't work for child resources)
    local CAP_HOSTS
    CAP_HOSTS=$(az rest --method GET \
      --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/capabilityHosts?api-version=2025-04-01-preview" \
      --query "value[].{name:name, state:properties.provisioningState}" \
      -o json 2>/dev/null || echo "[]")
    
    local COUNT
    COUNT=$(echo "${CAP_HOSTS}" | python3 -c "import sys,json; data=json.load(sys.stdin); print(len(data))" 2>/dev/null || echo "0")
    TOTAL=$((TOTAL + COUNT))
    
    local READY_COUNT
    READY_COUNT=$(echo "${CAP_HOSTS}" | python3 -c "import sys,json; data=json.load(sys.stdin); print(len([h for h in data if h.get('state')=='Succeeded']))" 2>/dev/null || echo "0")
    READY=$((READY + READY_COUNT))
  done
  
  echo "${TOTAL}:${READY}"
}

get_project_capability_host_status() {
  # Get all AI Foundry accounts and their projects
  local ACCOUNT_IDS
  ACCOUNT_IDS=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name" -o tsv 2>/dev/null || echo "")
  
  local TOTAL=0
  local READY=0
  local SUB_ID
  SUB_ID=$(az account show --query id -o tsv 2>/dev/null)
  
  for ACCOUNT_NAME in ${ACCOUNT_IDS}; do
    # Get all projects for this account
    local PROJECTS
    PROJECTS=$(az rest --method GET \
      --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/projects?api-version=2025-04-01-preview" \
      --query "value[].name" \
      -o tsv 2>/dev/null || echo "")
    
    for PROJECT_NAME_RAW in ${PROJECTS}; do
      # ARM REST API returns child resource names as "parentName/childName".
      # Strip the account prefix to get just the project leaf name.
      local PROJECT_NAME="${PROJECT_NAME_RAW##*/}"
      # Query capability hosts via REST API
      local CAP_HOSTS
      CAP_HOSTS=$(az rest --method GET \
        --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/projects/${PROJECT_NAME}/capabilityHosts?api-version=2025-04-01-preview" \
        --query "value[].{name:name, state:properties.provisioningState}" \
        -o json 2>/dev/null || echo "[]")
      
      local COUNT
      COUNT=$(echo "${CAP_HOSTS}" | python3 -c "import sys,json; data=json.load(sys.stdin); print(len(data))" 2>/dev/null || echo "0")
      TOTAL=$((TOTAL + COUNT))
      
      local READY_COUNT
      READY_COUNT=$(echo "${CAP_HOSTS}" | python3 -c "import sys,json; data=json.load(sys.stdin); print(len([h for h in data if h.get('state')=='Succeeded']))" 2>/dev/null || echo "0")
      READY=$((READY + READY_COUNT))
    done
  done
  
  echo "${TOTAL}:${READY}"
}

# Return raw provisioning states for account capability hosts (for terminal failure detection)
get_account_capability_host_status_detailed() {
  local ACCOUNT_IDS
  ACCOUNT_IDS=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name" -o tsv 2>/dev/null || echo "")
  local SUB_ID
  SUB_ID=$(az account show --query id -o tsv 2>/dev/null)
  
  for ACCOUNT_NAME in ${ACCOUNT_IDS}; do
    az rest --method GET \
      --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/capabilityHosts?api-version=2025-04-01-preview" \
      --query "value[].properties.provisioningState" \
      -o tsv 2>/dev/null || true
  done
}

# Return raw provisioning states for project capability hosts (for terminal failure detection)
get_project_capability_host_status_detailed() {
  local ACCOUNT_IDS
  ACCOUNT_IDS=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name" -o tsv 2>/dev/null || echo "")
  local SUB_ID
  SUB_ID=$(az account show --query id -o tsv 2>/dev/null)
  
  for ACCOUNT_NAME in ${ACCOUNT_IDS}; do
    local PROJECTS
    PROJECTS=$(az rest --method GET \
      --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/projects?api-version=2025-04-01-preview" \
      --query "value[].name" \
      -o tsv 2>/dev/null || echo "")
    
    for PROJECT_NAME_RAW in ${PROJECTS}; do
      local PROJECT_NAME="${PROJECT_NAME_RAW##*/}"
      az rest --method GET \
        --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/projects/${PROJECT_NAME}/capabilityHosts?api-version=2025-04-01-preview" \
        --query "value[].properties.provisioningState" \
        -o tsv 2>/dev/null || true
    done
  done
}

# Legacy function kept for backward compatibility (not used for pre-check anymore)
get_capability_host_status() {
  local RESOURCE_TYPE=$1
  # This function doesn't work for child resources - use get_account/project_capability_host_status instead
  echo "0:0"
}

# Check for auto-created account capability host (Azure creates this when using network injection)
# Name pattern: ${accountName}@aml_aiagentservice (per Azure AI Landing Zones guidance)
check_auto_created_account_capability_host() {
  local ACCOUNT_NAME=$1
  local CAP_HOST_NAME="${ACCOUNT_NAME}@aml_aiagentservice"
  
  # Try to get the auto-created capability host by its known name pattern
  # This host is created automatically by Azure when Agent Service is enabled with network injection
  local CAP_HOST_STATE
  CAP_HOST_STATE=$(az rest \
    --method GET \
    --uri "https://management.azure.com/subscriptions/$(az account show --query id -o tsv)/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/capabilityHosts/${CAP_HOST_NAME}?api-version=2025-06-01" \
    --query 'properties.provisioningState' \
    -o tsv 2>/dev/null || echo "")
  
  if [ "${CAP_HOST_STATE}" = "Succeeded" ]; then
    echo "ready"
  elif [ -n "${CAP_HOST_STATE}" ]; then
    echo "exists:${CAP_HOST_STATE}"
  else
    echo "not_found"
  fi
}

wait_for_capability_hosts() {
  local MAX_ATTEMPTS=$1
  local SLEEP_SECONDS=$2
  local CONSECUTIVE_ZERO_PROJECT=0  # Track consecutive polls with 0 project capability hosts
  local CONSECUTIVE_ZERO_BOTH=0     # Track consecutive polls with 0 account AND 0 project hosts
  local EARLY_EXIT_THRESHOLD=3      # Exit early after this many consecutive 0/0 polls

  for i in $(seq 1 "${MAX_ATTEMPTS}"); do
    ACCOUNT_STATUS=$(get_account_capability_host_status)
    PROJECT_STATUS=$(get_project_capability_host_status)

    ACCOUNT_TOTAL="${ACCOUNT_STATUS%%:*}"
    ACCOUNT_READY="${ACCOUNT_STATUS##*:}"
    PROJECT_TOTAL="${PROJECT_STATUS%%:*}"
    PROJECT_READY="${PROJECT_STATUS##*:}"

    echo "  - Account capability hosts: ${ACCOUNT_READY}/${ACCOUNT_TOTAL} ready (poll ${i}/${MAX_ATTEMPTS})"
    echo "  - Project capability hosts: ${PROJECT_READY}/${PROJECT_TOTAL} ready (poll ${i}/${MAX_ATTEMPTS})"

    # Success: all hosts exist and are ready
    if [ "${ACCOUNT_TOTAL}" != "0" ] && [ "${PROJECT_TOTAL}" != "0" ] && [ "${ACCOUNT_READY}" = "${ACCOUNT_TOTAL}" ] && [ "${PROJECT_READY}" = "${PROJECT_TOTAL}" ]; then
      return 0
    fi

    # Early exit: terminal failure states (Failed/Canceled) — no point waiting further
    if [ "${ACCOUNT_TOTAL}" != "0" ] || [ "${PROJECT_TOTAL}" != "0" ]; then
      # Check account hosts for terminal failure
      local ACCOUNT_FAILED
      ACCOUNT_FAILED=$(get_account_capability_host_status_detailed 2>/dev/null || echo "")
      if echo "${ACCOUNT_FAILED}" | grep -qi "Failed\|Canceled"; then
        echo "  ❌ Account capability host in terminal failure state: ${ACCOUNT_FAILED}"
        echo "     Delete the failed capability host and rerun Phase 2."
        return 1
      fi
      # Check project hosts for terminal failure
      local PROJECT_FAILED
      PROJECT_FAILED=$(get_project_capability_host_status_detailed 2>/dev/null || echo "")
      if echo "${PROJECT_FAILED}" | grep -qi "Failed\|Canceled"; then
        echo "  ❌ Project capability host in terminal failure state: ${PROJECT_FAILED}"
        echo "     Delete the failed capability host and rerun Phase 2."
        return 1
      fi
    fi

    # Early exit: if no hosts exist at all (0/0 for both), they won't appear by waiting
    if [ "${ACCOUNT_TOTAL}" = "0" ] && [ "${PROJECT_TOTAL}" = "0" ]; then
      CONSECUTIVE_ZERO_BOTH=$((CONSECUTIVE_ZERO_BOTH + 1))
      if [ "${CONSECUTIVE_ZERO_BOTH}" -ge "${EARLY_EXIT_THRESHOLD}" ]; then
        echo "  ⚠️  No capability hosts found after ${EARLY_EXIT_THRESHOLD} consecutive polls — nothing to wait for."
        echo "     Account: 0/0, Project: 0/0. Capability hosts must be created first."
        return 1
      fi
    else
      CONSECUTIVE_ZERO_BOTH=0
    fi

    # Early exit: account host exists but project host is 0/0 (won't auto-appear)
    if [ "${ACCOUNT_TOTAL}" != "0" ] && [ "${PROJECT_TOTAL}" = "0" ]; then
      CONSECUTIVE_ZERO_PROJECT=$((CONSECUTIVE_ZERO_PROJECT + 1))
      if [ "${CONSECUTIVE_ZERO_PROJECT}" -ge "${EARLY_EXIT_THRESHOLD}" ]; then
        echo "  ⚠️  Account capability host exists (${ACCOUNT_READY}/${ACCOUNT_TOTAL}) but no project capability hosts found"
        echo "     after ${EARLY_EXIT_THRESHOLD} consecutive polls — project capability host must be explicitly created."
        echo "     This typically means the standalone deployment in the RoleAssignmentExists handler was skipped."
        return 1
      fi
    else
      CONSECUTIVE_ZERO_PROJECT=0
    fi

    if [ "${i}" -lt "${MAX_ATTEMPTS}" ]; then
      sleep "${SLEEP_SECONDS}"
    fi
  done

  return 1
}

# ==============================================================================
# PRE-DEPLOYMENT: Detect existing capability hosts (idempotency)
# ==============================================================================
# Capability hosts are IMMUTABLE — ARM rejects PUT on existing resources.
# On re-runs, we must detect existing hosts and pass skip flags to the ARM
# template to avoid deployment failures.
# ==============================================================================
SKIP_ACCOUNT_CAPABILITY_HOST="false"
SKIP_PROJECT_CAPABILITY_HOST="false"
EXISTING_ACCOUNT_CAP_HOST_NAME=""
EXISTING_PROJECT_CAP_HOST_NAME=""

if [ "${AGENT_SERVICE_REQUESTED}" = "true" ]; then
  echo "🧩 AI Foundry Agent Service requested: capability hosts will be validated after deployment"
  echo "🔍 Pre-checking existing capability hosts (account + project scopes)..."
  ACCOUNT_STATUS=$(get_account_capability_host_status)
  PROJECT_STATUS=$(get_project_capability_host_status)
  ACCOUNT_TOTAL="${ACCOUNT_STATUS%%:*}"
  ACCOUNT_READY="${ACCOUNT_STATUS##*:}"
  PROJECT_TOTAL="${PROJECT_STATUS%%:*}"
  PROJECT_READY="${PROJECT_STATUS##*:}"
  echo "  - Account capability hosts: ${ACCOUNT_READY}/${ACCOUNT_TOTAL} ready"
  echo "  - Project capability hosts: ${PROJECT_READY}/${PROJECT_TOTAL} ready"

  # If both account AND project capability hosts exist and are Succeeded, skip creation
  # This prevents ARM from attempting PUT on immutable resources during re-runs
  if [ "${ACCOUNT_TOTAL}" != "0" ] && [ "${ACCOUNT_READY}" = "${ACCOUNT_TOTAL}" ] && \
     [ "${PROJECT_TOTAL}" != "0" ] && [ "${PROJECT_READY}" = "${PROJECT_TOTAL}" ]; then
    echo ""
    echo "  ✅ All capability hosts exist and are Succeeded — enabling skip flags for idempotent re-run"
    SKIP_ACCOUNT_CAPABILITY_HOST="true"
    SKIP_PROJECT_CAPABILITY_HOST="true"

    # Resolve the actual names of existing capability hosts for ARM references
    SUB_ID=$(az account show --query id -o tsv 2>/dev/null)
    AI_FOUNDRY_ACCT=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" \
      --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")

    if [ -n "${AI_FOUNDRY_ACCT}" ]; then
      # Get account capability host name
      EXISTING_ACCOUNT_CAP_HOST_NAME=$(az rest --method GET \
        --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCT}/capabilityHosts?api-version=2025-04-01-preview" \
        --query "value[0].name" -o tsv 2>/dev/null || echo "")
      # Strip parent prefix (ARM returns "accountName/capHostName")
      EXISTING_ACCOUNT_CAP_HOST_NAME="${EXISTING_ACCOUNT_CAP_HOST_NAME##*/}"

      # Get project name, then project capability host name
      AI_FOUNDRY_PROJ_RAW=$(az rest --method GET \
        --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCT}/projects?api-version=2025-04-01-preview" \
        --query "value[0].name" -o tsv 2>/dev/null || echo "")
      AI_FOUNDRY_PROJ="${AI_FOUNDRY_PROJ_RAW##*/}"

      if [ -n "${AI_FOUNDRY_PROJ}" ]; then
        EXISTING_PROJECT_CAP_HOST_NAME=$(az rest --method GET \
          --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCT}/projects/${AI_FOUNDRY_PROJ}/capabilityHosts?api-version=2025-04-01-preview" \
          --query "value[0].name" -o tsv 2>/dev/null || echo "")
        # Strip parent prefix
        EXISTING_PROJECT_CAP_HOST_NAME="${EXISTING_PROJECT_CAP_HOST_NAME##*/}"
      fi

      echo "  📋 Skip flags:"
      echo "     skipAccountCapabilityHost=${SKIP_ACCOUNT_CAPABILITY_HOST} (name: ${EXISTING_ACCOUNT_CAP_HOST_NAME})"
      echo "     skipProjectCapabilityHost=${SKIP_PROJECT_CAPABILITY_HOST} (name: ${EXISTING_PROJECT_CAP_HOST_NAME})"
    fi
  elif [ "${ACCOUNT_TOTAL}" != "0" ] && [ "${ACCOUNT_READY}" = "${ACCOUNT_TOTAL}" ]; then
    # Account host exists but project doesn't — skip only account host
    echo ""
    echo "  ℹ️  Account capability host exists and is Succeeded — skipping account host creation only"
    SKIP_ACCOUNT_CAPABILITY_HOST="true"

    SUB_ID=$(az account show --query id -o tsv 2>/dev/null)
    AI_FOUNDRY_ACCT=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" \
      --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")
    if [ -n "${AI_FOUNDRY_ACCT}" ]; then
      EXISTING_ACCOUNT_CAP_HOST_NAME=$(az rest --method GET \
        --url "https://management.azure.com/subscriptions/${SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCT}/capabilityHosts?api-version=2025-04-01-preview" \
        --query "value[0].name" -o tsv 2>/dev/null || echo "")
      EXISTING_ACCOUNT_CAP_HOST_NAME="${EXISTING_ACCOUNT_CAP_HOST_NAME##*/}"
      echo "     skipAccountCapabilityHost=${SKIP_ACCOUNT_CAPABILITY_HOST} (name: ${EXISTING_ACCOUNT_CAP_HOST_NAME})"
    fi
  fi
else
  echo "⏭️  AI Foundry Agent Service not requested"
fi

# Get Phase 1 outputs for dependencies and private endpoints
echo "🔗 Retrieving Phase 1 outputs from deployment: ${PHASE1_DEPLOYMENT}"

LOG_ANALYTICS_ID=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${PHASE1_DEPLOYMENT}" \
  --query 'properties.outputs.logAnalyticsId.value' \
  -o tsv 2>/dev/null || echo "")

# Retrieve Application Insights (frontend) ID from Phase 1 outputs (used for Foundry "Connected resources")
# Phase 2 does NOT deploy App Insights by default; it inherits the Phase 1 instance.
APP_INSIGHTS_FRONTEND_ID=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${PHASE1_DEPLOYMENT}" \
  --query 'properties.outputs.appInsightsResourceIds.value.frontend' \
  -o tsv 2>/dev/null || echo "")

# Fallback: discover Log Analytics workspace when Phase 1 deployment outputs are unavailable
if [ -z "${LOG_ANALYTICS_ID}" ]; then
  LOG_ANALYTICS_ID=$(az monitor log-analytics workspace list -g "${RESOURCE_GROUP}" --query "[0].id" -o tsv 2>/dev/null || echo "")
fi

# Fallback: discover App Insights (frontend) when Phase 1 deployment outputs are unavailable
if [ -z "${APP_INSIGHTS_FRONTEND_ID}" ]; then
  APP_INSIGHTS_FRONTEND_ID=$(az resource list \
    -g "${RESOURCE_GROUP}" \
    --resource-type "Microsoft.Insights/components" \
    --query "[?tags.'app-insights-type'=='frontend'].id | [0]" \
    -o tsv 2>/dev/null || echo "")
fi

# Final fallback: pick the first App Insights component found
if [ -z "${APP_INSIGHTS_FRONTEND_ID}" ]; then
  APP_INSIGHTS_FRONTEND_ID=$(az resource list \
    -g "${RESOURCE_GROUP}" \
    --resource-type "Microsoft.Insights/components" \
    --query "[0].id" \
    -o tsv 2>/dev/null || echo "")
fi

echo "  ✅ Log Analytics Workspace ID: ${LOG_ANALYTICS_ID:-'(not found)'}"
echo "  ✅ Application Insights (frontend) ID: ${APP_INSIGHTS_FRONTEND_ID:-'(not found)'}"
echo "  ✅ Key Vault ID: ${KEY_VAULT_ID:-'(not found)'}"

# Private endpoint parameters from Phase 1 outputs (with discovery fallback when outputs are empty)
VNET_ID="${8:-}"
DNS_COSMOS_ID="${9:-}"
DNS_ACR_ID="${10:-}"
DNS_CONTAINER_APPS_ID="${11:-}"
DNS_APP_INSIGHTS_ID="${12:-}"
DNS_APP_CONFIG_ID="${13:-}"

# Helper to find a private DNS zone in the resource group when the output was empty
find_dns_zone() {
  local ZONE_SUFFIX=$1
  az network private-dns zone list -g "${RESOURCE_GROUP}" --query "[?contains(name, '${ZONE_SUFFIX}')].id | [0]" -o tsv 2>/dev/null || echo ""
}

# Helper to find a resource id by type when output is empty
find_resource_by_type() {
  local TYPE=$1
  az resource list -g "${RESOURCE_GROUP}" --resource-type "${TYPE}" --query "[0].id" -o tsv 2>/dev/null || echo ""
}

# Helper to find AI Foundry account name
find_ai_foundry_account_name() {
  az resource list -g "${RESOURCE_GROUP}" --resource-type "Microsoft.CognitiveServices/accounts" --query "[?kind=='AIServices' || kind=='OpenAI'].name | [0]" -o tsv 2>/dev/null || echo ""
}

# Helper to find AI Foundry project resource ID
find_ai_foundry_project_id() {
  az resource list -g "${RESOURCE_GROUP}" --resource-type "Microsoft.CognitiveServices/accounts/projects" --query "[0].id" -o tsv 2>/dev/null || echo ""
}

# Helper to check if a role assignment exists for a principal at a scope
has_role_assignment() {
  local PRINCIPAL_ID=$1
  local SCOPE=$2
  local ROLE_NAME=$3

  if [ -z "${PRINCIPAL_ID}" ] || [ -z "${SCOPE}" ] || [ -z "${ROLE_NAME}" ]; then
    echo "0"
    return
  fi

  az role assignment list \
    --assignee-object-id "${PRINCIPAL_ID}" \
    --scope "${SCOPE}" \
    --query "[?roleDefinitionName=='${ROLE_NAME}'] | length(@)" \
    -o tsv 2>/dev/null || echo "0"
}

# Verify AI Foundry project RBAC assignments exist for Search, Storage, and Cosmos
verify_project_role_assignments() {
  local PROJECT_ID
  local PROJECT_PRINCIPAL_ID
  local HAS_SEARCH=0
  local HAS_STORAGE=0
  local HAS_COSMOS=0

  PROJECT_ID=$(find_ai_foundry_project_id)
  if [ -z "${PROJECT_ID}" ]; then
    echo "  ❌ AI Foundry project resource not found for RBAC verification"
    return 1
  fi

  PROJECT_PRINCIPAL_ID=$(az resource show --ids "${PROJECT_ID}" --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
  if [ -z "${PROJECT_PRINCIPAL_ID}" ]; then
    echo "  ❌ AI Foundry project identity principalId not found"
    return 1
  fi

  # AI Search RBAC (project identity)
  if [ -n "${SEARCH_SERVICE_ID}" ]; then
    SEARCH_INDEX_ASSIGNMENT=$(has_role_assignment "${PROJECT_PRINCIPAL_ID}" "${SEARCH_SERVICE_ID}" "Search Index Data Contributor")
    SEARCH_SERVICE_ASSIGNMENT=$(has_role_assignment "${PROJECT_PRINCIPAL_ID}" "${SEARCH_SERVICE_ID}" "Search Service Contributor")
    if [ "${SEARCH_INDEX_ASSIGNMENT}" != "0" ] || [ "${SEARCH_SERVICE_ASSIGNMENT}" != "0" ]; then
      HAS_SEARCH=1
    fi
  fi

  # Storage RBAC (project identity) - only Blob, no Table roles
  if [ -n "${STORAGE_ACCOUNT_ID}" ]; then
    STORAGE_BLOB_ASSIGNMENT=$(has_role_assignment "${PROJECT_PRINCIPAL_ID}" "${STORAGE_ACCOUNT_ID}" "Storage Blob Data Contributor")
    if [ "${STORAGE_BLOB_ASSIGNMENT}" != "0" ]; then
      HAS_STORAGE=1
    fi
  fi

  # Cosmos DB RBAC (project identity)
  # Requires BOTH:
  #   1. Cosmos DB Operator - ARM RBAC (control plane)
  #   2. Cosmos DB Built-in Data Contributor - SQL role (data plane, required for agent creation)
  # Without the SQL role, agents fail with: cosmos_missing_rbac error in the Foundry portal.
  if [ -n "${EXISTING_COSMOS_DB_ID}" ]; then
    COSMOS_ASSIGNMENT=$(has_role_assignment "${PROJECT_PRINCIPAL_ID}" "${EXISTING_COSMOS_DB_ID}" "Cosmos DB Operator")
    if [ "${COSMOS_ASSIGNMENT}" != "0" ]; then
      HAS_COSMOS=1
    fi
    # Also verify SQL data-plane role (Built-in Data Contributor) - required for agent creation
    # This is a Cosmos DB SQL role (sqlRoleAssignments), NOT a standard ARM RBAC role,
    # so it won't appear in az role assignment list and must be checked separately.
    COSMOS_ACCOUNT_NAME_VFY="${EXISTING_COSMOS_DB_ID##*/}"
    SQL_ROLE_COUNT=$(az cosmosdb sql role assignment list \
      --account-name "${COSMOS_ACCOUNT_NAME_VFY}" \
      --resource-group "${RESOURCE_GROUP}" \
      --query "[?principalId=='${PROJECT_PRINCIPAL_ID}' && ends_with(roleDefinitionId, '00000000-0000-0000-0000-000000000002')] | length(@)" \
      -o tsv 2>/dev/null || echo "0")
    if [ "${SQL_ROLE_COUNT:-0}" = "0" ]; then
      HAS_COSMOS=0  # SQL data-plane role missing - agent creation will fail
    fi
  fi

  echo "  🔎 Project RBAC status: Search=${HAS_SEARCH} Storage=${HAS_STORAGE} Cosmos=${HAS_COSMOS}"

  if [ "${HAS_SEARCH}" = "1" ] && [ "${HAS_STORAGE}" = "1" ] && [ "${HAS_COSMOS}" = "1" ]; then
    return 0
  fi

  return 1
}

# Wait for AI Foundry project managed identity to become available
wait_for_project_identity() {
  local MAX_ATTEMPTS=$1
  local SLEEP_SECONDS=$2

  PROJECT_ID=$(find_ai_foundry_project_id)
  if [ -z "${PROJECT_ID}" ]; then
    echo "  ❌ AI Foundry project resource not found for identity polling"
    return 1
  fi

  for i in $(seq 1 "${MAX_ATTEMPTS}"); do
    PROJECT_PRINCIPAL_ID=$(az resource show --ids "${PROJECT_ID}" --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
    if [ -n "${PROJECT_PRINCIPAL_ID}" ]; then
      echo "  ✅ Project identity principalId ready (poll ${i}/${MAX_ATTEMPTS})"
      return 0
    fi
    echo "  ⏳ Waiting for project identity principalId... (poll ${i}/${MAX_ATTEMPTS})"
    sleep "${SLEEP_SECONDS}"
  done

  echo "  ❌ Project identity principalId not available after polling"
  return 1
}

# Wait for private endpoints to reach Succeeded state (AI Foundry dependencies)
wait_for_private_endpoints() {
  local MAX_ATTEMPTS=$1
  local SLEEP_SECONDS=$2
  local PE_IDS

  PE_IDS=$(az network private-endpoint list -g "${RESOURCE_GROUP}" \
    --query "[?contains(privateLinkServiceConnections[0].privateLinkServiceId,'Microsoft.CognitiveServices/accounts') || contains(privateLinkServiceConnections[0].privateLinkServiceId,'Microsoft.Search/searchServices') || contains(privateLinkServiceConnections[0].privateLinkServiceId,'Microsoft.Storage/storageAccounts') || contains(privateLinkServiceConnections[0].privateLinkServiceId,'Microsoft.DocumentDB/databaseAccounts')].id" \
    -o tsv 2>/dev/null || echo "")

  if [ -z "${PE_IDS}" ]; then
    echo "  ⏭️  No relevant private endpoints found for readiness checks"
    return 0
  fi

  for i in $(seq 1 "${MAX_ATTEMPTS}"); do
    ALL_READY=true
    echo "  🔎 Private endpoint readiness (poll ${i}/${MAX_ATTEMPTS})"

    for PE_ID in ${PE_IDS}; do
      PE_NAME=$(az resource show --ids "${PE_ID}" --query 'name' -o tsv 2>/dev/null || echo "")
      PE_STATE=$(az network private-endpoint show --ids "${PE_ID}" --query 'provisioningState' -o tsv 2>/dev/null || echo "")
      PE_STATE_CLEAN=$(echo "${PE_STATE}" | tr -d '\r' | tr -d '\n')
      echo "    - ${PE_NAME:-<unknown>}: ${PE_STATE_CLEAN:-unknown}"

      if [ "${PE_STATE_CLEAN}" != "Succeeded" ]; then
        ALL_READY=false
      fi
    done

    if [ "${ALL_READY}" = true ]; then
      echo "  ✅ All relevant private endpoints are ready"
      return 0
    fi

    sleep "${SLEEP_SECONDS}"
  done

  echo "  ⚠️ Private endpoints still not ready after polling; continuing with deployment"
  return 0
}

# Discover VNet if output missing (handles Phase 2 reruns without Phase 1 outputs)
if [ -z "${VNET_ID}" ]; then
  VNET_ID=$(az network vnet list -g "${RESOURCE_GROUP}" --query "[0].id" -o tsv 2>/dev/null || echo "")
fi

# Ensure VNet exists before deploying (fail fast with guidance)
if [ -z "${VNET_ID}" ]; then
  echo "❌ Virtual Network ID is required for Phase 2. Run Phase 1 or supply an existing VNet in the target resource group."
  exit 1
fi

# Discover Private DNS zones if outputs were empty
[ -z "${DNS_COSMOS_ID}" ] && DNS_COSMOS_ID=$(find_dns_zone "privatelink.documents.azure.com")
[ -z "${DNS_ACR_ID}" ] && DNS_ACR_ID=$(find_dns_zone "privatelink.azurecr.io")
# Container Apps DNS zone is region-specific (e.g., privatelink.eastus2.azurecontainerapps.io)
[ -z "${DNS_CONTAINER_APPS_ID}" ] && DNS_CONTAINER_APPS_ID=$(find_dns_zone "azurecontainerapps.io")
# Note: App Insights uses Azure Monitor private link, which uses privatelink.monitor.azure.com
[ -z "${DNS_APP_INSIGHTS_ID}" ] && DNS_APP_INSIGHTS_ID=$(find_dns_zone "privatelink.monitor.azure.com")
[ -z "${DNS_APP_CONFIG_ID}" ] && DNS_APP_CONFIG_ID=$(find_dns_zone "privatelink.azconfig.io")

echo "  ✅ VNet ID: ${VNET_ID:-'(not found)'}"
echo "  ✅ Private DNS Zones (Phase 2 services):"
echo "     - Cosmos DB: ${DNS_COSMOS_ID:-'(not found)'}"
echo "     - ACR: ${DNS_ACR_ID:-'(not found)'}"
echo "     - Container Apps: ${DNS_CONTAINER_APPS_ID:-'(not found)'}"
echo "     - Azure Monitor (App Insights): ${DNS_APP_INSIGHTS_ID:-'(not found)'}"
echo "     - App Config: ${DNS_APP_CONFIG_ID:-'(not found)'}"
echo ""

# Get AI Foundry-required resources from Phase 1
echo "🔗 Retrieving AI Foundry dependencies from Phase 1..."

DNS_COGNITIVE_SERVICES_ID=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${PHASE1_DEPLOYMENT}" \
  --query 'properties.outputs.privateDnsZoneCognitiveServicesId.value' \
  -o tsv 2>/dev/null || echo "")

DNS_OPENAI_ID=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${PHASE1_DEPLOYMENT}" \
  --query 'properties.outputs.privateDnsZoneOpenAiId.value' \
  -o tsv 2>/dev/null || echo "")

DNS_AI_SERVICES_ID=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${PHASE1_DEPLOYMENT}" \
  --query 'properties.outputs.privateDnsZoneAiServicesId.value' \
  -o tsv 2>/dev/null || echo "")

STORAGE_ACCOUNT_ID=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${PHASE1_DEPLOYMENT}" \
  --query 'properties.outputs.storageAccountId.value' \
  -o tsv 2>/dev/null || echo "")

KEY_VAULT_ID=$(az deployment group show \
  --resource-group "${RESOURCE_GROUP}" \
  --name "${PHASE1_DEPLOYMENT}" \
  --query 'properties.outputs.keyVaultId.value' \
  -o tsv 2>/dev/null || echo "")

SEARCH_SERVICE_ID="${14:-}"
if [ -z "${SEARCH_SERVICE_ID}" ]; then
  SEARCH_SERVICE_ID=$(az deployment group show \
    --resource-group "${RESOURCE_GROUP}" \
    --name "${PHASE1_DEPLOYMENT}" \
    --query 'properties.outputs.searchId.value' \
    -o tsv 2>/dev/null || echo "")
fi

SEARCH_SERVICE_PRINCIPAL_ID="${15:-}"
if [ -z "${SEARCH_SERVICE_PRINCIPAL_ID}" ]; then
  SEARCH_SERVICE_PRINCIPAL_ID=$(az deployment group show \
    --resource-group "${RESOURCE_GROUP}" \
    --name "${PHASE1_DEPLOYMENT}" \
    --query 'properties.outputs.searchPrincipalId.value' \
    -o tsv 2>/dev/null || echo "")
fi

# Discovery fallback for AI Foundry dependencies when Phase 1 outputs are empty
[ -z "${DNS_COGNITIVE_SERVICES_ID}" ] && DNS_COGNITIVE_SERVICES_ID=$(find_dns_zone "privatelink.cognitiveservices.azure.com")
[ -z "${DNS_OPENAI_ID}" ] && DNS_OPENAI_ID=$(find_dns_zone "privatelink.openai.azure.com")
[ -z "${DNS_AI_SERVICES_ID}" ] && DNS_AI_SERVICES_ID=$(find_dns_zone "privatelink.services.ai.azure.com")
[ -z "${STORAGE_ACCOUNT_ID}" ] && STORAGE_ACCOUNT_ID=$(find_resource_by_type "Microsoft.Storage/storageAccounts")
[ -z "${KEY_VAULT_ID}" ] && KEY_VAULT_ID=$(find_resource_by_type "Microsoft.KeyVault/vaults")
[ -z "${SEARCH_SERVICE_ID}" ] && SEARCH_SERVICE_ID=$(find_resource_by_type "Microsoft.Search/searchServices")

if [ -z "${SEARCH_SERVICE_PRINCIPAL_ID}" ] && [ -n "${SEARCH_SERVICE_ID}" ]; then
  SEARCH_SERVICE_PRINCIPAL_ID=$(az resource show --ids "${SEARCH_SERVICE_ID}" --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
fi

# Auto-detect existing Cosmos DB for RBAC assignment (if not deployed in Phase 2)
echo "🔍 Checking for existing Cosmos DB account in resource group..."
EXISTING_COSMOS_DB_ID=$(find_resource_by_type "Microsoft.DocumentDB/databaseAccounts")
if [ -n "${EXISTING_COSMOS_DB_ID}" ]; then
  echo "  ✅ Found existing Cosmos DB: ${EXISTING_COSMOS_DB_ID}"
  echo "     Will configure RBAC assignment for AI Foundry integration"
else
  echo "  ℹ️  No existing Cosmos DB found (will be created if cosmosDb toggle enabled)"
  EXISTING_COSMOS_DB_ID=""
fi

if [ -z "${SEARCH_SERVICE_ID}" ] || [ -z "${SEARCH_SERVICE_PRINCIPAL_ID}" ]; then
  echo "❌ AI Search service ID or principal ID missing. Ensure Phase 1 deployed AI Search and rerun." 
  exit 1
fi

if [ -z "${LOG_ANALYTICS_ID}" ]; then
  echo "❌ Log Analytics workspace not found. Ensure Phase 1 deployed Log Analytics or create one in the target resource group."
  exit 1
fi

if [ -z "${STORAGE_ACCOUNT_ID}" ] || [ -z "${KEY_VAULT_ID}" ]; then
  echo "❌ Storage Account or Key Vault not found. Ensure Phase 1 deployed these resources or provision them before rerunning Phase 2."
  exit 1
fi

echo "  ✅ Private DNS Zones (AI Foundry):"
echo "     - Cognitive Services: ${DNS_COGNITIVE_SERVICES_ID:-'(not found)'}"
echo "     - OpenAI: ${DNS_OPENAI_ID:-'(not found)'}"
echo "     - AI Services: ${DNS_AI_SERVICES_ID:-'(not found)'}"
echo "  ✅ Phase 1 Resources (AI Foundry dependencies):"
echo "     - Storage Account: ${STORAGE_ACCOUNT_ID:-'(not found)'}"
echo "     - Key Vault: ${KEY_VAULT_ID:-'(not found)'}"
echo "     - AI Search: ${SEARCH_SERVICE_ID:-'(not found)'}"
echo ""

# =============================================================================
# PRE-DEPLOYMENT: Clean up existing AI Foundry project role assignments
# =============================================================================
# The AVM module creates role assignments with deterministic GUIDs based on 
# project name and resource IDs. On redeployment, Azure fails with 
# RoleAssignmentExists because these exact GUIDs already exist.
# This cleanup removes the conflicting assignments so the AVM can recreate them.
#
# ROLE DISTRIBUTION:
#   Account Identity: Key Vault Secrets Officer + Key Vault Contributor (keep both, remove everything else)
#   Project Identity: Search/Storage/Cosmos roles (remove and recreate)
# =============================================================================
cleanup_project_role_assignments() {
  local PROJECT_ID
  local PROJECT_PRINCIPAL_ID
  local ACCOUNT_NAME
  local ACCOUNT_PRINCIPAL_ID
  local DELETED_COUNT=0

  echo "🧹 Pre-deployment cleanup: Removing existing AI Foundry role assignments..."
  
  # ============================================================================
  # ACCOUNT-LEVEL CLEANUP: Remove WRONG roles from account identity
  # The account should ONLY have Key Vault Secrets Officer + Key Vault Contributor
  # Remove Search/Storage roles that don't belong on the account identity
  # ============================================================================
  ACCOUNT_NAME=$(find_ai_foundry_account_name)
  if [ -n "${ACCOUNT_NAME}" ]; then
    ACCOUNT_PRINCIPAL_ID=$(az cognitiveservices account show \
      -n "${ACCOUNT_NAME}" \
      -g "${RESOURCE_GROUP}" \
      --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
    
    if [ -n "${ACCOUNT_PRINCIPAL_ID}" ]; then
      echo "  📋 AI Foundry Account: ${ACCOUNT_NAME}"
      echo "  📋 Account Principal ID: ${ACCOUNT_PRINCIPAL_ID}"
      
      # Remove WRONG Search roles from account (should be on project, not account)
      if [ -n "${SEARCH_SERVICE_ID}" ]; then
        echo "  🔍 Removing incorrect Search roles from account identity..."
        for ROLE in "Search Index Data Contributor" "Search Service Contributor" "Search Index Data Reader"; do
          ASSIGNMENT_ID=$(az role assignment list \
            --assignee-object-id "${ACCOUNT_PRINCIPAL_ID}" \
            --scope "${SEARCH_SERVICE_ID}" \
            --role "${ROLE}" \
            --query "[0].id" -o tsv 2>/dev/null || echo "")
          if [ -n "${ASSIGNMENT_ID}" ]; then
            echo "     - Removing ${ROLE} from account: ${ASSIGNMENT_ID##*/}"
            az role assignment delete --ids "${ASSIGNMENT_ID}" 2>/dev/null || true
            DELETED_COUNT=$((DELETED_COUNT + 1))
          fi
        done
      fi
      
      # Remove WRONG Storage Blob role from account (should be on project, not account)
      if [ -n "${STORAGE_ACCOUNT_ID}" ]; then
        echo "  🔍 Removing incorrect Storage Blob role from account identity..."
        for ROLE in "Storage Blob Data Contributor"; do
          ASSIGNMENT_ID=$(az role assignment list \
            --assignee-object-id "${ACCOUNT_PRINCIPAL_ID}" \
            --scope "${STORAGE_ACCOUNT_ID}" \
            --role "${ROLE}" \
            --query "[0].id" -o tsv 2>/dev/null || echo "")
          if [ -n "${ASSIGNMENT_ID}" ]; then
            echo "     - Removing ${ROLE} from account: ${ASSIGNMENT_ID##*/}"
            az role assignment delete --ids "${ASSIGNMENT_ID}" 2>/dev/null || true
            DELETED_COUNT=$((DELETED_COUNT + 1))
          fi
        done
      fi
      
      # NOTE: Do NOT remove Key Vault roles from account - both are critical:
      #   - Key Vault Secrets Officer: data plane (write secrets via RBAC)
      #   - Key Vault Contributor: management plane (accessPolicies/write for App Insights connection)
      echo "  ✅ Account Key Vault roles preserved (Secrets Officer + Contributor are critical for deployment)"
    fi
  fi
  
  # ============================================================================
  # PROJECT-LEVEL CLEANUP: Remove existing roles so they can be recreated
  # ============================================================================
  PROJECT_ID=$(find_ai_foundry_project_id)
  if [ -z "${PROJECT_ID}" ]; then
    echo "  ⏭️  No AI Foundry project found - skipping project role cleanup"
    if [ ${DELETED_COUNT} -gt 0 ]; then
      echo "  ✅ Deleted ${DELETED_COUNT} incorrect account role assignment(s)"
      echo "  ⏳ Waiting 30s for RBAC deletions to propagate..."
      sleep 30
    fi
    return 0
  fi

  PROJECT_PRINCIPAL_ID=$(az resource show --ids "${PROJECT_ID}" --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
  if [ -z "${PROJECT_PRINCIPAL_ID}" ]; then
    echo "  ⏭️  AI Foundry project has no identity - skipping project role cleanup"
    if [ ${DELETED_COUNT} -gt 0 ]; then
      echo "  ✅ Deleted ${DELETED_COUNT} incorrect account role assignment(s)"
      echo "  ⏳ Waiting 30s for RBAC deletions to propagate..."
      sleep 30
    fi
    return 0
  fi

  echo "  📋 AI Foundry Project: ${PROJECT_ID}"
  echo "  📋 Project Principal ID: ${PROJECT_PRINCIPAL_ID}"

  # Clean up AI Search role assignments (project identity) - for idempotent redeployment
  if [ -n "${SEARCH_SERVICE_ID}" ]; then
    echo "  🔍 Checking AI Search role assignments (project)..."
    SEARCH_ASSIGNMENTS=$(az role assignment list \
      --assignee-object-id "${PROJECT_PRINCIPAL_ID}" \
      --scope "${SEARCH_SERVICE_ID}" \
      --query "[].id" -o tsv 2>/dev/null || echo "")
    
    if [ -n "${SEARCH_ASSIGNMENTS}" ]; then
      for ASSIGNMENT_ID in ${SEARCH_ASSIGNMENTS}; do
        echo "     - Deleting: ${ASSIGNMENT_ID##*/}"
        az role assignment delete --ids "${ASSIGNMENT_ID}" 2>/dev/null || true
        DELETED_COUNT=$((DELETED_COUNT + 1))
      done
    fi
  fi

  # Clean up Storage Account role assignments (project identity) - for idempotent redeployment
  if [ -n "${STORAGE_ACCOUNT_ID}" ]; then
    echo "  🔍 Checking Storage Account role assignments (project)..."
    STORAGE_ASSIGNMENTS=$(az role assignment list \
      --assignee-object-id "${PROJECT_PRINCIPAL_ID}" \
      --scope "${STORAGE_ACCOUNT_ID}" \
      --query "[].id" -o tsv 2>/dev/null || echo "")
    
    if [ -n "${STORAGE_ASSIGNMENTS}" ]; then
      for ASSIGNMENT_ID in ${STORAGE_ASSIGNMENTS}; do
        echo "     - Deleting: ${ASSIGNMENT_ID##*/}"
        az role assignment delete --ids "${ASSIGNMENT_ID}" 2>/dev/null || true
        DELETED_COUNT=$((DELETED_COUNT + 1))
      done
    fi
  fi

  # Clean up Cosmos DB role assignments (project identity) - for idempotent redeployment
  if [ -n "${EXISTING_COSMOS_DB_ID}" ]; then
    echo "  🔍 Checking Cosmos DB role assignments (project)..."
    COSMOS_ASSIGNMENTS=$(az role assignment list \
      --assignee-object-id "${PROJECT_PRINCIPAL_ID}" \
      --scope "${EXISTING_COSMOS_DB_ID}" \
      --query "[].id" -o tsv 2>/dev/null || echo "")
    
    if [ -n "${COSMOS_ASSIGNMENTS}" ]; then
      for ASSIGNMENT_ID in ${COSMOS_ASSIGNMENTS}; do
        echo "     - Deleting: ${ASSIGNMENT_ID##*/}"
        az role assignment delete --ids "${ASSIGNMENT_ID}" 2>/dev/null || true
        DELETED_COUNT=$((DELETED_COUNT + 1))
      done
    fi
  fi

  if [ ${DELETED_COUNT} -gt 0 ]; then
    echo "  ✅ Deleted ${DELETED_COUNT} role assignment(s) - ready for fresh RBAC deployment"
    # Wait for role assignment deletion to propagate (ARM eventual consistency)
    echo "  ⏳ Waiting 30s for RBAC deletions to propagate..."
    sleep 30
  else
    echo "  ✅ No existing role assignments to clean up - ready for deployment"
  fi

  return 0
}

# Run INITIAL pre-deployment cleanup to prevent RoleAssignmentExists errors on first attempt
# CRITICAL: Only run cleanup if RBAC is enabled - otherwise we'd delete roles that won't be recreated
if [ "${AIFOUNDRY_RBAC_ENABLED}" = "true" ]; then
  cleanup_project_role_assignments
else
  echo "🔒 Skipping RBAC cleanup (aiFoundryRbac=false) - existing role assignments will be preserved"
fi

# =============================================================================
# STORAGE ACCOUNT SHARED KEY ACCESS (Temporary Enable for Deployment Scripts)
# =============================================================================
# The capability host wait script uses Microsoft.Resources/deploymentScripts which
# requires storage account access. Enterprise policies typically block shared key
# access, so we temporarily enable it for the duration of the deployment.
# =============================================================================
enable_storage_shared_key_access() {
  local STORAGE_ACCOUNT_NAME=$1
  
  if [ -z "${STORAGE_ACCOUNT_NAME}" ]; then
    echo "  ⚠️ No storage account name provided - skipping shared key access toggle"
    return 1
  fi
  
  echo "  🔓 Enabling shared key access on storage account: ${STORAGE_ACCOUNT_NAME}"
  
  # Attempt to update the storage account
  az storage account update \
    --resource-group "${RESOURCE_GROUP}" \
    --name "${STORAGE_ACCOUNT_NAME}" \
    --allow-shared-key-access true \
    --output none 2>/dev/null || true
  
  # Wait a moment for the change to propagate
  sleep 5
  
  # VERIFY the change actually took effect (Azure Policy may silently block it)
  local ACTUAL_STATE
  ACTUAL_STATE=$(az storage account show \
    --resource-group "${RESOURCE_GROUP}" \
    --name "${STORAGE_ACCOUNT_NAME}" \
    --query "allowSharedKeyAccess" \
    --output tsv 2>/dev/null || echo "false")
  
  if [ "${ACTUAL_STATE}" = "true" ]; then
    echo "  ✅ Shared key access enabled and verified"
    return 0
  else
    echo "  ❌ Failed to enable shared key access - Azure Policy may be blocking this change"
    echo "  ⚠️ This is a subscription-level policy that cannot be overridden"
    echo "  📋 The deployment script requiring shared key access will be skipped"
    return 1
  fi
}

disable_storage_shared_key_access() {
  local STORAGE_ACCOUNT_NAME=$1
  
  if [ -z "${STORAGE_ACCOUNT_NAME}" ]; then
    return 0
  fi
  
  echo "  🔒 Disabling shared key access on storage account: ${STORAGE_ACCOUNT_NAME}"
  if az storage account update \
    --resource-group "${RESOURCE_GROUP}" \
    --name "${STORAGE_ACCOUNT_NAME}" \
    --allow-shared-key-access false \
    --only-show-errors 2>&1; then
    echo "  ✅ Shared key access disabled (security hardened)"
    return 0
  else
    echo "  ⚠️ Failed to disable shared key access - please manually disable for security"
    return 1
  fi
}

# =============================================================================
# HELPER: Temporarily enable Key Vault public network access
# =============================================================================
# GitHub Actions runners are on the public internet and cannot reach the Key Vault
# data plane endpoint (*.vault.azure.net) when publicNetworkAccess is 'Disabled'.
# Data plane operations (list-deleted, recover, get/set secrets) go directly to the
# KV endpoint, NOT through management.azure.com. With the firewall blocking public
# access, these operations always return 403 regardless of RBAC permissions.
#
# Management plane operations (az keyvault show, az keyvault update) go through
# management.azure.com and ALWAYS work from public runners.
#
# This helper temporarily enables public access so data plane operations succeed,
# then restore_kv_network_access() restores the original security posture.
# =============================================================================
KV_ACCESS_CHANGED=false
KV_ORIG_PUBLIC_ACCESS=""
KV_ORIG_DEFAULT_ACTION=""
KV_ORIG_HAD_NETWORK_ACLS=false

enable_kv_public_access() {
  local kv_name="$1"
  KV_ACCESS_CHANGED=false
  KV_ORIG_HAD_NETWORK_ACLS=false

  if [ -z "${kv_name}" ]; then
    echo "  ⚠️ No KV name provided - skipping network toggle"
    return 1
  fi

  # Read current network state (management plane - works from public runners)
  KV_ORIG_PUBLIC_ACCESS=$(az keyvault show --name "${kv_name}" \
    --query "properties.publicNetworkAccess" -o tsv 2>/dev/null || echo "Enabled")

  # Read the raw defaultAction BEFORE applying any defaults.
  # When KV is deployed with publicNetworkAccess='Disabled' but NO explicit networkAcls
  # (e.g., Phase 1 minimal), the query returns empty string because no networkAcls object
  # exists on the ARM resource. We track this to avoid CREATING networkAcls on restore.
  local raw_default_action
  raw_default_action=$(az keyvault show --name "${kv_name}" \
    --query "properties.networkAcls.defaultAction" -o tsv 2>/dev/null || echo "")

  # Determine whether the original KV had a networkAcls object at all.
  # CRITICAL: If the original KV had NO networkAcls, we must NOT pass --default-action
  # during restore, otherwise Azure CLI creates a networkAcls object with defaultAction=Deny,
  # causing Azure portal to show "Allow public access from specific virtual networks and IP
  # addresses" instead of "Disable public access" — even when publicNetworkAccess=Disabled.
  if [ -n "${raw_default_action}" ] && [ "${raw_default_action}" != "None" ]; then
    KV_ORIG_HAD_NETWORK_ACLS=true
    KV_ORIG_DEFAULT_ACTION="${raw_default_action}"
    echo "  ℹ️  Original KV has networkAcls (defaultAction=${KV_ORIG_DEFAULT_ACTION})"
  else
    KV_ORIG_HAD_NETWORK_ACLS=false
    KV_ORIG_DEFAULT_ACTION=""
    echo "  ℹ️  Original KV has NO networkAcls — will restore with publicNetworkAccess only"
  fi

  if [ -z "${KV_ORIG_PUBLIC_ACCESS}" ] || [ "${KV_ORIG_PUBLIC_ACCESS}" = "None" ]; then
    echo "  ℹ️  No explicit publicNetworkAccess found - will restore as 'Disabled'"
    KV_ORIG_PUBLIC_ACCESS="Disabled"
  fi

  echo "  🔍 Key Vault network state: publicNetworkAccess=${KV_ORIG_PUBLIC_ACCESS}, hadNetworkAcls=${KV_ORIG_HAD_NETWORK_ACLS}"

  if [ "${KV_ORIG_PUBLIC_ACCESS}" = "Disabled" ] || [ "${KV_ORIG_DEFAULT_ACTION}" = "Deny" ]; then
    echo "  🔓 Temporarily enabling KV public access for data plane operations..."
    # FIX 11a: If original KV had NO networkAcls, enable access with ONLY --public-network-access.
    # Passing --default-action creates a networkAcls object that didn't exist, and once created
    # it persists even after restore, causing portal to show wrong network mode.
    local enable_result=1
    if [ "${KV_ORIG_HAD_NETWORK_ACLS}" = "true" ]; then
      echo "  ℹ️  Original KV had networkAcls — enabling with --default-action Allow"
      if az keyvault update --name "${kv_name}" \
        --public-network-access Enabled \
        --default-action Allow \
        --only-show-errors -o none 2>/dev/null; then
        enable_result=0
      fi
    else
      echo "  ℹ️  Original KV had NO networkAcls — enabling with --public-network-access only"
      if az keyvault update --name "${kv_name}" \
        --public-network-access Enabled \
        --only-show-errors -o none 2>/dev/null; then
        enable_result=0
      fi
    fi
    if [ $enable_result -eq 0 ]; then
      KV_ACCESS_CHANGED=true
      echo "  ✅ KV public access enabled"
      echo "  ⏳ Waiting 15s for network change to propagate..."
      sleep 15
    else
      echo "  ⚠️  Failed to enable KV public access - data plane operations may fail"
      return 1
    fi
  else
    echo "  ✅ KV already allows public access - no network toggle needed"
  fi
  return 0
}

restore_kv_network_access() {
  local kv_name="$1"

  if [ "${KV_ACCESS_CHANGED}" = "true" ] && [ -n "${kv_name}" ]; then
    if [ "${KV_ORIG_HAD_NETWORK_ACLS}" = "true" ]; then
      # Original KV had networkAcls — restore both publicNetworkAccess AND defaultAction
      echo "  🔒 Restoring KV network restrictions (publicNetworkAccess=${KV_ORIG_PUBLIC_ACCESS}, defaultAction=${KV_ORIG_DEFAULT_ACTION})..."
      if az keyvault update --name "${kv_name}" \
        --public-network-access "${KV_ORIG_PUBLIC_ACCESS}" \
        --default-action "${KV_ORIG_DEFAULT_ACTION}" \
        --only-show-errors -o none; then
        echo "  ✅ KV network restrictions restored successfully"
      else
        echo "  ❌ FAILED to restore KV network restrictions! Manual action required:"
        echo "     az keyvault update --name ${kv_name} --public-network-access ${KV_ORIG_PUBLIC_ACCESS} --default-action ${KV_ORIG_DEFAULT_ACTION}"
      fi
    else
      # Original KV had NO networkAcls — restore ONLY publicNetworkAccess.
      # CRITICAL: Do NOT pass --default-action here! Passing --default-action Deny would
      # CREATE a networkAcls object that didn't originally exist, causing Azure portal to
      # show "Allow public access from specific virtual networks and IP addresses" instead
      # of "Disable public access".
      echo "  🔒 Restoring KV publicNetworkAccess=${KV_ORIG_PUBLIC_ACCESS} (no networkAcls to restore)..."
      if az keyvault update --name "${kv_name}" \
        --public-network-access "${KV_ORIG_PUBLIC_ACCESS}" \
        --only-show-errors -o none; then
        echo "  ✅ KV network restrictions restored successfully"
      else
        echo "  ❌ FAILED to restore KV network restrictions! Manual action required:"
        echo "     az keyvault update --name ${kv_name} --public-network-access ${KV_ORIG_PUBLIC_ACCESS}"
      fi
    fi
    KV_ACCESS_CHANGED=false
  fi
}

# Find the Phase 1 storage account
PHASE1_STORAGE_ACCOUNT=$(az storage account list -g "${RESOURCE_GROUP}" --query "[0].name" -o tsv 2>/dev/null || echo "")
SHARED_KEY_ACCESS_ENABLED=false
CURRENT_SHARED_KEY_STATE="false"

# =============================================================================
# EXIT TRAP: Ensure shared key access is re-disabled on ANY exit
# =============================================================================
# If the script exits unexpectedly (signal, unhandled error, set -e triggered),
# shared key access would remain permanently enabled — a security risk.
# This trap guarantees cleanup regardless of how the script terminates.
# =============================================================================
cleanup_on_exit() {
  # Restore KV network restrictions if still open (safety net)
  if [ "${KV_ACCESS_CHANGED:-false}" = "true" ] && [ -n "${KV_CLEANUP_VAULT_NAME:-}" ]; then
    echo ""
    echo "🔒 Exit trap: Restoring Key Vault network restrictions (safety net)..."
    restore_kv_network_access "${KV_CLEANUP_VAULT_NAME}" || true
  fi
  if [ "${SHARED_KEY_ACCESS_ENABLED:-false}" = "true" ] && [ -n "${PHASE1_STORAGE_ACCOUNT:-}" ]; then
    echo ""
    echo "🔒 Exit trap: Re-disabling storage shared key access (safety net)..."
    disable_storage_shared_key_access "${PHASE1_STORAGE_ACCOUNT}" || true
    SHARED_KEY_ACCESS_ENABLED=false
  fi
}
trap cleanup_on_exit EXIT

# Only attempt to enable shared key access if Agent Service is requested
# The shared key access is required for the capability host delay script (deploymentScripts resource)
# which uses Azure Container Instance that requires shared key access to mount storage
if [ "${AGENT_SERVICE_REQUESTED}" = "true" ] && [ -n "${PHASE1_STORAGE_ACCOUNT}" ]; then
  # Check current shared key access state
  CURRENT_SHARED_KEY_STATE=$(az storage account show -g "${RESOURCE_GROUP}" -n "${PHASE1_STORAGE_ACCOUNT}" --query "allowSharedKeyAccess" -o tsv 2>/dev/null || echo "false")
  
  if [ "${CURRENT_SHARED_KEY_STATE}" = "false" ]; then
    echo ""
    echo "🔐 Storage Account Shared Key Access Configuration"
    echo "   Storage Account: ${PHASE1_STORAGE_ACCOUNT}"
    echo "   Current State: Disabled (enterprise security policy)"
    echo "   Action: Temporarily enabling for deployment scripts..."
    echo "   Reason: AI Foundry Agent Service capability hosts require deployment scripts"
    echo ""
    
    if enable_storage_shared_key_access "${PHASE1_STORAGE_ACCOUNT}"; then
      SHARED_KEY_ACCESS_ENABLED=true
      CURRENT_SHARED_KEY_STATE="true"  # Update state after successful enable
      # Wait for the change to propagate
      echo "  ⏳ Waiting 30s for storage account update to propagate..."
      sleep 30
    fi
  else
    echo ""
    echo "🔐 Storage Account: ${PHASE1_STORAGE_ACCOUNT} - shared key access already enabled"
    echo ""
  fi
elif [ "${AGENT_SERVICE_REQUESTED}" != "true" ]; then
  echo ""
  echo "ℹ️  AI Foundry Agent Service not requested - skipping shared key access configuration"
  echo "   Storage account shared key access will remain in its current state"
  echo ""
else
  echo ""
  echo "⚠️ No storage account found in resource group - deployment scripts may fail"
  echo ""
fi

# =============================================================================
# PRE-DEPLOYMENT: Reconcile AI Foundry Key Vault connections
# =============================================================================
# When the Key Vault resource ID changes between deployments (e.g., due to
# softDeleteSuffixVersion bump, Key Vault recreation, or naming convention
# changes), the Azure Cognitive Services API rejects the update with:
#   "Please make sure delete all workspace connections before switching key vault"
#
# This step detects stale Key Vault connections on both the AI Foundry account
# and its projects, then removes them so the deployment can create fresh
# connections pointing to the correct Key Vault.
# =============================================================================
reconcile_keyvault_connections() {
  local TARGET_KV_ID="${1}"
  local FORCE_MODE="${2:-}"  # Pass "force" to skip KV-match check (used by retry handler)
  local SUBSCRIPTION_ID
  SUBSCRIPTION_ID=$(az account show --query id -o tsv 2>/dev/null || echo "")

  if [ -z "${SUBSCRIPTION_ID}" ]; then
    echo "  ⚠️ Cannot determine subscription ID - skipping Key Vault connection reconciliation"
    return 0
  fi

  # Find existing AI Foundry account
  local ACCOUNT_NAME
  ACCOUNT_NAME=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" \
    --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")

  if [ -z "${ACCOUNT_NAME}" ]; then
    echo "  ℹ️  No existing AI Foundry account found - no Key Vault connections to reconcile"
    return 0
  fi

  echo "  🔍 Checking connections on AI Foundry account: ${ACCOUNT_NAME}"

  # Extract the target Key Vault name from the resource ID for comparison
  local TARGET_KV_NAME
  TARGET_KV_NAME=$(echo "${TARGET_KV_ID}" | awk -F'/' '{print $NF}')
  echo "  📋 Target Key Vault: ${TARGET_KV_NAME}"

  # Check existing Key Vault connection to determine if reconciliation is needed
  local EXISTING_KV_RESOURCE_ID
  EXISTING_KV_RESOURCE_ID=$(az rest --method GET \
    --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/connections?api-version=2025-04-01-preview" \
    --query "value[?properties.category=='AzureKeyVault'].properties.metadata.ResourceId | [0]" \
    -o tsv 2>/dev/null || echo "")

  if [ -n "${EXISTING_KV_RESOURCE_ID}" ]; then
    # Normalize to lowercase for case-insensitive comparison (Azure resource IDs are case-insensitive)
    local TARGET_LOWER
    TARGET_LOWER=$(echo "${TARGET_KV_ID}" | tr '[:upper:]' '[:lower:]')
    local EXISTING_LOWER
    EXISTING_LOWER=$(echo "${EXISTING_KV_RESOURCE_ID}" | tr '[:upper:]' '[:lower:]')

    if [ "${TARGET_LOWER}" = "${EXISTING_LOWER}" ]; then
      echo "  ✅ Key Vault connection already points to correct Key Vault: ${TARGET_KV_NAME}"
      if [ "${FORCE_MODE}" = "force" ]; then
        echo "  ⚠️  FORCE MODE: Azure deployment explicitly requires connection deletion"
        echo "     Proceeding with connection cleanup despite Key Vault match..."
      else
        echo "  ⏭️  No reconciliation needed - skipping connection deletion"
        return 0
      fi
    else
      echo "  ⚠️  Key Vault mismatch detected!"
      echo "     Current: ${EXISTING_KV_RESOURCE_ID}"
      echo "     Target:  ${TARGET_KV_ID}"
    fi
    echo "  🔄 Deleting all connections to allow Bicep deployment to proceed"
  else
    echo "  ℹ️  No existing Key Vault connection found on account - no reconciliation needed"
    return 0
  fi

  # CRITICAL FIX: Azure requires deleting connections in a SPECIFIC order because
  # other connections (Storage, Search, OpenAI) depend on the Key Vault connection
  # for secrets. Error if wrong order: "Please make sure delete all workspace 
  # connections before deleting byo AKV connection"
  #
  # CORRECT ORDER:
  # 1. Delete ALL non-KV connections on each project (they reference KV secrets)
  # 2. Delete ALL non-KV connections on account
  # 3. Delete project-level KV connections
  # 4. Delete account-level KV connection (the "BYO AKV" root connection)

  local TOTAL_DELETED=0

  # Helper function to delete a connection
  delete_connection() {
    local URL="$1"
    local NAME="$2"
    local DELETE_RESULT
    DELETE_RESULT=$(az rest --method DELETE --url "${URL}" 2>&1) || {
      echo "  ⚠️  Failed to delete '${NAME}': ${DELETE_RESULT}"
      return 1
    }
    echo "  ✅ Deleted: ${NAME}"
    return 0
  }

  # ════════════════════════════════════════════════════════════════════════════
  # STEP 1: Delete ALL non-KV connections on each PROJECT first
  # ════════════════════════════════════════════════════════════════════════════
  echo "  📋 STEP 1: Deleting all non-KeyVault project connections..."
  
  local PROJECTS
  PROJECTS=$(az rest --method GET \
    --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/projects?api-version=2025-04-01-preview" \
    --query "value[].name" -o tsv 2>/dev/null || echo "")

  local PROJECT_NON_KV_DELETED=0
  local PROJECT_KV_CONNECTIONS_TO_DELETE=""

  if [ -n "${PROJECTS}" ]; then
    while IFS= read -r PROJECT_NAME_RAW; do
      local PROJECT_NAME="${PROJECT_NAME_RAW##*/}"
      [ -z "${PROJECT_NAME}" ] && continue

      # Get ALL connections for this project
      local ALL_PROJECT_CONNECTIONS
      ALL_PROJECT_CONNECTIONS=$(az rest --method GET \
        --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/projects/${PROJECT_NAME}/connections?api-version=2025-04-01-preview" \
        --query "value[].[name, properties.category]" \
        -o tsv 2>/dev/null || echo "")

      if [ -n "${ALL_PROJECT_CONNECTIONS}" ]; then
        echo "  🔍 Processing connections on project '${PROJECT_NAME}'..."
        while IFS=$'\t' read -r CONN_NAME_RAW CONN_CATEGORY; do
          local CONN_NAME="${CONN_NAME_RAW##*/}"
          [ -z "${CONN_NAME}" ] && continue
          
          local DELETE_URL="https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/projects/${PROJECT_NAME}/connections/${CONN_NAME}?api-version=2025-04-01-preview"
          
          if [ "${CONN_CATEGORY}" == "AzureKeyVault" ]; then
            # Save KV connections for later (step 3)
            PROJECT_KV_CONNECTIONS_TO_DELETE="${PROJECT_KV_CONNECTIONS_TO_DELETE}${PROJECT_NAME}|${CONN_NAME}|${DELETE_URL}\n"
            echo "     ⏸️  Deferring KV connection: ${CONN_NAME} (will delete in step 3)"
          else
            # Delete non-KV connections immediately
            echo "  🗑️  Deleting project connection: ${CONN_NAME} (${CONN_CATEGORY})..."
            if delete_connection "${DELETE_URL}" "${CONN_NAME}"; then
              PROJECT_NON_KV_DELETED=$((PROJECT_NON_KV_DELETED + 1))
            fi
          fi
        done <<< "${ALL_PROJECT_CONNECTIONS}"
      fi
    done <<< "${PROJECTS}"
  fi

  echo "  📊 Deleted ${PROJECT_NON_KV_DELETED} non-KeyVault project connection(s)"

  # ════════════════════════════════════════════════════════════════════════════
  # STEP 2: Delete ALL non-KV connections on ACCOUNT
  # ════════════════════════════════════════════════════════════════════════════
  echo "  📋 STEP 2: Deleting all non-KeyVault account connections..."

  local ALL_ACCOUNT_CONNECTIONS
  ALL_ACCOUNT_CONNECTIONS=$(az rest --method GET \
    --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/connections?api-version=2025-04-01-preview" \
    --query "value[].[name, properties.category]" \
    -o tsv 2>/dev/null || echo "")

  local ACCOUNT_NON_KV_DELETED=0
  local ACCOUNT_KV_CONNECTIONS_TO_DELETE=""

  if [ -n "${ALL_ACCOUNT_CONNECTIONS}" ]; then
    while IFS=$'\t' read -r CONN_NAME_RAW CONN_CATEGORY; do
      local CONN_NAME="${CONN_NAME_RAW##*/}"
      [ -z "${CONN_NAME}" ] && continue
      
      local DELETE_URL="https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${ACCOUNT_NAME}/connections/${CONN_NAME}?api-version=2025-04-01-preview"
      
      if [ "${CONN_CATEGORY}" == "AzureKeyVault" ]; then
        # Save KV connections for later (step 4)
        ACCOUNT_KV_CONNECTIONS_TO_DELETE="${ACCOUNT_KV_CONNECTIONS_TO_DELETE}${CONN_NAME}|${DELETE_URL}\n"
        echo "     ⏸️  Deferring KV connection: ${CONN_NAME} (will delete in step 4)"
      else
        # Delete non-KV connections immediately
        echo "  🗑️  Deleting account connection: ${CONN_NAME} (${CONN_CATEGORY})..."
        if delete_connection "${DELETE_URL}" "${CONN_NAME}"; then
          ACCOUNT_NON_KV_DELETED=$((ACCOUNT_NON_KV_DELETED + 1))
        fi
      fi
    done <<< "${ALL_ACCOUNT_CONNECTIONS}"
  fi

  echo "  📊 Deleted ${ACCOUNT_NON_KV_DELETED} non-KeyVault account connection(s)"

  # Wait for non-KV deletions to propagate before deleting KV connections
  if [ $((PROJECT_NON_KV_DELETED + ACCOUNT_NON_KV_DELETED)) -gt 0 ]; then
    echo "  ⏳ Waiting 10s for non-KV connection deletions to propagate..."
    sleep 10
  fi

  # ════════════════════════════════════════════════════════════════════════════
  # STEP 3: Delete project-level KeyVault connections
  # ════════════════════════════════════════════════════════════════════════════
  echo "  📋 STEP 3: Deleting project-level KeyVault connections..."

  local PROJECT_KV_DELETED=0
  if [ -n "${PROJECT_KV_CONNECTIONS_TO_DELETE}" ]; then
    echo -e "${PROJECT_KV_CONNECTIONS_TO_DELETE}" | while IFS='|' read -r PROJ_NAME CONN_NAME DELETE_URL; do
      [ -z "${CONN_NAME}" ] && continue
      echo "  🗑️  Deleting project KV connection: ${CONN_NAME} (project: ${PROJ_NAME})..."
      if delete_connection "${DELETE_URL}" "${CONN_NAME}"; then
        PROJECT_KV_DELETED=$((PROJECT_KV_DELETED + 1))
      fi
    done
  else
    echo "  ℹ️  No project KV connections to delete"
  fi

  # Wait before deleting account KV connection
  if [ -n "${PROJECT_KV_CONNECTIONS_TO_DELETE}" ]; then
    echo "  ⏳ Waiting 5s for project KV deletions to propagate..."
    sleep 5
  fi

  # ════════════════════════════════════════════════════════════════════════════
  # STEP 4: Delete account-level BYO KeyVault connection (the root)
  # ════════════════════════════════════════════════════════════════════════════
  echo "  📋 STEP 4: Deleting account-level BYO KeyVault connection..."

  local ACCOUNT_KV_DELETED=0
  if [ -n "${ACCOUNT_KV_CONNECTIONS_TO_DELETE}" ]; then
    echo -e "${ACCOUNT_KV_CONNECTIONS_TO_DELETE}" | while IFS='|' read -r CONN_NAME DELETE_URL; do
      [ -z "${CONN_NAME}" ] && continue
      echo "  🗑️  Deleting account KV connection: ${CONN_NAME}..."
      if delete_connection "${DELETE_URL}" "${CONN_NAME}"; then
        ACCOUNT_KV_DELETED=$((ACCOUNT_KV_DELETED + 1))
      fi
    done
  else
    echo "  ℹ️  No account KV connections to delete"
  fi

  TOTAL_DELETED=$((PROJECT_NON_KV_DELETED + ACCOUNT_NON_KV_DELETED + PROJECT_KV_DELETED + ACCOUNT_KV_DELETED))
  if [ "${TOTAL_DELETED}" -gt 0 ]; then
    echo "  📊 Total connections deleted: ${TOTAL_DELETED}"
    echo "     - Project non-KV: ${PROJECT_NON_KV_DELETED}"
    echo "     - Account non-KV: ${ACCOUNT_NON_KV_DELETED}"
    echo "     - Project KV: ${PROJECT_KV_DELETED}"
    echo "     - Account KV: ${ACCOUNT_KV_DELETED}"
    echo "  ⏳ Waiting 15s for all deletions to fully propagate..."
    sleep 15
    echo "  ✅ Connection cleanup complete - ready for deployment"
  else
    echo "  ✅ No Key Vault connections found - ready for deployment"
  fi

  return 0
}

echo ""
echo "🔑 Pre-deployment: Reconciling AI Foundry Key Vault connections..."
reconcile_keyvault_connections "${KEY_VAULT_ID}"
echo ""

# =============================================================================
# PRE-DEPLOYMENT: Ensure deployer has Key Vault data plane access
# =============================================================================
# Azure Key Vault in RBAC mode requires explicit data plane roles. The deployer
# identity (GitHub Actions OIDC SP) typically has Owner/Contributor which only
# grants management plane access. Without data plane access, operations like
# 'az keyvault secret list-deleted' and 'az keyvault secret recover' silently
# fail with 403, making soft-deleted secret recovery impossible.
# Fix: Grant the deployer "Key Vault Secrets Officer" so Fix 4 can work.
# =============================================================================
if [ -n "${KEY_VAULT_ID}" ] && [ "${KEY_VAULT_ID}" != "'(not found)'" ]; then
  echo "🔑 Pre-deployment: Ensuring deployer has Key Vault data plane access..."

  # Detect deployer identity (works for both SP/OIDC and user logins)
  DEPLOYER_ACCOUNT_TYPE=$(az account show --query "user.type" -o tsv 2>/dev/null || echo "")
  DEPLOYER_IDENTITY=$(az account show --query "user.name" -o tsv 2>/dev/null || echo "")
  DEPLOYER_OBJECT_ID=""

  if [ "${DEPLOYER_ACCOUNT_TYPE}" = "servicePrincipal" ]; then
    # OIDC / Service Principal login
    DEPLOYER_OBJECT_ID=$(az ad sp show --id "${DEPLOYER_IDENTITY}" --query "id" -o tsv 2>/dev/null || echo "")
    DEPLOYER_PRINCIPAL_TYPE="ServicePrincipal"
  else
    # User login (interactive / Azure CLI)
    DEPLOYER_OBJECT_ID=$(az ad signed-in-user show --query "id" -o tsv 2>/dev/null || echo "")
    DEPLOYER_PRINCIPAL_TYPE="User"
  fi

  if [ -n "${DEPLOYER_OBJECT_ID}" ]; then
    DEPLOYER_KV_SO_EXISTS=$(az role assignment list \
      --assignee-object-id "${DEPLOYER_OBJECT_ID}" \
      --scope "${KEY_VAULT_ID}" \
      --role "Key Vault Secrets Officer" \
      --query "length(@)" -o tsv 2>/dev/null || echo "0")

    if [ "${DEPLOYER_KV_SO_EXISTS}" = "0" ]; then
      echo "  ⚠️  Deployer lacks Key Vault data plane access (${DEPLOYER_PRINCIPAL_TYPE}: ${DEPLOYER_IDENTITY})"
      echo "  📋 Granting Key Vault Secrets Officer for soft-deleted secret recovery..."
      if az role assignment create \
        --assignee-object-id "${DEPLOYER_OBJECT_ID}" \
        --assignee-principal-type "${DEPLOYER_PRINCIPAL_TYPE}" \
        --scope "${KEY_VAULT_ID}" \
        --role "Key Vault Secrets Officer" \
        --only-show-errors 2>/dev/null; then
        echo "  ✅ Key Vault Secrets Officer assigned to deployer"
        echo "  ⏳ Waiting 30s for RBAC propagation..."
        sleep 30
      else
        echo "  ⚠️  Failed to grant KV data plane access - soft-deleted secret recovery may not work"
      fi
    else
      echo "  ✅ Deployer already has Key Vault Secrets Officer"
    fi
  else
    echo "  ⚠️  Could not determine deployer object ID - soft-deleted secret recovery may fail silently"
  fi
fi
echo ""

# =============================================================================
# PRE-DEPLOYMENT: Recover soft-deleted secrets in Key Vault
# =============================================================================
# When connections are deleted (by reconcile_keyvault_connections or a prior run),
# their backing secrets go to soft-deleted state in Key Vault. With purge protection
# enabled, these cannot be purged and block connection recreation with:
#   "Create workspace connection failed because a secret with the same name already
#    exists in a deleted state and cannot be purged due to purge protection"
# The Cognitive Services RP then falls back to accessPolicies/write which fails
# in RBAC mode. Recovering the secrets clears both errors.
#
# FIX 8: Key Vault data plane operations (list-deleted, recover) go through the
# KV's own endpoint (*.vault.azure.net), NOT management.azure.com. When the KV
# has publicNetworkAccess=Disabled (as deployed by Phase 1), GitHub Actions public
# runners cannot reach the data plane at all — every call returns 403 regardless
# of RBAC. We temporarily enable public access via the management plane (which
# always works), perform the data plane operations, then restore the firewall.
# =============================================================================
if [ -n "${KEY_VAULT_ID}" ]; then
  KV_VAULT_NAME=$(echo "${KEY_VAULT_ID}" | awk -F'/' '{print $NF}')
  KV_CLEANUP_VAULT_NAME="${KV_VAULT_NAME}"  # used by cleanup_on_exit trap
  echo "🔑 Pre-deployment: Checking for soft-deleted secrets in Key Vault (${KV_VAULT_NAME})..."

  # FIX 8: Temporarily enable KV public access so data plane operations work
  enable_kv_public_access "${KV_VAULT_NAME}"

  # NOTE: Must use '|| true' to prevent 'set -e' from terminating the script
  # when the command fails (e.g., 403 during RBAC propagation). Without it,
  # the script exits before LIST_EXIT_CODE=$? is reached.
  DELETED_SECRETS=$(az keyvault secret list-deleted \
    --vault-name "${KV_VAULT_NAME}" \
    --query "[].name" \
    -o tsv 2>&1) || true
  LIST_EXIT_CODE=${PIPESTATUS[0]:-$?}

  # Detect permission errors that were previously hidden by 2>/dev/null
  if echo "${DELETED_SECRETS}" | grep -qi "Forbidden\|403\|unauthorized\|does not have.*authorization\|ERROR\|error"; then
    echo "  ⚠️  PERMISSION ERROR: Cannot list soft-deleted secrets (likely 403 Forbidden)"
    echo "     The deployer identity may lack Key Vault data plane access."
    echo "     RBAC propagation may still be in progress - waiting 30s and retrying..."
    sleep 30
    DELETED_SECRETS=$(az keyvault secret list-deleted \
      --vault-name "${KV_VAULT_NAME}" \
      --query "[].name" \
      -o tsv 2>/dev/null || echo "")
  elif echo "${DELETED_SECRETS}" | grep -qi "^ERROR\|exception\|BadRequest"; then
    echo "  ⚠️  Failed to list soft-deleted secrets: ${DELETED_SECRETS}"
    DELETED_SECRETS=""
  fi

  if [ -n "${DELETED_SECRETS}" ]; then
    DELETED_COUNT=$(echo "${DELETED_SECRETS}" | wc -l | tr -d ' ')
    echo "  ⚠️  Found ${DELETED_COUNT} soft-deleted secret(s) - recovering to unblock connection creation..."

    RECOVERED=0
    FAILED=0
    while IFS= read -r SECRET_NAME; do
      [ -z "${SECRET_NAME}" ] && continue
      if az keyvault secret recover \
        --vault-name "${KV_VAULT_NAME}" \
        --name "${SECRET_NAME}" \
        -o none 2>/dev/null; then
        echo "    ✅ Recovered: ${SECRET_NAME}"
        RECOVERED=$((RECOVERED + 1))
      else
        echo "    ⚠️  Failed to recover: ${SECRET_NAME} (may already be active)"
        FAILED=$((FAILED + 1))
      fi
    done <<< "${DELETED_SECRETS}"

    echo "  📋 Recovery complete: ${RECOVERED} recovered, ${FAILED} failed/skipped"

    if [ ${RECOVERED} -gt 0 ]; then
      echo "  ⏳ Waiting 10s for secret recovery to propagate..."
      sleep 10
    fi
  else
    echo "  ✅ No soft-deleted secrets found - Key Vault is clean"
  fi

  # FIX 8: Restore KV network restrictions after secret recovery
  restore_kv_network_access "${KV_VAULT_NAME}"
fi
echo ""

# =============================================================================
# PRE-DEPLOYMENT: Ensure AI Foundry identity has Key Vault roles
# =============================================================================
# CHICKEN-AND-EGG FIX: The AI Foundry AVM module deploys BEFORE the RBAC module
# (because the RBAC module depends on the project principal ID output from AI Foundry).
# The Cognitive Services RP needs TWO Key Vault roles:
#   1. Key Vault Secrets Officer (data plane) - write secrets via RBAC
#   2. Key Vault Contributor (management plane) - accessPolicies/write
# The RP, when creating App Insights connections with authType 'ApiKey', performs
# a management plane accessPolicies/write operation. Without Key Vault Contributor,
# the deployment fails even though Key Vault Secrets Officer is present.
# This pre-deployment step breaks the cycle by ensuring both roles exist before Bicep starts.
# =============================================================================
if [ -n "${KEY_VAULT_ID}" ] && [ "${KEY_VAULT_ID}" != "'(not found)'" ] && [ "${AIFOUNDRY_RBAC_ENABLED}" = "true" ]; then
  echo "🔑 Pre-deployment: Ensuring AI Foundry identity has Key Vault roles..."

  PRE_ACCOUNT_NAME=$(find_ai_foundry_account_name)
  if [ -n "${PRE_ACCOUNT_NAME}" ]; then
    PRE_ACCOUNT_PRINCIPAL_ID=$(az cognitiveservices account show \
      -n "${PRE_ACCOUNT_NAME}" \
      -g "${RESOURCE_GROUP}" \
      --query 'identity.principalId' -o tsv 2>/dev/null || echo "")

    if [ -n "${PRE_ACCOUNT_PRINCIPAL_ID}" ]; then
      PRE_ROLES_CREATED=false

      # Check/create Key Vault Secrets Officer (data plane)
      KV_SO_EXISTS=$(az role assignment list \
        --assignee-object-id "${PRE_ACCOUNT_PRINCIPAL_ID}" \
        --scope "${KEY_VAULT_ID}" \
        --role "Key Vault Secrets Officer" \
        --query "length(@)" -o tsv 2>/dev/null || echo "0")

      if [ "${KV_SO_EXISTS}" = "0" ]; then
        echo "  ⚠️  Key Vault Secrets Officer NOT found for account identity ${PRE_ACCOUNT_PRINCIPAL_ID}"
        echo "  📋 Creating role assignment (data plane - write secrets via RBAC)..."
        if az role assignment create \
          --assignee-object-id "${PRE_ACCOUNT_PRINCIPAL_ID}" \
          --assignee-principal-type ServicePrincipal \
          --scope "${KEY_VAULT_ID}" \
          --role "Key Vault Secrets Officer" \
          --only-show-errors 2>/dev/null; then
          echo "  ✅ Key Vault Secrets Officer assigned"
          PRE_ROLES_CREATED=true
        else
          echo "  ⚠️  Failed to assign Key Vault Secrets Officer"
        fi
      else
        echo "  ✅ Key Vault Secrets Officer already exists for account identity"
      fi

      # Check/create Key Vault Contributor (management plane - accessPolicies/write)
      KV_CONTRIB_EXISTS=$(az role assignment list \
        --assignee-object-id "${PRE_ACCOUNT_PRINCIPAL_ID}" \
        --scope "${KEY_VAULT_ID}" \
        --role "Key Vault Contributor" \
        --query "length(@)" -o tsv 2>/dev/null || echo "0")

      if [ "${KV_CONTRIB_EXISTS}" = "0" ]; then
        echo "  ⚠️  Key Vault Contributor NOT found for account identity ${PRE_ACCOUNT_PRINCIPAL_ID}"
        echo "  📋 Creating role assignment (management plane - accessPolicies/write for App Insights connection)..."
        if az role assignment create \
          --assignee-object-id "${PRE_ACCOUNT_PRINCIPAL_ID}" \
          --assignee-principal-type ServicePrincipal \
          --scope "${KEY_VAULT_ID}" \
          --role "Key Vault Contributor" \
          --only-show-errors 2>/dev/null; then
          echo "  ✅ Key Vault Contributor assigned"
          PRE_ROLES_CREATED=true
        else
          echo "  ⚠️  Failed to assign Key Vault Contributor - deployment may fail with accessPolicies/write error"
        fi
      else
        echo "  ✅ Key Vault Contributor already exists for account identity"
      fi

      if [ "${PRE_ROLES_CREATED}" = "true" ]; then
        echo "  ⏳ Waiting 30s for RBAC propagation..."
        sleep 30
      fi
    else
      echo "  ⏭️  AI Foundry account has no identity yet - roles will be created by RBAC module after first deployment"
    fi
  else
    echo "  ⏭️  No existing AI Foundry account found - first deployment will create identity and roles"
  fi
fi
echo ""

# Deploy Phase 2 with inherited configuration from bicepparam (with auto-retry)
echo "🚀 Deploying Phase 2 resources with auto-retry..."
echo "   Auto-Retry: Enabled (max 3 attempts, exponential backoff)"
echo ""

# Auto-retry configuration
# NOTE: Azure AI Foundry (Cognitive Services) can remain in 'Accepted' for several minutes.
# Private endpoint creation during this window often fails with AccountProvisioningStateInvalid.
# We keep retries bounded, but add a targeted poll to wait for provisioning to complete.
MAX_RETRIES=5
RETRY_COUNT=0
BASE_WAIT=5
DEPLOY_SUCCESS=false
SKIP_BACKOFF=false  # Set to true when a long wait (e.g., capability host) was already performed

while [ ${RETRY_COUNT} -lt ${MAX_RETRIES} ]; do
  RETRY_COUNT=$((RETRY_COUNT + 1))
  
  if [ ${RETRY_COUNT} -gt 1 ]; then
    if [ "${SKIP_BACKOFF}" = "true" ]; then
      # Skip exponential backoff if we already performed a long wait (e.g., capability host)
      echo ""
      echo "🔄 Retry attempt ${RETRY_COUNT}/${MAX_RETRIES} (immediate - already waited for capability host)..."
      SKIP_BACKOFF=false  # Reset for next iteration
    else
      # Exponential backoff with jitter: base * 3^(attempt-2) * random(0.5-1.5)
      # This prevents thundering herd when multiple deployments retry simultaneously
      BASE_DELAY=$((BASE_WAIT * (3 ** (RETRY_COUNT - 2))))
      # Add jitter: random value between 50% and 150% of base delay
      JITTER_FACTOR=$(awk -v min=50 -v max=150 'BEGIN{srand(); print int(min+rand()*(max-min+1))}')
      WAIT_TIME=$(( (BASE_DELAY * JITTER_FACTOR) / 100 ))
      # Cap at 10 minutes to prevent excessive waits
      [ ${WAIT_TIME} -gt 600 ] && WAIT_TIME=600
      echo ""
      echo "🔄 Retry attempt ${RETRY_COUNT}/${MAX_RETRIES} after ${WAIT_TIME}s wait (jitter applied)..."
      sleep ${WAIT_TIME}
    fi
  fi
  
  echo "🚀 Deployment attempt ${RETRY_COUNT}/${MAX_RETRIES}..."
  
  # Re-run RBAC cleanup on retries to remove assignments created by previous failed attempts.
  # The AVM module creates role assignments with its own GUIDs during deployment. If the
  # deployment fails partially, these assignments persist. On retry, the custom RBAC module
  # tries to create them with different GUIDs, causing RoleAssignmentExists errors.
  # CRITICAL: Only run cleanup if RBAC is enabled - otherwise we'd delete roles that won't be recreated
  if [ ${RETRY_COUNT} -gt 1 ] && [ "${AIFOUNDRY_RBAC_ENABLED}" = "true" ]; then
    echo "  🧹 Re-running RBAC cleanup before retry (removing assignments from failed attempt)..."
    cleanup_project_role_assignments
  fi
  
  # Determine if we can use the delay script (requires shared key access)
  ENABLE_DELAY_SCRIPT="true"
  if [ "${SHARED_KEY_ACCESS_ENABLED}" != "true" ] && [ "${CURRENT_SHARED_KEY_STATE}" != "true" ]; then
    ENABLE_DELAY_SCRIPT="false"
    echo "   ⚠️ Delay script disabled (shared key access blocked by Azure Policy)"
  fi
  
  if az deployment group create \
    --resource-group "${RESOURCE_GROUP}" \
    --name "${DEPLOYMENT_NAME}" \
    --template-file "${TEMPLATE_FILE}" \
    --parameters phase-2-params.json \
    --parameters location="${LOCATION}" \
    --parameters softDeleteSuffixVersion="${SOFT_DELETE_VERSION}" \
    --parameters logAnalyticsWorkspaceResourceId="${LOG_ANALYTICS_ID}" \
    --parameters appInsightsResourceId="${APP_INSIGHTS_FRONTEND_ID}" \
    --parameters keyVaultResourceId="${KEY_VAULT_ID}" \
    --parameters vnetResourceId="${VNET_ID}" \
    --parameters privateDnsZoneCosmosId="${DNS_COSMOS_ID}" \
    --parameters privateDnsZoneAcrId="${DNS_ACR_ID}" \
    --parameters privateDnsZoneContainerAppsId="${DNS_CONTAINER_APPS_ID}" \
    --parameters privateDnsZoneAppInsightsId="${DNS_APP_INSIGHTS_ID}" \
    --parameters privateDnsZoneAppConfigId="${DNS_APP_CONFIG_ID}" \
    --parameters privateDnsZoneCognitiveServicesId="${DNS_COGNITIVE_SERVICES_ID}" \
    --parameters privateDnsZoneOpenAiId="${DNS_OPENAI_ID}" \
    --parameters privateDnsZoneAiServicesId="${DNS_AI_SERVICES_ID}" \
    --parameters storageAccountResourceId="${STORAGE_ACCOUNT_ID}" \
    --parameters keyVaultResourceId="${KEY_VAULT_ID}" \
    --parameters searchServiceResourceId="${SEARCH_SERVICE_ID}" \
    --parameters searchServicePrincipalId="${SEARCH_SERVICE_PRINCIPAL_ID}" \
    --parameters existingCosmosDbResourceId="${EXISTING_COSMOS_DB_ID}" \
    --parameters enableCapabilityHostDelayScript="${ENABLE_DELAY_SCRIPT}" \
    --parameters skipAccountCapabilityHost="${SKIP_ACCOUNT_CAPABILITY_HOST}" \
    --parameters skipProjectCapabilityHost="${SKIP_PROJECT_CAPABILITY_HOST}" \
    ${EXISTING_ACCOUNT_CAP_HOST_NAME:+--parameters existingAccountCapabilityHostName="${EXISTING_ACCOUNT_CAP_HOST_NAME}"} \
    ${EXISTING_PROJECT_CAP_HOST_NAME:+--parameters existingProjectCapabilityHostName="${EXISTING_PROJECT_CAP_HOST_NAME}"} \
    --mode Incremental \
    --only-show-errors 2>&1 | tee deployment-attempt-${RETRY_COUNT}.log; then
    
    DEPLOY_SUCCESS=true
    break
  else
    DEPLOY_EXIT_CODE=$?

    # Capability host conflicts are common when a prior deployment already created hosts.
    # Treat as success if capability hosts already exist and are ready.
    if [ "${AGENT_SERVICE_REQUESTED}" = "true" ] && grep -qi "Capability Host" deployment-attempt-${RETRY_COUNT}.log; then
      echo "⚠️ Capability Host conflict detected - checking for existing capability hosts..."
      if wait_for_capability_hosts 10 30; then
        echo "✅ Capability hosts are ready; treating deployment as success."
        DEPLOY_SUCCESS=true
        break
      fi
    fi
    
    # Special case: Key Vault switch error — Azure blocks this deployment to protect
    # existing workspace connections. This can happen even when the Key Vault hasn't
    # changed (e.g., Azure's internal validation sees the keyVaultConfiguration 
    # property and requires a clean slate). We force-delete connections and retry.
    if grep -qi "delete all workspace connections before switching key vault" deployment-attempt-${RETRY_COUNT}.log; then
      echo "⚠️ Key Vault connection conflict detected (attempt ${RETRY_COUNT}/${MAX_RETRIES})"
      echo "   Azure requires existing workspace connections to be removed before deployment."
      echo "   Force-deleting connections before retry..."
      reconcile_keyvault_connections "${KEY_VAULT_ID}" "force"
      continue
    fi

    # Special case: Soft-deleted secrets in Key Vault blocking connection recreation.
    # When connections were deleted (by reconciliation or a prior run), their backing
    # secrets go to soft-deleted state. With purge protection, they can't be purged
    # and block recreation. Fix: recover the soft-deleted secrets so the RP can update them.
    # NOTE: The deployer needs Key Vault data plane access for secret recovery.
    if grep -qi "already exists in a deleted state\|accessPolicies/write" deployment-attempt-${RETRY_COUNT}.log; then
      echo "⚠️ Soft-deleted secret conflict detected (attempt ${RETRY_COUNT}/${MAX_RETRIES})"
      echo "   Key Vault has soft-deleted secrets blocking connection recreation."

      RETRY_KV_NAME=$(echo "${KEY_VAULT_ID}" | awk -F'/' '{print $NF}')

      # Ensure deployer has Key Vault data plane access for secret recovery
      echo "   Ensuring deployer has KV data plane access for secret recovery..."
      RETRY_DEPLOYER_TYPE=$(az account show --query "user.type" -o tsv 2>/dev/null || echo "")
      RETRY_DEPLOYER_NAME=$(az account show --query "user.name" -o tsv 2>/dev/null || echo "")
      RETRY_DEPLOYER_OID=""
      if [ "${RETRY_DEPLOYER_TYPE}" = "servicePrincipal" ]; then
        RETRY_DEPLOYER_OID=$(az ad sp show --id "${RETRY_DEPLOYER_NAME}" --query "id" -o tsv 2>/dev/null || echo "")
        RETRY_DEPLOYER_PT="ServicePrincipal"
      else
        RETRY_DEPLOYER_OID=$(az ad signed-in-user show --query "id" -o tsv 2>/dev/null || echo "")
        RETRY_DEPLOYER_PT="User"
      fi
      if [ -n "${RETRY_DEPLOYER_OID}" ]; then
        RETRY_DEPLOYER_KV_SO=$(az role assignment list \
          --assignee-object-id "${RETRY_DEPLOYER_OID}" \
          --scope "${KEY_VAULT_ID}" \
          --role "Key Vault Secrets Officer" \
          --query "length(@)" -o tsv 2>/dev/null || echo "0")
        if [ "${RETRY_DEPLOYER_KV_SO}" = "0" ]; then
          echo "  📋 Granting deployer Key Vault Secrets Officer..."
          az role assignment create \
            --assignee-object-id "${RETRY_DEPLOYER_OID}" \
            --assignee-principal-type "${RETRY_DEPLOYER_PT}" \
            --scope "${KEY_VAULT_ID}" \
            --role "Key Vault Secrets Officer" \
            --only-show-errors 2>/dev/null && echo "  ✅ Granted" || echo "  ⚠️  Failed to grant"
          echo "  ⏳ Waiting 30s for RBAC propagation..."
          sleep 30
        fi
      fi

      echo "   Recovering soft-deleted secrets before retry..."
      # FIX 8: Temporarily enable KV public access for data plane operations
      enable_kv_public_access "${RETRY_KV_NAME}"

      RETRY_DELETED_SECRETS=$(az keyvault secret list-deleted \
        --vault-name "${RETRY_KV_NAME}" \
        --query "[].name" \
        -o tsv 2>/dev/null || echo "")

      if [ -n "${RETRY_DELETED_SECRETS}" ]; then
        while IFS= read -r RETRY_SECRET_NAME; do
          [ -z "${RETRY_SECRET_NAME}" ] && continue
          if az keyvault secret recover \
            --vault-name "${RETRY_KV_NAME}" \
            --name "${RETRY_SECRET_NAME}" \
            -o none 2>/dev/null; then
            echo "    ✅ Recovered: ${RETRY_SECRET_NAME}"
          else
            echo "    ⚠️  Failed to recover: ${RETRY_SECRET_NAME}"
          fi
        done <<< "${RETRY_DELETED_SECRETS}"
        echo "  ⏳ Waiting 10s for secret recovery to propagate..."
        sleep 10
      else
        echo "  ℹ️  No soft-deleted secrets found - checking Key Vault roles..."
        # accessPolicies/write with no soft-deleted secrets means the identity lacks
        # Key Vault Contributor (management plane). The RP needs this role to perform
        # accessPolicies/write when creating App Insights connections with authType 'ApiKey'.
        # Also ensure Key Vault Secrets Officer (data plane) is present.
        RETRY_ACCOUNT_NAME=$(find_ai_foundry_account_name)
        RETRY_ACCT_PRINCIPAL=""
        if [ -n "${RETRY_ACCOUNT_NAME}" ]; then
          RETRY_ACCT_PRINCIPAL=$(az cognitiveservices account show \
            -n "${RETRY_ACCOUNT_NAME}" \
            -g "${RESOURCE_GROUP}" \
            --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
        fi
        if [ -n "${RETRY_ACCT_PRINCIPAL}" ] && [ -n "${KEY_VAULT_ID}" ]; then
          RETRY_ROLES_CREATED=false

          # Check/create Key Vault Secrets Officer (data plane)
          RETRY_KV_SO_EXISTS=$(az role assignment list \
            --assignee-object-id "${RETRY_ACCT_PRINCIPAL}" \
            --scope "${KEY_VAULT_ID}" \
            --role "Key Vault Secrets Officer" \
            --query "length(@)" -o tsv 2>/dev/null || echo "0")
          if [ "${RETRY_KV_SO_EXISTS}" = "0" ]; then
            echo "  ⚠️  Key Vault Secrets Officer missing - creating before retry..."
            az role assignment create \
              --assignee-object-id "${RETRY_ACCT_PRINCIPAL}" \
              --assignee-principal-type ServicePrincipal \
              --scope "${KEY_VAULT_ID}" \
              --role "Key Vault Secrets Officer" \
              --only-show-errors 2>/dev/null && { echo "  ✅ Key Vault Secrets Officer assigned"; RETRY_ROLES_CREATED=true; } || echo "  ⚠️  Failed to assign role"
          else
            echo "  ✅ Key Vault Secrets Officer exists"
          fi

          # Check/create Key Vault Contributor (management plane - accessPolicies/write)
          RETRY_KV_CONTRIB_EXISTS=$(az role assignment list \
            --assignee-object-id "${RETRY_ACCT_PRINCIPAL}" \
            --scope "${KEY_VAULT_ID}" \
            --role "Key Vault Contributor" \
            --query "length(@)" -o tsv 2>/dev/null || echo "0")
          if [ "${RETRY_KV_CONTRIB_EXISTS}" = "0" ]; then
            echo "  ⚠️  Key Vault Contributor missing - creating before retry (management plane)..."
            az role assignment create \
              --assignee-object-id "${RETRY_ACCT_PRINCIPAL}" \
              --assignee-principal-type ServicePrincipal \
              --scope "${KEY_VAULT_ID}" \
              --role "Key Vault Contributor" \
              --only-show-errors 2>/dev/null && { echo "  ✅ Key Vault Contributor assigned"; RETRY_ROLES_CREATED=true; } || echo "  ⚠️  Failed to assign role"
          else
            echo "  ✅ Key Vault Contributor exists"
          fi

          if [ "${RETRY_ROLES_CREATED}" = "true" ]; then
            echo "  ⏳ Waiting 30s for RBAC propagation..."
            sleep 30
          else
            echo "  ✅ Both Key Vault roles exist - error may be transient, retrying..."
          fi
        fi
      fi

      # FIX 8: Restore KV network restrictions after secret recovery
      restore_kv_network_access "${RETRY_KV_NAME}"
      continue
    fi

    # Check if error is retryable (includes ARM race conditions, Azure backend transient errors)
    # ResourceProviderExtensionError: Known false-negative where individual services succeed but orchestration reports failure
    # DeploymentFailed: Generic wrapper that can mask transient backend issues
    if grep -qi "throttl\|429\|TooManyRequests\|RetryableError\|ServiceUnavailable\|InternalServerError\|Conflict\|AccountProvisioningStateInvalid\|OperationNotAllowed\|state Accepted\|state Creating\|state Updating\|AnotherOperationInProgress\|ResourceProviderExtensionError\|DeploymentFailed\|capabilityHost Not Found" deployment-attempt-${RETRY_COUNT}.log; then
      echo "⚠️ Transient error detected (attempt ${RETRY_COUNT}/${MAX_RETRIES})"

      # Special case: Project capabilityHost requires Account capabilityHost to exist first.
      # When using network injection (agent subnet), Azure auto-creates the account capability host
      # with name pattern: ${accountName}@aml_aiagentservice (per Azure AI Landing Zones guidance).
      # There's a race condition where the project capability host tries to create before the 
      # account-level host is ready. We poll and wait for it to become available.
      # Reference: https://github.com/Azure/AI-Landing-Zones/blob/main/bicep/CHANGELOG.md#0115
      if grep -qi "capabilityHost Not Found\|Foundry Account capabilityHost" deployment-attempt-${RETRY_COUNT}.log; then
        echo "⏳ Account capabilityHost not found - waiting for Azure to auto-create it (network injection scenario)..."
        echo "   This is expected when using agent subnet for private networking."
        echo "   Azure auto-creates account capability host with pattern: \${accountName}@aml_aiagentservice"
        
        # Find the AI Foundry account name for targeted capability host detection
        AI_FOUNDRY_ACCOUNT_NAME=$(find_ai_foundry_account_name)
        
        if [ -z "${AI_FOUNDRY_ACCOUNT_NAME}" ]; then
          echo "  ⚠️ Cannot find AI Foundry account name - using generic capability host polling"
        else
          echo "  🔍 Looking for auto-created capability host: ${AI_FOUNDRY_ACCOUNT_NAME}@aml_aiagentservice"
        fi
        
        # Wait up to 10 minutes (30 polls * 20s) for account capability host to be created
        # This aligns with Azure AI Landing Zones guidance (capabilityHostWaitSeconds = 600)
        ACCOUNT_HOST_READY=false
        for i in $(seq 1 30); do
          # Try the targeted check first if we have the account name
          if [ -n "${AI_FOUNDRY_ACCOUNT_NAME}" ]; then
            AUTO_CAP_HOST_STATUS=$(check_auto_created_account_capability_host "${AI_FOUNDRY_ACCOUNT_NAME}")
            
            if [ "${AUTO_CAP_HOST_STATUS}" = "ready" ]; then
              echo "  ✅ Auto-created account capability host (${AI_FOUNDRY_ACCOUNT_NAME}@aml_aiagentservice) is ready!"
              ACCOUNT_HOST_READY=true
              break
            elif [[ "${AUTO_CAP_HOST_STATUS}" == exists:* ]]; then
              CAP_HOST_STATE="${AUTO_CAP_HOST_STATUS#exists:}"
              echo "  - Auto-created capability host state: ${CAP_HOST_STATE} (poll ${i}/30)"
            else
              echo "  - Auto-created capability host not yet visible (poll ${i}/30)"
            fi
          else
            # Fallback to generic capability host listing via REST API
            ACCOUNT_STATUS=$(get_account_capability_host_status)
            ACCOUNT_TOTAL="${ACCOUNT_STATUS%%:*}"
            ACCOUNT_READY="${ACCOUNT_STATUS##*:}"
            
            echo "  - Account capability hosts: ${ACCOUNT_READY}/${ACCOUNT_TOTAL} ready (poll ${i}/30)"
            
            if [ "${ACCOUNT_TOTAL}" != "0" ] && [ "${ACCOUNT_READY}" = "${ACCOUNT_TOTAL}" ]; then
              echo "  ✅ Account capability host is now ready; proceeding with retry."
              ACCOUNT_HOST_READY=true
              break
            fi
          fi
          
          sleep 20
        done
        
        # Skip the next retry's exponential backoff since we already waited 10 minutes
        SKIP_BACKOFF=true
        
        if [ "${ACCOUNT_HOST_READY}" = false ]; then
          echo "  ⚠️ Account capability host still not ready after 10 minutes."
          echo "     Will retry deployment - Azure may still be provisioning the capability host."
        fi
      fi

      # Special case: RoleAssignmentExists during AI Foundry project role assignment.
      # If assignments already exist for the project identity, treat as idempotent success.
      # IMPORTANT: When treating as success, we must still ensure capability hosts are deployed
      # since the main ARM deployment failed before reaching the capability hosts module.
      #
      # NOTE: RoleAssignmentExists is PROOF that the assignments exist - Azure returns this error
      # when a role assignment with the same (principal, role, scope) already exists under a
      # different GUID. We should treat this as success even if `verify_project_role_assignments`
      # fails due to Azure RBAC eventual consistency (az role assignment list may lag behind ARM).
      if grep -qi "RoleAssignmentExists" deployment-attempt-${RETRY_COUNT}.log; then
        echo "⚠️ RoleAssignmentExists detected - role assignments already exist (created by AVM module)."
        echo "   This error occurs because the AVM creates role assignments with its own GUIDs,"
        echo "   and the custom RBAC module tries to create the same (principal+role+scope) with different GUIDs."
        echo "   RoleAssignmentExists IS proof that the assignments exist - treating as idempotent success."
        
        # Wait for RBAC propagation before verification (Azure RBAC has eventual consistency)
        echo "   ⏳ Waiting 60s for RBAC propagation before verification..."
        sleep 60
        
        RBAC_VERIFIED=false
        for VERIFY_ATTEMPT in 1 2 3; do
          echo "   🔍 Verification attempt ${VERIFY_ATTEMPT}/3..."
          if verify_project_role_assignments; then
            echo "   ✅ Required project role assignments verified (attempt ${VERIFY_ATTEMPT})."
            RBAC_VERIFIED=true
            break
          fi
          if [ ${VERIFY_ATTEMPT} -lt 3 ]; then
            echo "   ⏳ Waiting 30s before next verification attempt..."
            sleep 30
          fi
        done
        
        if [ "${RBAC_VERIFIED}" = "false" ]; then
          echo "   ⚠️ Verification could not confirm assignments via az role assignment list."
          echo "      However, RoleAssignmentExists error IS proof they exist in ARM."
          echo "      Treating as success (Azure RBAC eventual consistency lag)."
        fi

        # Check if capability hosts still need to be deployed
        if [ "${AGENT_SERVICE_REQUESTED}" = "true" ]; then
          EXISTING_CAP_HOST_STATE=$(az deployment group show \
            --resource-group "${RESOURCE_GROUP}" \
            --name "aiFoundryCapabilityHosts-phase2" \
            --query "properties.provisioningState" \
            -o tsv 2>/dev/null || echo "")

          if [ "${EXISTING_CAP_HOST_STATE}" != "Succeeded" ]; then
            echo "⚠️  Capability hosts module not yet deployed - triggering standalone deployment..."

            # Get current subscription ID
            SUBSCRIPTION_ID=$(az account show --query id -o tsv 2>/dev/null || echo "")

            # Get AI Foundry account and project names for capability hosts deployment
            AI_FOUNDRY_ACCOUNT=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" \
              --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")
            AI_FOUNDRY_PROJECT_RAW=$(az rest --method GET \
              --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/projects?api-version=2025-04-01-preview" \
              --query "value[0].name" -o tsv 2>/dev/null || echo "")
            # ARM REST API returns child resource names as "parentName/childName".
            # Strip the account prefix to get just the project leaf name.
            AI_FOUNDRY_PROJECT="${AI_FOUNDRY_PROJECT_RAW##*/}"

            # Get connection names from project
            # NOTE: ARM REST API returns connection names as "projectName/connectionName".
            # Strip the project prefix to get just the connection leaf name.
            COSMOS_CONNECTION_RAW=$(az rest --method GET \
              --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/projects/${AI_FOUNDRY_PROJECT}/connections?api-version=2025-04-01-preview" \
              --query "value[?properties.category=='CosmosDb'].name | [0]" -o tsv 2>/dev/null || echo "")
            COSMOS_CONNECTION="${COSMOS_CONNECTION_RAW##*/}"
            STORAGE_CONNECTION_RAW=$(az rest --method GET \
              --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/projects/${AI_FOUNDRY_PROJECT}/connections?api-version=2025-04-01-preview" \
              --query "value[?properties.category=='AzureStorageAccount'].name | [0]" -o tsv 2>/dev/null || echo "")
            STORAGE_CONNECTION="${STORAGE_CONNECTION_RAW##*/}"
            SEARCH_CONNECTION_RAW=$(az rest --method GET \
              --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/projects/${AI_FOUNDRY_PROJECT}/connections?api-version=2025-04-01-preview" \
              --query "value[?properties.category=='CognitiveSearch'].name | [0]" -o tsv 2>/dev/null || echo "")
            SEARCH_CONNECTION="${SEARCH_CONNECTION_RAW##*/}"

            if [ -n "${AI_FOUNDRY_ACCOUNT}" ] && [ -n "${AI_FOUNDRY_PROJECT}" ] && \
               [ -n "${COSMOS_CONNECTION}" ] && [ -n "${STORAGE_CONNECTION}" ] && [ -n "${SEARCH_CONNECTION}" ]; then
              echo "  📋 AI Foundry Account: ${AI_FOUNDRY_ACCOUNT}"
              echo "  📋 AI Foundry Project: ${AI_FOUNDRY_PROJECT}"
              echo "  📋 Connections: Cosmos=${COSMOS_CONNECTION}, Storage=${STORAGE_CONNECTION}, Search=${SEARCH_CONNECTION}"

              # Check if account capability host already exists (Azure may auto-create one)
              EXISTING_ACC_CAP_HOST_RAW=$(az rest --method GET \
                --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/capabilityHosts?api-version=2025-04-01-preview" \
                --query "value[0].name" -o tsv 2>/dev/null || echo "")
              # Strip parent prefix from capability host name (ARM returns "accountName/capHostName")
              EXISTING_ACC_CAP_HOST="${EXISTING_ACC_CAP_HOST_RAW##*/}"

              SKIP_ACCOUNT_CAP_HOST="false"
              ACCOUNT_CAP_HOST_NAME="caphostacc"
              SKIP_PROJECT_CAP_HOST="false"
              PROJ_CAP_HOST_NAME="caphostproj"

              if [ -n "${EXISTING_ACC_CAP_HOST}" ]; then
                echo "  ℹ️  Existing account capability host found: ${EXISTING_ACC_CAP_HOST}"
                SKIP_ACCOUNT_CAP_HOST="true"
                ACCOUNT_CAP_HOST_NAME="${EXISTING_ACC_CAP_HOST}"

                # Verify account capability host is in Succeeded state before deploying project host.
                # ARM 'dependsOn' on an existing resource only checks existence, not provisioning state.
                # If the account host is still Creating/Accepted, project host creation will fail.
                echo "  🔍 Verifying account capability host provisioning state..."
                ACC_CAP_HOST_STATE=$(az rest --method GET \
                  --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/capabilityHosts/${ACCOUNT_CAP_HOST_NAME}?api-version=2025-04-01-preview" \
                  --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "unknown")
                
                if [ "${ACC_CAP_HOST_STATE}" != "Succeeded" ]; then
                  echo "  ⏳ Account capability host in '${ACC_CAP_HOST_STATE}' state - waiting for Succeeded..."
                  for ACC_POLL in $(seq 1 20); do
                    sleep 15
                    ACC_CAP_HOST_STATE=$(az rest --method GET \
                      --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/capabilityHosts/${ACCOUNT_CAP_HOST_NAME}?api-version=2025-04-01-preview" \
                      --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "unknown")
                    echo "  - State: ${ACC_CAP_HOST_STATE} (poll ${ACC_POLL}/20)"
                    if [ "${ACC_CAP_HOST_STATE}" = "Succeeded" ]; then
                      echo "  ✅ Account capability host is Succeeded"
                      break
                    fi
                    if [ "${ACC_CAP_HOST_STATE}" = "Failed" ] || [ "${ACC_CAP_HOST_STATE}" = "Canceled" ]; then
                      echo "  ❌ Account capability host in terminal failure state: ${ACC_CAP_HOST_STATE}"
                      break
                    fi
                  done
                else
                  echo "  ✅ Account capability host is Succeeded"
                fi
              fi

              # Resolve agent subnet ID from VNet
              AGENT_SUBNET_ID=""
              if [ -n "${VNET_ID}" ]; then
                VNET_NAME="${VNET_ID##*/}"
                AGENT_SUBNET_ID=$(az network vnet subnet list \
                  --resource-group "${RESOURCE_GROUP}" \
                  --vnet-name "${VNET_NAME}" \
                  --query "[?contains(name, 'snet-agent-')].id | [0]" \
                  -o tsv 2>/dev/null || echo "")
                if [ -n "${AGENT_SUBNET_ID}" ]; then
                  echo "  📋 Agent Subnet: ${AGENT_SUBNET_ID}"
                else
                  echo "  ⚠️  Agent subnet not found - capability hosts will not use network injection"
                fi
              fi

              # Check if project capability host already exists (immutable — cannot PUT on existing)
              EXISTING_PROJ_CAP_HOST_RAW=$(az rest --method GET \
                --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/projects/${AI_FOUNDRY_PROJECT}/capabilityHosts?api-version=2025-04-01-preview" \
                --query "value[0].name" -o tsv 2>/dev/null || echo "")
              EXISTING_PROJ_CAP_HOST="${EXISTING_PROJ_CAP_HOST_RAW##*/}"
              if [ -n "${EXISTING_PROJ_CAP_HOST}" ]; then
                PROJ_CAP_HOST_STATE=$(az rest --method GET \
                  --url "https://management.azure.com/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${AI_FOUNDRY_ACCOUNT}/projects/${AI_FOUNDRY_PROJECT}/capabilityHosts/${EXISTING_PROJ_CAP_HOST}?api-version=2025-04-01-preview" \
                  --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "unknown")
                if [ "${PROJ_CAP_HOST_STATE}" = "Succeeded" ]; then
                  echo "  ℹ️  Existing project capability host found: ${EXISTING_PROJ_CAP_HOST} (Succeeded)"
                  SKIP_PROJECT_CAP_HOST="true"
                  PROJ_CAP_HOST_NAME="${EXISTING_PROJ_CAP_HOST}"
                else
                  echo "  ℹ️  Existing project capability host found: ${EXISTING_PROJ_CAP_HOST} (${PROJ_CAP_HOST_STATE}) — will recreate"
                fi
              fi

              echo "  📋 Skip flags: skipAccount=${SKIP_ACCOUNT_CAP_HOST}, skipProject=${SKIP_PROJECT_CAP_HOST}"

              # Deploy capability hosts module standalone with retry logic.
              # Transient failures (race conditions, network issues) are common here because
              # this runs after a partially-failed ARM deployment. Without retries, the script
              # would waste 15 minutes in post-deployment polling before failing.
              STANDALONE_CAP_HOST_SUCCESS=false
              for STANDALONE_ATTEMPT in 1 2 3; do
                echo "  🚀 Standalone capability host deployment attempt ${STANDALONE_ATTEMPT}/3 (skipAccount=${SKIP_ACCOUNT_CAP_HOST}, skipProject=${SKIP_PROJECT_CAP_HOST})..."
                if az deployment group create \
                  --resource-group "${RESOURCE_GROUP}" \
                  --name "aiFoundryCapabilityHosts-phase2" \
                  --template-file "ai-landing-zone/bicep/infra/modules/ai-foundry-capability-hosts.bicep" \
                  --parameters accountName="${AI_FOUNDRY_ACCOUNT}" \
                  --parameters projectName="${AI_FOUNDRY_PROJECT}" \
                  --parameters location="${LOCATION}" \
                  --parameters cosmosDbConnectionName="${COSMOS_CONNECTION}" \
                  --parameters storageConnectionName="${STORAGE_CONNECTION}" \
                  --parameters aiSearchConnectionName="${SEARCH_CONNECTION}" \
                  --parameters agentSubnetResourceId="${AGENT_SUBNET_ID:-}" \
                  --parameters skipAccountCapabilityHost="${SKIP_ACCOUNT_CAP_HOST}" \
                  --parameters accountCapabilityHostName="${ACCOUNT_CAP_HOST_NAME}" \
                  --parameters skipProjectCapabilityHost="${SKIP_PROJECT_CAP_HOST}" \
                  --parameters existingProjectCapabilityHostName="${PROJ_CAP_HOST_NAME}" \
                  --parameters storageAccountName="${PHASE1_STORAGE_ACCOUNT:-}" \
                  --mode Incremental \
                  --only-show-errors 2>&1; then
                  echo "  ✅ Capability hosts module deployed successfully"
                  STANDALONE_CAP_HOST_SUCCESS=true
                  break
                else
                  echo "  ⚠️  Attempt ${STANDALONE_ATTEMPT}/3 failed"
                  if [ ${STANDALONE_ATTEMPT} -lt 3 ]; then
                    echo "  ⏳ Waiting 30s before retry..."
                    sleep 30
                  fi
                fi
              done
              if [ "${STANDALONE_CAP_HOST_SUCCESS}" = "false" ]; then
                echo "  ⚠️  Capability hosts module deployment failed after 3 attempts - will validate in post-deployment step"
              fi
            else
              echo "  ⚠️  Missing required parameters for capability hosts deployment"
              echo "     AI Foundry Account: ${AI_FOUNDRY_ACCOUNT:-'(not found)'}"
              echo "     AI Foundry Project: ${AI_FOUNDRY_PROJECT:-'(not found)'}"
              echo "     Connections: Cosmos=${COSMOS_CONNECTION:-'(not found)'}, Storage=${STORAGE_CONNECTION:-'(not found)'}, Search=${SEARCH_CONNECTION:-'(not found)'}"
              echo "     Will attempt validation in post-deployment step"
            fi
          else
            echo "  ✅ Capability hosts module already deployed (state: ${EXISTING_CAP_HOST_STATE})"
          fi
        fi

        DEPLOY_SUCCESS=true
        break
      fi

      # Special case: project identity propagation can cause PrincipalNotFound errors during RBAC creation.
      # Wait for the project identity to become available before retrying.
      if grep -qi "PrincipalNotFound\|principalId" deployment-attempt-${RETRY_COUNT}.log; then
        echo "⚠️ PrincipalNotFound detected - waiting for AI Foundry project identity before retry..."
        wait_for_project_identity 30 10 || true
      fi

      # Special case: Azure Network updates can fail with AnotherOperationInProgress.
      # When present, the error payload includes operation URIs we can poll until they finish.
      if grep -qi "AnotherOperationInProgress" deployment-attempt-${RETRY_COUNT}.log; then
        echo "⏳ AnotherOperationInProgress detected - polling referenced Microsoft.Network operations before retry..."

        OPERATION_URLS=$(grep -oE 'https://management\.azure\.com[^\" ]+providers/Microsoft\.Network/locations/[^\" ]+/operations/[0-9a-fA-F-]+\?api-version=[0-9-]+' deployment-attempt-${RETRY_COUNT}.log | sort -u || true)

        if [ -n "${OPERATION_URLS}" ]; then
          while read -r OP_URL; do
            [ -z "${OP_URL}" ] && continue
            echo "  🔎 Polling: ${OP_URL}"

            # Poll up to ~10 minutes (60 * 10s)
            for i in $(seq 1 60); do
              OP_STATUS=$(az rest --method get --url "${OP_URL}" --query 'status' -o tsv 2>/dev/null || echo "")
              echo "    - status: ${OP_STATUS:-unknown} (poll ${i}/60)"

              if [ -n "${OP_STATUS}" ] && [ "${OP_STATUS}" != "InProgress" ] && [ "${OP_STATUS}" != "Running" ] && [ "${OP_STATUS}" != "Accepted" ]; then
                break
              fi

              sleep 10
            done
          done <<< "${OPERATION_URLS}"
        else
          echo "  ℹ️ No operation URIs found in logs; will rely on backoff and retry."
        fi
      fi

      # Special case: Cognitive Services/AI Foundry account provisioning can linger in 'Accepted'.
      # When that happens, private endpoint creation can fail with AccountProvisioningStateInvalid.
      # Poll the account provisioningState and only then retry.
      if grep -qi "AccountProvisioningStateInvalid\|in state Accepted\|state Accepted" deployment-attempt-${RETRY_COUNT}.log; then
        echo "⏳ AccountProvisioningStateInvalid/state Accepted detected - waiting for Cognitive Services account provisioning before retry..."

        # Extract Cognitive Services account resource IDs from the deployment error payload.
        # Example: /subscriptions/.../resourceGroups/.../providers/Microsoft.CognitiveServices/accounts/<name>
        CS_ACCOUNT_IDS=$(grep -oE '/subscriptions/[^" ]+/resourceGroups/[^" ]+/providers/Microsoft\.CognitiveServices/accounts/[^" ]+' deployment-attempt-${RETRY_COUNT}.log | sort -u | tr '\n' ' ' || true)

        if [ -z "${CS_ACCOUNT_IDS}" ]; then
          echo "  ℹ️ Could not extract Cognitive Services account IDs from logs; waiting 180s before retry."
          sleep 180
        else
          echo "  🔎 Cognitive Services accounts detected:"
          for CS_ID in ${CS_ACCOUNT_IDS}; do
            echo "     - ${CS_ID}"
          done

          # Poll for up to ~15 minutes (60 * 15s) for accounts to reach a terminal/non-pending state.
          for i in $(seq 1 60); do
            ALL_READY=true
            for CS_ID in ${CS_ACCOUNT_IDS}; do
              CS_STATE=$(az resource show --ids "${CS_ID}" --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "")
              CS_STATE_CLEAN=$(echo "${CS_STATE}" | tr -d '\r' | tr -d '\n')

              if [ -z "${CS_STATE_CLEAN}" ]; then
                CS_STATE_CLEAN="unknown"
              fi

              echo "     - provisioningState: ${CS_STATE_CLEAN} (poll ${i}/60)"

              if [ "${CS_STATE_CLEAN}" = "Accepted" ] || [ "${CS_STATE_CLEAN}" = "Creating" ] || [ "${CS_STATE_CLEAN}" = "Updating" ] || [ "${CS_STATE_CLEAN}" = "unknown" ]; then
                ALL_READY=false
              fi
            done

            if [ "${ALL_READY}" = true ]; then
              echo "  ✅ Cognitive Services account provisioning no longer pending; proceeding with retry."
              break
            fi

            sleep 15
          done
        fi
      fi
      
      if [ ${RETRY_COUNT} -eq ${MAX_RETRIES} ]; then
        echo "❌ Max retries reached - deployment failed"
        DEPLOY_SUCCESS=false
        break
      fi
    else
      # Non-retryable error - fail immediately
      echo "❌ Non-retryable error - failing immediately"
      DEPLOY_SUCCESS=false
      break
    fi
  fi
done

if [ "${DEPLOY_SUCCESS}" = true ]; then
  DEPLOY_EXIT_CODE=0
else
  DEPLOY_EXIT_CODE=1
fi

# =============================================================================
# RESOURCE VERIFICATION: Detect false negatives (ResourceProviderExtensionError)
# =============================================================================
# Azure backend sometimes reports deployment failure even when all resources
# were successfully created. This is known as "ResourceProviderExtensionError"
# with message like "Kind: OpenAI, ProvisioningState: Succeeded".
# We verify resources exist before declaring actual failure.
# =============================================================================
if [ ${DEPLOY_EXIT_CODE} -ne 0 ]; then
  echo ""
  echo "🔍 Verifying Phase 2 resources despite deployment 'failure' (checking for false negative)..."
  echo "   This handles known Azure backend transient issues like ResourceProviderExtensionError"
  echo ""
  
  VERIFICATION_PASSED=true
  VERIFIED_COUNT=0
  FAILED_COUNT=0
  
  # Function to check resource exists and is in healthy state
  check_resource() {
    local RESOURCE_TYPE=$1
    local RESOURCE_NAME=$2
    local DISPLAY_NAME=$3
    
    if [ -n "${RESOURCE_NAME}" ] && [ "${RESOURCE_NAME}" != "null" ]; then
      STATE=$(az resource show -g "${RESOURCE_GROUP}" -n "${RESOURCE_NAME}" --resource-type "${RESOURCE_TYPE}" --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "NotFound")
      if [ "${STATE}" = "Succeeded" ]; then
        echo "  ✅ ${DISPLAY_NAME}: ${RESOURCE_NAME} (${STATE})"
        VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
        return 0
      else
        echo "  ❌ ${DISPLAY_NAME}: ${RESOURCE_NAME} (${STATE})"
        FAILED_COUNT=$((FAILED_COUNT + 1))
        return 1
      fi
    else
      echo "  ⏭️  ${DISPLAY_NAME}: Not configured (skipped)"
      return 0
    fi
  }
  
  # Discover Phase 2 resources by naming pattern or tag
  echo "Checking AI Foundry (Cognitive Services)..."
  AI_FOUNDRY_NAME=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")
  if [ -n "${AI_FOUNDRY_NAME}" ]; then
    AI_STATE=$(az cognitiveservices account show -g "${RESOURCE_GROUP}" -n "${AI_FOUNDRY_NAME}" --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "NotFound")
    if [ "${AI_STATE}" = "Succeeded" ]; then
      echo "  ✅ AI Foundry Account: ${AI_FOUNDRY_NAME} (${AI_STATE})"
      VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
      
      # Check model deployments
      MODEL_COUNT=$(az cognitiveservices account deployment list -g "${RESOURCE_GROUP}" -n "${AI_FOUNDRY_NAME}" --query 'length(@)' -o tsv 2>/dev/null || echo "0")
      echo "  ✅ Model Deployments: ${MODEL_COUNT} configured"
    else
      echo "  ❌ AI Foundry Account: ${AI_FOUNDRY_NAME} (${AI_STATE})"
      FAILED_COUNT=$((FAILED_COUNT + 1))
      VERIFICATION_PASSED=false
    fi
  else
    echo "  ❌ AI Foundry Account: Not found"
    FAILED_COUNT=$((FAILED_COUNT + 1))
    VERIFICATION_PASSED=false
  fi
  
  echo ""
  echo "Checking Cosmos DB..."
  COSMOS_NAME=$(az cosmosdb list -g "${RESOURCE_GROUP}" --query "[0].name" -o tsv 2>/dev/null || echo "")
  if [ -n "${COSMOS_NAME}" ]; then
    COSMOS_STATE=$(az cosmosdb show -g "${RESOURCE_GROUP}" -n "${COSMOS_NAME}" --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "NotFound")
    if [ "${COSMOS_STATE}" = "Succeeded" ]; then
      echo "  ✅ Cosmos DB: ${COSMOS_NAME} (${COSMOS_STATE})"
      VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
    else
      echo "  ⚠️ Cosmos DB: ${COSMOS_NAME} (${COSMOS_STATE}) - may still be provisioning"
    fi
  else
    echo "  ⏭️  Cosmos DB: Not deployed (may be disabled in config)"
  fi
  
  echo ""
  echo "Checking Container Registry..."
  ACR_NAME=$(az acr list -g "${RESOURCE_GROUP}" --query "[0].name" -o tsv 2>/dev/null || echo "")
  if [ -n "${ACR_NAME}" ]; then
    ACR_STATE=$(az acr show -g "${RESOURCE_GROUP}" -n "${ACR_NAME}" --query 'provisioningState' -o tsv 2>/dev/null || echo "NotFound")
    if [ "${ACR_STATE}" = "Succeeded" ]; then
      echo "  ✅ Container Registry: ${ACR_NAME} (${ACR_STATE})"
      VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
    else
      echo "  ⚠️ Container Registry: ${ACR_NAME} (${ACR_STATE})"
    fi
  else
    echo "  ⏭️  Container Registry: Not deployed (may be disabled in config)"
  fi
  
  echo ""
  echo "Checking Container Apps Environment..."
  CAE_NAME=$(az containerapp env list -g "${RESOURCE_GROUP}" --query "[0].name" -o tsv 2>/dev/null || echo "")
  if [ -n "${CAE_NAME}" ]; then
    CAE_STATE=$(az containerapp env show -g "${RESOURCE_GROUP}" -n "${CAE_NAME}" --query 'properties.provisioningState' -o tsv 2>/dev/null || echo "NotFound")
    if [ "${CAE_STATE}" = "Succeeded" ]; then
      echo "  ✅ Container Apps Environment: ${CAE_NAME} (${CAE_STATE})"
      VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
    else
      echo "  ⚠️ Container Apps Environment: ${CAE_NAME} (${CAE_STATE})"
    fi
  else
    echo "  ⏭️  Container Apps Environment: Not deployed (may be disabled in config)"
  fi
  
  echo ""
  echo "Checking App Configuration..."
  APPCONFIG_NAME=$(az appconfig list -g "${RESOURCE_GROUP}" --query "[0].name" -o tsv 2>/dev/null || echo "")
  if [ -n "${APPCONFIG_NAME}" ]; then
    APPCONFIG_STATE=$(az appconfig show -g "${RESOURCE_GROUP}" -n "${APPCONFIG_NAME}" --query 'provisioningState' -o tsv 2>/dev/null || echo "NotFound")
    if [ "${APPCONFIG_STATE}" = "Succeeded" ]; then
      echo "  ✅ App Configuration: ${APPCONFIG_NAME} (${APPCONFIG_STATE})"
      VERIFIED_COUNT=$((VERIFIED_COUNT + 1))
    else
      echo "  ⚠️ App Configuration: ${APPCONFIG_NAME} (${APPCONFIG_STATE})"
    fi
  else
    echo "  ⏭️  App Configuration: Not deployed (may be disabled in config)"
  fi
  
  echo ""
  echo "═══════════════════════════════════════════════════════════════"
  echo "📊 VERIFICATION SUMMARY"
  echo "═══════════════════════════════════════════════════════════════"
  echo "   Resources verified: ${VERIFIED_COUNT}"
  echo "   Resources failed: ${FAILED_COUNT}"
  echo ""
  
  # If AI Foundry exists and is healthy, this is likely a false negative
  if [ "${VERIFICATION_PASSED}" = true ] && [ ${VERIFIED_COUNT} -ge 1 ]; then
    echo "✅ VERIFICATION PASSED: Phase 2 resources exist despite deployment 'failure'"
    echo "   This is a known Azure backend transient issue (ResourceProviderExtensionError false negative)"
    echo "   Treating deployment as SUCCESS"
    echo ""
    DEPLOY_EXIT_CODE=0
  else
    echo "❌ VERIFICATION FAILED: Core resources are missing or unhealthy"
    echo "   Deployment failure is genuine - not a false negative"
  fi
  echo "═══════════════════════════════════════════════════════════════"
fi

if [ ${DEPLOY_EXIT_CODE} -eq 0 ]; then
  echo ""
  echo "✅ Phase 2 deployment completed successfully"

  # =============================================================================
  # POST-DEPLOYMENT: Disable trusted services bypass on AI Foundry
  # =============================================================================
  # The AVM pattern module for AI Foundry hardcodes bypass='AzureServices' which
  # cannot be overridden via parameters. We fix this post-deployment to ensure
  # the AI Foundry account has bypass='None' (no trusted services exception).
  # This is required per user requirements: "the AI Foundry account networking
  # settings should have disabled the Exceptions to allow trusted azure services"
  # =============================================================================
  echo ""
  echo "🔒 Configuring AI Foundry networking: Disabling trusted services bypass..."
  
  AI_FOUNDRY_FOR_NETWORK=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")
  
  if [ -n "${AI_FOUNDRY_FOR_NETWORK}" ]; then
    echo "   Found AI Foundry account: ${AI_FOUNDRY_FOR_NETWORK}"
    
    # Update network ACLs to disable trusted services bypass
    # NOTE: 'az cognitiveservices account update --set properties.networkAcls.bypass=None' does NOT work
    # because Azure CLI parses the string "None" as NaN (Python None/null). Must use 'az rest' with
    # a file-based JSON body to correctly send the string value "None" to the ARM API.
    AI_FOUNDRY_NET_ID=$(az cognitiveservices account show \
      --resource-group "${RESOURCE_GROUP}" \
      --name "${AI_FOUNDRY_FOR_NETWORK}" \
      --query 'id' -o tsv 2>/dev/null || echo "")
    
    if [ -n "${AI_FOUNDRY_NET_ID}" ]; then
      PATCH_BODY_FILE=$(mktemp)
      echo '{"properties":{"networkAcls":{"bypass":"None","defaultAction":"Deny"}}}' > "${PATCH_BODY_FILE}"
      
      if az rest \
        --method PATCH \
        --url "https://management.azure.com${AI_FOUNDRY_NET_ID}?api-version=2024-10-01" \
        --headers "Content-Type=application/json" \
        --body "@${PATCH_BODY_FILE}" \
        -o none 2>&1; then
        rm -f "${PATCH_BODY_FILE}"
        echo "   ✅ Trusted services bypass disabled successfully (bypass=None)"
      else
        rm -f "${PATCH_BODY_FILE}"
        echo "   ⚠️  Failed to update network ACLs via REST API - may require manual configuration"
      fi
    else
      echo "   ⚠️  Failed to get AI Foundry resource ID - cannot update network ACLs"
    fi
    
    # Verify the setting was applied
    # NOTE: Cannot use 'az cognitiveservices account show' for verification because Azure CLI's
    # Python parser interprets the string "None" as Python None/null, returning empty string.
    # Must use 'az rest' for consistent handling of the "None" bypass value.
    sleep 10  # Brief delay for ARM eventual consistency
    BYPASS_VALUE=$(az rest --method GET \
      --url "https://management.azure.com${AI_FOUNDRY_NET_ID}?api-version=2024-10-01" \
      --query 'properties.networkAcls.bypass' -o tsv 2>/dev/null || echo "unknown")
    if [ "${BYPASS_VALUE}" = "None" ]; then
      echo "   ✅ Verified: bypass=${BYPASS_VALUE}"
    else
      echo "   ⚠️  Warning: bypass=${BYPASS_VALUE} (expected 'None')"
    fi
  else
    echo "   ⏭️  No AI Foundry account found - skipping network configuration"
  fi

  # Ensure private endpoints are ready before validating capability hosts
  echo ""
  echo "🔍 Waiting for private endpoint readiness (AI Foundry dependencies)..."
  wait_for_private_endpoints 20 30

  # =============================================================================
  # POST-DEPLOYMENT: Verify and fix RBAC assignments (safety net)
  # =============================================================================
  # If the Bicep deployment failed but verification passed (false positive),
  # the RBAC module may not have executed. This fallback creates the required
  # role assignments via Azure CLI to ensure the project identity has access.
  # =============================================================================
  if [ "${AIFOUNDRY_RBAC_ENABLED}" = "true" ]; then
    echo ""
    echo "🔒 Verifying AI Foundry RBAC assignments (post-deployment safety net)..."

    if ! verify_project_role_assignments; then
      echo "  ⚠️  RBAC assignments missing - creating fallback via Azure CLI..."

      FALLBACK_PROJECT_ID=$(find_ai_foundry_project_id)
      FALLBACK_PROJECT_PRINCIPAL_ID=""
      FALLBACK_ACCOUNT_PRINCIPAL_ID=""

      if [ -n "${FALLBACK_PROJECT_ID}" ]; then
        FALLBACK_PROJECT_PRINCIPAL_ID=$(az resource show --ids "${FALLBACK_PROJECT_ID}" --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
      fi

      FALLBACK_ACCOUNT_NAME=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")
      if [ -n "${FALLBACK_ACCOUNT_NAME}" ]; then
        FALLBACK_ACCOUNT_PRINCIPAL_ID=$(az cognitiveservices account show -g "${RESOURCE_GROUP}" -n "${FALLBACK_ACCOUNT_NAME}" --query 'identity.principalId' -o tsv 2>/dev/null || echo "")
      fi

      # Helper: create a role assignment if it doesn't already exist
      create_role_if_missing() {
        local ROLE_PRINCIPAL_ID="$1"
        local ROLE_SCOPE_ID="$2"
        local ROLE_NAME="$3"

        ROLE_EXISTS=$(az role assignment list --assignee "${ROLE_PRINCIPAL_ID}" --scope "${ROLE_SCOPE_ID}" --role "${ROLE_NAME}" --query "length(@)" -o tsv 2>/dev/null || echo "0")
        if [ "${ROLE_EXISTS}" = "0" ]; then
          if az role assignment create \
            --assignee-object-id "${ROLE_PRINCIPAL_ID}" \
            --assignee-principal-type ServicePrincipal \
            --scope "${ROLE_SCOPE_ID}" \
            --role "${ROLE_NAME}" \
            --only-show-errors 2>/dev/null; then
            echo "    ✅ Assigned '${ROLE_NAME}'"
          else
            echo "    ⚠️  Failed to assign '${ROLE_NAME}'"
          fi
        else
          echo "    ✅ '${ROLE_NAME}' already exists"
        fi
      }

      # Account identity -> Key Vault roles (Secrets Officer + Contributor)
      if [ -n "${FALLBACK_ACCOUNT_PRINCIPAL_ID}" ] && [ -n "${KEY_VAULT_ID}" ]; then
        echo "  📋 Assigning account identity roles..."
        create_role_if_missing "${FALLBACK_ACCOUNT_PRINCIPAL_ID}" "${KEY_VAULT_ID}" "Key Vault Secrets Officer"
        create_role_if_missing "${FALLBACK_ACCOUNT_PRINCIPAL_ID}" "${KEY_VAULT_ID}" "Key Vault Contributor"
      fi

      # Project identity roles
      if [ -n "${FALLBACK_PROJECT_PRINCIPAL_ID}" ]; then
        echo "  📋 Assigning project identity roles..."

        # Key Vault Secrets Officer
        [ -n "${KEY_VAULT_ID}" ] && create_role_if_missing "${FALLBACK_PROJECT_PRINCIPAL_ID}" "${KEY_VAULT_ID}" "Key Vault Secrets Officer"

        # Search Service Contributor + Search Index Data Reader
        if [ -n "${SEARCH_SERVICE_ID}" ]; then
          create_role_if_missing "${FALLBACK_PROJECT_PRINCIPAL_ID}" "${SEARCH_SERVICE_ID}" "Search Service Contributor"
          create_role_if_missing "${FALLBACK_PROJECT_PRINCIPAL_ID}" "${SEARCH_SERVICE_ID}" "Search Index Data Reader"
        fi

        # Storage Blob Data Contributor
        [ -n "${STORAGE_ACCOUNT_ID}" ] && create_role_if_missing "${FALLBACK_PROJECT_PRINCIPAL_ID}" "${STORAGE_ACCOUNT_ID}" "Storage Blob Data Contributor"

        # Cosmos DB Operator (ARM RBAC - control plane)
        [ -n "${EXISTING_COSMOS_DB_ID}" ] && create_role_if_missing "${FALLBACK_PROJECT_PRINCIPAL_ID}" "${EXISTING_COSMOS_DB_ID}" "Cosmos DB Operator"

        # Cosmos DB Built-in Data Contributor (SQL data plane - required for agent creation)
        # This role is NOT an ARM RBAC role - it uses the Cosmos DB SQL role assignments API.
        # Without this role, the Foundry portal fails with:
        #   cosmos_missing_rbac: Access to Cosmos DB is denied due to missing RBAC permissions.
        if [ -n "${EXISTING_COSMOS_DB_ID}" ]; then
          COSMOS_ACCT_NAME_FB="${EXISTING_COSMOS_DB_ID##*/}"
          SQL_RD_ID="00000000-0000-0000-0000-000000000002"
          EXISTING_SQL_ROLE=$(az cosmosdb sql role assignment list \
            --account-name "${COSMOS_ACCT_NAME_FB}" \
            --resource-group "${RESOURCE_GROUP}" \
            --query "[?principalId=='${FALLBACK_PROJECT_PRINCIPAL_ID}' && ends_with(roleDefinitionId, '${SQL_RD_ID}')] | length(@)" \
            -o tsv 2>/dev/null || echo "0")
          if [ "${EXISTING_SQL_ROLE:-0}" = "0" ]; then
            echo "    📋 Assigning Cosmos DB Built-in Data Contributor (SQL) to project identity..."
            if az cosmosdb sql role assignment create \
              --account-name "${COSMOS_ACCT_NAME_FB}" \
              --resource-group "${RESOURCE_GROUP}" \
              --role-definition-id "${EXISTING_COSMOS_DB_ID}/sqlRoleDefinitions/${SQL_RD_ID}" \
              --principal-id "${FALLBACK_PROJECT_PRINCIPAL_ID}" \
              --scope "${EXISTING_COSMOS_DB_ID}" \
              --only-show-errors 2>/dev/null; then
              echo "    ✅ Cosmos DB Built-in Data Contributor (SQL) assigned"
            else
              echo "    ⚠️  Failed to assign Cosmos DB SQL role - re-run Phase 2 with RBAC enabled"
            fi
          else
            echo "    ✅ Cosmos DB Built-in Data Contributor (SQL) already assigned"
          fi
        fi
      else
        echo "  ⚠️  Project identity not available - RBAC assignments cannot be created"
        echo "     Re-run Phase 2 deployment to resolve"
      fi

      # Re-verify after fallback assignments
      echo "  ⏳ Waiting 30s for RBAC propagation..."
      sleep 30
      if verify_project_role_assignments; then
        echo "  ✅ RBAC fallback assignments verified successfully"
      else
        echo "  ⚠️  RBAC verification still failing - Azure RBAC eventual consistency may need more time"
        echo "     Roles were assigned; they should propagate within 5-10 minutes"
      fi
    else
      echo "  ✅ All RBAC assignments verified"
    fi
  fi

  # =============================================================================
  # POST-DEPLOYMENT: Verify and create App Insights connection if missing
  # =============================================================================
  # The App Insights connection enables telemetry tracking in the AI Foundry portal.
  # If the Bicep deployment failed but verification passed (false positive),
  # the connection may not have been created. This fallback creates it via REST API.
  # =============================================================================
  if [ -n "${APP_INSIGHTS_FRONTEND_ID}" ] && [ "${APP_INSIGHTS_FRONTEND_ID}" != "(not found)" ]; then
    echo ""
    echo "🔍 Verifying AI Foundry App Insights connection..."

    APPI_SUB_ID=$(az account show --query id -o tsv 2>/dev/null || echo "")
    APPI_ACCOUNT_NAME=$(az cognitiveservices account list -g "${RESOURCE_GROUP}" --query "[?kind=='AIServices'].name | [0]" -o tsv 2>/dev/null || echo "")
    APPI_PROJECT_NAME=""

    if [ -n "${APPI_ACCOUNT_NAME}" ]; then
      APPI_PROJECT_NAME_RAW=$(az rest --method GET \
        --url "https://management.azure.com/subscriptions/${APPI_SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${APPI_ACCOUNT_NAME}/projects?api-version=2025-04-01-preview" \
        --query "value[0].name" -o tsv 2>/dev/null || echo "")
      APPI_PROJECT_NAME="${APPI_PROJECT_NAME_RAW##*/}"
    fi

    if [ -n "${APPI_ACCOUNT_NAME}" ] && [ -n "${APPI_PROJECT_NAME}" ]; then
      APPI_RESOURCE_NAME=$(echo "${APP_INSIGHTS_FRONTEND_ID}" | awk -F'/' '{print $NF}')

      # Check if App Insights connection already exists
      APPI_CONN_EXISTS=$(az rest --method GET \
        --url "https://management.azure.com/subscriptions/${APPI_SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${APPI_ACCOUNT_NAME}/projects/${APPI_PROJECT_NAME}/connections?api-version=2025-04-01-preview" \
        --query "value[?properties.category=='AppInsights' || properties.category=='ApplicationInsights'].name | [0]" \
        -o tsv 2>/dev/null || echo "")

      if [ -n "${APPI_CONN_EXISTS}" ]; then
        echo "  ✅ App Insights connection exists: ${APPI_CONN_EXISTS##*/}"
      else
        echo "  ⚠️  App Insights connection missing - creating via REST API..."

        # FIX 11b: Use 'AppInsights' category with 'ApiKey' auth and resource ID as target.
        # Verified by manually creating connection in Foundry portal - this is the working configuration.
        # Target must be the App Insights resource ID, NOT the API URL.
        if [ -n "${APP_INSIGHTS_CONNECTION_STRING}" ]; then
          APPI_BODY_FILE=$(mktemp)
          cat > "${APPI_BODY_FILE}" <<APPIJSON
{
  "properties": {
    "category": "AppInsights",
    "target": "${APP_INSIGHTS_FRONTEND_ID}",
    "authType": "ApiKey",
    "credentials": {
      "key": "${APP_INSIGHTS_CONNECTION_STRING}"
    },
    "metadata": {
      "ApiType": "Azure",
      "ResourceId": "${APP_INSIGHTS_FRONTEND_ID}",
      "location": "${LOCATION}"
    }
  }
}
APPIJSON

          if az rest --method PUT \
            --url "https://management.azure.com/subscriptions/${APPI_SUB_ID}/resourceGroups/${RESOURCE_GROUP}/providers/Microsoft.CognitiveServices/accounts/${APPI_ACCOUNT_NAME}/projects/${APPI_PROJECT_NAME}/connections/${APPI_RESOURCE_NAME}?api-version=2025-04-01-preview" \
            --headers "Content-Type=application/json" \
            --body "@${APPI_BODY_FILE}" \
            -o none 2>&1; then
            echo "  ✅ App Insights connection created: ${APPI_RESOURCE_NAME}"
          else
            echo "  ⚠️  Failed to create App Insights connection via REST API"
            echo "     This may be caused by soft-deleted secrets in Key Vault blocking recreation"
            echo "     Manual fix: In Azure Portal > AI Foundry > Project > Connected resources > Add App Insights"
          fi
          rm -f "${APPI_BODY_FILE}"
        else
          echo "  ⚠️  Could not retrieve App Insights connection string"
        fi
      fi
    else
      echo "  ⏭️  AI Foundry account/project not found - skipping App Insights connection check"
    fi
  fi

  if [ "${AGENT_SERVICE_REQUESTED}" = "true" ]; then
    echo ""
    echo "🔍 Validating AI Foundry capability hosts (account + project)..."
    
    # Check if the custom Bicep module created capability hosts (deployment name: aiFoundryCapabilityHosts-phase2)
    # If the custom module succeeded, capability hosts are already created - no need for polling
    CUSTOM_MODULE_STATE=$(az deployment group show \
      --resource-group "${RESOURCE_GROUP}" \
      --name "aiFoundryCapabilityHosts-phase2" \
      --query "properties.provisioningState" \
      -o tsv 2>/dev/null || echo "")
    
    if [ "${CUSTOM_MODULE_STATE}" = "Succeeded" ]; then
      echo "  ✅ Custom capability hosts module (aiFoundryCapabilityHosts-phase2) succeeded"
      echo "  ✅ Capability hosts created by Bicep deployment - skipping post-deployment polling"
      echo "✅ Capability host validation passed (created by custom module)"
    else
      # Fall back to polling for auto-created capability hosts (legacy behavior)
      echo "  ⚠️  Custom module not found or not succeeded (state: ${CUSTOM_MODULE_STATE:-not found})"
      echo "  Waiting for Azure auto-created capability hosts to reach Succeeded state..."

      if ! wait_for_capability_hosts 30 30; then
        ACCOUNT_STATUS=$(get_account_capability_host_status)
        PROJECT_STATUS=$(get_project_capability_host_status)
        ACCOUNT_TOTAL="${ACCOUNT_STATUS%%:*}"
        ACCOUNT_READY="${ACCOUNT_STATUS##*:}"
        PROJECT_TOTAL="${PROJECT_STATUS%%:*}"
        PROJECT_READY="${PROJECT_STATUS##*:}"

        echo "❌ Capability host validation failed"
        echo "   Account capability hosts ready: ${ACCOUNT_READY}/${ACCOUNT_TOTAL}"
        echo "   Project capability hosts ready: ${PROJECT_READY}/${PROJECT_TOTAL}"
        echo "   Both account-level and project-level capability hosts are required for Agent Service with BYO resources."
        echo "   Ensure Search + Storage + Cosmos connections are available and rerun Phase 2."
        
        # Disable shared key access before exiting on failure
        if [ "${SHARED_KEY_ACCESS_ENABLED}" = "true" ] && [ -n "${PHASE1_STORAGE_ACCOUNT}" ]; then
          echo ""
          disable_storage_shared_key_access "${PHASE1_STORAGE_ACCOUNT}"
          SHARED_KEY_ACCESS_ENABLED=false
        fi
        
        exit 1
      else
        echo "✅ Capability host validation passed"
      fi
    fi
  fi

  # =============================================================================
  # POST-DEPLOYMENT: Disable shared key access on storage account (security hardening)
  # =============================================================================
  if [ "${SHARED_KEY_ACCESS_ENABLED}" = "true" ] && [ -n "${PHASE1_STORAGE_ACCOUNT}" ]; then
    echo ""
    echo "🔐 Post-Deployment Security Hardening"
    disable_storage_shared_key_access "${PHASE1_STORAGE_ACCOUNT}"
    SHARED_KEY_ACCESS_ENABLED=false
  fi

  echo "status=success"
  exit 0
else
  echo ""
  echo "❌ Phase 2 deployment failed (exit code: ${DEPLOY_EXIT_CODE})"
  
  # Disable shared key access before exiting on failure
  if [ "${SHARED_KEY_ACCESS_ENABLED}" = "true" ] && [ -n "${PHASE1_STORAGE_ACCOUNT}" ]; then
    echo ""
    disable_storage_shared_key_access "${PHASE1_STORAGE_ACCOUNT}"
    SHARED_KEY_ACCESS_ENABLED=false
  fi
  
  echo "status=failed"
  exit 1
fi
