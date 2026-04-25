# Container Apps Private Endpoint DNS Registration Analysis

**Date**: January 26, 2026  
**Status**: ✅ **ANALYSIS COMPLETE - Implementation Required**

## Problem Statement

The user identified that Container Apps Environment private endpoints are not automatically registering DNS A records in the `privatelink.<region>.azurecontainerapps.io` Private DNS zone. The screenshot shows the expected behavior with a DNS record `salmonridge-d39b7a97` pointing to the private IP `10.2030.0.39`.

## Current Implementation Analysis

### Bicep Implementation Status ✅

**Location**: `bicep/infra/main.bicep`

The Bicep implementation is **COMPLETE** and properly configured:

1. **Private DNS Zone Created** (lines 2601-2621):
   ```bicep
   module privateDnsZoneContainerApps 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.containerApps) {
     name: 'dep-containerapps-env-private-dns-zone'
     params: {
       privateDnsZone: union({
         name: 'privatelink.${location}.azurecontainerapps.io'  // ✅ Region-specific zone
         location: 'global'
         virtualNetworkLinks: [
           {
             name: string(networkNames.containerAppsPrivateDnsZoneLink)
             registrationEnabled: false
             virtualNetworkResourceId: varVnetResourceId
           }
         ]
       }, containerAppsPrivateDnsZoneDefinition ?? {})
     }
   }
   ```

2. **Private Endpoint with DNS Group** (lines 3009-3050):
   ```bicep
   module privateEndpointContainerAppsEnv 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasContainerEnv) {
     name: 'containerapps-env-private-endpoint-${varUniqueSuffix}'
     params: {
       privateEndpoint: union({
         name: string(networkNames.containerAppsPrivateEndpoint)
         subnetResourceId: varPeSubnetId
         privateLinkServiceConnections: [
           {
             name: 'ccaConnection'
             properties: {
               privateLinkServiceId: containerEnv!.outputs.resourceId
               groupIds: ['managedEnvironments']  // ✅ Correct group ID
             }
           }
         ]
         privateDnsZoneGroup: {  // ✅ DNS zone group present
           name: 'ccaDnsZoneGroup'
           privateDnsZoneGroupConfigs: [
             {
               name: 'ccaARecord'
               privateDnsZoneResourceId: privateDnsZoneContainerApps!.outputs.resourceId
             }
           ]
         }
       }, containerAppEnvPrivateEndpointDefinition ?? {})
     }
   }
   ```

3. **Output Exposed** (line 2897):
   ```bicep
   output containerAppsPrivateDnsZoneResourceId string = ...
     ? privateDnsZoneContainerApps!.outputs.resourceId
     : ''
   ```

**Bicep Conclusion**: ✅ **Fully functional** - DNS A record registration is automatic via `privateDnsZoneGroup`.

---

### Terraform Implementation Status ❌

**Location**: `terraform/main.networking.tf`, `terraform/main.compute.tf`, `terraform/locals.networking.tf`

The Terraform implementation is **INCOMPLETE** - missing critical components:

#### ❌ Missing Component 1: Private DNS Zone Definition

**File**: `terraform/locals.networking.tf` (lines 450-475)

**Current State**:
```terraform
private_dns_zone_map = {
  key_vault_zone = { name = "privatelink.vaultcore.azure.net" }
  cosmosdb_zone = { name = "privatelink.documents.azure.com" }
  storage_blob_zone = { name = "privatelink.blob.core.windows.net" }
  storage_file_zone = { name = "privatelink.file.core.windows.net" }
  storage_table_zone = { name = "privatelink.table.core.windows.net" }
  storage_queue_zone = { name = "privatelink.queue.core.windows.net" }
  storage_web_zone = { name = "privatelink.web.core.windows.net" }
  ai_search_zone = { name = "privatelink.search.windows.net" }
  container_registry_zone = { name = "privatelink.azurecr.io" }
  app_configuration_zone = { name = "privatelink.azconfig.io" }
  ai_foundry_openai_zone = { name = "privatelink.openai.azure.com" }
  ai_foundry_ai_services_zone = { name = "privatelink.services.ai.azure.com" }
  ai_foundry_cognitive_services_zone = { name = "privatelink.cognitiveservices.azure.com" }
  monitor_zone = { name = "privatelink.monitor.azure.com" }
  // ❌ NO container_apps_zone entry!
}
```

