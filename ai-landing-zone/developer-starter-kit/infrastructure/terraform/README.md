# Terraform Infrastructure Templates

This directory contains Terraform templates for deploying Azure infrastructure for Azure AI Foundry agent projects.

## 📁 Directory Structure

```
terraform/
├── main.tf                 # Main orchestration template
├── variables.tf            # Variable definitions and validation
├── deploy.sh              # Automated deployment script
├── modules/
│   ├── storage/
│   │   └── main.tf        # Storage Account module (ADLS Gen2)
│   └── cosmos/
│       └── main.tf        # Cosmos DB module
└── environments/
    ├── dev.tfvars         # Development environment configuration
    ├── test.tfvars        # Test environment configuration
    └── prod.tfvars        # Production environment configuration
```

## 🚀 Quick Start

### Prerequisites

1. **Terraform CLI** installed ([Install Guide](https://www.terraform.io/downloads))
2. **Azure CLI** installed and logged in
3. **Azure Subscription** with permissions to create resources
4. **Security Group Object ID** (Azure AD group for access)

### Step 1: Get Security Group Object ID

```bash
# Find your security group
az ad group list --filter "displayName eq 'YOUR_GROUP_NAME'" --query "[].{Name:displayName, ObjectId:id}" -o table
```

### Step 2: Update Variables File

Edit `environments/dev.tfvars`:

```hcl
project_name                = "hello-world-agent"
environment                 = "dev"
location                    = "eastus"
resource_group_name         = "rg-hello-world-agent-dev"
security_group_object_id    = "YOUR_SECURITY_GROUP_OBJECT_ID"  # ← Replace this

storage_sku                 = "Standard_LRS"
storage_access_tier         = "Hot"
cosmos_throughput           = 400
```

### Step 3: Deploy Using Script

```bash
# Make script executable
chmod +x deploy.sh

# Deploy
./deploy.sh --environment dev --project-name hello-world-agent --security-group-id YOUR_GUID
```

### Alternative: Manual Deployment

```bash
# Initialize Terraform
terraform init

# Plan deployment
terraform plan -var-file=environments/dev.tfvars

# Apply deployment
terraform apply -var-file=environments/dev.tfvars

# View outputs
terraform output
```

## 📦 Deployed Resources

### Storage Module (`modules/storage/main.tf`)

Deploys:

- **Azure Storage Account** with Azure Data Lake Storage Gen2 (ADLS Gen2) enabled
- **Blob Containers:** `agent-data`, `uploads`, `logs`
- **Security:** TLS 1.2 minimum, RBAC-only authentication (no shared keys)
- **Data Protection:** Soft delete enabled (7-day retention)

### Cosmos DB Module (`modules/cosmos/main.tf`)

Deploys:

- **Cosmos DB SQL Database** (connects to existing account or creates new)
- **Cosmos DB Container** with partition key `/conversationId`
- **Throughput:** 400 RU/s (dev), 1000 RU/s (prod), configurable
- **Indexing:** Automatic indexing on all paths

### RBAC Assignments

Automatically assigns roles to your security group:

1. **Storage Blob Data Contributor** - Read/write blob access
2. **Cosmos DB Built-in Data Contributor** - Read/write Cosmos DB access

## 🔧 Configuration

### Variables

| Variable                            | Description                                                   | Default           | Required |
| ----------------------------------- | ------------------------------------------------------------- | ----------------- | -------- |
| `project_name`                      | Project name (3-24 chars, lowercase alphanumeric and hyphens) | -                 | Yes      |
| `environment`                       | Environment (dev/test/prod)                                   | -                 | Yes      |
| `location`                          | Azure region                                                  | `eastus`          | No       |
| `resource_group_name`               | Resource group name                                           | -                 | Yes      |
| `security_group_object_id`          | Azure AD group Object ID (GUID format)                        | -                 | Yes      |
| `storage_sku`                       | Storage replication (Standard_LRS/GRS/RAGRS/ZRS)              | `Standard_LRS`    | No       |
| `storage_access_tier`               | Access tier (Hot/Cool)                                        | `Hot`             | No       |
| `storage_minimum_tls_version`       | Minimum TLS version (TLS1_2/TLS1_3)                           | `TLS1_2`          | No       |
| `cosmos_partition_key_path`         | Cosmos DB partition key path                                  | `/conversationId` | No       |
| `cosmos_throughput`                 | Cosmos DB throughput (400-1000000 RU/s)                       | `400`             | No       |
| `existing_cosmos_db_account_name`   | Use existing Cosmos DB account (optional)                     | `null`            | No       |
| `existing_cosmos_db_resource_group` | Resource group of existing Cosmos DB                          | `null`            | No       |
| `tags`                              | Custom tags (map of strings)                                  | `{}`              | No       |

### Validation

All variables include validation rules:

- `project_name`: Must match regex `^[a-z0-9-]{3,24}$`
- `environment`: Must be one of `dev`, `test`, or `prod`
- `security_group_object_id`: Must be valid GUID format
- `storage_sku`: Must be one of `Standard_LRS`, `Standard_GRS`, `Standard_RAGRS`, `Standard_ZRS`
- `storage_access_tier`: Must be `Hot` or `Cool`
- `storage_minimum_tls_version`: Must be `TLS1_2` or `TLS1_3`
- `cosmos_throughput`: Must be between 400 and 1000000

## 🌍 Environments

### Development (`environments/dev.tfvars`)

**Purpose:** Local development and testing

**Configuration:**

- Location: East US
- Storage: Standard_LRS (minimal redundancy)
- Cosmos DB: 400 RU/s
- Tags: Environment=dev, Owner=Developer Team

**Cost:** ~$10-20/month

### Test (`environments/test.tfvars`)

**Purpose:** Integration testing and QA

**Configuration:**

- Location: West US 2
- Storage: Standard_LRS
- Cosmos DB: 400 RU/s
- Tags: Environment=test, Owner=QA Team

**Cost:** ~$15-30/month

### Production (`environments/prod.tfvars`)

**Purpose:** Production workloads

**Configuration:**

- Location: East US 2 (paired region for DR)
- Storage: Standard_GRS (geo-redundant)
- Cosmos DB: 1000 RU/s (autoscale)
- Tags: Environment=prod, CostCenter=Engineering, Compliance=Required
- Uses existing Cosmos DB account (shared)

**Cost:** ~$50-200+/month (varies with usage)

## 📊 Outputs

After deployment, Terraform provides the following outputs:

| Output                     | Description                               |
| -------------------------- | ----------------------------------------- |
| `resource_group_name`      | Name of the resource group                |
| `storage_account_name`     | Storage account name                      |
| `storage_account_id`       | Full Azure resource ID of storage account |
| `storage_blob_endpoint`    | Blob service endpoint URL                 |
| `storage_containers`       | List of created container names           |
| `cosmos_db_account_name`   | Cosmos DB account name                    |
| `cosmos_db_database_name`  | Cosmos DB database name                   |
| `cosmos_db_container_name` | Cosmos DB container name                  |
| `cosmos_db_endpoint`       | Cosmos DB endpoint URL                    |
| `environment`              | Deployed environment                      |
| `location`                 | Deployment location                       |

### View Outputs

```bash
# View all outputs
terraform output

# View specific output
terraform output storage_account_name

# Export outputs as JSON
terraform output -json > outputs.json
```

## 🛠️ Deployment Script (`deploy.sh`)

The `deploy.sh` script provides automated deployment with validation and helpful output.

### Usage

```bash
./deploy.sh [OPTIONS]
```

### Options

| Option                         | Description                      | Example                              |
| ------------------------------ | -------------------------------- | ------------------------------------ |
| `-e, --environment ENV`        | Environment name (dev/test/prod) | `--environment dev`                  |
| `-v, --var-file FILE`          | Path to tfvars file              | `--var-file environments/dev.tfvars` |
| `-g, --resource-group NAME`    | Resource group name              | `--resource-group rg-my-agent-dev`   |
| `-l, --location LOCATION`      | Azure region                     | `--location eastus`                  |
| `-n, --project-name NAME`      | Project name                     | `--project-name my-agent`            |
| `-s, --security-group-id GUID` | Security group Object ID         | `--security-group-id 12345678-...`   |
| `--auto-approve`               | Skip confirmation prompts        | `--auto-approve`                     |
| `--destroy`                    | Destroy infrastructure           | `--destroy`                          |
| `-h, --help`                   | Show help message                | `--help`                             |

### Examples

```bash
# Deploy with inline parameters
./deploy.sh -e dev -n my-agent -s 12345678-1234-1234-1234-123456789012

# Deploy with tfvars file
./deploy.sh --var-file environments/dev.tfvars --resource-group rg-my-agent-dev

# Deploy without confirmation
./deploy.sh -v environments/dev.tfvars --auto-approve

# Destroy infrastructure
./deploy.sh -v environments/dev.tfvars --destroy
```

## 🔧 Troubleshooting

### Error: "Terraform not found"

**Solution:** Install Terraform CLI:

```bash
# macOS
brew tap hashicorp/tap
brew install hashicorp/tap/terraform

# Windows (Chocolatey)
choco install terraform

# Linux
wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform
```

### Error: "Provider initialization failed"

**Solution:**

```bash
# Clear provider cache and reinitialize
rm -rf .terraform/ .terraform.lock.hcl
terraform init -upgrade
```

### Error: "State lock timeout"

**Cause:** Another terraform process is running or previous operation didn't complete.

**Solution:**

```bash
# Wait for lock to expire (usually 5-10 minutes)
# Or force unlock (use with caution)
terraform force-unlock <LOCK_ID>
```

### Error: "Storage account name already exists"

**Cause:** Storage account names must be globally unique.

**Solution:** Change the `project_name` in your tfvars file to something more unique:

```hcl
project_name = "my-agent-unique123"  # Add unique suffix
```

### Error: "InvalidTemplateDeployment"

**Solution:**

1. **Validate configuration:**

   ```bash
   terraform validate
   ```

2. **Format code:**

   ```bash
   terraform fmt -recursive
   ```

3. **Review plan for errors:**
   ```bash
   terraform plan -var-file=environments/dev.tfvars
   ```

## 🔄 Terraform State Management

### Local State (Default)

By default, Terraform stores state in a local `terraform.tfstate` file.

**Pros:**

- Simple setup
- Good for individual developers
- No additional infrastructure

**Cons:**

- Not suitable for teams
- No state locking
- Risk of state loss

### Remote State (Recommended for Teams)

For team environments, configure remote state with Azure Storage:

```hcl
# backend.tf
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-terraform-state"
    storage_account_name = "tfstate<uniqueid>"
    container_name       = "tfstate"
    key                  = "agent-infrastructure.tfstate"
  }
}
```

**Initialize with remote state:**

```bash
terraform init -backend-config="backend.hcl"
```

## 📚 Additional Resources

- [Terraform Documentation](https://www.terraform.io/docs)
- [Azure Provider Documentation](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Azure Storage Account Resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_account)
- [Azure Cosmos DB Resources](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cosmosdb_sql_database)
- [Terraform Best Practices](https://www.terraform-best-practices.com/)

## 🆘 Support

For issues specific to these templates:

1. Check the main [Infrastructure README](../README.md)
2. Review the [troubleshooting section](#-troubleshooting) above
3. Validate your configuration with `terraform validate`
4. Review Terraform plan output with `terraform plan`

For Azure AI Foundry agent development:

- See the [Developer Starter Kit README](../../README.md)
- Review sample agents in `samples/` directory
- Check Azure AI Foundry documentation

---

**Next Steps:**

- ✅ Deploy infrastructure using Terraform
- ✅ Configure authentication (managed identity or Azure AD)
- ✅ Deploy your agent application
- ✅ Test end-to-end functionality

Happy deploying! 🚀
