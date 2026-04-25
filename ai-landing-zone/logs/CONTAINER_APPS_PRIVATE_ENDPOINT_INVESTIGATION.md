# Container Apps Environment Private Endpoint Investigation

**Date**: January 26, 2026  
**Issue**: Deployment shows 2 private endpoints for Container Apps Environment, but IaC defines only 1

## Code Analysis Results

### Bicep Implementation

**Phase 2 Minimal** (`phase-2-minimal.bicep` lines 1183-1206):
```bicep
module privateEndpointContainerApps 'br/public:avm/res/network/private-endpoint:0.10.0' = if (...) {
  name: 'pe-container-apps-deployment'
  params: {
    name: 'pe-${containerEnvName}'
    privateLinkServiceConnections: [{
      name: 'containerAppsConnection'
      properties: {
        privateLinkServiceId: containerEnv!.outputs.resourceId
        groupIds: ['managedEnvironments']
      }
    }]
  }
}
```

**Main Deployment** (`main.bicep` lines 3008-3045):
```bicep
module privateEndpointContainerAppsEnv 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasContainerEnv) {
  name: 'containerapps-env-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: {
      name: string(networkNames.containerAppsPrivateEndpoint)
      privateLinkServiceConnections: [{
        name: 'ccaConnection'
        properties: {
          privateLinkServiceId: containerEnv!.outputs.resourceId
          groupIds: ['managedEnvironments']
        }
      }]
    }
  }
}
```

**Finding**: Only ONE private endpoint module defined in each deployment file with groupIds: ['managedEnvironments']

### Terraform Implementation

**Container Apps Environment** (`main.compute.tf` lines 1-28):
```terraform
module "container_apps_managed_environment" {
  source  = "Azure/avm-res-app-managedenvironment/azurerm"
  version = "~> 0.3"
  
  infrastructure_subnet_id       = module.ai_lz_vnet.subnets["ContainerAppEnvironmentSubnet"].resource_id
  internal_load_balancer_enabled = var.container_app_environment_definition.internal_load_balancer_enabled
  # No explicit private_endpoints block defined
}
```

**Finding**: Terraform does NOT explicitly define private endpoints - likely handled by AVM module or separate module

## Possible Causes for Duplicate Private Endpoints

### 1. Managed Infrastructure Resource Group (MOST LIKELY)

Container Apps Environment creates a managed infrastructure resource group:
- Bicep: `infrastructure_resource_group_name = "rg-managed-${azurerm_resource_group.this.name}"`
- This managed RG may contain additional private endpoints created by Azure automatically

**Azure Behavior**: When Container Apps Environment is deployed with:
- `internal_load_balancer_enabled: true` (Internal VIP)
- `infrastructure_subnet_id` configured
- `publicNetworkAccess: 'Disabled'`

Azure may automatically create:
1. **User-created Private Endpoint** - Defined in IaC for control plane access
2. **System-created Private Endpoint** - Auto-created by Azure for internal infrastructure communication

### 2. Multiple Private Link Subresource Types

Container Apps Environment may support multiple private link subresources:
- `managedEnvironments` - Control plane access (what we define)
- Potentially other subresources for data plane or infrastructure management

**Verification Needed**: Run this command against your actual deployment:
```powershell
az network private-link-resource list `
  --id "/subscriptions/<subscription-id>/resourceGroups/<rg-name>/providers/Microsoft.App/managedEnvironments/<env-name>" `
  --query "[].{Name:name, GroupId:properties.groupId}" `
  --output table
```

### 3. AVM Module Behavior

The Azure Verified Module (AVM) `avm-res-app-managedenvironment` v0.3 may:
- Automatically create additional private endpoints for infrastructure management
- Create private endpoints in both the main RG and managed infrastructure RG

### 4. Legacy Configuration Drift

Possible scenarios:
- Manual private endpoint creation outside of IaC
- Previous deployment iteration that created an extra endpoint
- Partial deployment rollback that left orphaned resources

## Investigation Steps

### Step 1: Identify Private Endpoints in Your Deployment

Run these commands in your Azure subscription:

```powershell
# List all private endpoints in your resource group
az network private-endpoint list `
  --resource-group <your-rg-name> `
  --query "[?contains(name, 'container') || contains(name, 'aca')].{Name:name, Id:id, PrivateLinkServiceId:privateLinkServiceConnections[0].privateLinkServiceId, GroupIds:privateLinkServiceConnections[0].groupIds}" `
  --output table

# Check the managed infrastructure resource group
az network private-endpoint list `
  --resource-group rg-managed-<your-rg-name> `
  --query "[].{Name:name, Id:id, PrivateLinkServiceId:privateLinkServiceConnections[0].privateLinkServiceId, GroupIds:privateLinkServiceConnections[0].groupIds}" `
  --output table
```

### Step 2: Check Private Link Subresource Types

```powershell
# Get Container Apps Environment resource ID
$containerEnvId = az containerapp env show `
  --name <your-container-env-name> `
  --resource-group <your-rg-name> `
  --query id `
  --output tsv

# List available private link resources
az network private-link-resource list --id $containerEnvId --output table
```

### Step 3: Compare Against IaC Definition

- IaC defines private endpoint with: `groupIds: ['managedEnvironments']`
- Check if actual deployment has additional groupIds or multiple connections

### Step 4: Check for System-Managed Resources

```powershell
# Check tags to identify IaC-managed vs system-managed resources
az network private-endpoint show `
  --name <private-endpoint-name> `
  --resource-group <rg-name> `
  --query "{Name:name, Tags:tags, ManagedBy:managedBy}" `
  --output json
```

## Expected Configuration (After Changes)

### Bicep
- `internal: true` ✅ (Changed)
- `publicNetworkAccess: 'Disabled'` ✅
- `infrastructureSubnetResourceId: acaSubnetId` ✅
- **1 Private Endpoint** defined with `groupIds: ['managedEnvironments']`

### Terraform
- `internal_load_balancer_enabled: true` ✅ (Changed)
- `infrastructure_subnet_id` configured ✅
- **Private endpoints** - unclear if explicitly defined or handled by AVM

## Recommendations

### If 2nd Private Endpoint is System-Created (Expected Behavior)
- **Action**: Document this as expected Azure behavior
- **Rationale**: Azure may create additional private endpoints for infrastructure management
- **No changes needed** to IaC

### If 2nd Private Endpoint is Orphaned Resource
- **Action**: Remove manually via Azure Portal or CLI
- **Command**: `az network private-endpoint delete --name <pe-name> --resource-group <rg-name>`
- **Prevention**: Ensure clean teardown in deployment scripts

### If 2nd Private Endpoint is from AVM Module
- **Action**: Review AVM module source code to understand behavior
- **Link**: https://github.com/Azure/terraform-azurerm-avm-res-app-managedenvironment
- **Consider**: May be intentional for high availability or redundancy

## Next Steps

1. **User to run investigation commands** to identify the 2 private endpoints
2. **Compare actual vs expected configuration** using command outputs
3. **Determine if 2nd endpoint is problematic** or expected Azure behavior
4. **Update IaC if needed** to remove duplicate or document as expected

## References

- [Azure Container Apps Environment Documentation](https://learn.microsoft.com/en-us/azure/container-apps/environment)
- [Private Endpoints for Container Apps](https://learn.microsoft.com/en-us/azure/container-apps/networking?tabs=workload-profiles-env%2Cazure-cli#private-endpoints)
- [AVM Container Apps Environment Module](https://github.com/Azure/terraform-azurerm-avm-res-app-managedenvironment)
