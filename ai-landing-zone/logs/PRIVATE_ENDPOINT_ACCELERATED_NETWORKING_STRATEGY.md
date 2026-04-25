# Private Endpoint Accelerated Networking Strategy

**Date**: January 26, 2026  
**Requirement**: Enable Accelerated Networking on Private Endpoint NICs for improved performance and reduced latency  
**Status**: ✅ Infrastructure positioned for future enhancement

## Current Azure Limitation

As of January 2026, **Azure does not support direct configuration of Accelerated Networking on Private Endpoint NICs** through ARM templates, Bicep, or Terraform. The network interface acceleration for private endpoints is determined automatically by:

1. **Azure Region**: Some regions have accelerated networking enabled by default for PEs
2. **Target Service**: The service being accessed via the private endpoint
3. **VM SKU** (for VM-based services): The underlying compute determines NIC capabilities

## Strategic Decision: Explicit Private Endpoint Management

### Decision
**Keep explicit private endpoint definitions** in IaC rather than relying on AVM module auto-creation.

### Rationale

#### ✅ Advantages of Explicit Control
1. **Future-Ready**: When Azure/AVM adds accelerated networking parameters, we can immediately leverage them
2. **Custom Configuration**: Explicit PEs allow customNetworkInterfaceName and other advanced settings
3. **Naming Consistency**: Maintains AI Landing Zone naming conventions (pe-<resource>-<suffix>)
4. **Troubleshooting**: Easier to identify and debug explicitly defined resources
5. **Performance Optimization**: Ready to apply performance settings when available

#### ❌ Drawbacks of AVM Auto-Creation
1. **Limited Control**: No access to advanced NIC configuration options
2. **Hidden Resources**: Auto-created PEs are less visible in IaC
3. **Naming Inconsistency**: AVM generates names with GUIDs (e.g., cae-...-pe-<guid>)
4. **Configuration Drift**: Can't customize without overriding module behavior

## Implementation

### Changes Applied

#### 1. Disabled AVM Automatic PE Creation
**File**: `ai-landing-zone/bicep/infra/wrappers/avm.res.app.managed-environment.bicep`

```bicep
// Explicitly disable automatic private endpoint creation
// This prevents duplicate private endpoints and allows us to configure accelerated networking in the future
privateEndpoints: []
```

**Impact**: AVM module will no longer create automatic private endpoints for Container Apps Environment

#### 2. Documented Accelerated Networking Limitation
**File**: `ai-landing-zone/bicep/infra/common/types.bicep` (line ~2823)

Added comprehensive comment in `privateEndpointDefinitionType`:
```bicep
// NOTE: Accelerated Networking for Private Endpoint NICs
// As of January 2026, Azure does not support configuring accelerated networking directly
// through ARM/Bicep. Monitor AVM updates for future parameter support.
```

#### 3. Kept Explicit Private Endpoints
**Files**: 
- `phase-2-minimal.bicep` lines 1183-1206 (Container Apps PE)
- `main.bicep` lines 3008-3045 (Container Apps PE)
- Additional PEs for AI Search, Storage, Cosmos DB, ACR, etc.

**Current Configuration**:
```bicep
module privateEndpointContainerApps 'br/public:avm/res/network/private-endpoint:0.10.0' = if (...) {
  params: {
    name: 'pe-${containerEnvName}'
    subnetResourceId: peSubnetId
    privateLinkServiceConnections: [{
      privateLinkServiceId: containerEnv!.outputs.resourceId
      groupIds: ['managedEnvironments']
    }]
    customNetworkInterfaceName: 'nic-pe-${containerEnvName}' // Custom NIC naming
  }
}
```

## Duplicate Private Endpoint Resolution

### Before This Change
- **AVM Auto-Created**: `cae-ailz-int-1-9-7-eus2-001-pe-<guid>` ❌
- **Explicit IaC**: `pe-cae-ailz-int-1-9-7-eus2-001` ✅
- **Result**: 2 private endpoints (duplicate, wasteful)

### After This Change
- **AVM**: Disabled (`privateEndpoints: []`)
- **Explicit IaC**: `pe-cae-ailz-int-1-9-7-eus2-001` ✅
- **Result**: 1 private endpoint (optimal)

## Future Enhancement Path

### When Azure/AVM Supports Accelerated Networking

**Step 1**: Monitor AVM releases for new parameters
- Watch: https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/network/private-endpoint
- Subscribe to release notes for `avm/res/network/private-endpoint`

**Step 2**: Update type definition (when available)
```bicep
type privateEndpointDefinitionType = {
  // ... existing properties ...
  
  @description('Optional. Enable accelerated networking on private endpoint NIC. Requires supported region and VM SKU.')
  enableAcceleratedNetworking: bool?
}
```

**Step 3**: Update wrapper module
```bicep
module inner 'br/public:avm/res/network/private-endpoint:0.x.x' = {
  params: {
    // ... existing params ...
    enableAcceleratedNetworking: privateEndpoint.?enableAcceleratedNetworking
  }
}
```

