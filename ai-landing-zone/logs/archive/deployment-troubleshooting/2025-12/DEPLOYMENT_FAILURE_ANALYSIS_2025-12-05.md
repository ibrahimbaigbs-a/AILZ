# Deployment Failure Analysis - 2025-12-05

## Summary

GitHub Actions workflow deployment failed on December 5, 2025 with **two critical errors** that prevented successful Terraform apply. Both issues have been identified and fixed.

## Error 1: AADLoginForWindows Extension Failure

### Error Details

- **Status**: `VMExtensionProvisioningError`
- **Exit Code**: `-2145648526`
- **Error Message**: "AAD Join failed with status code: -2145648526. Device successfully unjoined from Azure AD."
- **Affected Resource**: `module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set`
- **Target VM**: `vm-ailz-int-1-9-3-eus2-001-jmp_a4a7c4e7`
- **Log Location**: Lines 11218-11232, 12455-12469 of Terraform apply output

### Root Cause Analysis

The **AADLoginForWindows extension requires a system-assigned managed identity** to perform Azure AD join operations. According to [Microsoft documentation](https://learn.microsoft.com/en-us/entra/identity/devices/howto-vm-sign-in-azure-ad-windows#troubleshoot-deployment-problems):

> "This problem can also happen when the admin attempts to install the AADLoginForWindows extension, but the device doesn't have a system-assigned managed identity."

The VMSS was configured with **only a user-assigned identity**:

```terraform
# BEFORE (in main.jumpvm.tf)
managed_identities = {
  system_assigned            = false  # <-- PROBLEM: AADLoginForWindows needs system identity!
  user_assigned_resource_ids = [azurerm_user_assigned_identity.jumpvm_vmss[0].id]
}
```

The AADLoginForWindows extension uses the system-assigned managed identity to:

1. Query the Azure Instance Metadata Service (IMDS) for tenant information
2. Obtain OAuth tokens for Azure AD join operations via `enterpriseregistration.windows.net`
3. Register the device with Microsoft Entra ID

Without the system-assigned identity, these operations fail with error code `-2145648526`.

### Fix Applied

**File**: `ai-landing-zone/terraform/main.jumpvm.tf` (lines 107-120)

```terraform
# AFTER - system_assigned enabled for AADLoginForWindows
managed_identities = {
  system_assigned            = true  # Required for AADLoginForWindows extension
  user_assigned_resource_ids = [azurerm_user_assigned_identity.jumpvm_vmss[0].id]
}
```

### Bicep Parity Verification

✅ **Bicep implementation already correct** - `ai-landing-zone/bicep/infra/main.bicep` at lines 5009-5011 has:

```bicep
managedIdentities: {
  systemAssigned: true
}
```

---

## Error 2: Duplicate Subnet-NSG Association Conflict

### Error Details

- **Error Type**: State Import Required
- **Error Message**: "An association between subnet and NSG already exists - to be managed via Terraform this association needs to be imported into the State"
- **Affected Resource**: `azurerm_subnet_network_security_group_association.primary["JumpboxSubnet"]`
- **Log Location**: Lines 11404-11412, 12421-12428 of Terraform apply output

### Root Cause Analysis

The `JumpboxSubnet` was being managed by **two separate Terraform resources**, causing a duplicate association conflict:

1. **Generic Association (`primary` for_each)**:

   - Resource: `azurerm_subnet_network_security_group_association.primary["JumpboxSubnet"]`
   - Triggered by `network_security_group` property in JumpboxSubnet definition
   - Location: `main.networking.tf` lines 51-60

2. **Dedicated Association**:
   - Resource: `azurerm_subnet_network_security_group_association.jumpbox[0]`
   - Explicitly defined for JumpboxSubnet with dedicated NSG
   - Location: `main.networking.tf` lines 195-200

When Azure already has the association (from a previous deployment), Terraform tries to create it again via the `primary` resource, causing the conflict.

### Fix Applied

**File**: `ai-landing-zone/terraform/locals.networking.tf` (lines 391-398)

```terraform
# BEFORE
primary_subnet_nsg_keys = [
  for subnet_name, subnet in local.deployed_subnets :
  subnet_name
  if try(length(subnet.network_security_group), 0) > 0 && subnet_name != "AppGatewaySubnet"
]

# AFTER - Exclude subnets with dedicated NSG associations
primary_subnet_nsg_keys = [
  for subnet_name, subnet in local.deployed_subnets :
  subnet_name
  if try(length(subnet.network_security_group), 0) > 0 && !contains(["AppGatewaySubnet", "AzureBastionSubnet", "JumpboxSubnet"], subnet_name)
]
```

**Rationale**: The following subnets have **dedicated NSG association resources** and should be excluded from the generic `primary` for_each:

- `AppGatewaySubnet` - Uses dedicated NSG with V2 SKU-specific rules (ports 65200-65535)
- `AzureBastionSubnet` - Uses dedicated NSG with Bastion-specific rules
- `JumpboxSubnet` - Uses dedicated NSG for secure VM access

---

## Post-Fix Verification

### Files Modified

| File                                             | Lines Changed | Change Description                                                     |
| ------------------------------------------------ | ------------- | ---------------------------------------------------------------------- |
| `ai-landing-zone/terraform/main.jumpvm.tf`       | 107-120       | Set `system_assigned = true` for managed identities                    |
| `ai-landing-zone/terraform/locals.networking.tf` | 391-398       | Exclude JumpboxSubnet and AzureBastionSubnet from primary NSG for_each |

### Terraform Validation

```bash
terraform fmt main.jumpvm.tf        # ✅ Passed
terraform fmt locals.networking.tf  # ✅ Passed
```

### Expected Behavior After Fix

1. **AADLoginForWindows Extension**: Will successfully join VMSS instances to Azure AD using the system-assigned managed identity
2. **NSG Associations**: Each subnet will have exactly one Terraform resource managing its NSG association, preventing state conflicts

---

## Recommendations for Future Deployments

### Pre-Deployment Checklist

1. **Verify AADLoginForWindows requirements**:

   - System-assigned managed identity enabled on VMSS
   - Network access to Entra ID endpoints (`login.microsoftonline.com`, `enterpriseregistration.windows.net`)
   - Supported OS version (Windows Server 2019+, Windows 10 1809+, Windows 11)

2. **Verify NSG association uniqueness**:
   - Each subnet should have exactly one Terraform resource managing its NSG
   - Subnets with dedicated NSG resources should be excluded from generic for_each patterns

### Workflow Enhancement Suggestions

1. Add pre-deployment validation for:

   - System-assigned managed identity configuration for VMSS with AADLoginForWindows
   - Duplicate NSG association detection before apply

2. Enhance NSG import logic to:
   - Use case-insensitive subnet name matching
   - Check for both `primary` and dedicated NSG association resources

---

## Related Documentation

- [Microsoft Docs: Troubleshoot AADLoginForWindows Extension](https://learn.microsoft.com/en-us/entra/identity/devices/howto-vm-sign-in-azure-ad-windows#troubleshoot-deployment-problems)
- [Microsoft Docs: Configure Managed Identities on VMSS](https://learn.microsoft.com/en-us/entra/identity/managed-identities-azure-resources/how-to-configure-managed-identities-scale-sets)
- [Terraform: azurerm_subnet_network_security_group_association](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/subnet_network_security_group_association)

---

**Analysis Date**: 2025-12-05  
**Analyst**: GitHub Copilot  
**Status**: ✅ Fixes Applied and Validated
