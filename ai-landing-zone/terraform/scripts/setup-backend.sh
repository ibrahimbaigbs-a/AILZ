#!/bin/bash
# Setup Terraform Backend Storage Account
# This script creates the required Azure Storage Account and container
# for storing Terraform state files remotely.

set -euo pipefail

echo "🔧 Setting up Terraform Backend Storage Account..."
echo ""

# Configuration
BACKEND_RG_NAME="${1:-rg-terraform-state-eus2}"
BACKEND_LOCATION="${2:-eastus2}"
BACKEND_STORAGE_NAME="${3:-sttfstate$(date +%s | tail -c 7)ailz}"  # Generate unique name
BACKEND_CONTAINER_NAME="tfstate"

echo "📋 Configuration:"
echo "  Resource Group: ${BACKEND_RG_NAME}"
echo "  Location: ${BACKEND_LOCATION}"
echo "  Storage Account: ${BACKEND_STORAGE_NAME}"
echo "  Container: ${BACKEND_CONTAINER_NAME}"
echo ""

# Validate Azure CLI authentication
if ! az account show > /dev/null 2>&1; then
  echo "❌ Azure CLI authentication required. Run 'az login' first."
  exit 1
fi

SUBSCRIPTION_ID=$(az account show --query id -o tsv)
echo "✅ Authenticated to subscription: ${SUBSCRIPTION_ID}"
echo ""

# Create resource group for backend storage
echo "🏗️  Creating resource group..."
if az group show --name "${BACKEND_RG_NAME}" &>/dev/null; then
  echo "ℹ️  Resource group '${BACKEND_RG_NAME}' already exists"
else
  az group create \
    --name "${BACKEND_RG_NAME}" \
    --location "${BACKEND_LOCATION}" \
    --tags "Purpose=TerraformBackend" "ManagedBy=Script" \
    --output none
  echo "✅ Resource group created: ${BACKEND_RG_NAME}"
fi
echo ""

# Create storage account for Terraform state
echo "🏗️  Creating storage account..."
if az storage account show --name "${BACKEND_STORAGE_NAME}" --resource-group "${BACKEND_RG_NAME}" &>/dev/null; then
  echo "ℹ️  Storage account '${BACKEND_STORAGE_NAME}' already exists"
else
  az storage account create \
    --name "${BACKEND_STORAGE_NAME}" \
    --resource-group "${BACKEND_RG_NAME}" \
    --location "${BACKEND_LOCATION}" \
    --sku Standard_LRS \
    --kind StorageV2 \
    --https-only true \
    --min-tls-version TLS1_2 \
    --allow-blob-public-access false \
    --tags "Purpose=TerraformBackend" "ManagedBy=Script" \
    --output none
  echo "✅ Storage account created: ${BACKEND_STORAGE_NAME}"
fi
echo ""

# Enable versioning for state file history
echo "🔧 Enabling blob versioning..."
az storage account blob-service-properties update \
  --resource-group "${BACKEND_RG_NAME}" \
  --account-name "${BACKEND_STORAGE_NAME}" \
  --enable-versioning true \
  --output none
echo "✅ Blob versioning enabled"
echo ""

# Create container for state files
echo "🏗️  Creating container..."
if az storage container show \
  --name "${BACKEND_CONTAINER_NAME}" \
  --account-name "${BACKEND_STORAGE_NAME}" \
  --auth-mode login &>/dev/null; then
  echo "ℹ️  Container '${BACKEND_CONTAINER_NAME}' already exists"
else
  az storage container create \
    --name "${BACKEND_CONTAINER_NAME}" \
    --account-name "${BACKEND_STORAGE_NAME}" \
    --auth-mode login \
    --output none
  echo "✅ Container created: ${BACKEND_CONTAINER_NAME}"
fi
echo ""

# Enable soft delete for state file protection
echo "🔧 Configuring soft delete (7-day retention)..."
az storage account blob-service-properties update \
  --resource-group "${BACKEND_RG_NAME}" \
  --account-name "${BACKEND_STORAGE_NAME}" \
  --enable-delete-retention true \
  --delete-retention-days 7 \
  --output none
echo "✅ Soft delete configured"
echo ""

echo "═══════════════════════════════════════════════════════════════"
echo "✅ Terraform Backend Setup Complete!"
echo "═══════════════════════════════════════════════════════════════"
echo ""
echo "📋 Backend Configuration Details:"
echo ""
echo "  resource_group_name  = \"${BACKEND_RG_NAME}\""
echo "  storage_account_name = \"${BACKEND_STORAGE_NAME}\""
echo "  container_name       = \"${BACKEND_CONTAINER_NAME}\""
echo "  key                  = \"<deployment-name>.tfstate\"  # Dynamic per deployment"
echo ""
echo "🔐 GitHub Secrets to Configure:"
echo ""
echo "  TERRAFORM_BACKEND_RESOURCE_GROUP  = ${BACKEND_RG_NAME}"
echo "  TERRAFORM_BACKEND_STORAGE_ACCOUNT = ${BACKEND_STORAGE_NAME}"
echo "  TERRAFORM_BACKEND_CONTAINER       = ${BACKEND_CONTAINER_NAME}"
echo ""
echo "💡 Next Steps:"
echo ""
echo "  1. Add the above secrets to your GitHub repository:"
echo "     Settings → Secrets and variables → Actions → New repository secret"
echo ""
echo "  2. Update the GitHub Actions workflow to use backend configuration:"
echo "     terraform init \\"
echo "       -backend-config=\"resource_group_name=\${BACKEND_RG}\" \\"
echo "       -backend-config=\"storage_account_name=\${BACKEND_SA}\" \\"
echo "       -backend-config=\"container_name=\${BACKEND_CONTAINER}\" \\"
echo "       -backend-config=\"key=\${RESOURCE_GROUP_NAME}.tfstate\""
echo ""
echo "  3. For local development, create backend.tfvars:"
echo "     cat > backend.tfvars <<EOF"
echo "     resource_group_name  = \"${BACKEND_RG_NAME}\""
echo "     storage_account_name = \"${BACKEND_STORAGE_NAME}\""
echo "     container_name       = \"${BACKEND_CONTAINER_NAME}\""
echo "     key                  = \"local-dev.tfstate\""
echo "     EOF"
echo ""
echo "     terraform init -backend-config=backend.tfvars"
echo ""
echo "═══════════════════════════════════════════════════════════════"