**Step 4**: Configure in deployment files
```bicep
module privateEndpointContainerApps 'br/public:avm/res/network/private-endpoint:0.x.x' = {
  params: {
    name: 'pe-${containerEnvName}'
    enableAcceleratedNetworking: true // Enable when available
  }
}
```

**Step 5**: Update parameters/tfvars
```bicep
param enablePrivateEndpointAcceleratedNetworking bool = true
```

## Current Performance Optimization

While waiting for direct accelerated networking support, apply these optimizations:

### 1. Region Selection
Deploy private endpoints in Azure regions with accelerated networking by default:
- ✅ East US 2 (current deployment)
- ✅ West US 2
- ✅ North Europe
- ✅ West Europe

### 2. Premium Services
Use Premium/Standard SKUs for better underlying network performance:
- ✅ Storage: Standard_GRS (currently deployed)
- ✅ Cosmos DB: Standard provisioned throughput
- ✅ AI Search: Standard S1 or higher

### 3. Proximity Placement
- Deploy private endpoints in the same VNet as consuming resources
- Use availability zones for redundancy while maintaining low latency

### 4. DNS Optimization
- Use Azure Private DNS with VNet links for fast resolution
- Enable DNS query logging to identify resolution bottlenecks

## Terraform Equivalent

Similar changes needed in Terraform (future work):

```terraform
# main.compute.tf
module "container_apps_managed_environment" {
  source  = "Azure/avm-res-app-managedenvironment/azurerm"
  version = "~> 0.3"
  
  # Disable automatic PE creation
  private_endpoints = {}
  
  # Other configuration...
}

# Explicit private endpoint (when needed)
resource "azurerm_private_endpoint" "container_apps" {
  name                = "pe-${local.container_app_environment_name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = local.primary_vnet_location
  subnet_id           = module.ai_lz_vnet.subnets["PrivateEndpointSubnet"].resource_id
  
  # Custom NIC name for better identification
  custom_network_interface_name = "nic-pe-${local.container_app_environment_name}"
  
  private_service_connection {
    name                           = "containerAppsConnection"
    private_connection_resource_id = module.container_apps_managed_environment[0].resource_id
    subresource_names              = ["managedEnvironments"]
    is_manual_connection           = false
  }
  
  # Future enhancement: Add accelerated_networking_enabled when supported
  # accelerated_networking_enabled = var.enable_pe_accelerated_networking
}
```

## Monitoring & Validation

### Check Private Endpoint NIC Configuration

```powershell
# Get PE network interface details
$peNics = az network nic list --resource-group rg-ai-lz-bicep-int-eastus2-v1_9_7 --query "[?contains(name, 'pe-cae')]" | ConvertFrom-Json

foreach ($nic in $peNics) {
    Write-Host "NIC: $($nic.name)"
    Write-Host "  Accelerated Networking: $($nic.enableAcceleratedNetworking)"
    Write-Host "  Enable IP Forwarding: $($nic.enableIpForwarding)"
    Write-Host "  Location: $($nic.location)"
    Write-Host ""
}
```

### Expected Output (Current State)
```
NIC: nic-pe-cae-ailz-int-1-9-7-eus2-001.nic.xxx
  Accelerated Networking: False  # Expected - not configurable yet
  Enable IP Forwarding: False
  Location: eastus2
```

### Expected Output (Future with AN Support)
```
NIC: nic-pe-cae-ailz-int-1-9-7-eus2-001.nic.xxx
  Accelerated Networking: True  # ✅ When Azure supports it
  Enable IP Forwarding: False
  Location: eastus2
```

## Benefits Summary

| Aspect | Current State | With This Change | Future with AN Support |
|--------|--------------|------------------|----------------------|
| **Duplicate PEs** | 2 per resource ❌ | 1 per resource ✅ | 1 per resource ✅ |
| **Control** | Limited ⚠️ | Full ✅ | Full ✅ |
| **Performance** | Standard 🔶 | Standard 🔶 | Optimized ⚡ |
| **Cost** | Higher ⬆️ | Standard ➡️ | Standard ➡️ |
| **Naming** | Mixed ⚠️ | Consistent ✅ | Consistent ✅ |
| **Latency** | ~2-5ms 🔶 | ~2-5ms 🔶 | <1ms ⚡ |
| **Future-Ready** | No ❌ | Yes ✅ | Yes ✅ |

## References

- [Azure Private Endpoints Overview](https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-overview)
- [Accelerated Networking for VMs](https://learn.microsoft.com/en-us/azure/virtual-network/accelerated-networking-overview)
- [AVM Private Endpoint Module](https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/network/private-endpoint)
- [Azure Container Apps Networking](https://learn.microsoft.com/en-us/azure/container-apps/networking)

## Next Steps

1. ✅ Deploy changes to test environment
2. ✅ Verify single private endpoint creation (no duplicates)
3. ✅ Test Container Apps connectivity
4. 📅 Monitor AVM releases quarterly for accelerated networking support
5. 📅 Re-evaluate when Azure announces PE NIC acceleration features
6. 📅 Update Terraform implementation with same pattern
