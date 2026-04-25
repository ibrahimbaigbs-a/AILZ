# Azure Resource ID Case Sensitivity Issue

## Overview

Azure resource names are **case-insensitive**, but Azure Resource Manager (ARM) **resource IDs are case-sensitive** in their path components. This can cause deployment failures when Terraform modules construct resource IDs with different casing than how resources were created.

## Problem Description

### Symptoms

Deployment fails with errors like:

```
Error: Failed to create/update resource
creating/updating Resource: (ResourceId "/subscriptions/***/resourceGroups/rg-ai-lz-tf-eastus2-dev-000/providers/Microsoft.Network/virtualNetworks/vnet-core-ailz-dev-eus2-001/subnets/snet-appgw-ailz-dev-eus2-001"
RESPONSE 400: 400 Bad Request
ERROR CODE: InvalidResourceReference
{
  "error": {
    "code": "InvalidResourceReference",
    "message": "Resource /subscriptions/***/resourceGroups/RG-AI-LZ-TF-EASTUS2-DEV-000/providers/Microsoft.Network/networkSecurityGroups/NSG-AGENT-AILZ-DEV-EUS2-001 referenced by resource ... was not found."
  }
}
```

Notice the difference:

- **Created resource**: `rg-ai-lz-tf-eastus2-dev-000` (lowercase)
- **Referenced in error**: `RG-AI-LZ-TF-EASTUS2-DEV-000` (UPPERCASE)

### Root Cause

The Azure Verified Modules (AVM) `avm-res-network-virtualnetwork` module **version 0.7.1** has a bug where:

1. Resources are created with lowercase names (e.g., `rg-ai-lz-tf-eastus2-dev-000`)
2. The module uses the **azapi** provider to create subnets
3. When constructing child resource IDs for subnets, the module **uppercases the parent resource group and resource names**
4. Azure ARM API validates resource IDs with **case-sensitive matching**
5. The reference fails because `RG-AI-LZ-TF-EASTUS2-DEV-000` ≠ `rg-ai-lz-tf-eastus2-dev-000`

### Affected Resources

Any subnet association with:

- **Network Security Groups (NSGs)**
- **Route Tables**
- **Other resources referenced by resource ID**

Common subnet types affected:

- AppGatewaySubnet
- APIMSubnet
- JumpboxSubnet
- PowerPlatformSubnet
- DevOpsBuildSubnet
- PrivateEndpointSubnet
- AIFoundrySubnet
- FabricIntegrationSubnet
- ContainerAppEnvironmentSubnet

## Solution

### Primary Solution: Upgrade VNet Module (RECOMMENDED)

Upgrade the Azure Verified Modules Virtual Network module to version **0.9.0 or later**, which has the bug fix.

**File**: `ai-landing-zone/terraform/main.networking.tf`

**Change**:

```hcl
# Before (version with bug)
module "ai_lz_vnet" {
  source  = "Azure/avm-res-network-virtualnetwork/azurerm"
  version = "=0.7.1"  # ❌ Has case sensitivity bug
  ...
}

# After (fixed version)
module "ai_lz_vnet" {
  source  = "Azure/avm-res-network-virtualnetwork/azurerm"
   version = "~>0.9.0"  # ✅ Bug fixed in 0.9.x; newer 0.10+ releases change inputs
  ...
}
```

**Apply the fix:**

```powershell
cd ai-landing-zone/terraform

# Reinitialize to download new module version
terraform init -upgrade

# Verify the new version
terraform version

# Plan to see changes
terraform plan -var-file=dev-full.tfvars

# Apply the fix
terraform apply -var-file=dev-full.tfvars
```

### Alternative Solutions

#### Option 2: Force Uppercase Resource Names (NOT RECOMMENDED)

You could force all resource names to uppercase, but this:

- ❌ Violates Azure naming best practices (lowercase is preferred)
- ❌ Creates inconsistency with existing resources
- ❌ May cause issues with other modules expecting lowercase
- ❌ Doesn't address the root cause

#### Option 3: Manually Create NSGs and Route Tables First (WORKAROUND)

Create NSGs and route tables using separate `azurerm` resources before the VNet module, ensuring resource IDs are created correctly. However, this:

- ❌ Adds complexity to the code
- ❌ Circumvents the module's intended design
- ❌ Requires manual dependency management
- ✅ But works as a temporary workaround if upgrade is blocked

## Microsoft Documentation References

### Azure Resource Naming Rules

From [Naming rules and restrictions for Azure resources](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/resource-name-rules):

> "Resource and resource group names are **case-insensitive** unless specifically noted in the Valid Characters column."
>
> "When using various APIs to retrieve the name for a resource or resource group, the returned value might have different casing than what you originally specified for the name."

### Resource ID Structure

Resource IDs follow this pattern:

```
/subscriptions/<subscriptionID>/resourceGroups/<ResourceGroupName>/providers/<ResourceProvider>/<ResourceType>/<ResourceName>
```

**Example**:

```
/subscriptions/12345/resourceGroups/rg-ai-lz-tf-eastus2-dev-000/providers/Microsoft.Network/networkSecurityGroups/nsg-agent-ailz-dev-eus2-001
```

