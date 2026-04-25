# Microsoft Fabric Capacity Configuration Guide

## Overview

Microsoft Fabric Capacity requires **at least one administrator** to be specified during deployment. This is a mandatory requirement enforced by the Azure Fabric Capacity API.

## Error if Administrators Not Configured

If you attempt to deploy without specifying administrators, you will receive:

```
HTTP 400 Bad Request
{
  "error": {
    "code": "BadRequest",
    "subCode": 12,
    "message": "At least one capacity administrator is required"
  }
}
```

## Configuration Methods

### Terraform Deployment

Fabric Capacity administrators are configured via the `fabric_capacity_definition.administration.members` parameter in your `.tfvars` file.

#### Example Configuration

```hcl
fabric_capacity_definition = {
  deploy   = true
  name     = "fbcfabricailzdeveus2"
  location = "eastus2"
  sku = {
    name = "F2"
    tier = "Fabric"
  }
  administration = {
    members = [
      "d7b307cd-9f13-4d8c-9dce-c926d03427a0",  # User 1 Object ID
      "a1b2c3d4-e5f6-7890-abcd-ef1234567890"   # User 2 Object ID (optional)
    ]
  }
}
```

#### Finding Azure AD Object IDs

To get your current user's Azure AD Object ID:

```bash
# Current signed-in user
az ad signed-in-user show --query id -o tsv

# Specific user by UPN
az ad user show --id user@domain.com --query id -o tsv

# Service Principal
az ad sp show --id <app-id> --query id -o tsv
```

#### Variable Definition

The variable is defined in `variables.foundry.tf`:

```hcl
variable "fabric_capacity_definition" {
  type = object({
    deploy               = optional(bool, false)
    existing_resource_id = optional(string)
    name                 = optional(string)
    location             = optional(string)
    sku = optional(object({
      name = optional(string)
      tier = optional(string)
    }), {})
    administration = optional(object({
      members = optional(list(string), [])
    }), {})
    tags = optional(map(string), {})
  })
}
```

### Bicep Deployment

Fabric Capacity administrators are configured via the `fabricCapacityDefinition.administration.members` parameter in your `.bicepparam` file.

#### Example Configuration

```bicep
param fabricCapacityDefinition = {
  sku: {
    name: 'F2'
    tier: 'Fabric'
  }
  administration: {
    members: [
      'd7b307cd-9f13-4d8c-9dce-c926d03427a0'  // User 1 Object ID
      'a1b2c3d4-e5f6-7890-abcd-ef1234567890'  // User 2 Object ID (optional)
    ]
  }
}
```

#### Type Definition

The type is defined in `common/types.bicep`:

```bicep
type fabricCapacityDefinitionType = {
  name: string?
  location: string?
  sku: {
    name: string
    tier: string?
  }?
  administration: {
    members: string[]?
  }?
  tags: tagsType?
}
```

## Why Not a Workflow Parameter?

GitHub Actions `workflow_dispatch` has a **limit of 10 input parameters**. Both the Terraform and Bicep workflows already use:

1. `environment`
2. `location` (or `working-directory`)
3. `resource-group` (or `var-file`)
4. `template-file` / `parameter-file`
5. `primary-vnet-location`
6. `secondary-vnet-location`
7. `fabric-capacity-location`
8. `power-platform-location`
9. `action` / `operation`

Adding administrators as a workflow parameter would exceed this limit.

## Alternative Configuration Methods

### Method 1: Update Parameter Files (Recommended)

The recommended approach is to configure administrators directly in your tfvars/bicepparam files:

- **Terraform**: Edit `ai-landing-zone/terraform/dev-full.tfvars` (or your environment-specific tfvars)
- **Bicep**: Edit `ai-landing-zone/bicep/infra/main.bicepparam` (or your environment-specific bicepparam)

This ensures administrators are version-controlled and consistently deployed.

### Method 2: Environment Variable Override (Terraform Only)

For Terraform, you can override via environment variable without modifying files:

```bash
export TF_VAR_fabric_capacity_definition='{
  "deploy": true,
  "name": "fbcfabricailzdeveus2",
  "location": "eastus2",
  "sku": { "name": "F2", "tier": "Fabric" },
  "administration": { "members": ["d7b307cd-9f13-4d8c-9dce-c926d03427a0"] }
}'
```

**Note**: This is complex due to the nested object structure. Parameter files are preferred.

### Method 3: GitHub Secrets (Not Recommended)

While you could store administrator Object IDs in GitHub Secrets and inject them via workflow modifications, this:

- Violates the 10-parameter limit workaround
- Makes the configuration less transparent
- Complicates auditing and compliance

## Security Considerations

### Object IDs Are Not Secrets

