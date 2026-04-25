metadata name = 'Power Platform Dedicated Network Infrastructure'
metadata description = 'Deploys dedicated primary and secondary virtual networks for Power Platform environments with Network Injection support.'

///////////////////////////////////////////////////////////////////////////////////////////////////
// power-platform.bicep
//
// Purpose: Standalone deployment for Power Platform virtual network infrastructure, completely
//          independent from the main AI Landing Zone deployment.
//
// -----------------------------------------------------------------------------------------------
// Architecture:
//   - Primary VNet (westus): 10.210.0.0/16 with Power Platform subnet /24
//   - Secondary VNet (eastus): 10.211.0.0/16 with Power Platform subnet /24
//   - NAT Gateways: Zone-redundant for outbound internet connectivity
//   - Network Security Groups: Applied to Power Platform subnets
//   - CAF Naming: Workload 'pp', version 'v1', environment-specific
//   - CAF Tagging: Comprehensive compliance tags (CIS-Azure-2.0, MCSB)
//
// -----------------------------------------------------------------------------------------------

targetScope = 'subscription'

// ==============================================================================
// PARAMETERS
// ==============================================================================

@description('Name of the resource group for Power Platform network infrastructure.')
param resourceGroupName string

@description('Location for the primary virtual network.')
param primaryVnetLocation string = 'westus'

@description('Location for the secondary virtual network (paired region).')
param secondaryVnetLocation string = 'eastus'

@description('Deploy secondary virtual network for high availability.')
param deploySecondaryVirtualNetwork bool = true

@description('Enable telemetry for deployed resources.')
param enableTelemetry bool = true

@description('Primary virtual network address space.')
param primaryVnetAddressSpace string = '10.210.0.0/16'

@description('Primary Power Platform subnet address prefix.')
param primaryPowerPlatformSubnetPrefix string = '10.210.1.0/24'

@description('Secondary virtual network address space.')
param secondaryVnetAddressSpace string = '10.211.0.0/16'

@description('Secondary Power Platform subnet address prefix.')
param secondaryPowerPlatformSubnetPrefix string = '10.211.1.0/24'

@description('Deploy Network Security Groups for Power Platform subnets.')
param deployNSGs bool = true

@description('Deploy NAT Gateways for outbound internet connectivity.')
param deployNATGateways bool = true

@description('Idle timeout in minutes for NAT Gateway.')
param natGatewayIdleTimeoutInMinutes int = 10

@description('Deploy Power Platform Enterprise Policy for Network Injection.')
param deployEnterprisePolicyForNetworkInjection bool = true

@description('Tags to apply to all resources.')
param tags object = {}

// ==============================================================================
// VARIABLES
// ==============================================================================

var locationCodeMap = {
  australiacentral: 'auc'
  australiacentral2: 'auc2'
  australiaeast: 'aue'
  australiasoutheast: 'ause'
  brazilsouth: 'brs'
  brazilsoutheast: 'brse'
  canadacentral: 'cac'
  canadaeast: 'cae'
  centralindia: 'cin'
  centralus: 'cus'
  eastasia: 'ea'
  eastus: 'eus'
  eastus2: 'eus2'
  francecentral: 'frc'
  francesouth: 'frs'
  germanynorth: 'gn'
  germanywestcentral: 'gwc'
  japaneast: 'jpe'
  japanwest: 'jpw'
  jioindiacentral: 'jic'
  jioindiawest: 'jiw'
  koreacentral: 'krc'
  koreasouth: 'krs'
  northcentralus: 'ncus'
  northeurope: 'neu'
  norwayeast: 'noe'
  norwaywest: 'now'
  southafricanorth: 'san'
  southafricawest: 'saw'
  southcentralus: 'scus'
  southeastasia: 'sea'
  southindia: 'sin'
  swedencentral: 'swc'
  switzerlandnorth: 'swn'
  switzerlandwest: 'sww'
  uaecentral: 'uaec'
  uaenorth: 'uaen'
  uksouth: 'uks'
  ukwest: 'ukw'
  westcentralus: 'wcus'
  westeurope: 'weu'
  westindia: 'win'
  westus: 'wus'
  westus2: 'wus2'
  westus3: 'wus3'
}

