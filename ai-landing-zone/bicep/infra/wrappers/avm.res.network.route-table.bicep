// AVM Route Table wrapper (pass-through)
targetScope = 'resourceGroup'

@description('Route Table name.')
param name string

@description('Location for the Route Table.')
param location string = resourceGroup().location

@description('Disable BGP route propagation.')
param disableBgpRoutePropagation bool = false

@description('Route definitions.')
param routes array = []

@description('Tags for the Route Table.')
param tags object = {}

@description('Enable telemetry.')
param enableTelemetry bool = true

@description('Lock settings.')
param lock object?

@description('Role assignments.')
param roleAssignments array = []

module inner 'br/public:avm/res/network/route-table:0.5.0' = {
  name: 'rt-${uniqueString(name)}'
  params: {
    name: name
    location: location
    disableBgpRoutePropagation: disableBgpRoutePropagation
    routes: routes
    tags: tags
    enableTelemetry: enableTelemetry
    lock: lock
    roleAssignments: roleAssignments
  }
}

@description('Route Table resource ID.')
output resourceId string = inner.outputs.resourceId

@description('Route Table name.')
output name string = inner.outputs.name

@description('Route Table location.')
output location string = inner.outputs.location
