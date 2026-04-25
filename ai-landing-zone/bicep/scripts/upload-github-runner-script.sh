#!/bin/bash
# upload-github-runner-script.sh
# Purpose: Upload GitHub runner installation script to Azure Storage
# This script is called by the Phase 3 workflow when GitHub Runner is enabled
# It handles: storage discovery, network access, script upload, SAS token generation

set -euo pipefail

# Required environment variables
RESOURCE_GROUP="${RESOURCE_GROUP:?ERROR: RESOURCE_GROUP environment variable is required}"
WORKLOAD="${WORKLOAD:?ERROR: WORKLOAD environment variable is required}"
SCRIPT_PATH="${SCRIPT_PATH:?ERROR: SCRIPT_PATH environment variable is required}"

echo "🏃 GitHub Runner Configuration"
echo "================================"
echo ""
echo "📦 Automated Azure Storage setup for GitHub runner script..."

# Step 1: Identify Phase 1 storage account from deployment outputs
echo "  🔍 Discovering Phase 1 storage account from deployment outputs..."

# Get latest Phase 1 deployment name
PHASE1_DEPLOYMENT=$(az deployment group list \
  --resource-group "${RESOURCE_GROUP}" \
  --query "[?contains(name, 'ailz-phase1-') && !contains(name, '-core-')].{name:name, timestamp:properties.timestamp} | sort_by(@, &timestamp) | [-1].name" \
  -o tsv 2>/dev/null || echo "")

STORAGE_ACCOUNT=""
if [ -n "${PHASE1_DEPLOYMENT}" ]; then
  echo "     Found Phase 1 deployment: ${PHASE1_DEPLOYMENT}"
  # Get storage account name from Phase 1 deployment outputs
  STORAGE_ACCOUNT=$(az deployment group show \
    --resource-group "${RESOURCE_GROUP}" \
    --name "${PHASE1_DEPLOYMENT}" \
    --query "properties.outputs.storageName.value" \
    -o tsv 2>/dev/null || echo "")
fi

# Fallback: Query by naming convention if deployment output not found
if [ -z "${STORAGE_ACCOUNT}" ]; then
  echo "     Phase 1 deployment outputs not found, using naming convention fallback..."
  STORAGE_ACCOUNT=$(az storage account list \
    --resource-group "${RESOURCE_GROUP}" \
    --query "[?contains(name, 'st') && contains(name, '${WORKLOAD}')].name | [0]" \
    -o tsv 2>/dev/null || echo "")
fi

if [ -z "${STORAGE_ACCOUNT}" ]; then
  echo "❌ No storage account found in resource group ${RESOURCE_GROUP}"
  echo "   Phase 1 must be deployed first to create storage account."
  exit 1
fi

echo "  ✅ Storage Account: ${STORAGE_ACCOUNT} (Phase 1)"

# Step 2: Temporarily enable network access for GitHub Actions
echo "  🔓 Temporarily enabling network access for upload..."

# Capture original public network access setting
ORIGINAL_PUBLIC_ACCESS=$(az storage account show \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "publicNetworkAccess" \
  --output tsv)
echo "     Original public access: ${ORIGINAL_PUBLIC_ACCESS}"

# Capture original network rule default action
ORIGINAL_DEFAULT_ACTION=$(az storage account show \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "networkRuleSet.defaultAction" \
  --output tsv)
echo "     Original firewall default action: ${ORIGINAL_DEFAULT_ACTION}"

# Grant RBAC role to GitHub Actions service principal
echo "     Granting Storage Blob Data Contributor role to service principal..."

# Get service principal Object ID (not Application ID)
APP_ID=$(az account show --query user.name -o tsv)
PRINCIPAL_ID=$(az ad sp show --id "${APP_ID}" --query id -o tsv)
echo "     Service Principal Object ID: ${PRINCIPAL_ID}"

STORAGE_ID=$(az storage account show \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "id" \
  --output tsv)

# Create role assignment with proper service principal parameters
az role assignment create \
  --role "Storage Blob Data Contributor" \
  --assignee-object-id "${PRINCIPAL_ID}" \
  --assignee-principal-type ServicePrincipal \
  --scope "${STORAGE_ID}" \
  --output none 2>&1 | grep -v "already exists" || true

# Verify role assignment succeeded
ROLE_CHECK=$(az role assignment list \
  --assignee "${PRINCIPAL_ID}" \
  --scope "${STORAGE_ID}" \
  --role "Storage Blob Data Contributor" \
  --query "[].roleDefinitionName" -o tsv)

if [ -z "${ROLE_CHECK}" ]; then
  echo "     ❌ Failed to verify Storage Blob Data Contributor role assignment"
  exit 1
fi
echo "     ✅ Role assignment verified"

# Enable public access if currently disabled
if [ "${ORIGINAL_PUBLIC_ACCESS}" = "Disabled" ]; then
  echo "     Enabling public network access..."
  az storage account update \
    --name "${STORAGE_ACCOUNT}" \
    --resource-group "${RESOURCE_GROUP}" \
    --public-network-access Enabled \
    --output none
fi

# Set firewall to Allow if currently Deny
if [ "${ORIGINAL_DEFAULT_ACTION}" = "Deny" ]; then
  echo "     Setting firewall to Allow (bypass network rules)..."
  az storage account update \
    --name "${STORAGE_ACCOUNT}" \
    --resource-group "${RESOURCE_GROUP}" \
    --default-action Allow \
    --output none
fi

echo "  ✅ Network access enabled (temporary)"