var primaryLocationCode = locationCodeMap[primaryVnetLocation]
var secondaryLocationCode = locationCodeMap[secondaryVnetLocation]

// CAF Naming Convention: {resourceType}-{workload}-{environment}-{version}-{locationCode}-{instance}
var namingPrefix = 'pp-dev-v1' // Power Platform - Development - Version 1
var primaryVnetName = 'vnet-${namingPrefix}-${primaryLocationCode}-001'
var secondaryVnetName = 'vnet-${namingPrefix}-${secondaryLocationCode}-001'
var primaryNsgName = 'nsg-${namingPrefix}-${primaryLocationCode}-001'
var secondaryNsgName = 'nsg-${namingPrefix}-${secondaryLocationCode}-001'
var primaryNatGatewayName = 'ng-${namingPrefix}-${primaryLocationCode}-001'
var secondaryNatGatewayName = 'ng-${namingPrefix}-${secondaryLocationCode}-001'
var primaryPublicIpName = 'pip-nat-${namingPrefix}-${primaryLocationCode}-001'
var secondaryPublicIpName = 'pip-nat-${namingPrefix}-${secondaryLocationCode}-001'
var enterprisePolicyName = 'ppep-${namingPrefix}-${primaryLocationCode}-001'

// Common tags
var commonTags = union(tags, {
  WorkloadName: 'PowerPlatform'
  DataClassification: 'Confidential'
  Criticality: 'High'
  Environment: 'Development'
  Compliance: 'CIS-Azure-2.0, MCSB'
})

// ==============================================================================
// RESOURCE GROUP
// ==============================================================================

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: primaryVnetLocation
  tags: commonTags
}

// ==============================================================================
// PRIMARY REGION RESOURCES
// ==============================================================================

// Primary NSG
module primaryNsg './infra/wrappers/avm.res.network.network-security-group.bicep' = if (deployNSGs) {
  scope: rg
  name: 'deploy-primary-nsg'
  params: {
    nsg: {
      name: primaryNsgName
      location: primaryVnetLocation
      tags: commonTags
      enableTelemetry: enableTelemetry
      securityRules: [
        {
          name: 'AllowPowerPlatformOutbound'
          properties: {
            priority: 100
            direction: 'Outbound'
            access: 'Allow'
            protocol: 'Tcp'
            sourcePortRange: '*'
            destinationPortRange: '443'
            sourceAddressPrefix: 'VirtualNetwork'
            destinationAddressPrefix: 'PowerPlatformInfra'
            description: 'Allow Power Platform outbound connectivity'
          }
        }
      ]
    }
  }
}

// Primary Public IP for NAT Gateway
module primaryPublicIp './infra/wrappers/avm.res.network.public-ip-address.bicep' = if (deployNATGateways) {
  scope: rg
  name: 'deploy-primary-pip'
  params: {
    pip: {
      name: primaryPublicIpName
      location: primaryVnetLocation
      zones: [1, 2, 3]
      skuName: 'Standard'
      publicIPAllocationMethod: 'Static'
      tags: commonTags
      enableTelemetry: enableTelemetry
    }
  }
}

// Primary NAT Gateway
module primaryNatGateway './infra/wrappers/avm.res.network.nat-gateway.bicep' = if (deployNATGateways) {
  scope: rg
  name: 'deploy-primary-nat-gateway'
  params: {
    name: primaryNatGatewayName
    location: primaryVnetLocation
    zone: 1
    idleTimeoutInMinutes: natGatewayIdleTimeoutInMinutes
    publicIpResourceIds: deployNATGateways ? [primaryPublicIp!.outputs.resourceId] : []
    tags: commonTags
    enableTelemetry: enableTelemetry
  }
}

