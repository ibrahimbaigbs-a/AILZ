# Power Platform GitHub Actions Workflow Guide

**Version**: 1.0  
**Last Updated**: February 4, 2026  
**Estimated Setup Time**: 15-25 minutes  
**Difficulty Level**: ⭐⭐ Intermediate

This comprehensive guide covers deploying Power Platform dedicated network infrastructure using GitHub Actions workflows for both Bicep and Terraform implementations.

## Table of Contents

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Bicep Workflow](#bicep-workflow)
- [Terraform Workflow](#terraform-workflow)
- [Common Usage Patterns](#common-usage-patterns)
- [Troubleshooting](#troubleshooting)
- [Security Considerations](#security-considerations)

---

## Overview

The Power Platform infrastructure deployment workflows provide automated CI/CD for deploying dedicated virtual network infrastructure completely independent from the main AI Landing Zone deployment. Both workflows support:

- ✅ Primary and secondary virtual networks in Azure paired regions
- ✅ NAT Gateways with zone redundancy for outbound connectivity
- ✅ Network Security Groups (NSGs) for subnet-level security
- ✅ Power Platform Enterprise Policy with Network Injection
- ✅ Resource and SKU availability verification before deployment
- ✅ CAF naming conventions and compliance tagging
- ✅ Complete isolation from main AILZ networking (10.0.0.0/16, 10.1.0.0/16)

### Workflow Files

| Implementation | Workflow File                                          | Lines | Template/Module Files                                                                             |
| -------------- | ------------------------------------------------------ | ----- | ------------------------------------------------------------------------------------------------- |
| **Bicep**      | `.github/workflows/deploy-powerplatform-bicep.yml`     | 432   | `ai-landing-zone/bicep/power-platform.bicep`<br>`ai-landing-zone/bicep/power-platform.bicepparam` |
| **Terraform**  | `.github/workflows/deploy-powerplatform-terraform.yml` | 576   | `ai-landing-zone/power-platform/main.tf`<br>`ai-landing-zone/power-platform/terraform.tfvars`     |

---

## Prerequisites

### 1. GitHub Environment Setup

Configure a GitHub environment (e.g., `dev`, `staging`, `prod`) with the following secrets:

```yaml
AZURE_CLIENT_ID: "<service-principal-client-id>"
AZURE_TENANT_ID: "<azure-ad-tenant-id>"
AZURE_SUBSCRIPTION_ID: "<target-subscription-id>"
```

### 2. Azure Service Principal Permissions

The service principal must have:

- **Contributor** role on the target subscription (for resource deployment)
- **User Access Administrator** role (if assigning RBAC roles)

### 3. Azure Provider Registration

Ensure the following resource providers are registered:

```bash
az provider register --namespace Microsoft.Network
az provider register --namespace Microsoft.PowerPlatform
```

### 4. Bicep-Specific Prerequisites

- Bicep CLI 0.20.0 or later
- Azure CLI 2.50.0 or later

### 5. Terraform-Specific Prerequisites

- Terraform 1.13.5 (installed automatically by workflow)
- Modules symlink: `ai-landing-zone/power-platform/modules` → `../terraform/modules`

---

## Bicep Workflow

### Workflow: `deploy-powerplatform-bicep.yml`

**Path**: `.github/workflows/deploy-powerplatform-bicep.yml`

### Input Parameters

| Parameter                 | Type   | Required | Default                                | Description                               |
| ------------------------- | ------ | -------- | -------------------------------------- | ----------------------------------------- |
| `environment`             | string | ✅ Yes   | `dev`                                  | GitHub environment with Azure credentials |
| `subscription-id`         | string | ✅ Yes   | -                                      | Azure subscription ID for deployment      |
| `resource-group-name`     | string | ✅ Yes   | `rg-powerplatform-vnet-westus-dev-001` | Resource group name                       |
| `primary-vnet-location`   | string | No       | `westus`                               | Primary VNet Azure region                 |
| `secondary-vnet-location` | string | No       | _(from param file)_                    | Secondary VNet Azure region               |
| `power-platform-location` | choice | No       | `(use default)`                        | Enterprise Policy geography               |
| `operation`               | choice | ✅ Yes   | `validate`                             | `validate` or `deploy`                    |

#### Power Platform Location Choices

```
unitedstates, europe, asia, australia, japan, india, canada,
unitedkingdom, france, germany, switzerland, norway, brazil,
southafrica, uae, korea, singapore, sweden, italy, poland
```

### Usage Examples - Bicep

#### Example 1: Validate Deployment (Pre-flight Check)

```yaml
# Navigate to: Actions → Deploy Power Platform Network Infrastructure (Bicep) → Run workflow

environment: dev
subscription-id: "12345678-1234-1234-1234-123456789012"
resource-group-name: "rg-powerplatform-vnet-westus-dev-001"
primary-vnet-location: "westus"
secondary-vnet-location: "eastus"
power-platform-location: "unitedstates"
operation: validate
```

**What happens**:

1. ✅ Validates Bicep template syntax
2. ✅ Verifies resource availability in both regions
3. ✅ Compiles parameter file to JSON
4. ✅ Runs `az deployment sub validate`
5. ✅ Uploads validation results as artifact

**Outcome**: No resources created; provides validation report.

#### Example 2: Deploy Full Infrastructure

```yaml
environment: dev
subscription-id: "12345678-1234-1234-1234-123456789012"
resource-group-name: "rg-powerplatform-vnet-westus-dev-001"
primary-vnet-location: "westus"
secondary-vnet-location: "eastus"
power-platform-location: "unitedstates"
operation: deploy
```

**Deployed Resources**:

- Resource Group in westus
- Primary VNet (westus): 10.210.0.0/16 with Power Platform subnet
- Secondary VNet (eastus): 10.211.0.0/16 with Power Platform subnet
- 2x NAT Gateways (zone-redundant) with Public IPs
- 2x Network Security Groups
- Power Platform Enterprise Policy with Network Injection

#### Example 3: Deploy to Europe (UK Regions)

```yaml
environment: prod
subscription-id: "87654321-4321-4321-4321-210987654321"
resource-group-name: "rg-powerplatform-vnet-uksouth-prod-001"
primary-vnet-location: "uksouth"
secondary-vnet-location: "ukwest"
power-platform-location: "unitedkingdom"
operation: deploy
```

#### Example 4: Single Region Deployment

To deploy only primary region:

1. Update `power-platform.bicepparam`:

   ```bicep
   param deploySecondaryVirtualNetwork = false
   ```

2. Run workflow:
   ```yaml
   environment: dev
   subscription-id: "12345678-1234-1234-1234-123456789012"
   resource-group-name: "rg-powerplatform-vnet-westus-dev-001"
   primary-vnet-location: "westus"
   power-platform-location: "unitedstates"
   operation: deploy
   ```

### Bicep Workflow Steps

The workflow executes these steps:

1. **Checkout repository** - Retrieves code
2. **Ensure Bicep CLI available** - Installs/updates Bicep
3. **Authenticate to Azure** - OIDC authentication using federated credentials
4. **Set subscription context** - Targets correct subscription
5. **Validate inputs** - Checks all parameters and file existence
6. **Resolve VNet locations** - Determines effective locations from inputs or parameter file
7. **Verify resource availability** - Checks NAT Gateway, VNet, NSG, Public IP availability in both regions
8. **Validate Bicep template** - Syntax validation
9. **Build parameter overrides** - Compiles `.bicepparam` to JSON, applies location overrides
10. **Execute deployment** - Runs validate or deploy operation
11. **Summarize results** - Generates GitHub step summary with outputs and links
12. **Upload artifacts** - Stores logs, compiled parameters, deployment outputs

---

## Terraform Workflow

### Workflow: `deploy-powerplatform-terraform.yml`

**Path**: `.github/workflows/deploy-powerplatform-terraform.yml`

### Input Parameters

| Parameter                 | Type   | Required | Default                                           | Description                               |
| ------------------------- | ------ | -------- | ------------------------------------------------- | ----------------------------------------- |
| `environment`             | string | ✅ Yes   | `dev`                                             | GitHub environment with Azure credentials |
| `var-file`                | string | No       | `ai-landing-zone/power-platform/terraform.tfvars` | Path to tfvars file                       |
| `resource-group-name`     | string | No       | _(from tfvars)_                                   | Resource group name override              |
| `primary-vnet-location`   | string | No       | _(from tfvars)_                                   | Primary VNet location override            |
| `secondary-vnet-location` | string | No       | _(from tfvars)_                                   | Secondary VNet location override          |
| `power-platform-location` | choice | No       | `(use default)`                                   | Enterprise Policy geography               |
| `action`                  | choice | ✅ Yes   | `plan`                                            | `plan`, `apply`, or `destroy`             |

### Usage Examples - Terraform

#### Example 1: Generate Plan (Dry Run)

```yaml
# Navigate to: Actions → Deploy Power Platform Network Infrastructure (Terraform) → Run workflow

environment: dev
var-file: "ai-landing-zone/power-platform/terraform.tfvars"
resource-group-name: "" # Use value from tfvars
primary-vnet-location: "" # Use value from tfvars
secondary-vnet-location: "" # Use value from tfvars
power-platform-location: "unitedstates"
action: plan
```

**What happens**:

1. ✅ Initializes Terraform with plugin caching
2. ✅ Validates tfvars file and module structure
3. ✅ Verifies resource availability in target regions
4. ✅ Generates execution plan
5. ✅ Uploads plan as artifact

**Outcome**: No resources created; provides Terraform plan for review.

#### Example 2: Apply Configuration

```yaml
environment: dev
var-file: "ai-landing-zone/power-platform/terraform.tfvars"
resource-group-name: "rg-powerplatform-vnet-westus-dev-001"
primary-vnet-location: "westus"
secondary-vnet-location: "eastus"
power-platform-location: "unitedstates"
action: apply
```

**Deployed Resources**: Same as Bicep deployment (see Example 2 above)

#### Example 3: Destroy Infrastructure

```yaml
environment: dev
var-file: "ai-landing-zone/power-platform/terraform.tfvars"
action: destroy
```

**⚠️ Warning**: This permanently deletes all Power Platform network infrastructure!

#### Example 4: Deploy with Custom tfvars

1. Create custom tfvars file: `ai-landing-zone/power-platform/custom.tfvars`

   ```hcl
   resource_group_name = "rg-pp-vnet-northeurope-prod-001"
   primary_vnet_location = "northeurope"
   secondary_vnet_location = "westeurope"

   vnet_definition = {
     address_space = "10.220.0.0/16"
     subnet_prefix = "10.220.10.0/24"
   }

   secondary_vnet_definition = {
     address_space = "10.221.0.0/16"
     subnet_prefix = "10.221.10.0/24"
   }
   ```

2. Run workflow:
   ```yaml
   environment: prod
   var-file: "ai-landing-zone/power-platform/custom.tfvars"
   power-platform-location: "europe"
   action: apply
   ```

### Terraform Workflow Steps

1. **Checkout repository**
2. **Install Terraform CLI** - Version 1.13.5
3. **Configure plugin cache** - Speeds up initialization
4. **Restore plugin cache** - From GitHub Actions cache
5. **Install python-hcl2** - For parsing tfvars files
6. **Validate inputs** - Checks files, directories, module junction
7. **Resolve VNet locations** - Python script parses tfvars if needed
8. **Verify resource availability** - Checks all required Azure services in both regions
9. **Setup module junction** - Creates symlink to `../terraform/modules`
10. **Terraform init** - Initializes providers and modules
11. **Terraform format check** - Validates code formatting
12. **Terraform validate** - Validates configuration syntax
13. **Build command arguments** - Constructs var-file and CLI overrides
14. **Terraform plan/apply/destroy** - Executes requested action
15. **Show plan summary** - Displays planned changes
16. **Capture outputs** - Exports Terraform outputs as JSON
17. **Summarize results** - GitHub step summary with configuration details
18. **Upload artifacts** - Stores plans, logs, outputs

---

## Common Usage Patterns

### Pattern 1: Validation-First Deployment

**Best for**: Production environments requiring approval

**Workflow**:

1. Run `validate` operation (Bicep) or `plan` action (Terraform)
2. Review artifacts and logs
3. Get approval from stakeholders
4. Run `deploy` operation (Bicep) or `apply` action (Terraform)

### Pattern 2: Multi-Environment Strategy

**Scenario**: Separate dev, staging, prod environments

**Setup**:

```
# GitHub Environments
- dev (westus/eastus)
- staging (westus2/eastus2)
- prod (uksouth/ukwest)

# Parameter Files
- power-platform-dev.bicepparam
- power-platform-staging.bicepparam
- power-platform-prod.bicepparam
```

**Deployment**:

```yaml
# Dev
environment: dev
parameter-file: power-platform-dev.bicepparam

# Staging
environment: staging
parameter-file: power-platform-staging.bicepparam

# Prod (with validation)
environment: prod
parameter-file: power-platform-prod.bicepparam
operation: validate  # First validate
# Then: operation: deploy
```

### Pattern 3: Region Failover Testing

**Scenario**: Test disaster recovery by deploying to secondary region only

1. Update parameter file:

   ```bicep
   param deploySecondaryVirtualNetwork = true
   param primaryVnetLocation = 'eastus'  # Swap primary/secondary
   param secondaryVnetLocation = 'westus'
   ```

2. Deploy and test

### Pattern 4: Blue/Green Deployment

**Scenario**: Zero-downtime migration

1. Deploy new infrastructure (green):

   ```yaml
   resource-group-name: "rg-powerplatform-vnet-westus-green-001"
   ```

2. Test and validate

3. Switch traffic to green environment

4. Destroy old infrastructure (blue)

---

## Troubleshooting

### Issue: Resource Availability Verification Failed

**Symptom**:

```
❌ RESOURCE AVAILABILITY VERIFICATION FAILED
The following resources are NOT available in the target regions:
  - NAT Gateway in westeurope
```

**Resolution**:

1. Check [Azure Products by Region](https://azure.microsoft.com/en-us/explore/global-infrastructure/products-by-region/)
2. Choose alternative regions that support all services
3. Common region pairs with full support:
   - `westus` ↔ `eastus`
   - `uksouth` ↔ `ukwest`
   - `northeurope` ↔ `westeurope`
   - `australiaeast` ↔ `australiasoutheast`

### Issue: Terraform Module Junction Missing

**Symptom**:

```
⚠️ WARNING: modules directory not found at ai-landing-zone/power-platform/modules
💡 This deployment requires a junction/symlink to ../terraform/modules
```

**Resolution (Windows)**:

```powershell
cd ai-landing-zone\power-platform
cmd /c mklink /J modules ..\terraform\modules
```

**Resolution (Linux/macOS)**:

```bash
cd ai-landing-zone/power-platform
ln -s ../terraform/modules modules
```

### Issue: Parameter File Compilation Failed (Bicep)

**Symptom**:

```
❌ Failed to compile parameter file
```

**Resolution**:

1. Validate `.bicepparam` syntax:

   ```bash
   az bicep build-params --file power-platform.bicepparam
   ```

2. Common errors:

   - Missing `using './power-platform.bicep'` directive
   - Type mismatches (string vs bool)
   - Invalid parameter names

3. Check compiled output:
   ```bash
   az bicep build-params --file power-platform.bicepparam --outfile debug.json
   cat debug.json | jq .
   ```

### Issue: Overlapping IP Address Ranges

**Symptom**:

```
Error: Subnet address prefix overlaps with existing subnet
```

**Resolution**:
Ensure Power Platform ranges don't conflict:

**Main AILZ** (avoid these):

- Primary: `10.0.0.0/16`
- Secondary: `10.1.0.0/16`

**Power Platform** (recommended):

- Primary: `10.210.0.0/16`
- Secondary: `10.211.0.0/16`

Update in parameter/tfvars files:

```bicep
param primaryVnetAddressSpace = '10.220.0.0/16'  // Custom range
param secondaryVnetAddressSpace = '10.221.0.0/16'
```

### Issue: Terraform State Lock

**Symptom**:

```
Error: Error acquiring the state lock
Lock Info:
  ID: xxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
```

**Resolution**:

```bash
# Force unlock (use with caution!)
terraform force-unlock <lock-id>
```

**Prevention**: Ensure only one workflow runs at a time per environment.

### Issue: Authentication Failed

**Symptom**:

```
❌ Azure authentication failed
```

**Resolution**:

1. Verify GitHub secrets are correctly set:

   ```yaml
   AZURE_CLIENT_ID
   AZURE_TENANT_ID
   AZURE_SUBSCRIPTION_ID
   ```

2. Check federated credential configuration:

   ```bash
   az ad app federated-credential list --id <app-id>
   ```

3. Verify service principal permissions:
   ```bash
   az role assignment list --assignee <client-id> --subscription <subscription-id>
   ```

---

## Security Considerations

### Network Isolation

✅ **Default Behavior**: All Power Platform traffic routed through private endpoints
✅ **NAT Gateway**: Provides secure outbound internet connectivity
✅ **NSG Rules**: Restrictive rules allowing only Power Platform infrastructure

### Identity and Access

✅ **OIDC Authentication**: Workflows use federated credentials (no secrets in workflow)
✅ **Managed Identities**: Enterprise Policy uses System Assigned Identity
✅ **Least Privilege**: Service principal granted minimum required permissions

### Compliance

✅ **Tagging**: All resources tagged with:

- `CIS-Azure-Foundations-2.0`
- `Microsoft-Cloud-Security-Benchmark`
- Environment, workload, cost center tags

✅ **Zone Redundancy**: NAT Gateways deployed across availability zones
✅ **Audit Logging**: All deployments logged in Azure Activity Log

### Secrets Management

**Do Not**:

- ❌ Hardcode credentials in parameter files
- ❌ Commit secrets to Git repository
- ❌ Use long-lived access keys

**Do**:

- ✅ Use GitHub Environment secrets
- ✅ Leverage OIDC/federated credentials
- ✅ Rotate service principal credentials regularly
- ✅ Enable Azure Key Vault for runtime secrets

---

## Artifacts and Outputs

### Bicep Workflow Artifacts

**Artifact Name**: `bicep-{operation}-output`

**Contents**:

- `bicep-validate.json` - Validation results
- `bicep-deployment.json` - Deployment outputs and metadata
- `compiled-params.json` - Compiled parameter file
- `param-args.txt` - Parameter override arguments

### Terraform Workflow Artifacts

**Artifact Name**: `terraform-{action}-output`

**Contents**:

- `terraform-plan.txt` - Plan execution log
- `plan-summary.txt` - Human-readable plan summary
- `tfplan` - Binary plan file
- `terraform-apply.txt` - Apply execution log (if action=apply)
- `terraform-destroy.txt` - Destroy execution log (if action=destroy)
- `terraform-outputs.json` - Terraform outputs

### Accessing Artifacts

1. Navigate to workflow run in GitHub Actions
2. Scroll to "Artifacts" section at bottom
3. Download zip file
4. Extract and review logs/outputs

---

## Related Documentation

- [Bicep Implementation README](../bicep/power-platform-README.md)
- [Terraform Implementation README](../power-platform/README.md)
- [Power Platform VNet Support Overview](https://learn.microsoft.com/power-platform/admin/vnet-support-overview)
- [Configure VNet Support for Agents](https://learn.microsoft.com/power-platform/admin/vnet-support-configure)
- [Main AI Landing Zone README](../bicep/README.md)

---

## Quick Reference

### Bicep Workflow Trigger

```yaml
name: Deploy Power Platform Network Infrastructure (Bicep)
on: workflow_dispatch
workflow: .github/workflows/deploy-powerplatform-bicep.yml
```

### Terraform Workflow Trigger

```yaml
name: Deploy Power Platform Network Infrastructure (Terraform)
on: workflow_dispatch
workflow: .github/workflows/deploy-powerplatform-terraform.yml
```

### Resource Naming Examples

| Resource              | Example Name                |
| --------------------- | --------------------------- |
| Resource Group        | `rg-pp-vnet-westus-dev-001` |
| Primary VNet          | `vnet-pp-westus-dev-v1-001` |
| Secondary VNet        | `vnet-pp-eastus-dev-v1-001` |
| Primary NAT Gateway   | `ng-pp-wus-dev-v1-001`      |
| Secondary NAT Gateway | `ng-pp-eus-dev-v1-001`      |
| Primary NSG           | `nsg-pp-wus-dev-v1-001`     |
| Enterprise Policy     | `ppep-pp-wus-dev-v1-001`    |

### Default IP Ranges

| Network          | CIDR            | Usable IPs |
| ---------------- | --------------- | ---------- |
| Primary VNet     | `10.210.0.0/16` | 65,536     |
| Primary Subnet   | `10.210.1.0/24` | 251        |
| Secondary VNet   | `10.211.0.0/16` | 65,536     |
| Secondary Subnet | `10.211.1.0/24` | 251        |

---

**Last Updated**: November 18, 2025  
**Version**: 1.0  
**Maintained By**: AI Landing Zone Team
