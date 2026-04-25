# Terraform Backend Configuration Guide

## Overview

The AI Landing Zone Terraform deployment now supports **remote state management** using Azure Storage backend. This enables incremental deployments where Terraform can update existing infrastructure without destroying and recreating resources.

## 🎯 Benefits of Remote Backend

✅ **Persistent State**: State persists across GitHub Actions workflow runs  
✅ **Incremental Updates**: Deploy only changed resources (terraform plan/apply)  
✅ **State Locking**: Prevents concurrent modifications and state corruption  
✅ **Team Collaboration**: Share state across team members and CI/CD pipelines  
✅ **State History**: Version control and soft delete for state files  
✅ **Security**: State stored in encrypted Azure Storage with access controls

## 📋 Prerequisites

### 1. Azure Storage Account Setup

You need an Azure Storage Account to store Terraform state files. Use the provided script:

```bash
# Run from ai-landing-zone/terraform directory
chmod +x scripts/setup-backend.sh
./scripts/setup-backend.sh

# Or with custom values:
./scripts/setup-backend.sh "rg-terraform-state-eus2" "eastus2" "sttfstateailz001"
```

The script will:

- Create a resource group for backend storage
- Create a storage account with security best practices
- Enable blob versioning for state file history
- Create a container named "tfstate"
- Configure soft delete (7-day retention)

### 2. GitHub Secrets Configuration

Add these secrets to your GitHub repository (Settings → Secrets and variables → Actions):

| Secret Name                         | Value                     | Description                               |
| ----------------------------------- | ------------------------- | ----------------------------------------- |
| `TERRAFORM_BACKEND_RESOURCE_GROUP`  | `rg-terraform-state-eus2` | Resource group containing storage account |
| `TERRAFORM_BACKEND_STORAGE_ACCOUNT` | `sttfstateailz001`        | Storage account name                      |
| `TERRAFORM_BACKEND_CONTAINER`       | `tfstate`                 | Container name for state files            |

**Note**: The storage account name must be globally unique across Azure.

## 🚀 Usage

### GitHub Actions Workflow

The workflow automatically detects backend configuration and uses it when the secrets are configured.

**Workflow inputs remain the same:**

```yaml
environment: dev
var-file: ai-landing-zone/terraform/dev-full.tfvars
resource-group-name: rg-ai-lz-tf-int-eastus2-v1_7_0
action: plan # or apply
```

**State file naming:**

- State files are named after the resource group: `{resource-group-name}.tfstate`
- Example: `rg-ai-lz-tf-int-eastus2-v1_7_0.tfstate`

### Local Development

Create a `backend.tfvars` file in the `ai-landing-zone/terraform` directory:

```hcl
resource_group_name  = "rg-terraform-state-eus2"
storage_account_name = "sttfstateailz001"
container_name       = "tfstate"
key                  = "local-dev.tfstate"  # Use a unique key for local testing
```

**Initialize with backend:**

```bash
cd ai-landing-zone/terraform
terraform init -backend-config=backend.tfvars
```

**For incremental updates:**

```bash
# Plan changes (shows what will be added/modified/destroyed)
terraform plan -var-file="dev-full.tfvars"

# Apply changes (only deploys differences)
terraform apply -var-file="dev-full.tfvars"
```

## 🔄 Migrating Existing Deployments

If you have infrastructure deployed with local state, you need to import it into the remote backend.

### Option 1: Import Existing State (Recommended)

1. **Run the GitHub workflow once** with backend configured
2. **It will create new resources** (since it has no state)
3. **Import existing resources** into the new state:

```bash
# Example: Import existing resource group
terraform import -var-file="dev-full.tfvars" \
  azurerm_resource_group.rg \
  /subscriptions/{sub-id}/resourceGroups/rg-ai-lz-tf-int-eastus2-v1_7_0

# This process needs to be repeated for all existing resources
```

### Option 2: Manual State Upload (Advanced)

If you have a local `terraform.tfstate` file from a previous deployment:

