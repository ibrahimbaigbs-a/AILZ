targetScope = 'resourceGroup'

@description('Azure Monitor Private Link Scope (AMPLS) configuration. This wrapper will be wired from main.bicep.')
param privateLinkScope object

module inner 'br/public:avm/res/insights/private-link-scope:0.7.2' = {
  name: 'ampls-avm-${privateLinkScope.name}'
  params: {
    name: privateLinkScope.name
    accessModeSettings: privateLinkScope.?accessModeSettings
    location: privateLinkScope.?location
    lock: privateLinkScope.?lock
    roleAssignments: privateLinkScope.?roleAssignments
    scopedResources: privateLinkScope.?scopedResources
    privateEndpoints: privateLinkScope.?privateEndpoints
    tags: privateLinkScope.?tags
    enableTelemetry: privateLinkScope.?enableTelemetry
  }
}

@description('The resource ID of the Azure Monitor Private Link Scope.')
output resourceId string = inner.outputs.resourceId

@description('The name of the Azure Monitor Private Link Scope.')
output name string = inner.outputs.name