**Required Fix**:
```terraform
container_apps_zone = {
  name = "privatelink.${local.primary_vnet_location}.azurecontainerapps.io"
}
```

#### ❌ Missing Component 2: Private Endpoint Resource

**File**: `terraform/main.compute.tf`

**Current State**:
- Module `container_apps_managed_environment` exists (lines 1-29)
- **NO** corresponding `azurerm_private_endpoint` resource for Container Apps

**Required Resource** (similar to how `main.monitoring.tf` creates Azure Monitor private endpoint):
```terraform
resource "azurerm_private_endpoint" "container_apps_environment" {
  count               = var.flag_platform_landing_zone && var.container_app_environment_definition.deploy ? 1 : 0
  name                = lookup(local.caf_resource_names, "containerAppsPrivateEndpoint", "pe-cca-${local.caf_unique_seed}")
  location            = local.primary_vnet_location
  resource_group_name = azurerm_resource_group.this.name
  subnet_id           = module.ai_lz_vnet.subnets["PrivateEndpointsSubnet"].resource_id

  private_service_connection {
    name                           = "ccaConnection"
    private_connection_resource_id = module.container_apps_managed_environment[0].resource_id
    is_manual_connection           = false
    subresource_names              = ["managedEnvironments"]
  }

  private_dns_zone_group {
    name                 = "ccaDnsZoneGroup"
    private_dns_zone_ids = [module.private_dns_zones["container_apps_zone"].resource_id]
  }

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.privateEndpoint, {}),
    {
      Purpose = "Container Apps Environment Private Access"
    }
  )

  depends_on = [
    module.container_apps_managed_environment,
    module.private_dns_zones
  ]
}
```

#### ❌ Missing Component 3: CAF Naming Convention Entry

**File**: `terraform/locals.caf.tf` (line 369)

**Current State**:
```terraform
containerAppsPrivateEndpoint = {
  alias        = "containerAppsPrivateEndpoint"
  component    = ""  // ❌ Empty component
  service_name = "pe"
}
```

**Required Fix**:
```terraform
containerAppsPrivateEndpoint = {
  alias        = "containerAppsPrivateEndpoint"
  component    = "cca"  // ✅ Use "cca" for Container Apps
  service_name = "pe"
}
```

---

## DNS Registration Mechanism

When a private endpoint is created with a `private_dns_zone_group`, Azure automatically:

1. **Creates DNS A Record**: Registers the private endpoint's IP address
2. **Record Format**: `<endpoint-name>.<region>.azurecontainerapps.io` → `<private-ip>`
3. **Auto-Management**: Updates/deletes records when endpoint changes

**Example from user screenshot**:
- Zone: `privatelink.eastus2.azurecontainerapps.io`
- Record: `salmonridge-d39b7a97` (endpoint name)
- IP: `10.2030.0.39` (private IP from VNET)

---

## Required Implementation Changes

### Change 1: Add Container Apps Private DNS Zone (Terraform)

**File**: `terraform/locals.networking.tf`  
**Location**: Insert after `monitor_zone` (around line 476)

```terraform
container_apps_zone = {
  name = "privatelink.${local.primary_vnet_location}.azurecontainerapps.io"
}
```

### Change 2: Create Private Endpoint Resource (Terraform)

**File**: `terraform/main.compute.tf`  
**Location**: Append after existing `container_apps_managed_environment` module

```terraform
resource "azurerm_private_endpoint" "container_apps_environment" {
  count               = var.flag_platform_landing_zone && var.container_app_environment_definition.deploy ? 1 : 0
  name                = lookup(local.caf_resource_names, "containerAppsPrivateEndpoint", "pe-cca-${local.caf_unique_seed}")
  location            = local.primary_vnet_location
  resource_group_name = azurerm_resource_group.this.name
  subnet_id           = module.ai_lz_vnet.subnets["PrivateEndpointsSubnet"].resource_id

  private_service_connection {
    name                           = "ccaConnection"
    private_connection_resource_id = module.container_apps_managed_environment[0].resource_id
    is_manual_connection           = false
    subresource_names              = ["managedEnvironments"]
  }

  private_dns_zone_group {
    name                 = "ccaDnsZoneGroup"
    private_dns_zone_ids = [module.private_dns_zones["container_apps_zone"].resource_id]
  }

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.privateEndpoint, {}),
    {
      Purpose = "Container Apps Environment Private Access"
    }
  )

  depends_on = [
    module.container_apps_managed_environment,
    module.private_dns_zones
  ]
}
```

