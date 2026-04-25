# Storage Account Security Configuration

## Overview

This document explains the security architecture for Azure Storage Accounts in the AI Landing Zone, specifically addressing the balance between Terraform operational requirements and security best practices for authentication and network isolation.

## Security Requirements

According to Microsoft security best practices, Storage Accounts should:

1. **Disable shared key access** - Prevent authentication using storage account keys
2. **Use RBAC-only authentication** - Require Microsoft Entra ID (Azure AD) authentication
3. **Enforce least privilege** - Grant minimal necessary permissions via Azure RBAC roles
4. **Use private endpoints** - Isolate Storage Account from public internet
5. **Disable public network access** - Ensure all access goes through private endpoints

References:

- [Prevent Shared Key authorization for an Azure Storage account](https://learn.microsoft.com/en-us/azure/storage/common/shared-key-authorization-prevent)
- [Use private endpoints for Azure Storage](https://learn.microsoft.com/en-us/azure/storage/common/storage-private-endpoints)

## Network Security: Private Endpoints

### Required Private Endpoints

The AI Landing Zone deploys **separate private endpoints** for each Storage Account service:

| Service           | Subresource | Private DNS Zone                     | Purpose                              |
| ----------------- | ----------- | ------------------------------------ | ------------------------------------ |
| **Blob Storage**  | `blob`      | `privatelink.blob.core.windows.net`  | Object storage for unstructured data |
| **Table Storage** | `table`     | `privatelink.table.core.windows.net` | NoSQL key-value store                |
| **Queue Storage** | `queue`     | `privatelink.queue.core.windows.net` | Message queue for async processing   |
| **File Storage**  | `file`      | `privatelink.file.core.windows.net`  | SMB file shares                      |

**Configuration** (`dev-full.tfvars`):

```hcl
genai_storage_account_definition = {
  # ... other settings ...
  endpoint_types = ["blob", "table", "queue", "file"]
  public_network_access_enabled = false
}
```

### Why Separate Endpoints?

Microsoft requires a **separate private endpoint for each storage service** you need to access. This ensures:

- ✅ Granular network isolation per service
- ✅ Proper DNS resolution for each service endpoint
- ✅ Compliance with Azure Private Link architecture
- ✅ Prevention of cross-service access without explicit configuration

Reference: [Creating a private endpoint - Azure Storage](https://learn.microsoft.com/en-us/azure/storage/common/storage-private-endpoints#creating-a-private-endpoint)

## Terraform Provider Limitation

The Terraform `azurerm` provider requires key-based authentication **during Storage Account creation** to verify the Data Plane is available and accessible. Attempting to deploy with `shared_access_key_enabled = false` results in:

```
Error: waiting for the Data Plane for Storage Account to become available
Status: 403 Forbidden
Error Code: KeyBasedAuthenticationNotPermitted
```

This causes the resource creation to fail with:

```
Error: Missing Resource Identity After Create
```

## Solution: Automated Security Hardening

The AI Landing Zone implements a **two-phase deployment approach** that satisfies both Terraform operational requirements and security compliance:

### Phase 1: Initial Deployment (Terraform)

**Configuration** (`dev-full.tfvars`):

```hcl
genai_storage_account_definition = {
  # ... other settings ...
  shared_access_key_enabled = true  # Required for Terraform provider
}
```

During this phase:

- Terraform creates the Storage Account with shared key access **enabled**
- This allows the azurerm provider to verify the Data Plane
- Resource identity and role assignments are configured
- Private endpoints are established

### Phase 2: Automated Hardening (GitHub Actions)

**Workflow** (`.github/workflows/deploy-ailz-terraform.yml`):

After Terraform successfully completes the `apply` operation, the workflow automatically executes a security hardening step:

```yaml
- name: Security hardening - Disable Storage Account shared key access
  if: env.TF_ACTION == 'apply'
  run: |
    # Automatically disable shared key access
    az storage account update \
      --name "${STORAGE_ACCOUNT_NAME}" \
      --resource-group "${RESOURCE_GROUP_NAME}" \
      --allow-shared-key-access false
```

This step:

1. ✅ Extracts the Storage Account name from the tfvars file
2. ✅ Verifies the Storage Account was successfully deployed
3. ✅ Checks the current `allowSharedKeyAccess` setting
4. ✅ Disables shared key access if currently enabled
5. ✅ Verifies the security hardening was applied
6. ✅ Reports compliance status in the workflow summary

### Final Security State

After both phases complete:

| Setting                | Value                   | Security Posture |
| ---------------------- | ----------------------- | ---------------- |
| `allowSharedKeyAccess` | `false`                 | ✅ Compliant     |
| Authentication Method  | Microsoft Entra ID only | ✅ Compliant     |
| Authorization          | Azure RBAC roles        | ✅ Compliant     |
| Private Endpoints      | Enabled                 | ✅ Compliant     |
| Public Network Access  | Disabled                | ✅ Compliant     |

## Verification

### Check Security Settings

After deployment, verify the Storage Account is properly secured:

```bash
# Check shared key access setting
az storage account show \
  --name staifirstmigdev001 \
  --resource-group rg-ai-lz-dev-eastus2 \
  --query "allowSharedKeyAccess" \
  --output table

# Expected output: False
```

### GitHub Actions Workflow Output

The workflow provides detailed security compliance reporting:

```
🔒 Applying security hardening to Storage Account...
📦 Storage Account: staifirstmigdev001
📦 Resource Group: rg-ai-lz-dev-eastus2
Current shared key access setting: true
🔐 Disabling shared key access for enhanced security...
✅ Shared key access successfully disabled
✅ Storage Account is now RBAC-only (Microsoft Entra ID authentication required)

🛡️ Security Compliance:
  ✓ Storage Account uses Microsoft Entra ID authentication only
  ✓ Shared key authorization disabled
  ✓ Compliant with security best practices
```

## Accessing Storage Account Data

With shared key access disabled, applications and users must authenticate using Microsoft Entra ID with proper RBAC role assignments.

### Required RBAC Roles

| Role                                        | Scope                         | Use Case                         |
| ------------------------------------------- | ----------------------------- | -------------------------------- |
| **Storage Blob Data Contributor**           | Storage Account or Container  | Read/write access to blob data   |
| **Storage Blob Data Reader**                | Storage Account or Container  | Read-only access to blob data    |
| **Storage File Data SMB Share Contributor** | Storage Account or File Share | Read/write access to file shares |
| **Storage File Data SMB Share Reader**      | Storage Account or File Share | Read-only access to file shares  |

### Example: Grant Access to a User

```bash
# Grant blob data contributor role to a user
az role assignment create \
  --role "Storage Blob Data Contributor" \
  --assignee user@contoso.com \
  --scope "/subscriptions/{subscription-id}/resourceGroups/rg-ai-lz-dev-eastus2/providers/Microsoft.Storage/storageAccounts/staifirstmigdev001"
```

### Example: Grant Access to a Managed Identity

```bash
# Grant blob data reader role to a managed identity
az role assignment create \
  --role "Storage Blob Data Reader" \
  --assignee {managed-identity-object-id} \
  --scope "/subscriptions/{subscription-id}/resourceGroups/rg-ai-lz-dev-eastus2/providers/Microsoft.Storage/storageAccounts/staifirstmigdev001"
```

## Manual Hardening (Alternative Approach)

If not using the GitHub Actions workflow, you can manually disable shared key access after Terraform deployment:

### Using Azure CLI

```bash
az storage account update \
  --name staifirstmigdev001 \
  --resource-group rg-ai-lz-dev-eastus2 \
  --allow-shared-key-access false
```

### Using Azure Portal

1. Navigate to your Storage Account in the Azure portal
2. Select **Configuration** under **Settings**
3. Set **Allow storage account key access** to **Disabled**
4. Click **Save**

### Using Azure Policy

Deploy the built-in Azure Policy to enforce this setting across all Storage Accounts:

**Policy Name**: `Storage accounts should prevent shared key access`

**Policy ID**: `/providers/Microsoft.Authorization/policyDefinitions/8c6a50c6-9ffd-4ae7-986f-5fa6111f9a54`

```bash
# Assign the policy at subscription scope
az policy assignment create \
  --name "prevent-storage-shared-key" \
  --display-name "Storage accounts should prevent shared key access" \
  --policy "8c6a50c6-9ffd-4ae7-986f-5fa6111f9a54" \
  --scope "/subscriptions/{subscription-id}"
```

## Troubleshooting

### Issue: Applications failing to access Storage Account after hardening

**Symptom**: HTTP 403 errors with `KeyBasedAuthenticationNotPermitted`

**Cause**: Application is attempting to use storage account keys or connection strings

**Resolution**:

1. Update application to use Microsoft Entra ID authentication (managed identity or service principal)
2. Ensure proper RBAC role assignments are in place
3. Use Azure SDK authentication methods that support Microsoft Entra ID

**Example (Azure SDK for .NET)**:

```csharp
// ❌ Old approach (requires shared keys)
var blobServiceClient = new BlobServiceClient(connectionString);

// ✅ New approach (uses managed identity)
var blobServiceClient = new BlobServiceClient(
    new Uri("https://staifirstmigdev001.blob.core.windows.net"),
    new DefaultAzureCredential()
);
```

### Issue: Terraform state refresh failing after hardening

**Symptom**: Terraform shows errors when refreshing Storage Account state

**Cause**: Terraform stored state includes `shared_access_key_enabled = true` but Azure now has `false`

**Resolution**: This is expected and safe. Terraform state will show a drift, but the hardening step runs **after** Terraform completes, so no conflicts occur during deployment. On subsequent runs, Terraform will attempt to set it back to `true`, and the hardening step will disable it again.

**Alternative**: If drift is a concern, consider using a separate resource or `null_resource` with a provisioner to manage this setting, or accept the drift as intentional.

## Security Compliance Checklist

- [x] **Shared key access disabled** - Only Microsoft Entra ID authentication allowed
- [x] **RBAC role assignments configured** - Least privilege access granted
- [x] **Private endpoints enabled** - Storage Account not accessible from public internet
- [x] **Public network access disabled** - Only private endpoint access allowed
- [x] **TLS 1.2 minimum** - Enforced encryption in transit
- [x] **Blob soft delete enabled** - 7-day retention for deleted blobs
- [x] **Container soft delete enabled** - 7-day retention for deleted containers
- [x] **Versioning enabled** - Blob versioning for data protection
- [x] **Change feed enabled** - Audit trail of all changes

## References

- [Prevent Shared Key authorization for an Azure Storage account](https://learn.microsoft.com/en-us/azure/storage/common/shared-key-authorization-prevent)
- [Authorize access to data in Azure Storage](https://learn.microsoft.com/en-us/azure/storage/common/authorize-data-access)
- [Authorize access to blobs using Microsoft Entra ID](https://learn.microsoft.com/en-us/azure/storage/blobs/authorize-access-azure-active-directory)
- [Azure built-in roles for Storage](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles#storage)
- [Use Azure RBAC to assign a managed identity access to blob data](https://learn.microsoft.com/en-us/azure/storage/blobs/assign-azure-role-data-access)

## Last Updated

November 7, 2025
