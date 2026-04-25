# JumpBox VM Admin Password Rotation Guide

**Document Version:** 1.0  
**Last Updated:** December 4, 2025  
**Applies To:** AI Landing Zone Terraform Implementation  
**Target Audience:** Platform Operators, DevOps Engineers

---

## Overview

This guide provides step-by-step instructions for rotating the JumpBox Virtual Machine Scale Set (VMSS) admin password in the AI Landing Zone infrastructure. Password rotation is a critical security practice to minimize the risk of credential compromise.

**Important:** As of v1.9.0, the JumpBox admin password lifecycle has been optimized to **prevent automatic regeneration** during normal Terraform deployments. This prevents unnecessary VMSS replacements and deployment failures.

---

## Why Password Rotation Matters

### Security Benefits

- **Reduces Credential Exposure Window**: Limits the time a potentially compromised password is valid
- **Compliance**: Meets organizational password rotation policies and regulatory requirements (e.g., NIST, PCI-DSS)
- **Defense in Depth**: Part of a comprehensive security strategy alongside MFA and JIT access

### Current Configuration

- **Password Storage**: Securely stored in Azure Key Vault (`jumpvm-admin-password` secret)
- **Password Complexity**: 24 characters with special characters
- **Lifecycle Management**: Stable across deployments unless explicitly rotated (prevents forced VMSS replacement)
- **Default Expiration**: Configurable via `jumpvm_definition.password_security.expiration_days` (default: 90 days)

---

## Prerequisites

Before rotating the password, ensure you have:

- ✅ **Azure CLI** installed and authenticated (`az login`)
- ✅ **Terraform** installed (version matching deployment environment)
- ✅ **GitHub Repository Access** with write permissions to trigger workflows
- ✅ **Azure RBAC Permissions**:
  - `Key Vault Secrets Officer` or `Owner` on the Key Vault
  - `Contributor` or `Owner` on the resource group
  - `Virtual Machine Contributor` on the VMSS resource
- ✅ **Active Sessions Checked**: Verify no critical administrative tasks are running on JumpBox VMs
- ✅ **Backup Plan**: Document current VMSS instance IDs and health status before rotation

---

## Password Rotation Methods

### Method 1: Terraform Taint + GitHub Actions (Recommended)

**Best For:** Production environments with CI/CD pipelines

**Advantages:**

- ✅ Auditable via GitHub Actions logs
- ✅ Automated Key Vault update
- ✅ Consistent with infrastructure-as-code practices
- ✅ Rollback capability via Terraform state

**Process:**

1. **Taint the Password Resource**

   Navigate to the Terraform working directory locally or via GitHub Codespaces:

   ```bash
   cd ai-landing-zone/terraform

   # Initialize Terraform (if not already initialized)
   terraform init

   # Taint the random password resource to force regeneration
   terraform taint 'random_password.jumpvm_admin[0]'
   ```

   Expected output:

   ```
   Resource instance random_password.jumpvm_admin[0] has been marked as tainted.
   ```

2. **Commit and Push Taint State** (if using remote state)

   ```bash
   git add .
   git commit -m "Taint JumpBox admin password for rotation"
   git push origin <your-branch>
   ```

3. **Trigger GitHub Actions Deployment Workflow**

   - Navigate to GitHub Actions: `.github/workflows/deploy-ailz-terraform.yml`
   - Click "Run workflow"
   - Select appropriate environment (e.g., `dev`, `int`, `prod`)
   - Ensure `TF_ACTION` is set to `apply`
   - Start workflow

4. **Monitor Deployment Progress**

   Watch for these key stages in GitHub Actions logs:

   - ✅ Terraform plan shows `random_password.jumpvm_admin[0]` marked for replacement
   - ✅ Terraform apply regenerates password
   - ✅ VMSS receives new password (check for forced replacement warning)
   - ✅ Key Vault secret `jumpvm-admin-password` updated with new value
   - ✅ Deployment completes successfully