### Case Sensitivity in Resource IDs

While resource **names** are case-insensitive, the full resource **ID path** used in ARM API requests is **case-sensitive**. When you create a resource with lowercase names, subsequent references must use the exact same casing in the resource ID path.

## Validation

After applying the fix, verify:

1. **Module version upgraded**:

   ```powershell
   cd ai-landing-zone/terraform
   terraform init -upgrade
   Get-ChildItem .terraform/modules | Where-Object Name -like "*avm-res-network-virtualnetwork*"  # Should list version 0.9.x
   ```

2. **Deployment succeeds**:

   ```powershell
   terraform plan -var-file=dev-full.tfvars
   terraform apply -var-file=dev-full.tfvars
   ```

3. **All subnets created successfully**:

   ```powershell
   az network vnet subnet list --resource-group rg-ai-lz-tf-eastus2-dev-000 --vnet-name vnet-core-ailz-dev-eus2-001 --output table
   ```

4. **NSG associations correct**:

   ```powershell
   az network vnet subnet show --resource-group rg-ai-lz-tf-eastus2-dev-000 --vnet-name vnet-core-ailz-dev-eus2-001 --name snet-appgw-ailz-dev-eus2-001 --query "networkSecurityGroup.id" --output tsv
   ```

5. **Route table associations correct** (if firewall enabled):
   ```powershell
   az network vnet subnet show --resource-group rg-ai-lz-tf-eastus2-dev-000 --vnet-name vnet-core-ailz-dev-eus2-001 --name snet-aca-env-ailz-dev-eus2-001 --query "routeTable.id" --output tsv
   ```

## Prevention

### Best Practices

1. **Always use latest stable module versions**

   - AVM modules are rapidly evolving
   - Bug fixes and improvements are released frequently
   - Use `>=` version constraints for AVM modules to allow patch updates
   - Monitor [Azure Verified Modules releases](https://azure.github.io/Azure-Verified-Modules/)

2. **Test module upgrades in non-production first**

   - Always test in dev/test environments before production
   - Review module changelogs for breaking changes
   - Run `terraform plan` to preview changes

3. **Use consistent casing in all configurations**

   - Prefer **lowercase** for Azure resource names (best practice)
   - Be consistent across all parameter files and configurations
   - Azure CAF recommends lowercase for resource names

4. **Monitor Terraform provider updates**
   - Keep `azurerm` and `azapi` providers updated
   - Review provider changelogs for bug fixes
   - Test provider upgrades separately from module upgrades

### Testing Strategy

Before deploying to production:

```powershell
# 1. Verify module versions
terraform version
cat main.networking.tf | Select-String "version"

# 2. Initialize with upgrade
terraform init -upgrade

# 3. Validate configuration
terraform validate

# 4. Review execution plan
terraform plan -var-file=dev-full.tfvars -out=tfplan

# 5. Check for resource replacements (should be minimal)
terraform show -json tfplan | jq '.resource_changes[] | select(.change.actions[] | contains("delete"))'

# 6. Apply with approval
terraform apply tfplan
```

## Troubleshooting

### Issue: Module upgrade causes resource replacement

**Symptom**: `terraform plan` shows resources will be destroyed and recreated.

**Solution**:

1. Review what resources are being replaced
2. For network resources (VNet, subnets), replacements are usually safe but cause downtime
3. Consider using `terraform state mv` to preserve resources if possible
4. Plan maintenance window for resource replacements

### Issue: Terraform can't upgrade module

**Symptom**: `terraform init -upgrade` fails or doesn't download new version.

**Solution**:

```powershell
# Clear module cache
Remove-Item -Recurse -Force .terraform
Remove-Item terraform.lock.hcl

# Reinitialize
terraform init
```

### Issue: Azure resources exist but Terraform can't find them

**Symptom**: `terraform plan` wants to recreate existing resources.

**Solution**:

1. Check if resource IDs in state match actual resources
2. Verify casing in Azure Portal matches Terraform state
3. Use `terraform import` to re-import resources with correct casing
4. Or use `terraform state rm` and `terraform import` to correct state

## References

- [Azure Verified Modules - Terraform VNet Module](https://registry.terraform.io/modules/Azure/avm-res-network-virtualnetwork/azurerm/latest)
- [Azure Naming Rules and Restrictions](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/resource-name-rules)
- [Azure Resource Graph - Case Sensitivity](https://learn.microsoft.com/en-us/azure/governance/resource-graph/samples/samples-by-category)
- [Terraform AzAPI Provider Documentation](https://registry.terraform.io/providers/Azure/azapi/latest/docs)
- [Azure Verified Modules Specifications](https://azure.github.io/Azure-Verified-Modules/)

## Support

For issues or questions:

1. Check [AVM VNet Module Issues](https://github.com/Azure/terraform-azurerm-avm-res-network-virtualnetwork/issues)
2. Review [AVM Module Changelog](https://github.com/Azure/terraform-azurerm-avm-res-network-virtualnetwork/blob/main/CHANGELOG.md)
3. Consult the AI Landing Zone deployment logs
4. Contact the platform team for environment-specific issues
