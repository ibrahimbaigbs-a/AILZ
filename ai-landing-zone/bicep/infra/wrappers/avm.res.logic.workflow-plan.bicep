// Logic Apps Standard hosting plan wrapper
// Provisions an App Service plan tuned for Logic Apps Standard workloads via AVM

targetScope = 'resourceGroup'

import { logicAppStandardPlanDefinitionType } from '../common/types.bicep'

@description('Logic Apps Standard hosting plan configuration.')
param logicAppStandardPlan logicAppStandardPlanDefinitionType

var planName = logicAppStandardPlan.name!
var planLocation = logicAppStandardPlan.?location ?? resourceGroup().location
var planTags = logicAppStandardPlan.?tags ?? {}
var planSkuName = logicAppStandardPlan.?sku.?name ?? 'WS1'
var planSkuCapacity = logicAppStandardPlan.?sku.?capacity ?? 1
var planTelemetry = logicAppStandardPlan.?enableTelemetry ?? true
var planKindRaw = toLower(logicAppStandardPlan.?kind ?? 'elastic')
var planKind = planKindRaw == 'app'
  ? 'App'
  : planKindRaw == 'functionapp'
    ? 'FunctionApp'
    : planKindRaw == 'windows'
      ? 'Windows'
      : planKindRaw == 'linux'
        ? 'Linux'
        : 'Elastic'
var planReserved = logicAppStandardPlan.?reserved ?? true

module inner 'br/public:avm/res/web/serverfarm:0.2.4' = {
  name: 'logic-plan-${planName}'
  params: {
    name: planName
    location: planLocation
    tags: planTags
    skuName: planSkuName
    skuCapacity: planSkuCapacity
  kind: planKind
  reserved: planReserved
  appServiceEnvironmentId: logicAppStandardPlan.?appServiceEnvironmentResourceId
    workerTierName: logicAppStandardPlan.?workerTierName
    perSiteScaling: logicAppStandardPlan.?perSiteScaling
    elasticScaleEnabled: logicAppStandardPlan.?elasticScaleEnabled
    maximumElasticWorkerCount: logicAppStandardPlan.?maximumElasticWorkerCount
    targetWorkerCount: logicAppStandardPlan.?targetWorkerCount
    targetWorkerSize: logicAppStandardPlan.?targetWorkerSize
    zoneRedundant: logicAppStandardPlan.?zoneRedundant
    diagnosticSettings: logicAppStandardPlan.?diagnosticSettings
    roleAssignments: logicAppStandardPlan.?roleAssignments
    lock: logicAppStandardPlan.?lock
    enableTelemetry: planTelemetry
  }
}

output resourceId string = inner.outputs.resourceId
output name string = inner.outputs.name
output location string = inner.outputs.location
output resourceGroupName string = inner.outputs.resourceGroupName