5. **Verify Password Rotation**

   ```bash
   # Check Key Vault secret updated timestamp
   az keyvault secret show \
     --vault-name <key-vault-name> \
     --name jumpvm-admin-password \
     --query "attributes.updated" -o tsv

   # Expected: Recent timestamp matching deployment time
   ```

6. **Test JumpBox Access** (via Azure Bastion)

   - Connect to JumpBox via Azure Bastion
   - Attempt login with new password retrieved from Key Vault
   - Verify successful authentication

7. **Document Rotation**

   Update operational logs with:

   - Rotation date/time
   - Operator who performed rotation
   - GitHub Actions run ID for audit trail
   - New password expiration date (if configured)

---

### Method 2: Manual Terraform Apply (Development/Testing)

**Best For:** Development environments, troubleshooting, local testing

**Advantages:**

- ⚡ Faster for one-off rotations
- 🔍 Immediate feedback in terminal
- 🛠️ Useful for debugging password issues

**Process:**

1. **Authenticate to Azure**

   ```bash
   az login
   az account set --subscription <subscription-id>
   ```

2. **Navigate to Terraform Directory**

   ```bash
   cd ai-landing-zone/terraform
   ```

3. **Taint Password Resource**

   ```bash
   terraform taint 'random_password.jumpvm_admin[0]'
   ```

4. **Generate Terraform Plan**

   ```bash
   terraform plan -var-file=dev-full.tfvars -out=tfplan.binary
   ```

   Verify plan output shows:

   ```
   # random_password.jumpvm_admin[0] is tainted, so must be replaced
   -/+ resource "random_password" "jumpvm_admin" {
       ~ result = (sensitive value)
   }
   ```

   **Warning:** Check that VMSS is NOT marked for replacement:

   ```
   # Should see UPDATE in-place, NOT replacement:
   ~ module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set will be updated in-place
   ```

5. **Apply Changes**

   ```bash
   terraform apply tfplan.binary
   ```

6. **Verify Rotation** (same as Method 1, step 5-6)

---

## Emergency Password Reset (Azure Portal)

**Use Case:** Terraform state unavailable, urgent access needed

**Warning:** ⚠️ This method bypasses infrastructure-as-code and creates state drift. Use only in emergencies.

**Process:**

1. **Reset Password via Azure Portal**

   - Navigate to Azure Portal → Resource Groups → `rg-ai-lz-tf-<region>-<env>`
   - Select JumpBox VMSS (`vm-ailz-<env>-<region>-001-jmp`)
   - Go to **Settings** → **Instances**
   - Select an instance → **Reset password**
   - Enter new password (must meet complexity requirements: 24 chars, special characters)
   - Click **Update**
   - Repeat for all instances (if multiple)

2. **Update Key Vault Secret Manually**

   ```bash
   az keyvault secret set \
     --vault-name <key-vault-name> \
     --name jumpvm-admin-password \
     --value "<new-password>" \
     --expires "$(date -d '+90 days' --iso-8601=seconds)"
   ```

3. **Update Terraform State** (critical to prevent drift)

   ```bash
   # Import current password into Terraform state
   terraform import 'random_password.jumpvm_admin[0]' <new-password>

   # Or manually edit state (advanced users only):
   terraform state pull > state-backup.json
   # Edit random_password.jumpvm_admin[0].result attribute
   terraform state push state-backup.json
   ```

4. **Validate State Alignment**

   ```bash
   terraform plan -var-file=dev-full.tfvars

   # Expected: "No changes. Infrastructure is up-to-date."
   ```

---

## Best Practices

### Rotation Schedule

- **Production Environments**: Every 90 days (or per organizational policy)
- **Development Environments**: Every 180 days or as needed
- **Post-Incident**: Immediately after suspected credential exposure

### Security Considerations

- 🔒 **Never commit passwords to Git**: Always use Key Vault or environment variables
- 📧 **Rotate after team member departures**: Remove access for ex-employees
- 🔐 **Enable Key Vault audit logging**: Track password access patterns
- 🚨 **Combine with JIT access**: Use Azure Bastion + Just-In-Time VM access for added security

### Operational Hygiene