// Primary VNet
module primaryVnet './infra/wrappers/avm.res.network.virtual-network.bicep' = {
  scope: rg
  name: 'deploy-primary-vnet'
  params: {
    vnet: {
      name: primaryVnetName
      location: primaryVnetLocation
      addressPrefixes: [primaryVnetAddressSpace]
      tags: commonTags
      enableTelemetry: enableTelemetry
      subnets: [
        {
          name: 'PowerPlatformSubnet'
          addressPrefix: primaryPowerPlatformSubnetPrefix
          networkSecurityGroupResourceId: deployNSGs ? primaryNsg!.outputs.resourceId : null
          natGatewayResourceId: deployNATGateways ? primaryNatGateway!.outputs.resourceId : null
        }
      ]
    }
  }
}

// ==============================================================================
// SECONDARY REGION RESOURCES
// ==============================================================================

// Secondary NSG
module secondaryNsg './infra/wrappers/avm.res.network.network-security-group.bicep' = if (deploySecondaryVirtualNetwork && deployNSGs) {
  scope: rg
  name: 'deploy-secondary-nsg'
  params: {
    nsg: {
      name: secondaryNsgName
      location: secondaryVnetLocation
      tags: commonTags
      enableTelemetry: enableTelemetry
      securityRules: [
        {
          name: 'AllowPowerPlatformOutbound'
          properties: {
            priority: 100
            direction: 'Outbound'
            access: 'Allow'
            protocol: 'Tcp'
            sourcePortRange: '*'
            destinationPortRange: '443'
            sourceAddressPrefix: 'VirtualNetwork'
            destinationAddressPrefix: 'PowerPlatformInfra'
            description: 'Allow Power Platform outbound connectivity'
          }
        }
      ]
    }
  }
}

// Secondary Public IP for NAT Gateway
module secondaryPublicIp './infra/wrappers/avm.res.network.public-ip-address.bicep' = if (deploySecondaryVirtualNetwork && deployNATGateways) {
  scope: rg
  name: 'deploy-secondary-pip'
  params: {
    pip: {
      name: secondaryPublicIpName
      location: secondaryVnetLocation
      zones: [1, 2, 3]
      skuName: 'Standard'
      publicIPAllocationMethod: 'Static'
      tags: commonTags
      enableTelemetry: enableTelemetry
    }
  }
}

// Secondary NAT Gateway
module secondaryNatGateway './infra/wrappers/avm.res.network.nat-gateway.bicep' = if (deploySecondaryVirtualNetwork && deployNATGateways) {
  scope: rg
  name: 'deploy-secondary-nat-gateway'
  params: {
    name: secondaryNatGatewayName
    location: secondaryVnetLocation
    zone: 1
    idleTimeoutInMinutes: natGatewayIdleTimeoutInMinutes
    publicIpResourceIds: deploySecondaryVirtualNetwork && deployNATGateways
      ? [secondaryPublicIp!.outputs.resourceId]
      : []
    tags: commonTags
    enableTelemetry: enableTelemetry
  }
}

// Secondary VNet
module secondaryVnet './infra/wrappers/avm.res.network.virtual-network.bicep' = if (deploySecondaryVirtualNetwork) {
  scope: rg
  name: 'deploy-secondary-vnet'
  params: {
    vnet: {
      name: secondaryVnetName
      location: secondaryVnetLocation
      addressPrefixes: [secondaryVnetAddressSpace]
      tags: commonTags
      enableTelemetry: enableTelemetry
      subnets: [
        {
          name: 'PowerPlatformSubnet'
          addressPrefix: secondaryPowerPlatformSubnetPrefix
          networkSecurityGroupResourceId: deploySecondaryVirtualNetwork && deployNSGs
            ? secondaryNsg!.outputs.resourceId
            : null
          natGatewayResourceId: deploySecondaryVirtualNetwork && deployNATGateways
            ? secondaryNatGateway!.outputs.resourceId
            : null
        }
      ]
    }
  }
}

