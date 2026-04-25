// AVM NAT Gateway wrapper (pass-through)
targetScope = 'resourceGroup'

@description('NAT Gateway name.')
param name string

@description('Location for the NAT Gateway.')
param location string = resourceGroup().location

@description('Availability zone for the NAT Gateway.')
param zone int?

@description('Idle timeout in minutes.')
param idleTimeoutInMinutes int = 4

@description('Public IP resource IDs to associate with the NAT Gateway.')
param publicIpResourceIds array = []

@description('Tags for the NAT Gateway.')
param tags object = {}

@description('Enable telemetry.')
param enableTelemetry bool = true

@description('Lock settings.')
param lock object?

@description('Role assignments.')
param roleAssignments array = []

module inner 'br/public:avm/res/network/nat-gateway:1.1.0' = {
  name: 'natgw-${uniqueString(name)}'
  params: {
    name: name
    location: location
    zone: zone ?? 1
    idleTimeoutInMinutes: idleTimeoutInMinutes
    publicIpResourceIds: publicIpResourceIds
    tags: tags
    enableTelemetry: enableTelemetry
    lock: lock
    roleAssignments: roleAssignments
  }
}

@description('NAT Gateway resource ID.')
output resourceId string = inner.outputs.resourceId

@description('NAT Gateway name.')
output name string = inner.outputs.name

@description('NAT Gateway location.')
output location string = inner.outputs.location
