// Wrapper component that handles subnet selection and deployment to existing VNet
targetScope = 'resourceGroup'

@description('Required. Configuration for adding subnets to an existing VNet.')
param existingVNetSubnetsDefinition object

@description('Required. NSG resource IDs for automatic association with subnets.')
param nsgResourceIds object

@description('Optional. Standard subnet names used when deploying the default subnet set.')
param standardSubnetNames object = {}

// This wrapper handles subnet selection and deployment logic

// Default subnets for existing VNet scenario (192.168.x.x addressing)
var resolvedSubnetNames = {
  agentSubnet: string(standardSubnetNames.?agentSubnet ?? 'agent-subnet')
  privateEndpointSubnet: string(standardSubnetNames.?privateEndpointSubnet ?? 'pe-subnet')
  applicationGatewaySubnet: string(standardSubnetNames.?applicationGatewaySubnet ?? 'appgw-subnet')
  azureBastionSubnet: string(standardSubnetNames.?azureBastionSubnet ?? 'AzureBastionSubnet')
  azureFirewallSubnet: string(standardSubnetNames.?azureFirewallSubnet ?? 'AzureFirewallSubnet')
  apiManagementSubnet: string(standardSubnetNames.?apiManagementSubnet ?? 'apim-subnet')
  jumpboxSubnet: string(standardSubnetNames.?jumpboxSubnet ?? 'jumpbox-subnet')
  acaEnvironmentSubnet: string(standardSubnetNames.?acaEnvironmentSubnet ?? 'aca-env-subnet')
  devopsAgentsSubnet: string(standardSubnetNames.?devopsAgentsSubnet ?? 'devops-agents-subnet')
  powerPlatformSubnet: string(standardSubnetNames.?powerPlatformSubnet ?? 'power-platform-subnet')
  fabricIntegrationSubnet: string(standardSubnetNames.?fabricIntegrationSubnet ?? 'fabric-integration-subnet')
}

var defaultExistingVnetSubnets = [
  {
    name: resolvedSubnetNames.agentSubnet
    addressPrefix: '192.168.0.0/25'
    delegation: 'Microsoft.App/environments'
    serviceEndpoints: ['Microsoft.CognitiveServices']
    networkSecurityGroupResourceId: !empty(nsgResourceIds.agentNsgResourceId) ? nsgResourceIds.agentNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.privateEndpointSubnet
    addressPrefix: '192.168.1.64/27'
    serviceEndpoints: ['Microsoft.AzureCosmosDB']
    privateEndpointNetworkPolicies: 'Enabled'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.peNsgResourceId) ? nsgResourceIds.peNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.applicationGatewaySubnet
    addressPrefix: '192.168.0.128/26'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.applicationGatewayNsgResourceId) ? nsgResourceIds.applicationGatewayNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.azureBastionSubnet
    addressPrefix: '192.168.0.192/26'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.bastionNsgResourceId) ? nsgResourceIds.bastionNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.azureFirewallSubnet
    addressPrefix: '192.168.1.0/26'
  }
  {
    name: resolvedSubnetNames.apiManagementSubnet
    addressPrefix: '192.168.1.160/27'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.apiManagementNsgResourceId) ? nsgResourceIds.apiManagementNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.jumpboxSubnet
    addressPrefix: '192.168.1.96/28'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.jumpboxNsgResourceId) ? nsgResourceIds.jumpboxNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.acaEnvironmentSubnet
    addressPrefix: '192.168.1.112/28'
    delegation: 'Microsoft.App/environments'
    serviceEndpoints: ['Microsoft.AzureCosmosDB']
    networkSecurityGroupResourceId: !empty(nsgResourceIds.acaEnvironmentNsgResourceId) ? nsgResourceIds.acaEnvironmentNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.devopsAgentsSubnet
    addressPrefix: '192.168.1.128/28'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.devopsBuildAgentsNsgResourceId) ? nsgResourceIds.devopsBuildAgentsNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.powerPlatformSubnet
    addressPrefix: '192.168.1.64/27'
    privateEndpointNetworkPolicies: 'Enabled'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.peNsgResourceId) ? nsgResourceIds.peNsgResourceId : null
  }
  {
    name: resolvedSubnetNames.fabricIntegrationSubnet
    addressPrefix: '192.168.1.96/27'
    privateEndpointNetworkPolicies: 'Enabled'
    networkSecurityGroupResourceId: !empty(nsgResourceIds.peNsgResourceId) ? nsgResourceIds.peNsgResourceId : null
  }
]

// Enrich user subnets with NSG associations (when user provides custom subnets)
module enrichSubnetsWithNsgs '../enrich-subnets-with-nsgs/main.bicep' = if (existingVNetSubnetsDefinition.?useDefaultSubnets == false && !empty(existingVNetSubnetsDefinition.?subnets)) {
  name: 'm-enrich-subnets'
  params: {
    userSubnets: existingVNetSubnetsDefinition.subnets!
    agentNsgResourceId: nsgResourceIds.agentNsgResourceId
    peNsgResourceId: nsgResourceIds.peNsgResourceId
    applicationGatewayNsgResourceId: nsgResourceIds.applicationGatewayNsgResourceId
    apiManagementNsgResourceId: nsgResourceIds.apiManagementNsgResourceId
    jumpboxNsgResourceId: nsgResourceIds.jumpboxNsgResourceId
    acaEnvironmentNsgResourceId: nsgResourceIds.acaEnvironmentNsgResourceId
    devopsBuildAgentsNsgResourceId: nsgResourceIds.devopsBuildAgentsNsgResourceId
    bastionNsgResourceId: nsgResourceIds.bastionNsgResourceId
  }
}

// Determine which subnets to use: custom subnets (enriched with NSGs), defaults, or raw custom
var subnetsForExistingVnet = existingVNetSubnetsDefinition.?useDefaultSubnets != false && empty(existingVNetSubnetsDefinition.?subnets) 
  ? defaultExistingVnetSubnets
  : existingVNetSubnetsDefinition.?useDefaultSubnets == false && !empty(existingVNetSubnetsDefinition.?subnets)
    ? enrichSubnetsWithNsgs!.outputs.enrichedSubnets
    : existingVNetSubnetsDefinition.subnets!

// Deploy subnets to existing VNet
module existingVNetSubnetsDeployment '../deploy-subnets-to-vnet/main.bicep' = {
  name: 'm-deploy-subnets'
  params: {
    existingVNetName: existingVNetSubnetsDefinition.existingVNetName
    subnets: subnetsForExistingVnet
  }
}

@description('Array of deployed subnet resource IDs.')
output subnetResourceIds array = existingVNetSubnetsDeployment.outputs.subnetResourceIds

@description('The resource ID of the parent Virtual Network.')
output virtualNetworkResourceId string = existingVNetSubnetsDeployment.outputs.virtualNetworkResourceId

@description('Array of subnet names.')
output subnetNames array = existingVNetSubnetsDeployment.outputs.subnetNames