- 📝 **Document rotations in change management system**
- ✅ **Test access immediately after rotation**
- 🧪 **Perform rotation dry-run in dev environment first**
- 📊 **Monitor VMSS health metrics post-rotation**

---

## Troubleshooting

### Issue 1: VMSS Marked for Replacement After Taint

**Symptom:** Terraform plan shows VMSS will be replaced, not updated in-place

**Cause:** VMSS `admin_password` attribute detected change, forcing replacement (Azure limitation)

**Solution:**

This should NOT happen with v1.9.0+ lifecycle configuration. If it does:

1. Check `main.jumpvm.tf` line 15-21 has correct lifecycle:

   ```terraform
   lifecycle {
     ignore_changes = [result]
   }
   ```

2. If lifecycle is correct but replacement still occurs, investigate Terraform state corruption:

   ```bash
   terraform state show 'module.jumpvm_vmss[0].azurerm_orchestrated_virtual_machine_scale_set.virtual_machine_scale_set'
   ```

3. Contact platform team if issue persists.

---

### Issue 2: Key Vault Access Denied During Rotation

**Symptom:** `403 Forbidden` error when updating Key Vault secret

**Cause:** Insufficient RBAC permissions on Key Vault

**Solution:**

```bash
# Grant yourself Key Vault Secrets Officer role
az role assignment create \
  --role "Key Vault Secrets Officer" \
  --assignee "<your-user-principal-id>" \
  --scope "/subscriptions/<subscription-id>/resourceGroups/<rg-name>/providers/Microsoft.KeyVault/vaults/<kv-name>"

# Verify permissions
az role assignment list --assignee "<your-user-principal-id>" --scope "<kv-resource-id>"
```

---

### Issue 3: Password Regenerates on Every Deployment (Pre-v1.9.0)

**Symptom:** Password changes even without explicit taint, forcing VMSS replacement

**Cause:** Incorrect lifecycle configuration (`ignore_changes = [keepers]` instead of `[result]`)

**Solution:** Upgrade to v1.9.0+ or manually apply fix from [CHANGELOG.md](CHANGELOG.md).

---

## Compliance and Audit

### Audit Trail Components

1. **GitHub Actions Logs**: Workflow execution history with timestamps
2. **Terraform State History**: Password resource version history (stored in backend)
3. **Key Vault Audit Logs**: Secret update events with caller identity
4. **Azure Activity Log**: VMSS update operations

### Retrieving Audit Evidence

```bash
# Key Vault secret history
az monitor activity-log list \
  --resource-id "/subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.KeyVault/vaults/<kv-name>/secrets/jumpvm-admin-password" \
  --start-time "2025-01-01" \
  --query "[].{Time:eventTimestamp, Caller:caller, Operation:operationName.value}" -o table

# Terraform state versions (if using Azure Storage backend)
az storage blob list \
  --account-name <backend-storage-account> \
  --container-name <container-name> \
  --prefix terraform.tfstate \
  --query "[].{Name:name, LastModified:properties.lastModified}" -o table
```

---

## Related Documentation

- [Deployment Failure Root Cause Analysis - December 4, 2025](../logs/DEPLOYMENT_FAILURE_ROOT_CAUSE_ANALYSIS_2025-12-04.md)
- [Terraform CHANGELOG](CHANGELOG.md)
- [Azure Key Vault Best Practices](https://learn.microsoft.com/en-us/azure/key-vault/general/best-practices)
- [Azure VMSS Admin Password Management](https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-faq#how-do-i-reset-the-password-for-vms-in-my-virtual-machine-scale-set)

---

## Support

For issues with password rotation:

1. Check [Troubleshooting](#troubleshooting) section above
2. Review [GitHub Actions workflow logs](.github/workflows/deploy-ailz-terraform.yml)
3. Contact platform team with:
   - GitHub Actions run ID (if applicable)
   - Terraform plan output
   - Error messages from logs

---

**Document Owner:** AI Landing Zone Platform Team  
**Review Frequency:** Quarterly or after major lifecycle changes  
**Last Reviewed:** December 4, 2025
