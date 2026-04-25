import { fabricCapacityDefinitionType } from '../common/types.bicep'

@description('Required. Microsoft Fabric capacity configuration object.')
param fabricCapacity fabricCapacityDefinitionType

var capacitySku = union(
  {
    tier: 'Fabric'
  },
  fabricCapacity.?sku ?? {}
)

var adminMembers = fabricCapacity.?administration.?members ?? []

resource fabricCapacityResource 'Microsoft.Fabric/capacities@2025-01-15-preview' = {
  name: fabricCapacity.name!
  location: fabricCapacity.location!
  tags: fabricCapacity.?tags ?? {}
  sku: {
    name: capacitySku.name
    tier: capacitySku.?tier ?? 'Fabric'
  }
  properties: length(adminMembers) > 0 ? {
    administration: {
      members: adminMembers
    }
  } : {}
}

output resourceId string = fabricCapacityResource.id
output name string = fabricCapacityResource.name
output location string = fabricCapacityResource.location
output sku object = {
  name: fabricCapacityResource.sku.name
  tier: fabricCapacityResource.sku.tier
}
