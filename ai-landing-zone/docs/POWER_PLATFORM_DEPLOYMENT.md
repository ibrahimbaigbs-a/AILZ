# Power Platform Enterprise Policy Deployment Guide

## ✅ Configuration Fixed - Ready for Deployment

### Summary of Changes

Based on **official Microsoft documentation** verification, the Power Platform configuration has been corrected:

1. **Removed incorrect 4-VNet configuration** - Microsoft only requires 2 VNets
2. **Updated regional pairing** - Secondary VNet must be in `westus` (not `eastus`)
3. **Deleted unnecessary provisioning script** - `create-powerplatform-vnets.ps1` removed

---

## 📚 Official Microsoft Requirements

According to [Microsoft Learn documentation](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure) and the [official PowerShell scripts](https://github.com/microsoft/powerplatform-enterprisepolicies):

- **Requirement**: Exactly **2 VNets in different regions** (NOT 4)
- **United States Geo**: `eastus` + `westus` pairing required
- **Subnet Delegation**: `Microsoft.PowerPlatform/enterprisePolicies`

### What Was Wrong Before

- ❌ Error message said "4 vnets required" (misleading)
- ❌ Secondary VNet was in `eastus` instead of `westus`
- ❌ Created unnecessary configuration for 4 VNets

### Root Cause

The "4 vnets" error was caused by **incorrect regional pairing**, not missing VNets. The secondary VNet must be in `westus` for the United States geo.

---

## 🚀 Deployment Instructions

### Prerequisites

1. ✅ Resource group `rg-ai-lz-tf-eastus2-dev-001` deletion in progress
2. ✅ Configuration files updated with correct settings
3. ✅ GitHub Actions workflow ready

### Step 1: Verify Resource Group Deletion

```powershell
# Check if resource group still exists
az group show --name rg-ai-lz-tf-eastus2-dev-001

# If it exists, wait for deletion to complete (10-20 minutes)
# You should get: ERROR: ResourceGroupNotFound
```

### Step 2: Run GitHub Actions Workflow

Navigate to: `.github/workflows/deploy-ailz-terraform.yml`

**Workflow Inputs:**

```yaml
environment: dev
working-directory: ai-landing-zone/terraform
var-file: ai-landing-zone/terraform/dev-full.tfvars
location: eastus2
resource-group-name: rg-ai-lz-tf-eastus2-dev-001
primary-vnet-location: eastus2
secondary-vnet-location: westus # ⚠️ CRITICAL: Must be westus
fabric-capacity-location: eastus2
power-platform-location: unitedstates
action: apply
```

**Critical Parameter:**

- `secondary-vnet-location: westus` ← **This is required for Power Platform**

---

### Workflow-Driven Location Resolution (New)

Both dedicated Power Platform workflows now **read the primary and secondary VNet locations directly from source-controlled configuration files** whenever you leave the workflow inputs blank:

- **Bicep workflow** compiles `power-platform.bicepparam`, extracts `primaryVNetLocation` and `secondaryVNetLocation`, and surfaces the resolved values plus their origin (`parameter file` vs. `workflow input`) in the job summary.
- **Terraform workflow** parses the selected tfvars file via `python-hcl2` to capture `primary_vnet_location` and `secondary_vnet_location`. If the values are missing, the run fails fast with guidance instead of silently defaulting to `westus/eastus`.

**How to use it:**

1. Leave both `primary-vnet-location` and `secondary-vnet-location` blank in the workflow form to enforce the locations defined in `power-platform.bicepparam` / `power-platform.tfvars`.
2. Provide overrides only when you intentionally need to deviate; the workflow passes explicit overrides to the deployment command and annotates the source in the summary.
3. Review the "Resolved Locations" section in the workflow logs to confirm the effective regions before the validation and deployment steps run.

This change prevents accidental drift between workflow inputs and the committed configuration while keeping overrides available for break-glass scenarios.

---

## 📋 Configuration Details

### Primary VNet (Auto-detected)

- **Name**: `vnet-core-ailz-dev-eus2-001`
- **Location**: `eastus2`
- **Subnet**: `PowerPlatformSubnet` (10.100.4.0/26)
- **Delegation**: `Microsoft.PowerPlatform/enterprisePolicies`

### Secondary VNet (Auto-detected)

- **Name**: `vnet-secondary-ailz-dev-wus-001` (will be created in westus)
- **Location**: `westus` ← **Must be westus per Microsoft docs**
- **Subnet**: `SecondaryPowerPlatformSubnet` (10.101.4.0/26)
- **Delegation**: `Microsoft.PowerPlatform/enterprisePolicies`

### Power Platform Enterprise Policy

- **Deploy**: `true`
- **Location**: `unitedstates` (geography-based)
- **Mode**: Subnet Injection
- **VNets**: Auto-detected from primary + secondary VNet configs
- **No manual virtual_networks array needed**

---

## ✅ Post-Deployment Steps

### 1. Verify Deployment

```powershell
# Check resource group
az group show --name rg-ai-lz-tf-eastus2-dev-001

# Check VNets
az network vnet list --resource-group rg-ai-lz-tf-eastus2-dev-001 -o table

# Check Power Platform Enterprise Policy
az resource list --resource-group rg-ai-lz-tf-eastus2-dev-001 \
  --resource-type "Microsoft.PowerPlatform/enterprisePolicies" -o table
```

### 2. Verify Key Vault RBAC Permissions (Auto-Configured)

The deployment automatically grants the service principal the **Key Vault Secrets Officer** role. Verify with:

```bash
# Get Key Vault resource ID
KV_ID=$(az keyvault show --name kv-sec-ailz-dev-eus2-001 \
  --resource-group rg-ai-lz-tf-eastus2-dev-001 --query id -o tsv)

# List role assignments
az role assignment list --scope $KV_ID -o table
```

**Note**: The role assignment is now handled automatically by Terraform in `locals.genai_services.tf`. No manual post-deployment step required!

---

## 🔍 Verification Checklist

After deployment, verify:

- [ ] Primary VNet exists in `eastus2` with PowerPlatformSubnet
- [ ] Secondary VNet exists in `westus` with SecondaryPowerPlatformSubnet
- [ ] Both subnets have `Microsoft.PowerPlatform/enterprisePolicies` delegation
- [ ] Power Platform Enterprise Policy resource exists
- [ ] Policy references exactly 2 VNets (primary + secondary)
- [ ] Bot Service channel has correct location property
- [ ] Fabric Capacity uses API version 2023-11-01
- [ ] Key Vault RBAC permissions automatically granted to service principal ✅ (Terraform-managed)

---

## 🔧 Technical Implementation Notes

### Automated Key Vault RBAC

The deployment now automatically grants the **Key Vault Secrets Officer** role to the deploying service principal. This is configured in `locals.genai_services.tf`:

```terraform
genai_key_vault_default_role_assignments = {
  deployment_sp_secrets_officer = {
    role_definition_id_or_name       = "Key Vault Secrets Officer"
    principal_id                     = data.azurerm_client_config.current.object_id
    description                      = "Allow deployment service principal to manage Key Vault secrets"
    skip_service_principal_aad_check = false
    principal_type                   = "ServicePrincipal"
  }
}
```

This eliminates the need for manual post-deployment RBAC configuration.

---

## 📖 Reference Documentation

- **Microsoft Learn**: [VNet Support Setup and Configuration](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure)
- **Official Scripts**: [PowerPlatform-EnterprisePolicies GitHub](https://github.com/microsoft/powerplatform-enterprisepolicies)
- **Supported Regions**: [VNet Support Overview](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-overview#supported-regions)

---

## 🐛 Troubleshooting

### If deployment fails with "4 vnets required" error:

1. Verify secondary VNet location is `westus` (not `eastus`)
2. Check subnet delegation is correctly set
3. Ensure `power_platform_enterprise_policy_definition.virtual_networks` is empty (module auto-detects)

### If VNet pairing errors occur:

- United States geo REQUIRES: `eastus` + `westus` (or `eastus2` + `westus`)
- Check: `ValidateVnetLocationForEnterprisePolicy.ps1` in Microsoft's repo for regional mappings

---

**Status**: ✅ Configuration corrected and ready for deployment
**Next Action**: Wait for resource group deletion, then run workflow with `secondary-vnet-location=westus`