# Wait for RBAC and network rule propagation (increased for Azure AD replication)
echo "     Waiting 90s for RBAC propagation across Azure AD replicas..."
sleep 90

# Step 3: Create scripts container (if not exists)
echo "  📁 Creating/verifying scripts container..."
az storage container create \
  --name scripts \
  --account-name "${STORAGE_ACCOUNT}" \
  --public-access off \
  --auth-mode login \
  --output none 2>/dev/null || true
echo "  ✅ Container 'scripts' ready (private access only)"

# Step 4: Upload GitHub runner installation script
echo "  📤 Uploading install-github-runner.sh..."

if [ ! -f "${SCRIPT_PATH}" ]; then
  echo "❌ Script not found: ${SCRIPT_PATH}"
  # Restore original network settings before exit
  echo "  🔒 Restoring original network settings..."
  if [ "${ORIGINAL_DEFAULT_ACTION}" = "Deny" ]; then
    az storage account update \
      --name "${STORAGE_ACCOUNT}" \
      --resource-group "${RESOURCE_GROUP}" \
      --default-action Deny \
      --output none || true
  fi
  if [ "${ORIGINAL_PUBLIC_ACCESS}" = "Disabled" ]; then
    az storage account update \
      --name "${STORAGE_ACCOUNT}" \
      --resource-group "${RESOURCE_GROUP}" \
      --public-network-access Disabled \
      --output none || true
  fi
  exit 1
fi

az storage blob upload \
  --account-name "${STORAGE_ACCOUNT}" \
  --container-name scripts \
  --name install-github-runner.sh \
  --file "${SCRIPT_PATH}" \
  --auth-mode login \
  --overwrite \
  --output none
echo "  ✅ Script uploaded successfully"

# Step 5: Generate user delegation SAS token BEFORE restoring network settings
# Note: User delegation SAS tokens have max 7-day expiry (Azure security limitation)
# CRITICAL: Must generate SAS while network is still open, otherwise auth fails
echo "  🔐 Generating user delegation SAS token (7-day expiry, read-only)..."
END_DATE=$(date -u -d "+7 days" '+%Y-%m-%dT%H:%MZ' 2>/dev/null || date -u -v +7d '+%Y-%m-%dT%H:%MZ')

SAS_TOKEN=$(az storage blob generate-sas \
  --account-name "${STORAGE_ACCOUNT}" \
  --container-name scripts \
  --name install-github-runner.sh \
  --permissions r \
  --expiry "${END_DATE}" \
  --auth-mode login \
  --as-user \
  --output tsv)

if [ -z "${SAS_TOKEN}" ]; then
  echo "❌ Failed to generate SAS token"
  # Restore network settings before exiting
  echo "  🔒 Restoring network settings before exit..."
  if [ "${ORIGINAL_DEFAULT_ACTION}" = "Deny" ]; then
    az storage account update \
      --name "${STORAGE_ACCOUNT}" \
      --resource-group "${RESOURCE_GROUP}" \
      --default-action Deny \
      --output none || true
  fi
  if [ "${ORIGINAL_PUBLIC_ACCESS}" = "Disabled" ]; then
    az storage account update \
      --name "${STORAGE_ACCOUNT}" \
      --resource-group "${RESOURCE_GROUP}" \
      --public-network-access Disabled \
      --output none || true
  fi
  exit 1
fi

# Step 6: Construct secure Azure Storage blob URL
GITHUB_RUNNER_SCRIPT_URL="https://${STORAGE_ACCOUNT}.blob.core.windows.net/scripts/install-github-runner.sh?${SAS_TOKEN}"
echo "  ✅ Script URL generated (SAS token expires: ${END_DATE})"

# Step 7: Restore original network settings (security compliance)
echo "  🔒 Restoring original network settings (security compliance)..."

# Restore firewall default action first
if [ "${ORIGINAL_DEFAULT_ACTION}" = "Deny" ]; then
  echo "     Restoring firewall to Deny..."
  az storage account update \
    --name "${STORAGE_ACCOUNT}" \
    --resource-group "${RESOURCE_GROUP}" \
    --default-action Deny \
    --output none
fi

# Restore public network access
if [ "${ORIGINAL_PUBLIC_ACCESS}" = "Disabled" ]; then
  echo "     Restoring public network access to Disabled..."
  az storage account update \
    --name "${STORAGE_ACCOUNT}" \
    --resource-group "${RESOURCE_GROUP}" \
    --public-network-access Disabled \
    --output none
fi

echo "  ✅ Network settings restored (security compliance maintained)"

# Step 8: Verify storage account has private endpoint
echo "  🔒 Verifying private endpoint configuration..."
PRIVATE_ENDPOINTS=$(az storage account show \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "privateEndpointConnections[?privateLinkServiceConnectionState.status=='Approved'].id" \
  -o tsv 2>/dev/null || echo "")

if [ -z "${PRIVATE_ENDPOINTS}" ]; then
  echo "  ⚠️  Warning: No approved private endpoints found on storage account"
  echo "     Build VMSS may require public network access to download script"
else
  PE_COUNT=$(echo "${PRIVATE_ENDPOINTS}" | wc -l)
  echo "  ✅ Private endpoints verified (${PE_COUNT} approved connection(s))"
fi

echo ""
echo "  ✅ Automated setup complete - GitHub runner script ready"
echo ""

# Output the URL for use by the calling workflow
echo "GITHUB_RUNNER_SCRIPT_URL=${GITHUB_RUNNER_SCRIPT_URL}"
