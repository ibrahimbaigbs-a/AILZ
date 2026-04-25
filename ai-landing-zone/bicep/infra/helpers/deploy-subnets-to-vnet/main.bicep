// Subnet deployment to existing VNet 
targetScope = 'resourceGroup'

@description('Required. Subnet configuration array.')
param subnets array

@description('Required. Existing Virtual Network name or Resource ID. When using Resource ID, the component should be deployed to the target resource group scope.')
param existingVNetName string

@description('Optional. When true (default), attempts to preserve existing subnet properties (delegations/NSG/route table) when not explicitly provided. Set to false to avoid ARM circular dependency issues caused by referencing the subnet being updated.')
param preserveExisting bool = true

// Parse Resource ID to extract VNet name (supports both name and Resource ID formats)
var vnetIdSegments = split(existingVNetName, '/')
var vnetName = length(vnetIdSegments) > 1 ? last(vnetIdSegments) : existingVNetName

// Reference existing VNet (assumes component is deployed to correct scope)
resource existingVNet 'Microsoft.Network/virtualNetworks@2023-11-01' existing = {
  name: vnetName
}

// Reference existing subnets to preserve properties not specified in update
resource existingSubnets 'Microsoft.Network/virtualNetworks/subnets@2023-11-01' existing = [for (subnet, index) in subnets: {
  name: subnet.name
  parent: existingVNet
}]

// Deploy each subnet to the existing VNet
@batchSize(1)
resource deployedSubnets 'Microsoft.Network/virtualNetworks/subnets@2023-11-01' = [for (subnet, index) in subnets: {
  name: subnet.name
  parent: existingVNet
  properties: union(
    {},
    contains(subnet, 'addressPrefix') ? { addressPrefix: subnet.addressPrefix } : {},
    contains(subnet, 'addressPrefixes') ? { addressPrefixes: subnet.addressPrefixes } : {},
    contains(subnet, 'applicationGatewayIPConfigurations') ? { applicationGatewayIPConfigurations: subnet.applicationGatewayIPConfigurations } : {},
    contains(subnet, 'defaultOutboundAccess') ? { defaultOutboundAccess: subnet.defaultOutboundAccess } : {},
    // Delegations: prefer explicit `delegations` array, then `delegation` shorthand, else optionally preserve.
    contains(subnet, 'delegations') ? { delegations: subnet.delegations } : (contains(subnet, 'delegation') && !empty(subnet.delegation) ? {
      delegations: [
        {
          name: '${subnet.name}-delegation'
          properties: {
            serviceName: subnet.delegation
          }
        }
      ]
    } : (preserveExisting ? { delegations: existingSubnets[index].properties.delegations } : {})),
    (contains(subnet, 'natGatewayResourceId') && !empty(subnet.natGatewayResourceId)) ? { natGateway: { id: subnet.natGatewayResourceId } } : {},
    // NSG: only set when explicitly provided, or when preserving existing.
    contains(subnet, 'networkSecurityGroupResourceId')
      ? { networkSecurityGroup: (subnet.networkSecurityGroupResourceId != null ? { id: subnet.networkSecurityGroupResourceId } : null) }
      : (preserveExisting && existingSubnets[index].properties.networkSecurityGroup != null
        ? { networkSecurityGroup: { id: existingSubnets[index].properties.networkSecurityGroup.id } }
        : {}),
    contains(subnet, 'privateEndpointNetworkPolicies') ? { privateEndpointNetworkPolicies: subnet.privateEndpointNetworkPolicies } : {},
    contains(subnet, 'privateLinkServiceNetworkPolicies') ? { privateLinkServiceNetworkPolicies: subnet.privateLinkServiceNetworkPolicies } : {},
    // Route table: only set when explicitly provided, or when preserving existing.
    contains(subnet, 'routeTableResourceId')
      ? { routeTable: (subnet.routeTableResourceId != null ? { id: subnet.routeTableResourceId } : null) }
      : (preserveExisting && existingSubnets[index].properties.routeTable != null
        ? { routeTable: { id: existingSubnets[index].properties.routeTable.id } }
        : {}),
    contains(subnet, 'serviceEndpointPolicies') ? { serviceEndpointPolicies: subnet.serviceEndpointPolicies } : {},
    contains(subnet, 'serviceEndpoints') ? { serviceEndpoints: subnet.serviceEndpoints } : {},
    contains(subnet, 'sharingScope') ? { sharingScope: subnet.sharingScope } : {}
  )
}]

@description('Array of deployed subnet resource IDs.')
output subnetResourceIds array = [for (subnet, index) in subnets: deployedSubnets[index].id]

@description('The resource ID of the parent Virtual Network.')
output virtualNetworkResourceId string = existingVNet.id

@description('Array of subnet names.')
output subnetNames array = [for (subnet, index) in subnets: deployedSubnets[index].name]