### Change 3: Update CAF Naming Convention (Terraform)

**File**: `terraform/locals.caf.tf`  
**Location**: Update line 371 (component field)

```terraform
containerAppsPrivateEndpoint = {
  alias        = "containerAppsPrivateEndpoint"
  component    = "cca"  // Changed from "" to "cca"
  service_name = "pe"
}
```

### Change 4: Add Output for Verification (Terraform)

**File**: `terraform/outputs.tf` (if exists) or create new section in appropriate file

```terraform
output "container_apps_private_endpoint_id" {
  description = "The resource ID of the Container Apps Environment private endpoint"
  value       = var.flag_platform_landing_zone && var.container_app_environment_definition.deploy ? azurerm_private_endpoint.container_apps_environment[0].id : null
}

output "container_apps_private_dns_zone_id" {
  description = "The resource ID of the Container Apps private DNS zone"
  value       = var.flag_platform_landing_zone ? try(module.private_dns_zones["container_apps_zone"].resource_id, null) : null
}
```

---

## Validation Steps

After implementing changes, verify DNS registration:

### Azure Portal Verification
1. Navigate to **Private DNS zones** in the resource group
2. Find zone: `privatelink.<region>.azurecontainerapps.io`
3. Check **Recordsets** - should see A record with:
   - Name: `<endpoint-name>`
   - IP address: Private IP from Container Apps subnet

### Azure CLI Verification
```bash
# Get Container Apps Environment private endpoint
az network private-endpoint show \
  --name <pe-name> \
  --resource-group <rg-name> \
  --query "customDnsConfigs[0].ipAddresses[0]" -o tsv

# List DNS records in Container Apps zone
az network private-dns record-set a list \
  --resource-group <rg-name> \
  --zone-name privatelink.<region>.azurecontainerapps.io \
  --query "[].{Name:name, IP:aRecords[0].ipv4Address}" -o table
```

### Terraform Plan Verification
```bash
# After implementing changes, verify plan shows new resources
terraform plan

# Expected outputs:
# + azurerm_private_endpoint.container_apps_environment[0]
# + module.private_dns_zones["container_apps_zone"]
```

---

## Consistency Analysis

| Component | Bicep Status | Terraform Status | Parity |
|-----------|-------------|------------------|--------|
| Private DNS Zone | ✅ Complete | ❌ Missing | ❌ NO |
| Private Endpoint | ✅ Complete | ❌ Missing | ❌ NO |
| DNS Zone Group | ✅ Complete | ❌ Missing | ❌ NO |
| Output Exposed | ✅ Complete | ❌ Missing | ❌ NO |
| CAF Naming | ✅ Complete | ⚠️ Incomplete (empty component) | ⚠️ PARTIAL |

**Overall Parity**: ❌ **0%** - Terraform implementation completely missing DNS registration capability

---

## Risk Assessment

**Impact**: HIGH  
**Reason**: Without DNS registration, Container Apps cannot be accessed via private endpoints using FQDN resolution, requiring hardcoded IP addresses.

**Mitigation**: All required changes are non-breaking additions. Existing deployments without private endpoints remain unaffected.

---

## Implementation Priority

**Priority**: **HIGH**  
**Effort**: **LOW** (4 file changes, ~80 lines of code)  
**Dependencies**: None - changes are additive  
**Testing Required**: Post-deployment DNS record verification

---

## References

- [Azure Container Apps Private Endpoints](https://learn.microsoft.com/en-us/azure/container-apps/vnet-custom-internal)
- [Private DNS Zones for Azure Services](https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-dns)
- [Container Apps DNS Configuration](https://learn.microsoft.com/en-us/azure/container-apps/networking)

---

**Next Steps**: Proceed with implementation following the changes outlined above.
