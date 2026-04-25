#!/bin/bash
# Assign Storage Blob Data Contributor role to Service Principal for Terraform Backend
# This script grants the GitHub Actions managed identity permission to read/write Terraform state files

set -euo pipefail

echo "🔐 Assigning Storage Blob Data Contributor role for Terraform backend access..."
echo ""

# Configuration
SP_CLIENT_ID="${1:-2fafeb58-a0b3-4957-a2aa-3f291124e420}"  # GitHub Actions Service Principal
BACKEND_RG_NAME="${2:-rg-terraform-state-eus2}"
BACKEND_STORAGE_NAME="${3:-sttfstate007274ailz}"
SUBSCRIPTION_ID="${4:-6fc38e58-9d69-4a48-9c3b-71fea978b093}"

echo "📋 Configuration:"
echo "  Service Principal Client ID: ${SP_CLIENT_ID}"
echo "  Backend Resource Group: ${BACKEND_RG_NAME}"
echo "  Backend Storage Account: ${BACKEND_STORAGE_NAME}"
echo "  Subscription ID: ${SUBSCRIPTION_ID}"
echo ""

# Validate Azure CLI authentication
if ! az account show > /dev/null 2>&1; then
  echo "❌ Azure CLI authentication required. Run 'az login' first."
  exit 1
fi

echo "✅ Authenticated to Azure"

# Set subscription context
echo "🔧 Setting subscription context..."
az account set --subscription "${SUBSCRIPTION_ID}"
CURRENT_SUB=$(az account show --query id -o tsv)
echo "✅ Using subscription: ${CURRENT_SUB}"
echo ""

# Get Service Principal Object ID
echo "🔍 Getting Service Principal Object ID..."
SP_OBJECT_ID=$(az ad sp show --id "${SP_CLIENT_ID}" --query id -o tsv)

if [ -z "${SP_OBJECT_ID}" ]; then
  echo "❌ Failed to get Service Principal Object ID"
  echo "   Verify that the Client ID is correct: ${SP_CLIENT_ID}"
  exit 1
fi

echo "✅ Service Principal Object ID: ${SP_OBJECT_ID}"
echo ""

# Build storage account scope
STORAGE_SCOPE="/subscriptions/${SUBSCRIPTION_ID}/resourceGroups/${BACKEND_RG_NAME}/providers/Microsoft.Storage/storageAccounts/${BACKEND_STORAGE_NAME}"

echo "🔐 Assigning 'Storage Blob Data Contributor' role..."
echo "   Scope: ${STORAGE_SCOPE}"
echo ""

# Check if role assignment already exists
EXISTING_ASSIGNMENT=$(az role assignment list \
  --assignee "${SP_OBJECT_ID}" \
  --role "Storage Blob Data Contributor" \
  --scope "${STORAGE_SCOPE}" \
  --query '[].id' -o tsv 2>/dev/null || true)

if [ -n "${EXISTING_ASSIGNMENT}" ]; then
  echo "ℹ️  Role assignment already exists: ${EXISTING_ASSIGNMENT}"
  echo "✅ Service Principal already has required permissions"
else
  # Assign role
  az role assignment create \
    --role "Storage Blob Data Contributor" \
    --assignee-object-id "${SP_OBJECT_ID}" \
    --assignee-principal-type ServicePrincipal \
    --scope "${STORAGE_SCOPE}" \
    --output none

  echo "✅ Role assignment created successfully"
fi

echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "✅ Backend RBAC Configuration Complete!"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "📋 Summary:"
echo "  Service Principal: ${SP_CLIENT_ID}"
echo "  Object ID: ${SP_OBJECT_ID}"
echo "  Role: Storage Blob Data Contributor"
echo "  Storage Account: ${BACKEND_STORAGE_NAME}"
echo ""
echo "💡 The GitHub Actions workflow can now:"
echo "  - Read Terraform state files from Azure Storage"
echo "  - Write Terraform state files to Azure Storage"
echo "  - List blobs in the tfstate container"
echo ""
echo "🚀 You can now run the deployment workflow!"
echo ""
echo "═══════════════════════════════════════════════════════════════"