Azure AD Object IDs are **not sensitive information**:

- They are GUIDs that identify principals in Azure AD
- They are visible in Azure Portal, Azure CLI, and audit logs
- They cannot be used for authentication without additional credentials
- They are required for RBAC assignments across Azure

Therefore, it's **safe and recommended** to store them in:

- ✅ Version-controlled parameter files (tfvars, bicepparam)
- ✅ Infrastructure-as-Code repositories
- ✅ Documentation and runbooks

### Do NOT Store

- ❌ Passwords or secrets
- ❌ Service Principal client secrets
- ❌ Certificates or private keys
- ❌ Personal Identifiable Information (PII) beyond Object IDs

## Deployment Validation

### Terraform

Before deploying, validate your configuration:

```bash
cd ai-landing-zone/terraform

# Validate configuration
terraform init
terraform validate

# Review plan to verify administrators
terraform plan -var-file=dev-full.tfvars
```

Look for output showing:

```
# module.fabric_capacity[0].azapi_resource.fabric_capacity will be created
+ resource "azapi_resource" "fabric_capacity" {
    + body = {
        + properties = {
            + administration = {
                + members = [
                    + "d7b307cd-9f13-4d8c-9dce-c926d03427a0",
                  ]
              }
          }
      }
  }
```

### Bicep

Before deploying, validate your configuration:

```bash
cd ai-landing-zone/bicep/infra

# Validate Bicep template
az bicep build --file main.bicep

# Compile parameters to JSON for inspection
az bicep build-params --file main.bicepparam --outfile compiled-params.json
cat compiled-params.json | jq '.parameters.fabricCapacityDefinition.value.administration'
```

Expected output:

```json
{
  "members": ["d7b307cd-9f13-4d8c-9dce-c926d03427a0"]
}
```

## Multi-Environment Configuration

For multiple environments, create environment-specific parameter files:

### Terraform

```
ai-landing-zone/terraform/
├── dev-full.tfvars      # Development (current user as admin)
├── test-full.tfvars     # Test (team admins)
├── prod-full.tfvars     # Production (production admins group)
```

Example `prod-full.tfvars`:

```hcl
fabric_capacity_definition = {
  deploy = true
  name   = "fbcfabricailzprodeus2"
  location = "eastus2"
  sku = {
    name = "F64"  # Production SKU
    tier = "Fabric"
  }
  administration = {
    members = [
      "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",  # Production Admin Group
      "ffffffff-gggg-hhhh-iiii-jjjjjjjjjjjj"   # Backup Admin Group
    ]
  }
}
```

### Bicep

```
ai-landing-zone/bicep/infra/
├── main.bicepparam           # Development
├── main.test.bicepparam      # Test
├── main.prod.bicepparam      # Production
```

Reference environment-specific parameter files in workflow:

```yaml
parameter-file: ai-landing-zone/bicep/infra/main.prod.bicepparam
```

## Troubleshooting

### Error: "At least one capacity administrator is required"

**Cause**: The `administration.members` array is empty or not specified.

**Solution**:

1. Add at least one Azure AD Object ID to the `members` array
2. Verify the Object ID is correct (36-character GUID format)
3. Ensure the parameter structure matches the examples above

### Error: "Invalid administrator principal ID"

**Cause**: The provided Object ID doesn't exist in Azure AD or is invalid.

**Solution**:

1. Verify the Object ID exists:

   ```bash
   az ad user show --id <object-id>
   # or
   az ad sp show --id <object-id>
   ```

2. Ensure you're using the **Object ID**, not:
   - Application (Client) ID
   - Principal ID from managed identity
   - User Principal Name (UPN) - must use Object ID

### Administrators Not Applied After Deployment

**Cause**: Parameter file was cached or not properly updated.

**Solution**:

1. For Terraform:

   ```bash
   terraform plan -var-file=dev-full.tfvars -refresh=true
   ```

2. For Bicep, recompile parameters:
   ```bash
   az bicep build-params --file main.bicepparam --outfile compiled-params.json
   ```

## References

- [Microsoft Fabric Capacity REST API Documentation](https://learn.microsoft.com/rest/api/fabric/capacities)
- [Azure AD Object IDs](https://learn.microsoft.com/azure/active-directory/develop/app-objects-and-service-principals)
- [GitHub Actions workflow_dispatch Limitations](https://docs.github.com/en/actions/using-workflows/events-that-trigger-workflows#workflow_dispatch)

## Support

For issues or questions:

1. Check this documentation first
2. Review the consistency audit reports in `ai-landing-zone/logs/`
3. Consult the variable definitions:
   - Terraform: `variables.foundry.tf`
   - Bicep: `common/types.bicep`
4. Contact the platform team for Azure AD access issues