// ==============================================================================
// POWER PLATFORM ENTERPRISE POLICY
// ==============================================================================

module enterprisePolicy './infra/wrappers/avm.res.power-platform.enterprise-policy.bicep' = if (deployEnterprisePolicyForNetworkInjection) {
  scope: rg
  name: 'deploy-enterprise-policy'
  params: {
    enterprisePolicy: {
      name: enterprisePolicyName
      location: primaryVnetLocation
      virtualNetworks: union(
        [
          {
            id: primaryVnet.outputs.resourceId
            subnetName: 'PowerPlatformSubnet'
          }
        ],
        deploySecondaryVirtualNetwork
          ? [
              {
                id: secondaryVnet!.outputs.resourceId
                subnetName: 'PowerPlatformSubnet'
              }
            ]
          : []
      )
      identity: {
        type: 'SystemAssigned'
      }
      tags: commonTags
    }
  }
}

// ==============================================================================
// OUTPUTS
// ==============================================================================

@description('Resource group name.')
output resourceGroupName string = rg.name

@description('Resource group ID.')
output resourceGroupId string = rg.id

@description('Primary VNet resource ID.')
output primaryVnetId string = primaryVnet.outputs.resourceId

@description('Primary VNet name.')
output primaryVnetName string = primaryVnetName

@description('Secondary VNet resource ID.')
output secondaryVnetId string = deploySecondaryVirtualNetwork ? secondaryVnet!.outputs.resourceId : ''

@description('Secondary VNet name.')
output secondaryVnetName string = deploySecondaryVirtualNetwork ? secondaryVnetName : ''

@description('Primary NAT Gateway resource ID.')
output primaryNatGatewayId string = deployNATGateways ? primaryNatGateway!.outputs.resourceId : ''

@description('Secondary NAT Gateway resource ID.')
output secondaryNatGatewayId string = deploySecondaryVirtualNetwork && deployNATGateways
  ? secondaryNatGateway!.outputs.resourceId
  : ''

@description('Primary NSG resource ID.')
output primaryNsgId string = deployNSGs ? primaryNsg!.outputs.resourceId : ''

@description('Secondary NSG resource ID.')
output secondaryNsgId string = deploySecondaryVirtualNetwork && deployNSGs ? secondaryNsg!.outputs.resourceId : ''

@description('Enterprise policy resource ID.')
output enterprisePolicyId string = deployEnterprisePolicyForNetworkInjection ? enterprisePolicy!.outputs.resourceId : ''

@description('Enterprise policy name.')
output enterprisePolicyName string = deployEnterprisePolicyForNetworkInjection ? enterprisePolicyName : ''

@description('Enterprise policy principal ID.')
output enterprisePolicyPrincipalId string = deployEnterprisePolicyForNetworkInjection
  ? enterprisePolicy!.outputs.principalId
  : ''

@description('Deployment summary.')
output deploymentSummary object = {
  resourceGroup: rg.name
  primaryRegion: primaryVnetLocation
  secondaryRegion: deploySecondaryVirtualNetwork ? secondaryVnetLocation : 'Not deployed'
  primaryVnet: {
    name: primaryVnetName
    addressSpace: primaryVnetAddressSpace
    subnet: primaryPowerPlatformSubnetPrefix
  }
  secondaryVnet: deploySecondaryVirtualNetwork
    ? {
        name: secondaryVnetName
        addressSpace: secondaryVnetAddressSpace
        subnet: secondaryPowerPlatformSubnetPrefix
      }
    : null
  natGatewaysDeployed: deployNATGateways
  nsgsDeployed: deployNSGs
  enterprisePolicyDeployed: deployEnterprisePolicyForNetworkInjection
}