```bash
# Upload local state to Azure Storage
az storage blob upload \
  --account-name sttfstateailz001 \
  --container-name tfstate \
  --name rg-ai-lz-tf-int-eastus2-v1_7_0.tfstate \
  --file terraform.tfstate \
  --auth-mode login
```

### Option 3: Fresh Deployment (Cleanest)

If acceptable, delete existing infrastructure and redeploy with backend configured:

```bash
# Clean deployment with backend from start
terraform init -backend-config=backend.tfvars
terraform apply -var-file="dev-full.tfvars"
```

## 🔐 Security Considerations

### Backend Storage Account Security

The setup script configures the storage account with:

- ✅ **HTTPS Only**: All connections encrypted in transit
- ✅ **TLS 1.2 Minimum**: Modern encryption standards
- ✅ **No Public Blob Access**: State files not publicly accessible
- ✅ **Soft Delete**: 7-day retention for accidental deletions
- ✅ **Versioning**: Track state file history

### Additional Hardening (Optional)

For production environments, consider:

1. **Network Restrictions**:

   ```bash
   az storage account update \
     --name sttfstateailz001 \
     --resource-group rg-terraform-state-eus2 \
     --default-action Deny

   # Add GitHub Actions runner IP ranges or use Private Endpoints
   ```

2. **Managed Identity Authentication**:

   - Use Azure AD authentication instead of storage account keys
   - Configure GitHub OIDC with Managed Identity access to storage account

3. **State Encryption**:
   - Enable customer-managed keys (CMK) for encryption at rest
   - Store encryption keys in Azure Key Vault

## 🧪 Testing Backend Configuration

Verify backend is working:

```bash
# Initialize Terraform
terraform init -backend-config=backend.tfvars

# Expected output:
# ✅ Successfully configured the backend "azurerm"!
# ✅ Terraform has been successfully initialized!

# Check state is in Azure Storage
az storage blob list \
  --account-name sttfstateailz001 \
  --container-name tfstate \
  --auth-mode login \
  --output table
```

## 📊 State File Management

### View State

```bash
# Show current state
terraform show

# List all resources in state
terraform state list

# Show specific resource
terraform state show azurerm_resource_group.rg
```

### State Operations

```bash
# Pull latest state from backend
terraform state pull > local-state-backup.json

# Push local state to backend (dangerous - use with caution)
terraform state push local-state-backup.json

# Remove resource from state (doesn't delete resource)
terraform state rm azurerm_resource_group.rg
```

## 🔧 Troubleshooting

### Error: "Failed to get existing workspaces"

**Cause**: Storage account credentials not configured or expired.

**Solution**:

```bash
# Re-authenticate with Azure CLI
az login
az account set --subscription <subscription-id>

# Re-initialize Terraform
terraform init -reconfigure -backend-config=backend.tfvars
```

### Error: "Error acquiring the state lock"

**Cause**: Another terraform operation is running or a lock was left from a crashed process.

**Solution**:

```bash
# View lock info
terraform force-unlock <lock-id>

# Or manually delete lock blob in storage account
az storage blob delete \
  --account-name sttfstateailz001 \
  --container-name tfstate \
  --name rg-ai-lz-tf-int-eastus2-v1_7_0.tfstate.lock \
  --auth-mode login
```

### Error: "Backend configuration changed"

**Cause**: Backend configuration doesn't match existing state.

**Solution**:

```bash
# Reinitialize with new backend config
terraform init -reconfigure -backend-config=backend.tfvars

# Or migrate state to new backend
terraform init -migrate-state -backend-config=backend.tfvars
```

## 📚 Additional Resources

- [Terraform Azure Backend Documentation](https://www.terraform.io/docs/language/settings/backends/azurerm.html)
- [Azure Storage Security Best Practices](https://learn.microsoft.com/azure/storage/common/storage-security-guide)
- [Terraform State Management](https://www.terraform.io/docs/language/state/index.html)

## 🆘 Support

For issues or questions:

1. Check troubleshooting section above
2. Review GitHub Actions workflow logs
3. Verify Azure Storage account access
4. Contact the AI Landing Zone team
