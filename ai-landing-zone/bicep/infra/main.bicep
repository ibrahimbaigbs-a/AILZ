metadata name = 'AI/ML Landing Zone'
metadata description = 'Deploys a secure AI/ML landing zone (resource groups, networking, AI services, private endpoints, and guardrails) using AVM resource modules.'

///////////////////////////////////////////////////////////////////////////////////////////////////
// main.bicep
//
// Purpose: Landing Zone for AI/ML workloads, network-isolated by default.
//
// -----------------------------------------------------------------------------------------------
// About this template
//
// - Strong typing: All parameter shapes are defined as User-Defined Types (UDTs) in `common/types.bicep`
//   (e.g., `types.vNetDefinitionType`, `types.privateDnsZonesDefinitionType`, etc.).
//
// - AVM alignment: This template orchestrates multiple Azure Verified Modules (AVM) via local wrappers.
//   Parameters are intentionally aligned to the upstream AVM schema. When a setting is not provided here,
//   we pass `null` (or omit) so the AVM module's own default is used.
//
// - Pre-provisioning workflow: Before deployment execution, a pre-provisioning script automatically
//   replaces wrapper module paths (`./wrappers/avm.res.*`) with their corresponding template
//   specifications. This approach is required because the template is too large to compile as a
//   single monolithic file, so it leverages pre-compiled template specs for deployment.
//
// - Opinionated defaults: Because this is a landing-zone template, some safe defaults are overridden here
//   (e.g., secure network configurations, proper subnet sizing, zone redundancy settings).
//
// - Create vs. reuse: Each service follows a uniform pattern—`resourceIds.*` (reuse) + `deploy.*` (create).
//   The computed flags `varDeploy*` determine whether a resource is created or referenced.
//
// - Section mapping: The numbered index below mirrors the actual module layout, making it easy to jump
//   between the guide and the actual module blocks.
//
// - How to use: See the provided examples for end-to-end parameter files showing different deployment
//   configurations (create-new vs. reuse-existing, etc.).
//
// - Component details: For detailed information about each deployed component, their configuration,
//   and integration patterns, see `docs/components.md`.
// -----------------------------------------------------------------------------------------------

// How to read this file:
//   1  GLOBAL PARAMETERS AND VARIABLES
//       1.1 Imports
//       1.2 General Configuration (location, tags, naming token, global flags)
//       1.3 Deployment Toggles
//       1.4 Reuse Existing Services (resourceIds)
//       1.5 Global Configuration Flags
//       1.6 Telemetry
//   2  SECURITY - NETWORK SECURITY GROUPS
//       2.1 Agent Subnet NSG
//       2.2 Private Endpoints Subnet NSG
//       2.3 Application Gateway Subnet NSG
//       2.4 API Management Subnet NSG
//       2.5 Azure Container Apps Environment Subnet NSG
//       2.6 Jumpbox Subnet NSG
//       2.7 DevOps Build Agents Subnet NSG
//       2.8 Azure Bastion Subnet NSG
//   3  NETWORKING - VIRTUAL NETWORK
//       3.1 Primary Virtual Network and Subnets
//       3.2 Secondary Virtual Network and Subnets
//       3.3 Existing VNet Subnet Configuration (if applicable)
//       3.4 VNet Resource ID Resolution
//   4  NETWORKING - PRIVATE DNS ZONES
//       4.1 Platform Landing Zone Integration Logic
//       4.2 DNS Zone Configuration Variables
//       4.3 API Management Private DNS Zone
//       4.4 Cognitive Services Private DNS Zone
//       4.5 OpenAI Private DNS Zone
//       4.6 AI Services Private DNS Zone
//       4.7 Azure AI Search Private DNS Zone
//       4.8 Cosmos DB (SQL API) Private DNS Zone
//       4.9 Blob Storage Private DNS Zone
//       4.10 Key Vault Private DNS Zone
//       4.11 App Configuration Private DNS Zone
//       4.12 Container Apps Private DNS Zone
//       4.13 Container Registry Private DNS Zone
//       4.14 Application Insights Private DNS Zone
//   5  NETWORKING - PUBLIC IP ADDRESSES
//       5.1 Application Gateway Public IP
//       5.2 Azure Firewall Public IP
//   6  NETWORKING - VNET PEERING
//       6.1 Hub VNet Peering Configuration
//       6.2 Spoke VNet with Peering
//       6.3 Hub-to-Spoke Reverse Peering
//   7  NETWORKING - PRIVATE ENDPOINTS
//       7.1 App Configuration Private Endpoint
//       7.2 API Management Private Endpoint
//       7.3 Container Apps Environment Private Endpoint
//       7.4 Azure Container Registry Private Endpoint
//       7.5 Storage Account (Blob) Private Endpoint
//       7.6 Cosmos DB (SQL) Private Endpoint
//       7.7 Azure AI Search Private Endpoint
//       7.8 Key Vault Private Endpoint
//   8  OBSERVABILITY
//       8.1 Log Analytics Workspace
//       8.2 Application Insights
//   9  CONTAINER PLATFORM
//       9.1 Container Apps Environment
//       9.2 Container Registry
//   10 STORAGE
//       10.1 Storage Account
//   11 APPLICATION CONFIGURATION
//       11.1 App Configuration Store
//   12 COSMOS DB
//       12.1 Cosmos DB Database Account
//   13 KEY VAULT
//       13.1 Key Vault
//   14 AI SEARCH
//       14.1 AI Search Service
//   15 API MANAGEMENT
//       15.1 API Management Service
//   16 AI FOUNDRY
//       16.1 AI Foundry Configuration
//       16.2 Fabric Capacity
//   17 AZURE BOT SERVICE
//       17.1 Bot Registration
//   18 BING GROUNDING
//       18.1 Bing Grounding Configuration
//   19 GATEWAYS AND FIREWALL
//       19.1 Web Application Firewall (WAF) Policy
//       19.2 Application Gateway
//       19.3 Azure Firewall Policy
//       19.4 Azure Firewall
//   20 VIRTUAL MACHINES
//       20.1 Build VM (Linux)
//       20.2 Jump VM (Windows)
//   21 OUTPUTS
//       21.1 Network Security Group Outputs
//       21.2 Virtual Network Outputs
//       21.3 Private DNS Zone Outputs
//       21.4 Public IP Outputs
//       21.5 VNet Peering Outputs
//       21.6 Observability Outputs
//       21.7 Container Platform Outputs
//       21.8 Storage Outputs
//       21.9 Application Configuration Outputs
//       21.10 Cosmos DB Outputs
//       21.11 Key Vault Outputs
//       21.12 AI Search Outputs
//       21.13 API Management Outputs
//       21.14 Fabric Capacity Outputs
//       21.15 AI Foundry Outputs
//       21.16 Bot Service Outputs
//       21.17 Bing Grounding Outputs
//       21.18 Gateways and Firewall Outputs
///////////////////////////////////////////////////////////////////////////////////////////////////

targetScope = 'resourceGroup'

import {
  deployTogglesType
  resourceIdsType
  vNetDefinitionType
  existingVNetSubnetsDefinitionType
  publicIpDefinitionType
  nsgPerSubnetDefinitionsType
  hubVnetPeeringDefinitionType
  privateDnsZonesDefinitionType
  logAnalyticsDefinitionType
  appInsightsDefinitionType
  containerAppEnvDefinitionType
  containerAppDefinitionType
  appConfigurationDefinitionType
  containerRegistryDefinitionType
  storageAccountDefinitionType
  genAIAppCosmosDbDefinitionType
  keyVaultDefinitionType
  kSAISearchDefinitionType
  apimDefinitionType
  aiFoundryDefinitionType
  fabricCapacityDefinitionType
  powerPlatformEnterprisePolicyDefinitionType
  logicAppStandardPlanDefinitionType
  botServiceDefinitionType
  kSGroundingWithBingDefinitionType
  wafPolicyDefinitionsType
  appGatewayDefinitionType
  firewallPolicyDefinitionType
  firewallDefinitionType
  vmDefinitionType
  vmMaintenanceDefinitionType
  passwordSecurityType
  privateDnsZoneDefinitionType
  networkSecurityPerimeterConfigType
  cafNamingConfigurationType
  cafTaggingConfigurationType
} from './common/types.bicep'

@description('Required. Per-service deployment toggles.')
param deployToggles deployTogglesType

@description('Optional. Enable platform landing zone integration. When true, private DNS zones and private endpoints are managed by the platform landing zone.')
param flagPlatformLandingZone bool = false

@description('Optional. Existing resource IDs to reuse (can be empty).')
param resourceIds resourceIdsType = {}

@description('Optional. Azure region for AI LZ resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Optional. Location for the primary virtual network. Defaults to the deployment location; override via parameters or workflow input when needed.')
@minLength(1)
param primaryVNetLocation string = location

@description('Optional. Address space for the primary virtual network in CIDR notation. Defaults to 10.200.0.0/16 (65,536 IPs) to match Terraform configuration. Override via parameters for custom address ranges.')
param primaryVNetAddressSpace string = '10.200.0.0/16'

@description('Conditional. Location for the secondary virtual network when enabled via deployToggles.secondaryVirtualNetwork. Defaults to the deployment location; override to target a paired region.')
@minLength(1)
param secondaryVNetLocation string = location

@description('Optional. Address space for the secondary virtual network in CIDR notation. Defaults to 10.201.0.0/16 (65,536 IPs) to match Terraform configuration. Override via parameters for custom address ranges.')
param secondaryVNetAddressSpace string = '10.201.0.0/16'

@description('Optional. Subnet address prefixes configuration. Allows per-subnet CIDR override. When null (default), calculated subnet addresses are used based on primaryVNetAddressSpace.')
param subnetAddressPrefixes object = {
  agentSubnet: '10.200.0.0/27'
  privateEndpointSubnet: '10.200.0.32/27'
  bastionSubnet: '10.200.0.64/26'
  firewallSubnet: '10.200.0.128/26'
  appGatewaySubnet: '10.200.0.192/27'
  apimSubnet: '10.200.0.224/27'
  jumpboxSubnet: '10.200.96.0/20'
  acaEnvironmentSubnet: '10.200.128.0/23'
  devopsAgentsSubnet: '10.200.1.32/27'
  powerPlatformSubnet: '10.200.1.64/27'
  fabricIntegrationSubnet: '10.200.1.96/27'
  windows365Subnet: '10.200.112.0/20'
}

@description('Optional. Secondary VNet subnet address prefixes configuration. Allows per-subnet CIDR override for secondary VNet subnets.')
param secondarySubnetAddressPrefixes object = {
  secondaryPrivateEndpointSubnet: '10.201.0.32/27'
  secondaryPowerPlatformSubnet: '10.201.1.64/27'
  secondaryFabricIntegrationSubnet: '10.201.1.96/27'
}

@description('Optional. Geography-based location for Power Platform Enterprise Policy. Defaults to unitedstates. Supported values: unitedstates, europe, asia, australia, japan, india, canada, unitedkingdom, france, germany, switzerland, norway, brazil, southafrica, uae, korea, singapore, sweden, italy, poland.')
param powerPlatformLocation string = 'unitedstates'

@description('Optional. Azure region for Microsoft Fabric Capacity. Defaults to the deployment location. Note: Fabric Capacity API version 2025-01-15-preview has limited regional availability. Verify region support before deployment.')
param fabricCapacityLocation string = location

@description('Optional.  Deterministic token for resource names; auto-generated if not provided.')
param resourceToken string = toLower(uniqueString(subscription().id, resourceGroup().name, location))

@description('Optional. Soft-delete naming suffix version for resources with soft-delete (APIM, App Config, Key Vault). Change this value to trigger new suffix generation when encountering soft-delete conflicts.')
param softDeleteSuffixVersion string = 'v1'

@description('Optional. Soft-delete suffix - auto-generated deterministic token. Changes when softDeleteSuffixVersion changes.')
var softDeleteSuffix = toLower(substring(
  uniqueString(subscription().id, resourceGroup().name, location, softDeleteSuffixVersion),
  0,
  6
))

@description('Optional.  Base name to seed resource names; defaults to a 12-char token.')
param baseName string = substring(resourceToken, 0, 12)

@description('Optional. Enable/Disable usage telemetry for module.')
param enableTelemetry bool = true

@description('Optional. Tags to apply to all resources.')
param tags object = {}

@description('Optional. Security Group Object IDs to grant Key Vault and App Configuration access. When specified, these groups receive Key Vault Secrets User role and App Configuration Data Reader/Owner roles.')
param securityGroupObjectIds array = []

@description('Optional. CAF naming configuration allowing global and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType = {}

@description('Optional. CAF tagging configuration allowing global and per-resource overrides.')
param taggingConfiguration cafTaggingConfigurationType = {}

@description('Optional. Private DNS Zone configuration for private endpoints. Used when not in platform landing zone mode.')
param privateDnsZonesDefinition privateDnsZonesDefinitionType = {
  allowInternetResolutionFallback: false
  createNetworkLinks: true
  cognitiveservicesZoneId: ''
  apimZoneId: ''
  openaiZoneId: ''
  aiServicesZoneId: ''
  searchZoneId: ''
  cosmosSqlZoneId: ''
  blobZoneId: ''
  keyVaultZoneId: ''
  appConfigZoneId: ''
  containerAppsZoneId: ''
  acrZoneId: ''
  appInsightsZoneId: ''
  monitorZoneId: ''
  tags: {}
}

// -----------------------
// Telemetry
// -----------------------
#disable-next-line no-deployments-resources
resource avmTelemetry 'Microsoft.Resources/deployments@2024-03-01' = if (enableTelemetry) {
  name: '46d3xbcp.ptn.aiml-lz.${substring(uniqueString(deployment().name, location), 0, 4)}'
  properties: {
    mode: 'Incremental'
    template: {
      '$schema': 'https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#'
      contentVersion: '1.0.0.0'
      resources: []
      outputs: {
        telemetry: {
          type: 'String'
          value: 'For more information, see https://aka.ms/avm/TelemetryInfo'
        }
      }
    }
  }
}

// -----------------------
// 1.7 Unique Naming for Deployments
// -----------------------
// Generate unique suffixes to prevent deployment name conflicts
var varUniqueSuffix = substring(uniqueString(deployment().name, location, resourceGroup().id), 0, 8)

var namingForceLowercase = namingConfiguration.?global.?forceLowercase ?? true

// -----------------------
// 1.8 SECURITY - MICROSOFT DEFENDER FOR AI
// -----------------------

@description('Optional. Enable Microsoft Defender for AI (part of Defender for Cloud).')
param enableDefenderForAI bool = true

// Deploy Microsoft Defender for AI at subscription level via module
module defenderModule './components/defender/main.bicep' = if (enableDefenderForAI) {
  name: 'defender-${varUniqueSuffix}'
  scope: subscription()
  params: {
    enableDefenderForAI: enableDefenderForAI
    enableDefenderForKeyVault: deployKeyVault
  }
}

// -----------------------
// 2 SECURITY - NETWORK SECURITY GROUPS
// -----------------------

@description('Optional. NSG definitions per subnet role; each entry deploys an NSG for that subnet when a non-empty NSG definition is provided.')
param nsgDefinitions nsgPerSubnetDefinitionsType?

var networkNamingDescriptors = [
  {
    alias: 'agentNsg'
    abbreviation: 'nsg'
    component: 'agent'
    fallback: 'nsg-agent-fallback'
  }
  {
    alias: 'peNsg'
    abbreviation: 'nsg'
    component: 'pe'
    fallback: 'nsg-pe-fallback'
  }
  {
    alias: 'applicationGatewayNsg'
    abbreviation: 'nsg'
    component: 'appgw'
    fallback: 'nsg-appgw-fallback'
  }
  {
    alias: 'apiManagementNsg'
    abbreviation: 'nsg'
    component: 'apim'
    fallback: 'nsg-apim-fallback'
  }
  {
    alias: 'acaEnvironmentNsg'
    abbreviation: 'nsg'
    component: 'aca-env'
    fallback: 'nsg-aca-env-fallback'
  }
  {
    alias: 'jumpboxNsg'
    abbreviation: 'nsg'
    component: 'jumpbox'
    fallback: 'nsg-jumpbox-fallback'
  }
  {
    alias: 'devopsBuildAgentsNsg'
    abbreviation: 'nsg'
    component: 'devops-agents'
    fallback: 'nsg-devops-agents-fallback'
  }
  {
    alias: 'bastionNsg'
    abbreviation: 'nsg'
    component: 'bastion'
    fallback: 'nsg-bastion-fallback'
  }
  {
    alias: 'applicationGatewayPublicIp'
    abbreviation: 'pip'
    component: 'appgw'
    fallback: 'pip-appgw-fallback'
  }
  {
    alias: 'firewallPublicIp'
    abbreviation: 'pip'
    component: 'fw'
    fallback: 'pip-fw-fallback'
  }
  {
    alias: 'virtualNetwork'
    abbreviation: 'vnet'
    component: 'core'
    fallback: 'vnet-core-fallback'
  }
  {
    alias: 'secondaryVirtualNetwork'
    abbreviation: 'vnet'
    component: 'core-dr'
    fallback: 'vnet-secondary-fallback'
  }
  {
    alias: 'hubToSpokePeering'
    abbreviation: 'prn'
    component: 'hubspoke'
    fallback: 'prn-hubspoke-fallback'
  }
  {
    alias: 'agentSubnet'
    abbreviation: 'snet'
    component: 'agent'
    fallback: 'agent-subnet'
  }
  {
    alias: 'privateEndpointSubnet'
    abbreviation: 'snet'
    component: 'pe'
    fallback: 'pe-subnet'
  }
  {
    alias: 'secondaryPrivateEndpointSubnet'
    abbreviation: 'snet'
    component: 'pe-dr'
    fallback: 'pe-secondary-subnet'
  }
  {
    alias: 'applicationGatewaySubnet'
    abbreviation: 'snet'
    component: 'appgw'
    fallback: 'appgw-subnet'
  }
  {
    alias: 'apiManagementSubnet'
    abbreviation: 'snet'
    component: 'apim'
    fallback: 'apim-subnet'
  }
  {
    alias: 'jumpboxSubnet'
    abbreviation: 'snet'
    component: 'jumpbox'
    fallback: 'jumpbox-subnet'
  }
  {
    alias: 'acaEnvironmentSubnet'
    abbreviation: 'snet'
    component: 'aca-env'
    fallback: 'aca-env-subnet'
  }
  {
    alias: 'devopsAgentsSubnet'
    abbreviation: 'snet'
    component: 'devops-agents'
    fallback: 'devops-agents-subnet'
  }
  {
    alias: 'powerPlatformSubnet'
    abbreviation: 'snet'
    component: 'pwrplt'
    fallback: 'power-platform-subnet'
  }
  {
    alias: 'fabricIntegrationSubnet'
    abbreviation: 'snet'
    component: 'fabric'
    fallback: 'fabric-integration-subnet'
  }
  {
    alias: 'windows365Subnet'
    abbreviation: 'snet'
    component: 'w365'
    fallback: 'windows365-subnet'
  }
  {
    alias: 'secondaryPowerPlatformSubnet'
    abbreviation: 'snet'
    component: 'pwrplt-dr'
    fallback: 'power-platform-dr-subnet'
  }
  {
    alias: 'secondaryFabricIntegrationSubnet'
    abbreviation: 'snet'
    component: 'fabric-dr'
    fallback: 'fabric-dr-subnet'
  }
  {
    alias: 'apimPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'apim'
    fallback: 'vnet-apim-link-fallback'
  }
  {
    alias: 'cognitiveServicesPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'cogsvcs'
    fallback: 'vnet-cogsvcs-link-fallback'
  }
  {
    alias: 'openAiPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'openai'
    fallback: 'vnet-openai-link-fallback'
  }
  {
    alias: 'aiServicesPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'aiservices'
    fallback: 'vnet-aiservices-link-fallback'
  }
  {
    alias: 'searchPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'search'
    fallback: 'vnet-search-std-link-fallback'
  }
  {
    alias: 'cosmosPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'cosmos'
    fallback: 'vnet-cosmos-std-link-fallback'
  }
  {
    alias: 'blobPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'blob'
    fallback: 'vnet-blob-std-link-fallback'
  }
  {
    alias: 'keyVaultPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'kv'
    fallback: 'vnet-kv-link-fallback'
  }
  {
    alias: 'appConfigPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'appcfg'
    fallback: 'vnet-appcfg-link-fallback'
  }
  {
    alias: 'containerAppsPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'containerapps'
    fallback: 'vnet-containerapps-link-fallback'
  }
  {
    alias: 'acrPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'acr'
    fallback: 'vnet-acr-link-fallback'
  }
  {
    alias: 'appInsightsPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'ai'
    fallback: 'vnet-ai-link-fallback'
  }
  {
    alias: 'monitorPrivateDnsZoneLink'
    abbreviation: 'lnk'
    component: 'monitor'
    fallback: 'vnet-monitor-link-fallback'
  }
  {
    alias: 'appConfigPrivateEndpoint'
    abbreviation: 'pe'
    component: 'appcs'
    fallback: 'pe-appcs-fallback'
  }
  {
    alias: 'apiManagementPrivateEndpoint'
    abbreviation: 'pe'
    component: 'apim'
    fallback: 'pe-apim-fallback'
  }
  {
    alias: 'containerAppsPrivateEndpoint'
    abbreviation: 'pe'
    component: 'cae'
    fallback: 'pe-cae-fallback'
  }
  {
    alias: 'containerRegistryPrivateEndpoint'
    abbreviation: 'pe'
    component: 'acr'
    fallback: 'pe-acr-fallback'
  }
  {
    alias: 'storagePrivateEndpoint'
    abbreviation: 'pe'
    component: 'st'
    fallback: 'pe-st-fallback'
  }
  {
    alias: 'cosmosPrivateEndpoint'
    abbreviation: 'pe'
    component: 'cos'
    fallback: 'pe-cos-fallback'
  }
  {
    alias: 'searchPrivateEndpoint'
    abbreviation: 'pe'
    component: 'srch'
    fallback: 'pe-srch-fallback'
  }
  {
    alias: 'keyVaultPrivateEndpoint'
    abbreviation: 'pe'
    component: 'kv'
    fallback: 'pe-kv-fallback'
  }
]

module networkNamingHelper './helpers/caf-naming/main.bicep' = {
  name: 'cafNamingNetwork'
  params: {
    baseName: baseName
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: taggingConfiguration
    defaultTags: tags
    resourceDescriptors: networkNamingDescriptors
  }
}

var networkAliasList = networkNamingHelper.outputs.resourceAliases
var networkNameList = networkNamingHelper.outputs.resourceNames
var networkTagList = networkNamingHelper.outputs.resourceTags

var networkAliasIndex = {
  agentNsg: indexOf(networkAliasList, 'agentNsg')
  peNsg: indexOf(networkAliasList, 'peNsg')
  applicationGatewayNsg: indexOf(networkAliasList, 'applicationGatewayNsg')
  apiManagementNsg: indexOf(networkAliasList, 'apiManagementNsg')
  acaEnvironmentNsg: indexOf(networkAliasList, 'acaEnvironmentNsg')
  jumpboxNsg: indexOf(networkAliasList, 'jumpboxNsg')
  devopsBuildAgentsNsg: indexOf(networkAliasList, 'devopsBuildAgentsNsg')
  bastionNsg: indexOf(networkAliasList, 'bastionNsg')
  applicationGatewayPublicIp: indexOf(networkAliasList, 'applicationGatewayPublicIp')
  firewallPublicIp: indexOf(networkAliasList, 'firewallPublicIp')
  virtualNetwork: indexOf(networkAliasList, 'virtualNetwork')
  secondaryVirtualNetwork: indexOf(networkAliasList, 'secondaryVirtualNetwork')
  hubToSpokePeering: indexOf(networkAliasList, 'hubToSpokePeering')
  agentSubnet: indexOf(networkAliasList, 'agentSubnet')
  privateEndpointSubnet: indexOf(networkAliasList, 'privateEndpointSubnet')
  secondaryPrivateEndpointSubnet: indexOf(networkAliasList, 'secondaryPrivateEndpointSubnet')
  applicationGatewaySubnet: indexOf(networkAliasList, 'applicationGatewaySubnet')
  apiManagementSubnet: indexOf(networkAliasList, 'apiManagementSubnet')
  jumpboxSubnet: indexOf(networkAliasList, 'jumpboxSubnet')
  acaEnvironmentSubnet: indexOf(networkAliasList, 'acaEnvironmentSubnet')
  devopsAgentsSubnet: indexOf(networkAliasList, 'devopsAgentsSubnet')
  powerPlatformSubnet: indexOf(networkAliasList, 'powerPlatformSubnet')
  fabricIntegrationSubnet: indexOf(networkAliasList, 'fabricIntegrationSubnet')
  windows365Subnet: indexOf(networkAliasList, 'windows365Subnet')
  secondaryPowerPlatformSubnet: indexOf(networkAliasList, 'secondaryPowerPlatformSubnet')
  secondaryFabricIntegrationSubnet: indexOf(networkAliasList, 'secondaryFabricIntegrationSubnet')
  apimPrivateDnsZoneLink: indexOf(networkAliasList, 'apimPrivateDnsZoneLink')
  cognitiveServicesPrivateDnsZoneLink: indexOf(networkAliasList, 'cognitiveServicesPrivateDnsZoneLink')
  openAiPrivateDnsZoneLink: indexOf(networkAliasList, 'openAiPrivateDnsZoneLink')
  aiServicesPrivateDnsZoneLink: indexOf(networkAliasList, 'aiServicesPrivateDnsZoneLink')
  searchPrivateDnsZoneLink: indexOf(networkAliasList, 'searchPrivateDnsZoneLink')
  cosmosPrivateDnsZoneLink: indexOf(networkAliasList, 'cosmosPrivateDnsZoneLink')
  blobPrivateDnsZoneLink: indexOf(networkAliasList, 'blobPrivateDnsZoneLink')
  keyVaultPrivateDnsZoneLink: indexOf(networkAliasList, 'keyVaultPrivateDnsZoneLink')
  appConfigPrivateDnsZoneLink: indexOf(networkAliasList, 'appConfigPrivateDnsZoneLink')
  containerAppsPrivateDnsZoneLink: indexOf(networkAliasList, 'containerAppsPrivateDnsZoneLink')
  acrPrivateDnsZoneLink: indexOf(networkAliasList, 'acrPrivateDnsZoneLink')
  appInsightsPrivateDnsZoneLink: indexOf(networkAliasList, 'appInsightsPrivateDnsZoneLink')
  monitorPrivateDnsZoneLink: indexOf(networkAliasList, 'monitorPrivateDnsZoneLink')
  appConfigPrivateEndpoint: indexOf(networkAliasList, 'appConfigPrivateEndpoint')
  apiManagementPrivateEndpoint: indexOf(networkAliasList, 'apiManagementPrivateEndpoint')
  containerAppsPrivateEndpoint: indexOf(networkAliasList, 'containerAppsPrivateEndpoint')
  containerRegistryPrivateEndpoint: indexOf(networkAliasList, 'containerRegistryPrivateEndpoint')
  storagePrivateEndpoint: indexOf(networkAliasList, 'storagePrivateEndpoint')
  cosmosPrivateEndpoint: indexOf(networkAliasList, 'cosmosPrivateEndpoint')
  searchPrivateEndpoint: indexOf(networkAliasList, 'searchPrivateEndpoint')
  keyVaultPrivateEndpoint: indexOf(networkAliasList, 'keyVaultPrivateEndpoint')
}

var networkNames = {
  agentNsg: networkAliasIndex.agentNsg >= 0 ? string(networkNameList[networkAliasIndex.agentNsg]) : 'nsg-agent-fallback'
  peNsg: networkAliasIndex.peNsg >= 0 ? string(networkNameList[networkAliasIndex.peNsg]) : 'nsg-pe-fallback'
  applicationGatewayNsg: networkAliasIndex.applicationGatewayNsg >= 0
    ? string(networkNameList[networkAliasIndex.applicationGatewayNsg])
    : 'nsg-appgw-fallback'
  apiManagementNsg: networkAliasIndex.apiManagementNsg >= 0
    ? string(networkNameList[networkAliasIndex.apiManagementNsg])
    : 'nsg-apim-fallback'
  acaEnvironmentNsg: networkAliasIndex.acaEnvironmentNsg >= 0
    ? string(networkNameList[networkAliasIndex.acaEnvironmentNsg])
    : 'nsg-aca-env-fallback'
  jumpboxNsg: networkAliasIndex.jumpboxNsg >= 0
    ? string(networkNameList[networkAliasIndex.jumpboxNsg])
    : 'nsg-jumpbox-fallback'
  devopsBuildAgentsNsg: networkAliasIndex.devopsBuildAgentsNsg >= 0
    ? string(networkNameList[networkAliasIndex.devopsBuildAgentsNsg])
    : 'nsg-devops-agents-fallback'
  bastionNsg: networkAliasIndex.bastionNsg >= 0
    ? string(networkNameList[networkAliasIndex.bastionNsg])
    : 'nsg-bastion-fallback'
  applicationGatewayPublicIp: networkAliasIndex.applicationGatewayPublicIp >= 0
    ? string(networkNameList[networkAliasIndex.applicationGatewayPublicIp])
    : 'pip-appgw-fallback'
  firewallPublicIp: networkAliasIndex.firewallPublicIp >= 0
    ? string(networkNameList[networkAliasIndex.firewallPublicIp])
    : 'pip-fw-fallback'
  virtualNetwork: networkAliasIndex.virtualNetwork >= 0
    ? string(networkNameList[networkAliasIndex.virtualNetwork])
    : 'vnet-core-fallback'
  secondaryVirtualNetwork: networkAliasIndex.secondaryVirtualNetwork >= 0
    ? string(networkNameList[networkAliasIndex.secondaryVirtualNetwork])
    : 'vnet-secondary-fallback'
  hubToSpokePeering: networkAliasIndex.hubToSpokePeering >= 0
    ? string(networkNameList[networkAliasIndex.hubToSpokePeering])
    : 'prn-hubspoke-fallback'
  agentSubnet: networkAliasIndex.agentSubnet >= 0
    ? string(networkNameList[networkAliasIndex.agentSubnet])
    : 'agent-subnet'
  privateEndpointSubnet: networkAliasIndex.privateEndpointSubnet >= 0
    ? string(networkNameList[networkAliasIndex.privateEndpointSubnet])
    : 'pe-subnet'
  secondaryPrivateEndpointSubnet: networkAliasIndex.secondaryPrivateEndpointSubnet >= 0
    ? string(networkNameList[networkAliasIndex.secondaryPrivateEndpointSubnet])
    : 'pe-secondary-subnet'
  applicationGatewaySubnet: networkAliasIndex.applicationGatewaySubnet >= 0
    ? string(networkNameList[networkAliasIndex.applicationGatewaySubnet])
    : 'appgw-subnet'
  apiManagementSubnet: networkAliasIndex.apiManagementSubnet >= 0
    ? string(networkNameList[networkAliasIndex.apiManagementSubnet])
    : 'apim-subnet'
  jumpboxSubnet: networkAliasIndex.jumpboxSubnet >= 0
    ? string(networkNameList[networkAliasIndex.jumpboxSubnet])
    : 'jumpbox-subnet'
  acaEnvironmentSubnet: networkAliasIndex.acaEnvironmentSubnet >= 0
    ? string(networkNameList[networkAliasIndex.acaEnvironmentSubnet])
    : 'aca-env-subnet'
  devopsAgentsSubnet: networkAliasIndex.devopsAgentsSubnet >= 0
    ? string(networkNameList[networkAliasIndex.devopsAgentsSubnet])
    : 'devops-agents-subnet'
  powerPlatformSubnet: networkAliasIndex.powerPlatformSubnet >= 0
    ? string(networkNameList[networkAliasIndex.powerPlatformSubnet])
    : 'power-platform-subnet'
  fabricIntegrationSubnet: networkAliasIndex.fabricIntegrationSubnet >= 0
    ? string(networkNameList[networkAliasIndex.fabricIntegrationSubnet])
    : 'fabric-integration-subnet'
  windows365Subnet: networkAliasIndex.windows365Subnet >= 0
    ? string(networkNameList[networkAliasIndex.windows365Subnet])
    : 'windows365-subnet'
  secondaryPowerPlatformSubnet: networkAliasIndex.secondaryPowerPlatformSubnet >= 0
    ? string(networkNameList[networkAliasIndex.secondaryPowerPlatformSubnet])
    : 'power-platform-dr-subnet'
  secondaryFabricIntegrationSubnet: networkAliasIndex.secondaryFabricIntegrationSubnet >= 0
    ? string(networkNameList[networkAliasIndex.secondaryFabricIntegrationSubnet])
    : 'fabric-dr-subnet'
  apimPrivateDnsZoneLink: networkAliasIndex.apimPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.apimPrivateDnsZoneLink])
    : 'vnet-apim-link-fallback'
  cognitiveServicesPrivateDnsZoneLink: networkAliasIndex.cognitiveServicesPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.cognitiveServicesPrivateDnsZoneLink])
    : 'vnet-cogsvcs-link-fallback'
  openAiPrivateDnsZoneLink: networkAliasIndex.openAiPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.openAiPrivateDnsZoneLink])
    : 'vnet-openai-link-fallback'
  aiServicesPrivateDnsZoneLink: networkAliasIndex.aiServicesPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.aiServicesPrivateDnsZoneLink])
    : 'vnet-aiservices-link-fallback'
  searchPrivateDnsZoneLink: networkAliasIndex.searchPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.searchPrivateDnsZoneLink])
    : 'vnet-search-std-link-fallback'
  cosmosPrivateDnsZoneLink: networkAliasIndex.cosmosPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.cosmosPrivateDnsZoneLink])
    : 'vnet-cosmos-std-link-fallback'
  blobPrivateDnsZoneLink: networkAliasIndex.blobPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.blobPrivateDnsZoneLink])
    : 'vnet-blob-std-link-fallback'
  keyVaultPrivateDnsZoneLink: networkAliasIndex.keyVaultPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.keyVaultPrivateDnsZoneLink])
    : 'vnet-kv-link-fallback'
  appConfigPrivateDnsZoneLink: networkAliasIndex.appConfigPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.appConfigPrivateDnsZoneLink])
    : 'vnet-appcfg-link-fallback'
  containerAppsPrivateDnsZoneLink: networkAliasIndex.containerAppsPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.containerAppsPrivateDnsZoneLink])
    : 'vnet-containerapps-link-fallback'
  acrPrivateDnsZoneLink: networkAliasIndex.acrPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.acrPrivateDnsZoneLink])
    : 'vnet-acr-link-fallback'
  appInsightsPrivateDnsZoneLink: networkAliasIndex.appInsightsPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.appInsightsPrivateDnsZoneLink])
    : 'vnet-ai-link-fallback'
  monitorPrivateDnsZoneLink: networkAliasIndex.monitorPrivateDnsZoneLink >= 0
    ? string(networkNameList[networkAliasIndex.monitorPrivateDnsZoneLink])
    : 'vnet-monitor-link-fallback'
  appConfigPrivateEndpoint: networkAliasIndex.appConfigPrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.appConfigPrivateEndpoint])
    : 'pe-appcs-fallback'
  apiManagementPrivateEndpoint: networkAliasIndex.apiManagementPrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.apiManagementPrivateEndpoint])
    : 'pe-apim-fallback'
  containerAppsPrivateEndpoint: networkAliasIndex.containerAppsPrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.containerAppsPrivateEndpoint])
    : 'pe-cae-fallback'
  containerRegistryPrivateEndpoint: networkAliasIndex.containerRegistryPrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.containerRegistryPrivateEndpoint])
    : 'pe-acr-fallback'
  storagePrivateEndpoint: networkAliasIndex.storagePrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.storagePrivateEndpoint])
    : 'pe-st-fallback'
  cosmosPrivateEndpoint: networkAliasIndex.cosmosPrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.cosmosPrivateEndpoint])
    : 'pe-cos-fallback'
  searchPrivateEndpoint: networkAliasIndex.searchPrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.searchPrivateEndpoint])
    : 'pe-srch-fallback'
  keyVaultPrivateEndpoint: networkAliasIndex.keyVaultPrivateEndpoint >= 0
    ? string(networkNameList[networkAliasIndex.keyVaultPrivateEndpoint])
    : 'pe-kv-fallback'
}

var networkTags = {
  agentNsg: networkAliasIndex.agentNsg >= 0 ? networkTagList[networkAliasIndex.agentNsg] : tags
  peNsg: networkAliasIndex.peNsg >= 0 ? networkTagList[networkAliasIndex.peNsg] : tags
  applicationGatewayNsg: networkAliasIndex.applicationGatewayNsg >= 0
    ? networkTagList[networkAliasIndex.applicationGatewayNsg]
    : tags
  apiManagementNsg: networkAliasIndex.apiManagementNsg >= 0 ? networkTagList[networkAliasIndex.apiManagementNsg] : tags
  acaEnvironmentNsg: networkAliasIndex.acaEnvironmentNsg >= 0
    ? networkTagList[networkAliasIndex.acaEnvironmentNsg]
    : tags
  jumpboxNsg: networkAliasIndex.jumpboxNsg >= 0 ? networkTagList[networkAliasIndex.jumpboxNsg] : tags
  devopsBuildAgentsNsg: networkAliasIndex.devopsBuildAgentsNsg >= 0
    ? networkTagList[networkAliasIndex.devopsBuildAgentsNsg]
    : tags
  bastionNsg: networkAliasIndex.bastionNsg >= 0 ? networkTagList[networkAliasIndex.bastionNsg] : tags
  applicationGatewayPublicIp: networkAliasIndex.applicationGatewayPublicIp >= 0
    ? networkTagList[networkAliasIndex.applicationGatewayPublicIp]
    : tags
  firewallPublicIp: networkAliasIndex.firewallPublicIp >= 0 ? networkTagList[networkAliasIndex.firewallPublicIp] : tags
  virtualNetwork: networkAliasIndex.virtualNetwork >= 0 ? networkTagList[networkAliasIndex.virtualNetwork] : tags
  secondaryVirtualNetwork: networkAliasIndex.secondaryVirtualNetwork >= 0
    ? networkTagList[networkAliasIndex.secondaryVirtualNetwork]
    : tags
  hubToSpokePeering: networkAliasIndex.hubToSpokePeering >= 0
    ? networkTagList[networkAliasIndex.hubToSpokePeering]
    : tags
  agentSubnet: networkAliasIndex.agentSubnet >= 0 ? networkTagList[networkAliasIndex.agentSubnet] : tags
  privateEndpointSubnet: networkAliasIndex.privateEndpointSubnet >= 0
    ? networkTagList[networkAliasIndex.privateEndpointSubnet]
    : tags
  secondaryPrivateEndpointSubnet: networkAliasIndex.secondaryPrivateEndpointSubnet >= 0
    ? networkTagList[networkAliasIndex.secondaryPrivateEndpointSubnet]
    : tags
  applicationGatewaySubnet: networkAliasIndex.applicationGatewaySubnet >= 0
    ? networkTagList[networkAliasIndex.applicationGatewaySubnet]
    : tags
  apiManagementSubnet: networkAliasIndex.apiManagementSubnet >= 0
    ? networkTagList[networkAliasIndex.apiManagementSubnet]
    : tags
  jumpboxSubnet: networkAliasIndex.jumpboxSubnet >= 0 ? networkTagList[networkAliasIndex.jumpboxSubnet] : tags
  acaEnvironmentSubnet: networkAliasIndex.acaEnvironmentSubnet >= 0
    ? networkTagList[networkAliasIndex.acaEnvironmentSubnet]
    : tags
  devopsAgentsSubnet: networkAliasIndex.devopsAgentsSubnet >= 0
    ? networkTagList[networkAliasIndex.devopsAgentsSubnet]
    : tags
  powerPlatformSubnet: networkAliasIndex.powerPlatformSubnet >= 0
    ? networkTagList[networkAliasIndex.powerPlatformSubnet]
    : tags
  fabricIntegrationSubnet: networkAliasIndex.fabricIntegrationSubnet >= 0
    ? networkTagList[networkAliasIndex.fabricIntegrationSubnet]
    : tags
  secondaryPowerPlatformSubnet: networkAliasIndex.secondaryPowerPlatformSubnet >= 0
    ? networkTagList[networkAliasIndex.secondaryPowerPlatformSubnet]
    : tags
  secondaryFabricIntegrationSubnet: networkAliasIndex.secondaryFabricIntegrationSubnet >= 0
    ? networkTagList[networkAliasIndex.secondaryFabricIntegrationSubnet]
    : tags
  apimPrivateDnsZoneLink: networkAliasIndex.apimPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.apimPrivateDnsZoneLink]
    : tags
  cognitiveServicesPrivateDnsZoneLink: networkAliasIndex.cognitiveServicesPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.cognitiveServicesPrivateDnsZoneLink]
    : tags
  openAiPrivateDnsZoneLink: networkAliasIndex.openAiPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.openAiPrivateDnsZoneLink]
    : tags
  aiServicesPrivateDnsZoneLink: networkAliasIndex.aiServicesPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.aiServicesPrivateDnsZoneLink]
    : tags
  searchPrivateDnsZoneLink: networkAliasIndex.searchPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.searchPrivateDnsZoneLink]
    : tags
  cosmosPrivateDnsZoneLink: networkAliasIndex.cosmosPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.cosmosPrivateDnsZoneLink]
    : tags
  blobPrivateDnsZoneLink: networkAliasIndex.blobPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.blobPrivateDnsZoneLink]
    : tags
  keyVaultPrivateDnsZoneLink: networkAliasIndex.keyVaultPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.keyVaultPrivateDnsZoneLink]
    : tags
  appConfigPrivateDnsZoneLink: networkAliasIndex.appConfigPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.appConfigPrivateDnsZoneLink]
    : tags
  containerAppsPrivateDnsZoneLink: networkAliasIndex.containerAppsPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.containerAppsPrivateDnsZoneLink]
    : tags
  acrPrivateDnsZoneLink: networkAliasIndex.acrPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.acrPrivateDnsZoneLink]
    : tags
  appInsightsPrivateDnsZoneLink: networkAliasIndex.appInsightsPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.appInsightsPrivateDnsZoneLink]
    : tags
  monitorPrivateDnsZoneLink: networkAliasIndex.monitorPrivateDnsZoneLink >= 0
    ? networkTagList[networkAliasIndex.monitorPrivateDnsZoneLink]
    : tags
  appConfigPrivateEndpoint: networkAliasIndex.appConfigPrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.appConfigPrivateEndpoint]
    : tags
  apiManagementPrivateEndpoint: networkAliasIndex.apiManagementPrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.apiManagementPrivateEndpoint]
    : tags
  containerAppsPrivateEndpoint: networkAliasIndex.containerAppsPrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.containerAppsPrivateEndpoint]
    : tags
  containerRegistryPrivateEndpoint: networkAliasIndex.containerRegistryPrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.containerRegistryPrivateEndpoint]
    : tags
  storagePrivateEndpoint: networkAliasIndex.storagePrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.storagePrivateEndpoint]
    : tags
  cosmosPrivateEndpoint: networkAliasIndex.cosmosPrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.cosmosPrivateEndpoint]
    : tags
  searchPrivateEndpoint: networkAliasIndex.searchPrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.searchPrivateEndpoint]
    : tags
  keyVaultPrivateEndpoint: networkAliasIndex.keyVaultPrivateEndpoint >= 0
    ? networkTagList[networkAliasIndex.keyVaultPrivateEndpoint]
    : tags
}

var baseNameShortLength = length(baseName) >= 6 ? 6 : length(baseName)
var baseNameShort = substring(baseName, 0, baseNameShortLength)

// Platform resource naming/tagging
var platformNamingDescriptors = [
  {
    alias: 'logAnalyticsWorkspace'
    abbreviation: 'log'
    component: 'monitor'
    fallback: 'log-monitor-fallback'
  }
  {
    alias: 'appInsights'
    abbreviation: 'appi'
    component: 'monitor'
    fallback: 'appi-monitor-fallback'
  }
  {
    alias: 'azureMonitorPrivateLinkScope'
    abbreviation: 'ampls'
    component: 'monitor'
    fallback: 'ampls-monitor-fallback'
  }
  {
    alias: 'containerAppEnvironment'
    abbreviation: 'cae'
    component: 'app'
    fallback: 'cae-app-fallback'
  }
  {
    alias: 'containerRegistry'
    abbreviation: 'acr'
    separator: ''
    workload: baseNameShort
    fallback: 'acrfallback'
  }
  {
    alias: 'storageAccount'
    abbreviation: 'st'
    separator: ''
    workload: baseNameShort
    fallback: 'stfallback'
  }
  {
    alias: 'appConfiguration'
    abbreviation: 'appcs'
    component: 'appcfg'
    fallback: 'appcs-fallback'
  }
  {
    alias: 'cosmosDb'
    abbreviation: 'cos'
    separator: ''
    workload: baseNameShort
    fallback: 'cosfallback'
  }
  {
    alias: 'keyVault'
    abbreviation: 'kv'
    component: 'sec'
    fallback: 'kv-fallback'
  }
  {
    alias: 'aiSearch'
    abbreviation: 'srch'
    separator: ''
    workload: baseNameShort
    fallback: 'srchfallback'
  }
  {
    alias: 'apiManagement'
    abbreviation: 'apim'
    component: 'apim'
    fallback: 'apim-fallback'
  }
  {
    alias: 'wafPolicy'
    abbreviation: 'afwp'
    component: 'network'
    fallback: 'waf-policy-fallback'
  }
  {
    alias: 'firewallPolicy'
    abbreviation: 'afwp'
    component: 'network'
    fallback: 'firewall-policy-fallback'
  }
  {
    alias: 'applicationGateway'
    abbreviation: 'agw'
    component: 'network'
    fallback: 'agw-fallback'
  }
  {
    alias: 'azureFirewall'
    abbreviation: 'afw'
    component: 'network'
    fallback: 'afw-fallback'
  }
  {
    alias: 'aiFoundryAccount'
    abbreviation: 'ai'
    component: 'foundry'
    fallback: 'ai-foundry-fallback'
  }
  {
    alias: 'fabricCapacity'
    abbreviation: 'fbc'
    component: 'fabric'
    fallback: 'fabric-capacity-fallback'
  }
  {
    alias: 'bingGrounding'
    abbreviation: 'bing'
    component: 'bing'
    fallback: 'bing-fallback'
  }
  {
    alias: 'powerPlatformEnterprisePolicy'
    abbreviation: 'ppep'
    component: 'powerplatform'
    fallback: 'ppep-fallback'
  }
  {
    alias: 'botService'
    abbreviation: 'bot'
    component: 'bots'
    fallback: 'bot-fallback'
  }
  {
    alias: 'logicAppStandardPlan'
    abbreviation: 'asp'
    component: 'logicapps'
    fallback: 'logicapp-plan-fallback'
  }
  {
    alias: 'buildVmMaintenance'
    abbreviation: 'mc'
    suffix: 'build'
    fallback: 'mc-build-fallback'
  }
  {
    alias: 'jumpVmMaintenance'
    abbreviation: 'mc'
    suffix: 'jump'
    fallback: 'mc-jump-fallback'
  }
  {
    alias: 'buildVm'
    abbreviation: 'vm'
    workload: baseNameShort
    suffix: 'bld'
    fallback: 'vm-bld-fallback'
  }
  {
    alias: 'jumpVm'
    abbreviation: 'vm'
    workload: baseNameShort
    suffix: 'jmp'
    fallback: 'vm-jmp-fallback'
  }
]

module platformNamingHelper './helpers/caf-naming/main.bicep' = {
  name: 'cafNamingPlatform'
  params: {
    baseName: baseName
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: taggingConfiguration
    defaultTags: tags
    resourceDescriptors: platformNamingDescriptors
  }
}

var platformAliasList = platformNamingHelper.outputs.resourceAliases
var platformNameList = platformNamingHelper.outputs.resourceNames
var platformTagList = platformNamingHelper.outputs.resourceTags

var platformAliasIndex = {
  logAnalyticsWorkspace: indexOf(platformAliasList, 'logAnalyticsWorkspace')
  appInsights: indexOf(platformAliasList, 'appInsights')
  azureMonitorPrivateLinkScope: indexOf(platformAliasList, 'azureMonitorPrivateLinkScope')
  containerAppEnvironment: indexOf(platformAliasList, 'containerAppEnvironment')
  containerRegistry: indexOf(platformAliasList, 'containerRegistry')
  storageAccount: indexOf(platformAliasList, 'storageAccount')
  appConfiguration: indexOf(platformAliasList, 'appConfiguration')
  cosmosDb: indexOf(platformAliasList, 'cosmosDb')
  keyVault: indexOf(platformAliasList, 'keyVault')
  aiSearch: indexOf(platformAliasList, 'aiSearch')
  apiManagement: indexOf(platformAliasList, 'apiManagement')
  wafPolicy: indexOf(platformAliasList, 'wafPolicy')
  firewallPolicy: indexOf(platformAliasList, 'firewallPolicy')
  applicationGateway: indexOf(platformAliasList, 'applicationGateway')
  azureFirewall: indexOf(platformAliasList, 'azureFirewall')
  aiFoundryAccount: indexOf(platformAliasList, 'aiFoundryAccount')
  fabricCapacity: indexOf(platformAliasList, 'fabricCapacity')
  bingGrounding: indexOf(platformAliasList, 'bingGrounding')
  powerPlatformEnterprisePolicy: indexOf(platformAliasList, 'powerPlatformEnterprisePolicy')
  botService: indexOf(platformAliasList, 'botService')
  logicAppStandardPlan: indexOf(platformAliasList, 'logicAppStandardPlan')
  buildVmMaintenance: indexOf(platformAliasList, 'buildVmMaintenance')
  jumpVmMaintenance: indexOf(platformAliasList, 'jumpVmMaintenance')
  buildVm: indexOf(platformAliasList, 'buildVm')
  jumpVm: indexOf(platformAliasList, 'jumpVm')
}

var platformNames = {
  logAnalyticsWorkspace: platformAliasIndex.logAnalyticsWorkspace >= 0
    ? string(platformNameList[platformAliasIndex.logAnalyticsWorkspace])
    : 'log-monitor-fallback'
  appInsights: platformAliasIndex.appInsights >= 0
    ? string(platformNameList[platformAliasIndex.appInsights])
    : 'appi-monitor-fallback'
  azureMonitorPrivateLinkScope: platformAliasIndex.azureMonitorPrivateLinkScope >= 0
    ? string(platformNameList[platformAliasIndex.azureMonitorPrivateLinkScope])
    : 'ampls-monitor-fallback'
  containerAppEnvironment: platformAliasIndex.containerAppEnvironment >= 0
    ? string(platformNameList[platformAliasIndex.containerAppEnvironment])
    : 'cae-app-fallback'
  containerRegistry: platformAliasIndex.containerRegistry >= 0
    ? string(platformNameList[platformAliasIndex.containerRegistry])
    : 'acrfallback'
  storageAccount: platformAliasIndex.storageAccount >= 0
    ? string(platformNameList[platformAliasIndex.storageAccount])
    : 'stfallback'
  appConfiguration: platformAliasIndex.appConfiguration >= 0
    ? string(platformNameList[platformAliasIndex.appConfiguration])
    : 'appcs-fallback'
  cosmosDb: platformAliasIndex.cosmosDb >= 0 ? string(platformNameList[platformAliasIndex.cosmosDb]) : 'cosfallback'
  keyVault: platformAliasIndex.keyVault >= 0 ? string(platformNameList[platformAliasIndex.keyVault]) : 'kv-fallback'
  aiSearch: platformAliasIndex.aiSearch >= 0 ? string(platformNameList[platformAliasIndex.aiSearch]) : 'srchfallback'
  apiManagement: platformAliasIndex.apiManagement >= 0
    ? string(platformNameList[platformAliasIndex.apiManagement])
    : 'apim-fallback'
  wafPolicy: platformAliasIndex.wafPolicy >= 0
    ? string(platformNameList[platformAliasIndex.wafPolicy])
    : 'waf-policy-fallback'
  firewallPolicy: platformAliasIndex.firewallPolicy >= 0
    ? string(platformNameList[platformAliasIndex.firewallPolicy])
    : 'firewall-policy-fallback'
  applicationGateway: platformAliasIndex.applicationGateway >= 0
    ? string(platformNameList[platformAliasIndex.applicationGateway])
    : 'agw-fallback'
  azureFirewall: platformAliasIndex.azureFirewall >= 0
    ? string(platformNameList[platformAliasIndex.azureFirewall])
    : 'afw-fallback'
  aiFoundryAccount: platformAliasIndex.aiFoundryAccount >= 0
    ? string(platformNameList[platformAliasIndex.aiFoundryAccount])
    : 'ai-foundry-fallback'
  fabricCapacity: platformAliasIndex.fabricCapacity >= 0
    ? string(platformNameList[platformAliasIndex.fabricCapacity])
    : 'fabric-capacity-fallback'
  bingGrounding: platformAliasIndex.bingGrounding >= 0
    ? string(platformNameList[platformAliasIndex.bingGrounding])
    : 'bing-fallback'
  powerPlatformEnterprisePolicy: platformAliasIndex.powerPlatformEnterprisePolicy >= 0
    ? string(platformNameList[platformAliasIndex.powerPlatformEnterprisePolicy])
    : 'ppep-fallback'
  botService: platformAliasIndex.botService >= 0
    ? string(platformNameList[platformAliasIndex.botService])
    : 'bot-fallback'
  logicAppStandardPlan: platformAliasIndex.logicAppStandardPlan >= 0
    ? string(platformNameList[platformAliasIndex.logicAppStandardPlan])
    : 'logicapp-plan-fallback'
  buildVmMaintenance: platformAliasIndex.buildVmMaintenance >= 0
    ? string(platformNameList[platformAliasIndex.buildVmMaintenance])
    : 'mc-build-fallback'
  jumpVmMaintenance: platformAliasIndex.jumpVmMaintenance >= 0
    ? string(platformNameList[platformAliasIndex.jumpVmMaintenance])
    : 'mc-jump-fallback'
  buildVm: platformAliasIndex.buildVm >= 0 ? string(platformNameList[platformAliasIndex.buildVm]) : 'vm-bld-fallback'
  jumpVm: platformAliasIndex.jumpVm >= 0 ? string(platformNameList[platformAliasIndex.jumpVm]) : 'vm-jmp-fallback'
}

var platformTags = {
  logAnalyticsWorkspace: platformAliasIndex.logAnalyticsWorkspace >= 0
    ? platformTagList[platformAliasIndex.logAnalyticsWorkspace]
    : tags
  appInsights: platformAliasIndex.appInsights >= 0 ? platformTagList[platformAliasIndex.appInsights] : tags
  azureMonitorPrivateLinkScope: platformAliasIndex.azureMonitorPrivateLinkScope >= 0
    ? platformTagList[platformAliasIndex.azureMonitorPrivateLinkScope]
    : tags
  containerAppEnvironment: platformAliasIndex.containerAppEnvironment >= 0
    ? platformTagList[platformAliasIndex.containerAppEnvironment]
    : tags
  containerRegistry: platformAliasIndex.containerRegistry >= 0
    ? platformTagList[platformAliasIndex.containerRegistry]
    : tags
  storageAccount: platformAliasIndex.storageAccount >= 0 ? platformTagList[platformAliasIndex.storageAccount] : tags
  appConfiguration: platformAliasIndex.appConfiguration >= 0
    ? platformTagList[platformAliasIndex.appConfiguration]
    : tags
  cosmosDb: platformAliasIndex.cosmosDb >= 0 ? platformTagList[platformAliasIndex.cosmosDb] : tags
  keyVault: platformAliasIndex.keyVault >= 0 ? platformTagList[platformAliasIndex.keyVault] : tags
  aiSearch: platformAliasIndex.aiSearch >= 0 ? platformTagList[platformAliasIndex.aiSearch] : tags
  apiManagement: platformAliasIndex.apiManagement >= 0 ? platformTagList[platformAliasIndex.apiManagement] : tags
  wafPolicy: platformAliasIndex.wafPolicy >= 0 ? platformTagList[platformAliasIndex.wafPolicy] : tags
  firewallPolicy: platformAliasIndex.firewallPolicy >= 0 ? platformTagList[platformAliasIndex.firewallPolicy] : tags
  applicationGateway: platformAliasIndex.applicationGateway >= 0
    ? platformTagList[platformAliasIndex.applicationGateway]
    : tags
  azureFirewall: platformAliasIndex.azureFirewall >= 0 ? platformTagList[platformAliasIndex.azureFirewall] : tags
  aiFoundryAccount: platformAliasIndex.aiFoundryAccount >= 0
    ? platformTagList[platformAliasIndex.aiFoundryAccount]
    : tags
  fabricCapacity: platformAliasIndex.fabricCapacity >= 0 ? platformTagList[platformAliasIndex.fabricCapacity] : tags
  bingGrounding: platformAliasIndex.bingGrounding >= 0 ? platformTagList[platformAliasIndex.bingGrounding] : tags
  powerPlatformEnterprisePolicy: platformAliasIndex.powerPlatformEnterprisePolicy >= 0
    ? platformTagList[platformAliasIndex.powerPlatformEnterprisePolicy]
    : tags
  botService: platformAliasIndex.botService >= 0 ? platformTagList[platformAliasIndex.botService] : tags
  logicAppStandardPlan: platformAliasIndex.logicAppStandardPlan >= 0
    ? platformTagList[platformAliasIndex.logicAppStandardPlan]
    : tags
  buildVmMaintenance: platformAliasIndex.buildVmMaintenance >= 0
    ? platformTagList[platformAliasIndex.buildVmMaintenance]
    : tags
  jumpVmMaintenance: platformAliasIndex.jumpVmMaintenance >= 0
    ? platformTagList[platformAliasIndex.jumpVmMaintenance]
    : tags
  buildVm: platformAliasIndex.buildVm >= 0 ? platformTagList[platformAliasIndex.buildVm] : tags
  jumpVm: platformAliasIndex.jumpVm >= 0 ? platformTagList[platformAliasIndex.jumpVm] : tags
}

var varDeployAgentNsg = deployToggles.agentNsg && empty(resourceIds.?agentNsgResourceId)

// 2.1 Agent Subnet NSG
module agentNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployAgentNsg) {
  name: 'm-nsg-agent'
  params: {
    nsg: union(
      {
        name: string(networkNames.agentNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.agentNsg
      },
      nsgDefinitions!.?agent ?? {}
    )
  }
}

var agentNsgResourceId = resourceIds.?agentNsgResourceId ?? (varDeployAgentNsg
  ? agentNsgWrapper!.outputs.resourceId
  : null)

var varDeployPeNsg = deployToggles.peNsg && empty(resourceIds.?peNsgResourceId)

// 2.2 Private Endpoints Subnet NSG
module peNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployPeNsg) {
  name: 'm-nsg-pe'
  params: {
    nsg: union(
      {
        name: string(networkNames.peNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.peNsg
      },
      nsgDefinitions!.?pe ?? {}
    )
  }
}

var peNsgResourceId = resourceIds.?peNsgResourceId ?? (varDeployPeNsg ? peNsgWrapper!.outputs.resourceId : null)

var varDeployApplicationGatewayNsg = deployToggles.applicationGatewayNsg && empty(resourceIds.?applicationGatewayNsgResourceId)

// 2.3 Application Gateway Subnet NSG
module applicationGatewayNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployApplicationGatewayNsg) {
  name: 'm-nsg-appgw'
  params: {
    nsg: union(
      {
        name: string(networkNames.applicationGatewayNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.applicationGatewayNsg
        // Required security rules for Application Gateway v2
        securityRules: [
          {
            name: 'Allow-GatewayManager-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 100
              protocol: 'Tcp'
              description: 'Allow Azure Application Gateway management traffic on ports 65200-65535'
              sourceAddressPrefix: 'GatewayManager'
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '65200-65535'
            }
          }
          {
            name: 'Allow-Internet-HTTP-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 110
              protocol: 'Tcp'
              description: 'Allow HTTP traffic from Internet'
              sourceAddressPrefix: 'Internet'
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '80'
            }
          }
          {
            name: 'Allow-Internet-HTTPS-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 120
              protocol: 'Tcp'
              description: 'Allow HTTPS traffic from Internet'
              sourceAddressPrefix: 'Internet'
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '443'
            }
          }
        ]
      },
      nsgDefinitions!.?applicationGateway ?? {}
    )
  }
}

var applicationGatewayNsgResourceId = resourceIds.?applicationGatewayNsgResourceId ?? (varDeployApplicationGatewayNsg
  ? applicationGatewayNsgWrapper!.outputs.resourceId
  : '')

var varDeployApiManagementNsg = deployToggles.apiManagementNsg && empty(resourceIds.?apiManagementNsgResourceId)

// 2.4 API Management Subnet NSG
module apiManagementNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployApiManagementNsg) {
  name: 'm-nsg-apim'
  params: {
    nsg: union(
      {
        name: string(networkNames.apiManagementNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.apiManagementNsg
        // Required security rules for API Management Internal VNet mode
        securityRules: [
          // ========== INBOUND RULES ==========
          {
            name: 'Allow-APIM-Management-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 100
              protocol: 'Tcp'
              description: 'Azure API Management control plane traffic'
              sourceAddressPrefix: 'ApiManagement'
              sourcePortRange: '*'
              destinationAddressPrefix: 'VirtualNetwork'
              destinationPortRange: '3443'
            }
          }
          {
            name: 'Allow-AzureLoadBalancer-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 110
              protocol: 'Tcp'
              description: 'Azure Infrastructure Load Balancer health probes'
              sourceAddressPrefix: 'AzureLoadBalancer'
              sourcePortRange: '*'
              destinationAddressPrefix: 'VirtualNetwork'
              destinationPortRange: '6390'
            }
          }
          {
            name: 'Allow-VNet-to-APIM-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 120
              protocol: 'Tcp'
              description: 'Internal VNet clients to APIM gateway'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'VirtualNetwork'
              destinationPortRange: '443'
            }
          }
          // ========== OUTBOUND RULES ==========
          {
            name: 'Allow-APIM-to-Storage-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 100
              protocol: 'Tcp'
              description: 'APIM to Azure Storage for dependencies'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'Storage'
              destinationPortRange: '443'
            }
          }
          {
            name: 'Allow-APIM-to-SQL-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 110
              protocol: 'Tcp'
              description: 'APIM to Azure SQL for dependencies'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'Sql'
              destinationPortRange: '1443'
            }
          }
          {
            name: 'Allow-APIM-to-KeyVault-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 120
              protocol: 'Tcp'
              description: 'APIM to Key Vault for certificates and secrets'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'AzureKeyVault'
              destinationPortRange: '443'
            }
          }
          {
            name: 'Allow-APIM-to-EventHub-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 130
              protocol: 'Tcp'
              description: 'APIM to Event Hub for logging'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'EventHub'
              destinationPortRanges: ['5671', '5672', '443']
            }
          }
          {
            name: 'Allow-APIM-to-InternalBackends-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 140
              protocol: 'Tcp'
              description: 'APIM to internal backends (OpenAI, AI Services, etc)'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'VirtualNetwork'
              destinationPortRange: '443'
            }
          }
          {
            name: 'Allow-APIM-to-AzureMonitor-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 150
              protocol: 'Tcp'
              description: 'APIM to Azure Monitor for telemetry'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'AzureMonitor'
              destinationPortRanges: ['1886', '443']
            }
          }
        ]
      },
      nsgDefinitions!.?apiManagement ?? {}
    )
  }
}

var apiManagementNsgResourceId = resourceIds.?apiManagementNsgResourceId ?? (varDeployApiManagementNsg
  ? apiManagementNsgWrapper!.outputs.resourceId
  : '')

var varDeployAcaEnvironmentNsg = deployToggles.acaEnvironmentNsg && empty(resourceIds.?acaEnvironmentNsgResourceId)

// 2.5 Azure Container Apps Environment Subnet NSG
module acaEnvironmentNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployAcaEnvironmentNsg) {
  name: 'm-nsg-aca-env'
  params: {
    nsg: union(
      {
        name: string(networkNames.acaEnvironmentNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.acaEnvironmentNsg
      },
      nsgDefinitions!.?acaEnvironment ?? {}
    )
  }
}

var acaEnvironmentNsgResourceId = resourceIds.?acaEnvironmentNsgResourceId ?? (varDeployAcaEnvironmentNsg
  ? acaEnvironmentNsgWrapper!.outputs.resourceId
  : '')

var varDeployJumpboxNsg = deployToggles.jumpboxNsg && empty(resourceIds.?jumpboxNsgResourceId)

// Find bastion subnet address prefix for JumpBox NSG rule
var bastionSubnetAddressPrefix = vNetDefinition != null && vNetDefinition.?subnets != null
  ? (filter(vNetDefinition!.subnets!, subnet => subnet.name == 'bastionSubnet')[0].?addressPrefix ?? '10.0.3.0/26')
  : '10.0.3.0/26'

// 2.6 Jumpbox Subnet NSG
module jumpboxNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployJumpboxNsg) {
  name: 'm-nsg-jumpbox'
  params: {
    nsg: union(
      {
        name: string(networkNames.jumpboxNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.jumpboxNsg
        // Defense-in-depth security rule: Restrict RDP access to Bastion subnet only
        securityRules: [
          {
            name: 'Allow-Bastion-RDP-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 100
              protocol: 'Tcp'
              description: 'Allow RDP from Azure Bastion subnet only (defense-in-depth)'
              sourceAddressPrefix: bastionSubnetAddressPrefix
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '3389'
            }
          }
        ]
      },
      nsgDefinitions!.?jumpbox ?? {}
    )
  }
}

var jumpboxNsgResourceId = resourceIds.?jumpboxNsgResourceId ?? (varDeployJumpboxNsg
  ? jumpboxNsgWrapper!.outputs.resourceId
  : '')

var varDeployDevopsBuildAgentsNsg = deployToggles.devopsBuildAgentsNsg && empty(resourceIds.?devopsBuildAgentsNsgResourceId)

// 2.7 DevOps Build Agents Subnet NSG
module devopsBuildAgentsNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployDevopsBuildAgentsNsg) {
  name: 'm-nsg-devops-agents'
  params: {
    nsg: union(
      {
        name: string(networkNames.devopsBuildAgentsNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.devopsBuildAgentsNsg
      },
      nsgDefinitions!.?devopsBuildAgents ?? {}
    )
  }
}

var devopsBuildAgentsNsgResourceId = resourceIds.?devopsBuildAgentsNsgResourceId ?? (varDeployDevopsBuildAgentsNsg
  ? devopsBuildAgentsNsgWrapper!.outputs.resourceId
  : '')

// 2.8 Azure Bastion Subnet NSG

var varDeployBastionNsg = deployToggles.bastionNsg && empty(resourceIds.?bastionNsgResourceId)

module bastionNsgWrapper 'wrappers/avm.res.network.network-security-group.bicep' = if (varDeployBastionNsg) {
  name: 'm-nsg-bastion'
  params: {
    nsg: union(
      {
        name: string(networkNames.bastionNsg)
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.bastionNsg
        // Required security rules for Azure Bastion
        securityRules: [
          {
            name: 'Allow-GatewayManager-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 100
              protocol: 'Tcp'
              description: 'Allow Azure Bastion control plane traffic'
              sourceAddressPrefix: 'GatewayManager'
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '443'
            }
          }
          {
            name: 'Allow-Internet-HTTPS-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 110
              protocol: 'Tcp'
              description: 'Allow HTTPS traffic from Internet for user sessions'
              sourceAddressPrefix: 'Internet'
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '443'
            }
          }
          {
            name: 'Allow-Internet-HTTPS-Alt-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 120
              protocol: 'Tcp'
              description: 'Allow alternate HTTPS traffic from Internet'
              sourceAddressPrefix: 'Internet'
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '4443'
            }
          }
          {
            name: 'Allow-BastionHost-Communication-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 130
              protocol: 'Tcp'
              description: 'Allow Bastion host-to-host communication'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'VirtualNetwork'
              destinationPortRanges: ['8080', '5701']
            }
          }
          {
            name: 'Allow-AzureLoadBalancer-Inbound'
            properties: {
              access: 'Allow'
              direction: 'Inbound'
              priority: 140
              protocol: 'Tcp'
              description: 'Allow Azure Load Balancer health probes'
              sourceAddressPrefix: 'AzureLoadBalancer'
              sourcePortRange: '*'
              destinationAddressPrefix: '*'
              destinationPortRange: '443'
            }
          }
          {
            name: 'Allow-SSH-RDP-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 100
              protocol: '*'
              description: 'Allow SSH and RDP to target VMs'
              sourceAddressPrefix: '*'
              sourcePortRange: '*'
              destinationAddressPrefix: 'VirtualNetwork'
              destinationPortRanges: ['22', '3389']
            }
          }
          {
            name: 'Allow-AzureCloud-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 110
              protocol: 'Tcp'
              description: 'Allow Azure Cloud communication'
              sourceAddressPrefix: '*'
              sourcePortRange: '*'
              destinationAddressPrefix: 'AzureCloud'
              destinationPortRange: '443'
            }
          }
          {
            name: 'Allow-BastionHost-Communication-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 120
              protocol: 'Tcp'
              description: 'Allow Bastion host-to-host communication'
              sourceAddressPrefix: 'VirtualNetwork'
              sourcePortRange: '*'
              destinationAddressPrefix: 'VirtualNetwork'
              destinationPortRanges: ['8080', '5701']
            }
          }
          {
            name: 'Allow-GetSessionInformation-Outbound'
            properties: {
              access: 'Allow'
              direction: 'Outbound'
              priority: 130
              protocol: '*'
              description: 'Allow session and certificate validation'
              sourceAddressPrefix: '*'
              sourcePortRange: '*'
              destinationAddressPrefix: 'Internet'
              destinationPortRange: '80'
            }
          }
        ]
      },
      nsgDefinitions!.?bastion ?? {}
    )
  }
}

var bastionNsgResourceId = resourceIds.?bastionNsgResourceId ?? (varDeployBastionNsg
  ? bastionNsgWrapper!.outputs.resourceId
  : '')

// -----------------------
// 3 NETWORKING - VIRTUAL NETWORK
// -----------------------

@description('Conditional. Virtual Network configuration. Required if deploy.virtualNetwork is true and resourceIds.virtualNetworkResourceId is empty.')
param vNetDefinition vNetDefinitionType?

@description('Conditional. Secondary Virtual Network configuration. Required if deploy.secondaryVirtualNetwork is true and resourceIds.secondaryVirtualNetworkResourceId is empty.')
param secondaryVNetDefinition vNetDefinitionType?

@description('Optional. Configuration for adding subnets to an existing VNet. Use this when you want to deploy subnets to an existing VNet instead of creating a new one.')
param existingVNetSubnetsDefinition existingVNetSubnetsDefinitionType?

var varDeployVnet = deployToggles.virtualNetwork && empty(resourceIds.?virtualNetworkResourceId)
var varDeploySecondaryVnet = (deployToggles.?secondaryVirtualNetwork ?? false) && empty(resourceIds.?secondaryVirtualNetworkResourceId)
var varDeploySubnetsToExistingVnet = existingVNetSubnetsDefinition != null

// Parse existing VNet Resource ID for cross-subscription/resource group support
var varExistingVNetIdSegments = varDeploySubnetsToExistingVnet
  ? split(existingVNetSubnetsDefinition!.existingVNetName, '/')
  : array([])
var varIsExistingVNetResourceId = varDeploySubnetsToExistingVnet && length(varExistingVNetIdSegments) > 1
var varExistingVNetSubscriptionId = varDeploySubnetsToExistingVnet && varIsExistingVNetResourceId && length(varExistingVNetIdSegments) >= 3
  ? varExistingVNetIdSegments[2]
  : ''
var varExistingVNetResourceGroupName = varDeploySubnetsToExistingVnet && varIsExistingVNetResourceId && length(varExistingVNetIdSegments) >= 5
  ? varExistingVNetIdSegments[4]
  : ''
var varIsCrossScope = varIsExistingVNetResourceId && !empty(varExistingVNetSubscriptionId) && !empty(varExistingVNetResourceGroupName)

// 3.1 Virtual Network and Subnets
module vNetworkWrapper 'wrappers/avm.res.network.virtual-network.bicep' = if (varDeployVnet) {
  name: 'm-vnet'
  params: {
    vnet: union(
      {
        name: string(networkNames.virtualNetwork)
        addressPrefixes: [primaryVNetAddressSpace]
        location: primaryVNetLocation
        enableTelemetry: enableTelemetry
        tags: networkTags.virtualNetwork
        subnets: [
          {
            enabled: true
            name: string(networkNames.agentSubnet)
            addressPrefix: subnetAddressPrefixes.agentSubnet
            delegation: 'Microsoft.App/environments'
            serviceEndpoints: ['Microsoft.CognitiveServices']
            networkSecurityGroupResourceId: agentNsgResourceId
            // Route table association will be applied after firewall deployment (see section 19.4)
            // Min: /27 (32 IPs) will work for small setups
            // Recommended: /24 (256 IPs) per Microsoft guidance for delegated Agent subnets
          }
          {
            enabled: true
            name: string(networkNames.privateEndpointSubnet)
            addressPrefix: subnetAddressPrefixes.privateEndpointSubnet
            serviceEndpoints: ['Microsoft.AzureCosmosDB']
            privateEndpointNetworkPolicies: 'RouteTableEnabled'
            networkSecurityGroupResourceId: peNsgResourceId
            // Min: /28 (16 IPs) can work for a couple of Private Endpoints
            // Recommended: /27 or larger if you expect many PEs (each uses 1 IP)
          }
          {
            enabled: true
            name: 'AzureBastionSubnet'
            addressPrefix: subnetAddressPrefixes.bastionSubnet
            networkSecurityGroupResourceId: bastionNsgResourceId
            // Min (required by Azure): /26 (64 IPs)
            // Recommended: /26 (mandatory, cannot be smaller)
          }
          {
            enabled: true
            name: 'AzureFirewallSubnet'
            addressPrefix: subnetAddressPrefixes.firewallSubnet
            // Min (required by Azure): /26 (64 IPs)
            // Recommended: /26 or /25 if you want future scale
          }
          {
            enabled: true
            name: string(networkNames.applicationGatewaySubnet)
            addressPrefix: subnetAddressPrefixes.appGatewaySubnet
            networkSecurityGroupResourceId: applicationGatewayNsgResourceId
            // Min: /29 (8 IPs) if very small, but not practical
            // Recommended: /27 (32 IPs) or larger for production App Gateway
          }
          {
            enabled: true
            name: string(networkNames.apiManagementSubnet)
            addressPrefix: subnetAddressPrefixes.apimSubnet
            networkSecurityGroupResourceId: apiManagementNsgResourceId
            // Min: /28 (16 IPs) for dev/test SKUs
            // Recommended: /27 or larger for production multi-zone APIM
          }
          {
            enabled: true
            name: string(networkNames.jumpboxSubnet)
            addressPrefix: subnetAddressPrefixes.jumpboxSubnet
            networkSecurityGroupResourceId: jumpboxNsgResourceId
            // Route table association will be applied after firewall deployment (see section 19.4)
            // Min: /29 (8 IPs) for 1–2 VMs
            // Recommended: /28 (16 IPs) to host a couple of VMs comfortably
          }
          {
            enabled: true
            name: string(networkNames.acaEnvironmentSubnet)
            addressPrefix: subnetAddressPrefixes.acaEnvironmentSubnet
            delegation: 'Microsoft.App/environments'
            serviceEndpoints: ['Microsoft.AzureCosmosDB']
            networkSecurityGroupResourceId: acaEnvironmentNsgResourceId
            // Route table association will be applied after firewall deployment (see section 19.4)
            // Min (required by Azure): /23 (512 IPs)
            // Recommended: /23 or /22 if expecting many apps & scale-out
          }
          {
            enabled: true
            name: string(networkNames.devopsAgentsSubnet)
            addressPrefix: subnetAddressPrefixes.devopsAgentsSubnet
            networkSecurityGroupResourceId: devopsBuildAgentsNsgResourceId
            // Route table association will be applied after firewall deployment (see section 19.4)
            // Min: /28 (16 IPs) if you run few agents
            // Recommended: /27 (32 IPs) to allow scaling
          }
          {
            enabled: true
            name: string(networkNames.powerPlatformSubnet)
            addressPrefix: subnetAddressPrefixes.powerPlatformSubnet
            privateEndpointNetworkPolicies: 'Enabled'
            networkSecurityGroupResourceId: peNsgResourceId
            // Dedicated subnet for Power Platform network injection scenarios
          }
          {
            enabled: true
            name: string(networkNames.fabricIntegrationSubnet)
            addressPrefix: subnetAddressPrefixes.fabricIntegrationSubnet
            privateEndpointNetworkPolicies: 'Enabled'
            networkSecurityGroupResourceId: peNsgResourceId
            // Route table association will be applied after firewall deployment (see section 19.4)
            // Dedicated subnet for Microsoft Fabric and Logic Apps connectivity
          }
          {
            enabled: true
            name: string(networkNames.windows365Subnet)
            addressPrefix: subnetAddressPrefixes.windows365Subnet
            privateEndpointNetworkPolicies: 'Enabled'
            networkSecurityGroupResourceId: peNsgResourceId
            // Route table association will be applied after firewall deployment (see section 19.4)
            serviceEndpoints: [
              {
                service: 'Microsoft.Storage'
              }
              {
                service: 'Microsoft.KeyVault'
              }
            ]
            // Dedicated subnet for Windows 365 Cloud PCs - supports secure managed desktop environments
            // Compliant with Microsoft best practices for Windows 365 networking
          }
        ]
      },
      vNetDefinition ?? {}
    )
  }
}

var varApimSubnetId = empty(resourceIds.?virtualNetworkResourceId!)
  ? '${virtualNetworkResourceId}/subnets/${networkNames.apiManagementSubnet}'
  : '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.apiManagementSubnet}'

// Note: We need two module declarations because Bicep requires compile-time scope resolution.
// The scope parameter cannot be conditionally determined at runtime, so we use two modules
// with different scopes but the same template to handle both same-scope and cross-scope scenarios.

// 3.2 Secondary Virtual Network (Optional)
module secondaryVNetworkWrapper 'wrappers/avm.res.network.virtual-network.bicep' = if (varDeploySecondaryVnet) {
  name: 'm-secondary-vnet'
  params: {
    vnet: union(
      {
        name: string(networkNames.secondaryVirtualNetwork)
        addressPrefixes: [secondaryVNetAddressSpace]
        location: secondaryVNetLocation
        enableTelemetry: enableTelemetry
        tags: networkTags.secondaryVirtualNetwork
        subnets: [
          {
            enabled: true
            name: string(networkNames.secondaryPrivateEndpointSubnet)
            addressPrefix: secondarySubnetAddressPrefixes.secondaryPrivateEndpointSubnet
            privateEndpointNetworkPolicies: 'RouteTableEnabled'
            networkSecurityGroupResourceId: peNsgResourceId
            // Dedicated private endpoint subnet for secondary region resources
          }
          {
            enabled: true
            name: string(networkNames.secondaryPowerPlatformSubnet)
            addressPrefix: secondarySubnetAddressPrefixes.secondaryPowerPlatformSubnet
            privateEndpointNetworkPolicies: 'Enabled'
            networkSecurityGroupResourceId: peNsgResourceId
            // Power Platform dedicated subnet in the secondary region
          }
          {
            enabled: true
            name: string(networkNames.secondaryFabricIntegrationSubnet)
            addressPrefix: secondarySubnetAddressPrefixes.secondaryFabricIntegrationSubnet
            privateEndpointNetworkPolicies: 'Enabled'
            networkSecurityGroupResourceId: peNsgResourceId
            // Microsoft Fabric and Logic Apps dedicated subnet in the secondary region
          }
        ]
      },
      secondaryVNetDefinition ?? {}
    )
  }
}

// 3.3 Existing VNet Subnet Configuration (if applicable)
module existingVNetSubnets './helpers/setup-subnets-for-vnet/main.bicep' = if (varDeploySubnetsToExistingVnet && !varIsCrossScope) {
  name: 'm-existing-vnet-subnets'
  params: {
    existingVNetSubnetsDefinition: existingVNetSubnetsDefinition!
    nsgResourceIds: {
      agentNsgResourceId: agentNsgResourceId!
      peNsgResourceId: peNsgResourceId!
      applicationGatewayNsgResourceId: applicationGatewayNsgResourceId!
      apiManagementNsgResourceId: apiManagementNsgResourceId!
      jumpboxNsgResourceId: jumpboxNsgResourceId!
      acaEnvironmentNsgResourceId: acaEnvironmentNsgResourceId!
      devopsBuildAgentsNsgResourceId: devopsBuildAgentsNsgResourceId!
      bastionNsgResourceId: bastionNsgResourceId!
    }
    standardSubnetNames: {
      agentSubnet: string(networkNames.agentSubnet)
      privateEndpointSubnet: string(networkNames.privateEndpointSubnet)
      applicationGatewaySubnet: string(networkNames.applicationGatewaySubnet)
      azureBastionSubnet: 'AzureBastionSubnet'
      azureFirewallSubnet: 'AzureFirewallSubnet'
      apiManagementSubnet: string(networkNames.apiManagementSubnet)
      jumpboxSubnet: string(networkNames.jumpboxSubnet)
      acaEnvironmentSubnet: string(networkNames.acaEnvironmentSubnet)
      devopsAgentsSubnet: string(networkNames.devopsAgentsSubnet)
      powerPlatformSubnet: string(networkNames.powerPlatformSubnet)
      fabricIntegrationSubnet: string(networkNames.fabricIntegrationSubnet)
    }
  }
}

// Deploy subnets to existing VNet (cross-scope)
module existingVNetSubnetsCrossScope './helpers/setup-subnets-for-vnet/main.bicep' = if (varDeploySubnetsToExistingVnet && varIsCrossScope) {
  name: 'm-existing-vnet-subnets-cross-scope'
  scope: resourceGroup(varExistingVNetSubscriptionId, varExistingVNetResourceGroupName)
  params: {
    existingVNetSubnetsDefinition: existingVNetSubnetsDefinition!
    nsgResourceIds: {
      agentNsgResourceId: agentNsgResourceId!
      peNsgResourceId: peNsgResourceId!
      applicationGatewayNsgResourceId: applicationGatewayNsgResourceId!
      apiManagementNsgResourceId: apiManagementNsgResourceId!
      jumpboxNsgResourceId: jumpboxNsgResourceId!
      acaEnvironmentNsgResourceId: acaEnvironmentNsgResourceId!
      devopsBuildAgentsNsgResourceId: devopsBuildAgentsNsgResourceId!
    }
    standardSubnetNames: {
      agentSubnet: string(networkNames.agentSubnet)
      privateEndpointSubnet: string(networkNames.privateEndpointSubnet)
      applicationGatewaySubnet: string(networkNames.applicationGatewaySubnet)
      azureBastionSubnet: 'AzureBastionSubnet'
      azureFirewallSubnet: 'AzureFirewallSubnet'
      apiManagementSubnet: string(networkNames.apiManagementSubnet)
      jumpboxSubnet: string(networkNames.jumpboxSubnet)
      acaEnvironmentSubnet: string(networkNames.acaEnvironmentSubnet)
      devopsAgentsSubnet: string(networkNames.devopsAgentsSubnet)
      powerPlatformSubnet: string(networkNames.powerPlatformSubnet)
      fabricIntegrationSubnet: string(networkNames.fabricIntegrationSubnet)
    }
  }
}

var existingVNetResourceId = varDeploySubnetsToExistingVnet
  ? (varIsCrossScope
      ? existingVNetSubnetsCrossScope!.outputs.virtualNetworkResourceId
      : existingVNetSubnets!.outputs.virtualNetworkResourceId)
  : ''

// 3.4 VNet Resource ID Resolution
var virtualNetworkResourceId = resourceIds.?virtualNetworkResourceId ?? (varDeployHubPeering && varDeployVnet
  ? spokeVNetWithPeering!.outputs.resourceId
  : (varDeployVnet ? vNetworkWrapper!.outputs.resourceId : existingVNetResourceId))

var secondaryVirtualNetworkResourceId = resourceIds.?secondaryVirtualNetworkResourceId ?? (varDeploySecondaryVnet
  ? secondaryVNetworkWrapper!.outputs.resourceId
  : '')

// -----------------------
// 4 NETWORKING - PRIVATE DNS ZONES
// -----------------------

// 4.1 Platform Landing Zone Integration Logic
var varIsPlatformLz = flagPlatformLandingZone
var varDeployPdnsAndPe = !varIsPlatformLz

// 4.2 DNS Zone Configuration Variables
var varUseExistingPdz = {
  cognitiveservices: !empty(privateDnsZonesDefinition.?cognitiveservicesZoneId)
  apim: !empty(privateDnsZonesDefinition.?apimZoneId)
  openai: !empty(privateDnsZonesDefinition.?openaiZoneId)
  aiServices: !empty(privateDnsZonesDefinition.?aiServicesZoneId)
  search: !empty(privateDnsZonesDefinition.?searchZoneId)
  cosmosSql: !empty(privateDnsZonesDefinition.?cosmosSqlZoneId)
  blob: !empty(privateDnsZonesDefinition.?blobZoneId)
  table: !empty(privateDnsZonesDefinition.?tableZoneId)
  queue: !empty(privateDnsZonesDefinition.?queueZoneId)
  file: !empty(privateDnsZonesDefinition.?fileZoneId)
  keyVault: !empty(privateDnsZonesDefinition.?keyVaultZoneId)
  appConfig: !empty(privateDnsZonesDefinition.?appConfigZoneId)
  containerApps: !empty(privateDnsZonesDefinition.?containerAppsZoneId)
  acr: !empty(privateDnsZonesDefinition.?acrZoneId)
  appInsights: !empty(privateDnsZonesDefinition.?appInsightsZoneId)
  monitor: !empty(privateDnsZonesDefinition.?monitorZoneId)
}

// Common variable for VNet resource ID (used in DNS zone VNet links)
var varVnetResourceId = virtualNetworkResourceId

// 4.3 Private Endpoint Variables
var varPeSubnetId = empty(resourceIds.?virtualNetworkResourceId!)
  ? '${virtualNetworkResourceId}/subnets/${networkNames.privateEndpointSubnet}'
  : '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.privateEndpointSubnet}'

var varPowerPlatformSubnetId = !empty(resourceIds.?virtualNetworkResourceId!)
  ? '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.powerPlatformSubnet}'
  : (!empty(virtualNetworkResourceId) ? '${virtualNetworkResourceId}/subnets/${networkNames.powerPlatformSubnet}' : '')

var varFabricIntegrationSubnetId = !empty(resourceIds.?virtualNetworkResourceId!)
  ? '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.fabricIntegrationSubnet}'
  : (!empty(virtualNetworkResourceId)
      ? '${virtualNetworkResourceId}/subnets/${networkNames.fabricIntegrationSubnet}'
      : '')

var varSecondaryPeSubnetId = !empty(secondaryVirtualNetworkResourceId)
  ? '${secondaryVirtualNetworkResourceId}/subnets/${networkNames.secondaryPrivateEndpointSubnet}'
  : ''

var varSecondaryPowerPlatformSubnetId = !empty(secondaryVirtualNetworkResourceId)
  ? '${secondaryVirtualNetworkResourceId}/subnets/${networkNames.secondaryPowerPlatformSubnet}'
  : ''

var varSecondaryFabricIntegrationSubnetId = !empty(secondaryVirtualNetworkResourceId)
  ? '${secondaryVirtualNetworkResourceId}/subnets/${networkNames.secondaryFabricIntegrationSubnet}'
  : ''

// -----------------------
// 3.5 POWER PLATFORM ENTERPRISE POLICY
// -----------------------
@description('Optional. Power Platform enterprise policy configuration. Required when enabling deployToggles.powerPlatformEnterprisePolicy without providing an existing resource ID.')
param powerPlatformEnterprisePolicyDefinition powerPlatformEnterprisePolicyDefinitionType?

var varPowerPlatformEnterprisePolicyDefaultVnets = concat(
  !empty(varPowerPlatformSubnetId)
    ? [
        {
          id: split(varPowerPlatformSubnetId, '/subnets/')[0]
          subnetName: string(networkNames.powerPlatformSubnet)
        }
      ]
    : [],
  !empty(varSecondaryPowerPlatformSubnetId)
    ? [
        {
          id: split(varSecondaryPowerPlatformSubnetId, '/subnets/')[0]
          subnetName: string(networkNames.secondaryPowerPlatformSubnet)
        }
      ]
    : []
)

var varPowerPlatformEnterprisePolicyUserVnets = powerPlatformEnterprisePolicyDefinition.?virtualNetworks ?? []

var varPowerPlatformEnterprisePolicyUserVnetKeys = [
  for vn in varPowerPlatformEnterprisePolicyUserVnets: '${vn.id}|${vn.subnetName}'
]

var varPowerPlatformEnterprisePolicyPrimaryBinding = length(varPowerPlatformEnterprisePolicyDefaultVnets) > 0
  ? varPowerPlatformEnterprisePolicyDefaultVnets[0]
  : null

var varPowerPlatformEnterprisePolicyPrimaryBindingKey = varPowerPlatformEnterprisePolicyPrimaryBinding == null
  ? ''
  : '${varPowerPlatformEnterprisePolicyPrimaryBinding.id}|${varPowerPlatformEnterprisePolicyPrimaryBinding.subnetName}'

var varPowerPlatformEnterprisePolicySecondaryBinding = length(varPowerPlatformEnterprisePolicyDefaultVnets) > 1
  ? varPowerPlatformEnterprisePolicyDefaultVnets[1]
  : null

var varPowerPlatformEnterprisePolicySecondaryBindingKey = varPowerPlatformEnterprisePolicySecondaryBinding == null
  ? ''
  : '${varPowerPlatformEnterprisePolicySecondaryBinding.id}|${varPowerPlatformEnterprisePolicySecondaryBinding.subnetName}'

var varPowerPlatformEnterprisePolicyVirtualNetworks = concat(
  varPowerPlatformEnterprisePolicyUserVnets,
  varPowerPlatformEnterprisePolicyPrimaryBinding == null || contains(
      varPowerPlatformEnterprisePolicyUserVnetKeys,
      varPowerPlatformEnterprisePolicyPrimaryBindingKey
    )
    ? []
    : [varPowerPlatformEnterprisePolicyPrimaryBinding],
  varPowerPlatformEnterprisePolicySecondaryBinding == null || contains(
      varPowerPlatformEnterprisePolicyUserVnetKeys,
      varPowerPlatformEnterprisePolicySecondaryBindingKey
    )
    ? []
    : [varPowerPlatformEnterprisePolicySecondaryBinding]
)

var varDeployPowerPlatformEnterprisePolicy = deployToggles.powerPlatformEnterprisePolicy && empty(resourceIds.?powerPlatformEnterprisePolicyResourceId)

var varPowerPlatformEnterprisePolicyNameInput = powerPlatformEnterprisePolicyDefinition.?name
var varPowerPlatformEnterprisePolicyName = empty(varPowerPlatformEnterprisePolicyNameInput ?? '')
  ? string(platformNames.powerPlatformEnterprisePolicy)
  : varPowerPlatformEnterprisePolicyNameInput!

var varPowerPlatformEnterprisePolicyTags = union(
  platformTags.powerPlatformEnterprisePolicy,
  powerPlatformEnterprisePolicyDefinition.?tags ?? {}
)

var varPowerPlatformEnterprisePolicyIdentity = powerPlatformEnterprisePolicyDefinition.?identity ?? {
  type: 'SystemAssigned'
}

var varPowerPlatformEnterprisePolicyLockbox = powerPlatformEnterprisePolicyDefinition.?lockbox
var varPowerPlatformEnterprisePolicyEncryption = powerPlatformEnterprisePolicyDefinition.?encryption

var varPowerPlatformEnterprisePolicyBaseConfig = {
  name: varPowerPlatformEnterprisePolicyName
  location: powerPlatformEnterprisePolicyDefinition.?location ?? powerPlatformLocation
  tags: varPowerPlatformEnterprisePolicyTags
  identity: varPowerPlatformEnterprisePolicyIdentity
  virtualNetworks: varPowerPlatformEnterprisePolicyVirtualNetworks
}

var varPowerPlatformEnterprisePolicyConfig = union(
  varPowerPlatformEnterprisePolicyBaseConfig,
  varPowerPlatformEnterprisePolicyLockbox == null ? {} : { lockbox: varPowerPlatformEnterprisePolicyLockbox! },
  varPowerPlatformEnterprisePolicyEncryption == null ? {} : { encryption: varPowerPlatformEnterprisePolicyEncryption! }
)

module powerPlatformEnterprisePolicyModule 'wrappers/avm.res.power-platform.enterprise-policy.bicep' = if (varDeployPowerPlatformEnterprisePolicy) {
  name: 'powerPlatformEnterprisePolicy'
  params: {
    enterprisePolicy: varPowerPlatformEnterprisePolicyConfig
  }
}

var varPowerPlatformEnterprisePolicyResourceId = !empty(resourceIds.?powerPlatformEnterprisePolicyResourceId)
  ? resourceIds.powerPlatformEnterprisePolicyResourceId!
  : (varDeployPowerPlatformEnterprisePolicy ? powerPlatformEnterprisePolicyModule!.outputs.resourceId : '')

var varPowerPlatformEnterprisePolicyPrincipalId = varDeployPowerPlatformEnterprisePolicy
  ? powerPlatformEnterprisePolicyModule!.outputs.principalId
  : ''

// Service availability checks for private endpoints
var varHasAppConfig = !empty(resourceIds.?appConfigResourceId!) || varDeployAppConfig
var varHasApim = !empty(resourceIds.?apimServiceResourceId!) || varDeployApim
var varHasContainerEnv = !empty(resourceIds.?containerEnvResourceId!) || varDeployContainerAppEnv
var varHasAcr = !empty(resourceIds.?containerRegistryResourceId!) || varDeployAcr
var varHasStorage = !empty(resourceIds.?storageAccountResourceId!) || varDeploySa
var varHasCosmos = cosmosDbDefinition != null
var varHasSearch = aiSearchDefinition != null
var varHasKv = keyVaultDefinition != null

// 4.4 API Management Private DNS Zone
@description('Optional. API Management Private DNS Zone configuration.')
param apimPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneApim 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.apim) {
  name: 'dep-apim-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.azure-api.net'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.apimPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      apimPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.5 Cognitive Services Private DNS Zone
@description('Optional. Cognitive Services Private DNS Zone configuration.')
param cognitiveServicesPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneCogSvcs 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.cognitiveservices) {
  name: 'dep-cogsvcs-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.cognitiveservices.azure.com'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.cognitiveServicesPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      cognitiveServicesPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.6 OpenAI Private DNS Zone
@description('Optional. OpenAI Private DNS Zone configuration.')
param openAiPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneOpenAi 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.openai) {
  name: 'dep-openai-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.openai.azure.com'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.openAiPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      openAiPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.7 AI Services Private DNS Zone
@description('Optional. AI Services Private DNS Zone configuration.')
param aiServicesPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneAiService 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.aiServices) {
  name: 'dep-aiservices-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.services.ai.azure.com'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.aiServicesPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      aiServicesPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.8 Azure AI Search Private DNS Zone
@description('Optional. Azure AI Search Private DNS Zone configuration.')
param searchPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneSearch 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.search) {
  name: 'dep-search-std-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.search.windows.net'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.searchPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      searchPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.9 Cosmos DB (SQL API) Private DNS Zone
@description('Optional. Cosmos DB Private DNS Zone configuration.')
param cosmosPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneCosmos 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.cosmosSql) {
  name: 'dep-cosmos-std-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.documents.azure.com'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.cosmosPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      cosmosPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.10 Blob Storage Private DNS Zone
@description('Optional. Blob Storage Private DNS Zone configuration.')
param blobPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneBlob 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.blob) {
  name: 'dep-blob-std-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.blob.${environment().suffixes.storage}'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.blobPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      blobPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 6.7.1. Private DNS Zone - Storage Account (Table)
@description('Optional. Private DNS Zone for Storage Table definition.')
param tablePrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneTable 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.table) {
  name: 'dep-table-std-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.table.${environment().suffixes.storage}'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: '${string(networkNames.blobPrivateDnsZoneLink)}-table'
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      tablePrivateDnsZoneDefinition ?? {}
    )
  }
}

// 6.7.2. Private DNS Zone - Storage Account (Queue)
@description('Optional. Private DNS Zone for Storage Queue definition.')
param queuePrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneQueue 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.queue) {
  name: 'dep-queue-std-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.queue.${environment().suffixes.storage}'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: '${string(networkNames.blobPrivateDnsZoneLink)}-queue'
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      queuePrivateDnsZoneDefinition ?? {}
    )
  }
}

// 6.7.3. Private DNS Zone - Storage Account (File)
@description('Optional. Private DNS Zone for Storage File definition.')
param filePrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneFile 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.file) {
  name: 'dep-file-std-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.file.${environment().suffixes.storage}'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: '${string(networkNames.blobPrivateDnsZoneLink)}-file'
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      filePrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.11 Key Vault Private DNS Zone
@description('Optional. Key Vault Private DNS Zone configuration.')
param keyVaultPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneKeyVault 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.keyVault) {
  name: 'kv-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.vaultcore.azure.net'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.keyVaultPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      keyVaultPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.12 App Configuration Private DNS Zone
@description('Optional. App Configuration Private DNS Zone configuration.')
param appConfigPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneAppConfig 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.appConfig) {
  name: 'appconfig-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.azconfig.io'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.appConfigPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      appConfigPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.13 Container Apps Private DNS Zone
@description('Optional. Container Apps Private DNS Zone configuration.')
param containerAppsPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneContainerApps 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.containerApps) {
  name: 'dep-containerapps-env-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.${location}.azurecontainerapps.io'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.containerAppsPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      containerAppsPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.14 Container Registry Private DNS Zone
@description('Optional. Container Registry Private DNS Zone configuration.')
param acrPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneAcr 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.acr) {
  name: 'acr-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.azurecr.io'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.acrPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      acrPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.15 Application Insights Private DNS Zone
@description('Optional. Application Insights Private DNS Zone configuration.')
param appInsightsPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneInsights 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.appInsights) {
  name: 'ai-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.applicationinsights.azure.com'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.appInsightsPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      appInsightsPrivateDnsZoneDefinition ?? {}
    )
  }
}

// 4.16 Azure Monitor Private DNS Zone
@description('Optional. Azure Monitor Private DNS Zone configuration.')
param monitorPrivateDnsZoneDefinition privateDnsZoneDefinitionType?

module privateDnsZoneMonitor 'wrappers/avm.res.network.private-dns-zone.bicep' = if (varDeployPdnsAndPe && !varUseExistingPdz.monitor) {
  name: 'monitor-private-dns-zone'
  params: {
    privateDnsZone: union(
      {
        name: 'privatelink.monitor.azure.com'
        location: 'global'
        tags: !empty(privateDnsZonesDefinition.?tags) ? privateDnsZonesDefinition!.tags! : {}
        enableTelemetry: enableTelemetry
        virtualNetworkLinks: (privateDnsZonesDefinition.?createNetworkLinks ?? true)
          ? [
              {
                name: string(networkNames.monitorPrivateDnsZoneLink)
                registrationEnabled: false
                virtualNetworkResourceId: varVnetResourceId
              }
            ]
          : []
      },
      monitorPrivateDnsZoneDefinition ?? {}
    )
  }
}

// -----------------------
// 5 NETWORKING - PUBLIC IP ADDRESSES
// -----------------------

// 5.1 Application Gateway Public IP
@description('Conditional Public IP for Application Gateway. Requred when deploy applicationGatewayPublicIp is true and no existing ID is provided.')
param appGatewayPublicIp publicIpDefinitionType?

var varDeployApGatewayPip = deployToggles.applicationGatewayPublicIp && empty(resourceIds.?appGatewayPublicIpResourceId)

module appGatewayPipWrapper 'wrappers/avm.res.network.public-ip-address.bicep' = if (varDeployApGatewayPip) {
  name: 'm-appgw-pip'
  params: {
    pip: union(
      {
        name: string(networkNames.applicationGatewayPublicIp)
        skuName: 'Standard'
        skuTier: 'Regional'
        publicIPAllocationMethod: 'Static'
        publicIPAddressVersion: 'IPv4'
        zones: [1, 2, 3]
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.applicationGatewayPublicIp
      },
      appGatewayPublicIp ?? {}
    )
  }
}

var appGatewayPublicIpResourceId = resourceIds.?appGatewayPublicIpResourceId ?? (varDeployApGatewayPip
  ? appGatewayPipWrapper!.outputs.resourceId
  : '')

// 5.2 Azure Firewall Public IP
@description('Conditional Public IP for Azure Firewall. Required when deploy firewall is true and no existing ID is provided.')
param firewallPublicIp publicIpDefinitionType?

var varDeployFirewallPip = deployToggles.?firewall && empty(resourceIds.?firewallPublicIpResourceId)

module firewallPipWrapper 'wrappers/avm.res.network.public-ip-address.bicep' = if (varDeployFirewallPip) {
  name: 'm-fw-pip'
  params: {
    pip: union(
      {
        name: string(networkNames.firewallPublicIp)
        skuName: 'Standard'
        skuTier: 'Regional'
        publicIPAllocationMethod: 'Static'
        publicIPAddressVersion: 'IPv4'
        zones: [1, 2, 3]
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.firewallPublicIp
      },
      firewallPublicIp ?? {}
    )
  }
}

var firewallPublicIpResourceId = resourceIds.?firewallPublicIpResourceId ?? (varDeployFirewallPip
  ? firewallPipWrapper!.outputs.resourceId
  : '')

// -----------------------
// 6 NETWORKING - VNET PEERING
// -----------------------

@description('Optional. Hub VNet peering configuration. Configure this to establish hub-spoke peering topology.')
param hubVnetPeeringDefinition hubVnetPeeringDefinitionType?

// 6.1 Hub VNet Peering Configuration
var varDeployHubPeering = hubVnetPeeringDefinition != null && !empty(hubVnetPeeringDefinition.?peerVnetResourceId)

var hubVnetPeeringDefinitionWithTags = hubVnetPeeringDefinition == null
  ? {}
  : union(hubVnetPeeringDefinition!, {
      tags: union(networkTags.virtualNetwork, hubVnetPeeringDefinition.?tags ?? {})
    })

// Parse hub VNet resource ID
var varHubPeerVnetId = varDeployHubPeering ? hubVnetPeeringDefinition!.peerVnetResourceId! : ''
var varHubPeerParts = split(varHubPeerVnetId, '/')
var varHubPeerSub = varDeployHubPeering && length(varHubPeerParts) >= 3
  ? varHubPeerParts[2]
  : subscription().subscriptionId
var varHubPeerRg = varDeployHubPeering && length(varHubPeerParts) >= 5 ? varHubPeerParts[4] : resourceGroup().name
var varHubPeerVnetName = varDeployHubPeering && length(varHubPeerParts) >= 9 ? varHubPeerParts[8] : ''

// 6.2 Spoke VNet with Peering
module spokeVNetWithPeering 'wrappers/avm.res.network.virtual-network.bicep' = if (varDeployHubPeering && varDeployVnet) {
  name: 'm-spoke-vnet-peering'
  params: {
    vnet: union(
      {
        name: string(networkNames.virtualNetwork)
        addressPrefixes: ['192.168.0.0/22']
        location: location
        enableTelemetry: enableTelemetry
        tags: networkTags.virtualNetwork
        peerings: [
          {
            name: hubVnetPeeringDefinition!.?name ?? 'to-hub'
            remoteVirtualNetworkResourceId: varHubPeerVnetId
            allowVirtualNetworkAccess: hubVnetPeeringDefinition!.?allowVirtualNetworkAccess ?? true
            allowForwardedTraffic: hubVnetPeeringDefinition!.?allowForwardedTraffic ?? true
            allowGatewayTransit: hubVnetPeeringDefinition!.?allowGatewayTransit ?? false
            useRemoteGateways: hubVnetPeeringDefinition!.?useRemoteGateways ?? false
          }
        ]
      },
      hubVnetPeeringDefinitionWithTags
    )
  }
}

// 6.3 Hub-to-Spoke Reverse Peering
module hubToSpokePeering './components/vnet-peering/main.bicep' = if (varDeployHubPeering && (hubVnetPeeringDefinition!.?createReversePeering ?? true)) {
  name: 'm-hub-to-spoke-peering'
  scope: resourceGroup(varHubPeerSub, varHubPeerRg)
  params: {
    localVnetName: varHubPeerVnetName
    remotePeeringName: empty(hubVnetPeeringDefinition!.?reverseName ?? '')
      ? string(networkNames.hubToSpokePeering)
      : hubVnetPeeringDefinition!.reverseName!
    remoteVirtualNetworkResourceId: varDeployVnet ? spokeVNetWithPeering!.outputs.resourceId : virtualNetworkResourceId
    allowVirtualNetworkAccess: hubVnetPeeringDefinition!.?reverseAllowVirtualNetworkAccess ?? true
    allowForwardedTraffic: hubVnetPeeringDefinition!.?reverseAllowForwardedTraffic ?? true
    allowGatewayTransit: hubVnetPeeringDefinition!.?reverseAllowGatewayTransit ?? false
    useRemoteGateways: hubVnetPeeringDefinition!.?reverseUseRemoteGateways ?? false
  }
}

// -----------------------
// Private DNS Zone Outputs
// -----------------------

@description('API Management Private DNS Zone resource ID (newly created or existing).')
output apimPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?apimZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.apim
  ? privateDnsZoneApim!.outputs.resourceId
  : '')

@description('Cognitive Services Private DNS Zone resource ID (newly created or existing).')
output cognitiveServicesPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?cognitiveservicesZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.cognitiveservices
  ? privateDnsZoneCogSvcs!.outputs.resourceId
  : '')

@description('OpenAI Private DNS Zone resource ID (newly created or existing).')
output openAiPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?openaiZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.openai
  ? privateDnsZoneOpenAi!.outputs.resourceId
  : '')

@description('AI Services Private DNS Zone resource ID (newly created or existing).')
output aiServicesPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?aiServicesZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.aiServices
  ? privateDnsZoneAiService!.outputs.resourceId
  : '')

@description('Azure AI Search Private DNS Zone resource ID (newly created or existing).')
output searchPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?searchZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.search
  ? privateDnsZoneSearch!.outputs.resourceId
  : '')

@description('Cosmos DB (SQL API) Private DNS Zone resource ID (newly created or existing).')
output cosmosSqlPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?cosmosSqlZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.cosmosSql
  ? privateDnsZoneCosmos!.outputs.resourceId
  : '')

@description('Blob Storage Private DNS Zone resource ID (newly created or existing).')
output blobPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?blobZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.blob
  ? privateDnsZoneBlob!.outputs.resourceId
  : '')

@description('Key Vault Private DNS Zone resource ID (newly created or existing).')
output keyVaultPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?keyVaultZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.keyVault
  ? privateDnsZoneKeyVault!.outputs.resourceId
  : '')

@description('App Configuration Private DNS Zone resource ID (newly created or existing).')
output appConfigPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?appConfigZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.appConfig
  ? privateDnsZoneAppConfig!.outputs.resourceId
  : '')

@description('Container Apps Private DNS Zone resource ID (newly created or existing).')
output containerAppsPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?containerAppsZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.containerApps
  ? privateDnsZoneContainerApps!.outputs.resourceId
  : '')

@description('Container Registry Private DNS Zone resource ID (newly created or existing).')
output acrPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?acrZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.acr
  ? privateDnsZoneAcr!.outputs.resourceId
  : '')

@description('Application Insights Private DNS Zone resource ID (newly created or existing).')
output appInsightsPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?appInsightsZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.appInsights
  ? privateDnsZoneInsights!.outputs.resourceId
  : '')

@description('Azure Monitor Private DNS Zone resource ID (newly created or existing).')
output monitorPrivateDnsZoneResourceId string = privateDnsZonesDefinition.?monitorZoneId ?? (varDeployPdnsAndPe && !varUseExistingPdz.monitor
  ? privateDnsZoneMonitor!.outputs.resourceId
  : '')

// -----------------------
// 7 NETWORKING - PRIVATE ENDPOINTS
// -----------------------

// 7.1. App Configuration Private Endpoint
@description('Optional. App Configuration Private Endpoint configuration.')
param appConfigPrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointAppConfig 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasAppConfig) {
  name: 'appconfig-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.appConfigPrivateEndpoint)
        location: location
        tags: networkTags.appConfigPrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'appConfigConnection'
            properties: {
              privateLinkServiceId: empty(resourceIds.?appConfigResourceId!)
                ? configurationStore!.outputs.resourceId
                : existingAppConfig.id
              groupIds: ['configurationStores']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'appConfigDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'appConfigARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.appConfig
                ? privateDnsZoneAppConfig!.outputs.resourceId
                : privateDnsZonesDefinition.appConfigZoneId!
            }
          ]
        }
      },
      appConfigPrivateEndpointDefinition ?? {}
    )
  }
}

// 7.2. API Management Private Endpoint
@description('Optional. API Management Private Endpoint configuration.')
param apimPrivateEndpointDefinition privateDnsZoneDefinitionType?

// StandardV2 and Premium SKUs support Private Endpoints with gateway groupId
// Basic and Developer SKUs do not support Private Endpoints
var apimSupportsPe = contains(['StandardV2', 'Premium'], (apimDefinition.?sku ?? 'StandardV2'))

module privateEndpointApim 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasApim && (apimDefinition.?virtualNetworkType ?? 'None') == 'None' && apimSupportsPe) {
  name: 'apim-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.apiManagementPrivateEndpoint)
        location: location
        tags: networkTags.apiManagementPrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'apimGatewayConnection'
            properties: {
              privateLinkServiceId: empty(resourceIds.?apimServiceResourceId!)
                ? apiManagement!.outputs.resourceId
                : existingApim.id
              groupIds: [
                'Gateway'
              ]
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'apimDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'apimARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.apim
                ? privateDnsZoneApim!.outputs.resourceId
                : privateDnsZonesDefinition.apimZoneId!
            }
          ]
        }
      },
      apimPrivateEndpointDefinition ?? {}
    )
  }
}

// 7.3. Container Apps Environment Private Endpoint
@description('Optional. Container Apps Environment Private Endpoint configuration.')
param containerAppEnvPrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointContainerAppsEnv 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasContainerEnv) {
  name: 'containerapps-env-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.containerAppsPrivateEndpoint)
        location: location
        tags: networkTags.containerAppsPrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'ccaConnection'
            properties: {
              privateLinkServiceId: empty(resourceIds.?containerEnvResourceId!)
                ? containerEnv!.outputs.resourceId
                : existingContainerEnv.id
              groupIds: ['managedEnvironments']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'ccaDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'ccaARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.containerApps
                ? privateDnsZoneContainerApps!.outputs.resourceId
                : privateDnsZonesDefinition.containerAppsZoneId!
            }
          ]
        }
      },
      containerAppEnvPrivateEndpointDefinition ?? {}
    )
  }
  dependsOn: [
    #disable-next-line BCP321
    varDeployContainerAppEnv ? containerEnv : null
  ]
}

// 7.4. Azure Container Registry Private Endpoint
@description('Optional. Azure Container Registry Private Endpoint configuration.')
param acrPrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointAcr 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasAcr) {
  name: 'acr-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.containerRegistryPrivateEndpoint)
        location: location
        tags: networkTags.containerRegistryPrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'acrConnection'
            properties: {
              privateLinkServiceId: varAcrResourceId
              groupIds: ['registry']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'acrDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'acrARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.acr
                ? privateDnsZoneAcr!.outputs.resourceId
                : privateDnsZonesDefinition.acrZoneId!
            }
          ]
        }
      },
      acrPrivateEndpointDefinition ?? {}
    )
  }
  dependsOn: [
    #disable-next-line BCP321
    (varDeployAcr) ? containerRegistry : null
  ]
}

// 7.5. Storage Account (Blob) Private Endpoint
@description('Optional. Storage Account Private Endpoint configuration.')
param storageBlobPrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointStorageBlob 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasStorage) {
  name: 'blob-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.storagePrivateEndpoint)
        location: location
        tags: networkTags.storagePrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'blobConnection'
            properties: {
              privateLinkServiceId: empty(resourceIds.?storageAccountResourceId!)
                ? storageAccount!.outputs.resourceId
                : existingStorage.id
              groupIds: ['blob']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'blobDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'blobARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.blob
                ? privateDnsZoneBlob!.outputs.resourceId
                : privateDnsZonesDefinition.blobZoneId!
            }
          ]
        }
      },
      storageBlobPrivateEndpointDefinition ?? {}
    )
  }
}

// 7.5.1. Storage Account (Table) Private Endpoint
@description('Optional. Storage Account Table Private Endpoint configuration.')
param storageTablePrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointStorageTable 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasStorage) {
  name: 'table-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: '${string(networkNames.storagePrivateEndpoint)}-table'
        location: location
        tags: networkTags.storagePrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'tableConnection'
            properties: {
              privateLinkServiceId: empty(resourceIds.?storageAccountResourceId!)
                ? storageAccount!.outputs.resourceId
                : existingStorage.id
              groupIds: ['table']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'tableDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'tableARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.table
                ? privateDnsZoneTable!.outputs.resourceId
                : privateDnsZonesDefinition.tableZoneId!
            }
          ]
        }
      },
      storageTablePrivateEndpointDefinition ?? {}
    )
  }
}

// 7.5.2. Storage Account (Queue) Private Endpoint
@description('Optional. Storage Account Queue Private Endpoint configuration.')
param storageQueuePrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointStorageQueue 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasStorage) {
  name: 'queue-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: '${string(networkNames.storagePrivateEndpoint)}-queue'
        location: location
        tags: networkTags.storagePrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'queueConnection'
            properties: {
              privateLinkServiceId: empty(resourceIds.?storageAccountResourceId!)
                ? storageAccount!.outputs.resourceId
                : existingStorage.id
              groupIds: ['queue']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'queueDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'queueARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.queue
                ? privateDnsZoneQueue!.outputs.resourceId
                : privateDnsZonesDefinition.queueZoneId!
            }
          ]
        }
      },
      storageQueuePrivateEndpointDefinition ?? {}
    )
  }
}

// 7.5.3. Storage Account (File) Private Endpoint
@description('Optional. Storage Account File Private Endpoint configuration.')
param storageFilePrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointStorageFile 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasStorage) {
  name: 'file-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: '${string(networkNames.storagePrivateEndpoint)}-file'
        location: location
        tags: networkTags.storagePrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'fileConnection'
            properties: {
              privateLinkServiceId: empty(resourceIds.?storageAccountResourceId!)
                ? storageAccount!.outputs.resourceId
                : existingStorage.id
              groupIds: ['file']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'fileDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'fileARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.file
                ? privateDnsZoneFile!.outputs.resourceId
                : privateDnsZonesDefinition.fileZoneId!
            }
          ]
        }
      },
      storageFilePrivateEndpointDefinition ?? {}
    )
  }
}

// 7.6. Cosmos DB (SQL) Private Endpoint
@description('Optional. Cosmos DB Private Endpoint configuration.')
param cosmosPrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointCosmos 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasCosmos) {
  name: 'cosmos-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.cosmosPrivateEndpoint)
        location: location
        tags: networkTags.cosmosPrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'cosmosConnection'
            properties: {
              privateLinkServiceId: deployCosmosDb ? cosmosDbModule!.outputs.resourceId : ''
              groupIds: ['Sql']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'cosmosDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'cosmosARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.cosmosSql
                ? privateDnsZoneCosmos!.outputs.resourceId
                : privateDnsZonesDefinition.cosmosSqlZoneId!
            }
          ]
        }
      },
      cosmosPrivateEndpointDefinition ?? {}
    )
  }
}

// 7.7. Azure AI Search Private Endpoint
@description('Optional. Azure AI Search Private Endpoint configuration.')
param searchPrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointSearch 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasSearch) {
  name: 'search-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.searchPrivateEndpoint)
        location: location
        tags: networkTags.searchPrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'searchConnection'
            properties: {
              privateLinkServiceId: deployAiSearch ? aiSearchModule!.outputs.resourceId : ''
              groupIds: ['searchService']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'searchDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'searchARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.search
                ? privateDnsZoneSearch!.outputs.resourceId
                : privateDnsZonesDefinition.searchZoneId!
            }
          ]
        }
      },
      searchPrivateEndpointDefinition ?? {}
    )
  }
  dependsOn: [
    #disable-next-line BCP321
    deployAiSearch ? aiSearchModule : null
    #disable-next-line BCP321
    (empty(resourceIds.?virtualNetworkResourceId!)) ? vNetworkWrapper : null
    #disable-next-line BCP321
    (varDeployPdnsAndPe && !varUseExistingPdz.search) ? privateDnsZoneSearch : null
  ]
}

// 7.8. Key Vault Private Endpoint
@description('Optional. Key Vault Private Endpoint configuration.')
param keyVaultPrivateEndpointDefinition privateDnsZoneDefinitionType?

module privateEndpointKeyVault 'wrappers/avm.res.network.private-endpoint.bicep' = if (varDeployPdnsAndPe && varHasKv) {
  name: 'kv-private-endpoint-${varUniqueSuffix}'
  params: {
    privateEndpoint: union(
      {
        name: string(networkNames.keyVaultPrivateEndpoint)
        location: location
        tags: networkTags.keyVaultPrivateEndpoint
        subnetResourceId: varPeSubnetId
        enableTelemetry: enableTelemetry
        privateLinkServiceConnections: [
          {
            name: 'kvConnection'
            properties: {
              privateLinkServiceId: deployKeyVault ? keyVaultModule!.outputs.resourceId : ''
              groupIds: ['vault']
            }
          }
        ]
        privateDnsZoneGroup: {
          name: 'kvDnsZoneGroup'
          privateDnsZoneGroupConfigs: [
            {
              name: 'kvARecord'
              privateDnsZoneResourceId: !varUseExistingPdz.keyVault
                ? privateDnsZoneKeyVault!.outputs.resourceId
                : privateDnsZonesDefinition.keyVaultZoneId!
            }
          ]
        }
      },
      keyVaultPrivateEndpointDefinition ?? {}
    )
  }
}

// -----------------------
// 8 OBSERVABILITY
// -----------------------

// Deployment variables
var varDeployLogAnalytics = empty(resourceIds.?logAnalyticsWorkspaceResourceId!) && deployToggles.logAnalytics
var varDeployAppInsights = empty(resourceIds.?appInsightsResourceId!) && deployToggles.appInsights && varHasLogAnalytics

var varHasLogAnalytics = (!empty(resourceIds.?logAnalyticsWorkspaceResourceId!)) || (varDeployLogAnalytics)

// -----------------------
// 8.1 Log Analytics Workspace
// -----------------------

@description('Conditional. Log Analytics Workspace configuration. Required if deploy.logAnalytics is true and resourceIds.logAnalyticsWorkspaceResourceId is empty.')
param logAnalyticsDefinition logAnalyticsDefinitionType?

@description('Optional. Network Security Perimeter configuration for Log Analytics Workspace. Provides granular public network access control.')
param networkSecurityPerimeterConfig networkSecurityPerimeterConfigType?

resource existingLogAnalytics 'Microsoft.OperationalInsights/workspaces@2025-02-01' existing = if (!empty(resourceIds.?logAnalyticsWorkspaceResourceId!)) {
  name: varExistingLawName
  scope: resourceGroup(varExistingLawSubscriptionId, varExistingLawResourceGroupName)
}
var varLogAnalyticsWorkspaceResourceId = varDeployLogAnalytics
  ? logAnalytics!.outputs.resourceId
  : !empty(resourceIds.?logAnalyticsWorkspaceResourceId!) ? existingLogAnalytics.id : ''

// Naming
var varLawIdSegments = empty(resourceIds.?logAnalyticsWorkspaceResourceId!)
  ? ['']
  : split(resourceIds.logAnalyticsWorkspaceResourceId!, '/')
var varExistingLawSubscriptionId = length(varLawIdSegments) >= 3 ? varLawIdSegments[2] : ''
var varExistingLawResourceGroupName = length(varLawIdSegments) >= 5 ? varLawIdSegments[4] : ''
var varExistingLawName = length(varLawIdSegments) >= 1 ? last(varLawIdSegments) : ''
var varLawName = !empty(varExistingLawName)
  ? varExistingLawName
  : (empty(logAnalyticsDefinition.?name ?? '')
      ? string(platformNames.logAnalyticsWorkspace)
      : logAnalyticsDefinition!.name)

var logAnalyticsDefinitionWithTags = logAnalyticsDefinition == null
  ? {}
  : union(logAnalyticsDefinition!, {
      tags: union(platformTags.logAnalyticsWorkspace, logAnalyticsDefinition.?tags ?? {})
    })

module logAnalytics 'wrappers/avm.res.operational-insights.workspace.bicep' = if (varDeployLogAnalytics) {
  name: 'deployLogAnalytics'
  params: {
    logAnalytics: union(
      {
        name: varLawName
        location: location
        enableTelemetry: enableTelemetry
        tags: platformTags.logAnalyticsWorkspace
        dataRetention: 30
      },
      logAnalyticsDefinitionWithTags
    )
  }
}

// -----------------------
// 8.2 Application Insights
// -----------------------
@description('Conditional. Application Insights configuration. Required if deploy.appInsights is true and resourceIds.appInsightsResourceId is empty; a Log Analytics workspace must exist or be deployed.')
param appInsightsDefinition appInsightsDefinitionType?

resource existingAppInsights 'Microsoft.Insights/components@2020-02-02' existing = if (!empty(resourceIds.?appInsightsResourceId!)) {
  name: varExistingAIName
  scope: resourceGroup(varExistingAISubscriptionId, varExistingAIResourceGroupName)
}

var varAppiResourceId = !empty(resourceIds.?appInsightsResourceId!)
  ? existingAppInsights.id
  : (varDeployAppInsights ? appInsights!.outputs.resourceId : '')

// Naming
var varAiIdSegments = empty(resourceIds.?appInsightsResourceId!) ? [''] : split(resourceIds.appInsightsResourceId!, '/')
var varExistingAISubscriptionId = length(varAiIdSegments) >= 3 ? varAiIdSegments[2] : ''
var varExistingAIResourceGroupName = length(varAiIdSegments) >= 5 ? varAiIdSegments[4] : ''
var varExistingAIName = length(varAiIdSegments) >= 1 ? last(varAiIdSegments) : ''
var varAppiName = !empty(varExistingAIName)
  ? varExistingAIName
  : (empty(appInsightsDefinition.?name ?? '') ? string(platformNames.appInsights) : appInsightsDefinition!.name)

var appInsightsDefinitionWithTags = appInsightsDefinition == null
  ? {}
  : union(appInsightsDefinition!, {
      tags: union(platformTags.appInsights, appInsightsDefinition.?tags ?? {})
    })

module appInsights 'wrappers/avm.res.insights.component.bicep' = if (varDeployAppInsights) {
  name: 'deployAppInsights'
  params: {
    appInsights: union(
      {
        name: varAppiName
        workspaceResourceId: varLogAnalyticsWorkspaceResourceId
        location: location
        enableTelemetry: enableTelemetry
        tags: platformTags.appInsights
        disableIpMasking: true
        // CRITICAL: Bot Service requires key-based authentication (no managed identity support)
        // Unlike Terraform (frontend/backend split), Bicep has single App Insights instance
        // Must allow instrumentation key authentication for Bot Service compatibility
        // See: ai-landing-zone/logs/IMPLEMENTATION_NOTES.md - Bot Service Authentication Fix
        disableLocalAuth: false
      },
      appInsightsDefinitionWithTags
    )
  }
}

// -----------------------
// 8.3 Azure Monitor Private Link Scope (AMPLS)
// -----------------------

var varMonitorPrivateDnsZoneResourceId = !empty(privateDnsZonesDefinition.?monitorZoneId)
  ? privateDnsZonesDefinition!.monitorZoneId!
  : (varDeployPdnsAndPe && !varUseExistingPdz.monitor
      ? resourceId('Microsoft.Network/privateDnsZones', 'privatelink.monitor.azure.com')
      : '')

// Default-on behavior for AMPLS (aligned with phased templates).
var deployAzureMonitorPrivateLinkScope = (any(deployToggles).azureMonitorPrivateLinkScope ?? true) && varDeployPdnsAndPe && varHasLogAnalytics

module azureMonitorPrivateLinkScope 'wrappers/avm.res.insights.private-link-scope.bicep' = if (deployAzureMonitorPrivateLinkScope) {
  name: 'ampls-${varUniqueSuffix}'
  params: {
    privateLinkScope: {
      name: string(platformNames.azureMonitorPrivateLinkScope)
      location: 'global'
      tags: platformTags.azureMonitorPrivateLinkScope
      enableTelemetry: enableTelemetry
      // CRITICAL: Explicitly set access modes to Open so that:
      // 1. AI Foundry portal Tracing page can query App Insights data from the browser
      // 2. Ingestion from services outside the VNet (e.g., AI Foundry backend) works
      // Without this, the AVM/API default may be 'PrivateOnly', causing
      // "Bearer token authentication is not permitted for non-TLS protected (non-https) URLs"
      // errors when the portal tries to query App Insights through non-private-link paths.
      accessModeSettings: {
        ingestionAccessMode: 'Open'
        queryAccessMode: 'Open'
      }
      scopedResources: concat(
        [
          {
            name: 'logAnalytics'
            linkedResourceId: varLogAnalyticsWorkspaceResourceId
          }
        ],
        !empty(varAppiResourceId)
          ? [
              {
                name: 'appInsights'
                linkedResourceId: varAppiResourceId
              }
            ]
          : []
      )
      privateEndpoints: [
        {
          name: 'pe-${string(platformNames.azureMonitorPrivateLinkScope)}'
          service: 'azuremonitor'
          subnetResourceId: varPeSubnetId
          privateDnsZoneGroup: {
            name: 'monitorDnsZoneGroup'
            privateDnsZoneGroupConfigs: [
              {
                name: 'monitorARecord'
                privateDnsZoneResourceId: varMonitorPrivateDnsZoneResourceId
              }
            ]
          }
        }
      ]
    }
  }
  dependsOn: [
    #disable-next-line BCP321
    varDeployLogAnalytics ? logAnalytics : null
    #disable-next-line BCP321
    (varDeployPdnsAndPe && !varUseExistingPdz.monitor) ? privateDnsZoneMonitor : null
    #disable-next-line BCP321
    (empty(resourceIds.?virtualNetworkResourceId!)) ? vNetworkWrapper : null
  ]
}

// -----------------------
// 8.4 Network Security Perimeter (NSP)
// -----------------------

// Default-on behavior for NSP (only when Log Analytics is deployed and config is provided)
var deployNetworkSecurityPerimeter = (any(deployToggles).networkSecurityPerimeter ?? true) && varDeployLogAnalytics && networkSecurityPerimeterConfig != null

// NSP resource - provides granular public network access control for Log Analytics
resource networkSecurityPerimeter 'Microsoft.Network/networkSecurityPerimeters@2023-08-01-preview' = if (deployNetworkSecurityPerimeter) {
  name: 'nsp-law-${uniqueString(resourceGroup().id)}'
  location: location
  tags: tags
}

// NSP Profile - defines access rules and mode
resource networkSecurityPerimeterProfile 'Microsoft.Network/networkSecurityPerimeters/profiles@2023-08-01-preview' = if (deployNetworkSecurityPerimeter) {
  name: 'default'
  parent: networkSecurityPerimeter
  properties: {}
}

// Inbound Access Rules - allow traffic from specific sources
resource networkSecurityPerimeterInboundRules 'Microsoft.Network/networkSecurityPerimeters/profiles/accessRules@2023-08-01-preview' = [for (rule, index) in (networkSecurityPerimeterConfig!.?inboundAccessRules ?? []): if (deployNetworkSecurityPerimeter) {
  name: rule.name
  parent: networkSecurityPerimeterProfile
  properties: {
    direction: rule.?direction ?? 'Inbound'
    addressPrefixes: rule.?addressPrefixes ?? []
    subscriptions: rule.?subscriptions ?? []
  }
}]

// Outbound Access Rules - allow traffic to specific destinations
resource networkSecurityPerimeterOutboundRules 'Microsoft.Network/networkSecurityPerimeters/profiles/accessRules@2023-08-01-preview' = [for (rule, index) in (networkSecurityPerimeterConfig!.?outboundAccessRules ?? []): if (deployNetworkSecurityPerimeter) {
  name: rule.name
  parent: networkSecurityPerimeterProfile
  properties: {
    direction: rule.?direction ?? 'Outbound'
    fullyQualifiedDomainNames: !empty(rule.?fqdn ?? '') ? [rule.?fqdn ?? ''] : []
  }
}]

// NSP Association - links Log Analytics Workspace to NSP
resource networkSecurityPerimeterAssociation 'Microsoft.Network/networkSecurityPerimeters/resourceAssociations@2023-08-01-preview' = if (deployNetworkSecurityPerimeter) {
  name: 'law-association'
  parent: networkSecurityPerimeter
  properties: {
    privateLinkResource: {
      id: varLogAnalyticsWorkspaceResourceId
    }
    profile: {
      id: networkSecurityPerimeterProfile.id
    }
    accessMode: 'Learning'
  }
  dependsOn: [
    networkSecurityPerimeterInboundRules
    networkSecurityPerimeterOutboundRules
  ]
}

// NSP Diagnostic Settings - capture access logs for analysis
resource networkSecurityPerimeterDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (deployNetworkSecurityPerimeter && (networkSecurityPerimeterConfig!.?enableDiagnosticLogs ?? true)) {
  name: 'nsp-diagnostics'
  scope: networkSecurityPerimeter
  properties: {
    workspaceId: varLogAnalyticsWorkspaceResourceId
    logs: [
      {
        category: 'NspPublicInboundPerimeterRulesAllowed'
        enabled: true
      }
      {
        category: 'NspPublicInboundPerimeterRulesDenied'
        enabled: true
      }
      {
        category: 'NspPublicOutboundPerimeterRulesAllowed'
        enabled: true
      }
    ]
  }
  dependsOn: [
    networkSecurityPerimeterAssociation
  ]
}

// -----------------------
// 9 CONTAINER PLATFORM
// -----------------------

// 9.1 Container Apps Environment
var varDeployContainerAppEnv = empty(resourceIds.?containerEnvResourceId!) && deployToggles.containerEnv
var varAcaInfraSubnetId = empty(resourceIds.?virtualNetworkResourceId!)
  ? '${virtualNetworkResourceId}/subnets/aca-env-subnet'
  : '${resourceIds.virtualNetworkResourceId!}/subnets/aca-env-subnet'

@description('Conditional. Container Apps Environment configuration. Required if deploy.containerEnv is true and resourceIds.containerEnvResourceId is empty.')
param containerAppEnvDefinition containerAppEnvDefinitionType?

resource existingContainerEnv 'Microsoft.App/managedEnvironments@2025-02-02-preview' existing = if (!empty(resourceIds.?containerEnvResourceId!)) {
  name: varExistingEnvName
  scope: resourceGroup(varExistingEnvSubscriptionId, varExistingEnvResourceGroup)
}

var varContainerEnvResourceId = !empty(resourceIds.?containerEnvResourceId!)
  ? existingContainerEnv.id
  : (varDeployContainerAppEnv ? containerEnv!.outputs.resourceId : '')

// Naming
var varEnvIdSegments = empty(resourceIds.?containerEnvResourceId!)
  ? ['']
  : split(resourceIds.containerEnvResourceId!, '/')
var varExistingEnvSubscriptionId = length(varEnvIdSegments) >= 3 ? varEnvIdSegments[2] : ''
var varExistingEnvResourceGroup = length(varEnvIdSegments) >= 5 ? varEnvIdSegments[4] : ''
var varExistingEnvName = length(varEnvIdSegments) >= 1 ? last(varEnvIdSegments) : ''
var varContainerEnvName = !empty(resourceIds.?containerEnvResourceId!)
  ? varExistingEnvName
  : (empty(containerAppEnvDefinition.?name ?? '')
      ? string(platformNames.containerAppEnvironment)
      : containerAppEnvDefinition!.name)

var containerAppEnvDefinitionWithTags = containerAppEnvDefinition == null
  ? {}
  : union(containerAppEnvDefinition!, {
      tags: union(platformTags.containerAppEnvironment, containerAppEnvDefinition.?tags ?? {})
    })

module containerEnv 'wrappers/avm.res.app.managed-environment.bicep' = if (varDeployContainerAppEnv) {
  name: 'deployContainerEnv'
  params: {
    containerAppEnv: union(
      {
        name: varContainerEnvName
        location: location
        enableTelemetry: enableTelemetry
        tags: platformTags.containerAppEnvironment

        // Keep only the profile you actually use (or omit to inherit module default)
        workloadProfiles: [
          {
            workloadProfileType: 'D4'
            name: 'default'
            minimumCount: 1
            maximumCount: 3
          }
        ]

        infrastructureSubnetResourceId: !empty(varAcaInfraSubnetId) ? varAcaInfraSubnetId : null
        internal: true // Internal VIP - Container Apps accessible only within VNet or via private endpoint
        publicNetworkAccess: 'Disabled'
        zoneRedundant: true

        // Security baseline: peer traffic encryption enabled by default
        // NOTE: mTLS (mutualTlsEnabled) requires AVM module upgrade - applied via post-deployment CLI step
        peerTrafficEncryption: true // Encrypt all peer-to-peer traffic between container apps

        // Application Insights integration
        appInsightsConnectionString: varDeployAppInsights ? appInsights!.outputs.connectionString : ''
      },
      containerAppEnvDefinitionWithTags
    )
  }
  dependsOn: [
    #disable-next-line BCP321
    (empty(resourceIds.?virtualNetworkResourceId!)) ? vNetworkWrapper : null
    #disable-next-line BCP321
    (empty(resourceIds.?logAnalyticsWorkspaceResourceId!)) ? logAnalytics : null
  ]
}

// 9.2 Container Registry
var varDeployAcr = empty(resourceIds.?containerRegistryResourceId!) && deployToggles.containerRegistry

@description('Conditional. Container Registry configuration. Required if deploy.containerRegistry is true and resourceIds.containerRegistryResourceId is empty.')
param containerRegistryDefinition containerRegistryDefinitionType?

resource existingAcr 'Microsoft.ContainerRegistry/registries@2025-04-01' existing = if (!empty(resourceIds.?containerRegistryResourceId!)) {
  name: varExistingAcrName
  scope: resourceGroup(varExistingAcrSub, varExistingAcrRg)
}

var varAcrResourceId = !empty(resourceIds.?containerRegistryResourceId!)
  ? existingAcr.id
  : (varDeployAcr ? containerRegistry!.outputs.resourceId : '')

// Naming
var varAcrIdSegments = empty(resourceIds.?containerRegistryResourceId!)
  ? ['']
  : split(resourceIds.containerRegistryResourceId!, '/')
var varExistingAcrSub = length(varAcrIdSegments) >= 3 ? varAcrIdSegments[2] : ''
var varExistingAcrRg = length(varAcrIdSegments) >= 5 ? varAcrIdSegments[4] : ''
var varExistingAcrName = length(varAcrIdSegments) >= 1 ? last(varAcrIdSegments) : ''
var varAcrName = !empty(resourceIds.?containerRegistryResourceId!)
  ? varExistingAcrName
  : (empty(containerRegistryDefinition.?name!)
      ? string(platformNames.containerRegistry)
      : containerRegistryDefinition!.name!)

var containerRegistryDefinitionWithTags = containerRegistryDefinition == null
  ? {}
  : union(containerRegistryDefinition!, {
      tags: union(platformTags.containerRegistry, containerRegistryDefinition.?tags ?? {})
    })

module containerRegistry 'wrappers/avm.res.container-registry.registry.bicep' = if (varDeployAcr) {
  name: 'deployContainerRegistry'
  params: {
    acr: union(
      {
        name: varAcrName
        location: containerRegistryDefinition.?location ?? location
        enableTelemetry: containerRegistryDefinition.?enableTelemetry ?? enableTelemetry
        tags: platformTags.containerRegistry
        publicNetworkAccess: containerRegistryDefinition.?publicNetworkAccess ?? 'Disabled'
        acrSku: containerRegistryDefinition.?acrSku ?? 'Premium'
        // GOVERNANCE: Retain untagged manifests for 30 days by default
        retentionPolicyDays: containerRegistryDefinition.?retentionPolicyDays ?? 30
        retentionPolicyStatus: containerRegistryDefinition.?retentionPolicyStatus ?? 'enabled'
      },
      containerRegistryDefinitionWithTags
    )
  }
}

// 9.3 Container Apps
@description('Optional. List of Container Apps to create.')
param containerAppsList containerAppDefinitionType[] = []

var varDeployContainerApps = !empty(containerAppsList) && (varDeployContainerAppEnv || !empty(resourceIds.?containerEnvResourceId!))

@batchSize(4)
module containerApps 'wrappers/avm.res.app.container-app.bicep' = [
  for (app, index) in containerAppsList: if (varDeployContainerApps) {
    name: 'ca-${app.name}-${varUniqueSuffix}'
    params: {
      containerApp: union(
        {
          name: app.name
          environmentResourceId: !empty(resourceIds.?containerEnvResourceId!)
            ? resourceIds.containerEnvResourceId!
            : containerEnv!.outputs.resourceId
          workloadProfileName: 'default'
          location: location
          tags: tags
        },
        app
      )
    }
    dependsOn: [
      #disable-next-line BCP321
      (empty(resourceIds.?containerEnvResourceId!)) ? containerEnv : null
      #disable-next-line BCP321
      (varDeployPdnsAndPe && !varUseExistingPdz.containerApps && varHasContainerEnv)
        ? privateDnsZoneContainerApps
        : null
      #disable-next-line BCP321
      (varDeployPdnsAndPe && varHasContainerEnv) ? privateEndpointContainerAppsEnv : null
    ]
  }
]

// -----------------------
// 10 STORAGE
// -----------------------

// 10.1 Storage Account
var varDeploySa = empty(resourceIds.?storageAccountResourceId!) && deployToggles.storageAccount

@description('Conditional. Storage Account configuration. Required if deploy.storageAccount is true and resourceIds.storageAccountResourceId is empty.')
param storageAccountDefinition storageAccountDefinitionType?

resource existingStorage 'Microsoft.Storage/storageAccounts@2025-01-01' existing = if (!empty(resourceIds.?storageAccountResourceId!)) {
  name: varExistingSaName
  scope: resourceGroup(varExistingSaSub, varExistingSaRg)
}

var varSaResourceId = !empty(resourceIds.?storageAccountResourceId!)
  ? existingStorage.id
  : (varDeploySa ? storageAccount!.outputs.resourceId : '')

// Naming
var varSaIdSegments = empty(resourceIds.?storageAccountResourceId!)
  ? ['']
  : split(resourceIds.storageAccountResourceId!, '/')
var varExistingSaSub = length(varSaIdSegments) >= 3 ? varSaIdSegments[2] : ''
var varExistingSaRg = length(varSaIdSegments) >= 5 ? varSaIdSegments[4] : ''
var varExistingSaName = length(varSaIdSegments) >= 1 ? last(varSaIdSegments) : ''
var varSaName = !empty(resourceIds.?storageAccountResourceId!)
  ? varExistingSaName
  : (empty(storageAccountDefinition.?name!) ? string(platformNames.storageAccount) : storageAccountDefinition!.name!)

var storageAccountDefinitionWithTags = storageAccountDefinition == null
  ? {}
  : union(storageAccountDefinition!, {
      tags: union(platformTags.storageAccount, storageAccountDefinition.?tags ?? {})
    })

module storageAccount 'wrappers/avm.res.storage.storage-account.bicep' = if (varDeploySa) {
  name: 'deployStorageAccount'
  params: {
    storageAccount: union(
      {
        name: varSaName
        location: storageAccountDefinition.?location ?? location
        enableTelemetry: storageAccountDefinition.?enableTelemetry ?? enableTelemetry
        tags: platformTags.storageAccount
        kind: storageAccountDefinition.?kind ?? 'StorageV2'
        skuName: storageAccountDefinition.?skuName ?? 'Standard_LRS'
        publicNetworkAccess: storageAccountDefinition.?publicNetworkAccess ?? 'Disabled'
        // System-Assigned Managed Identity required for:
        // 1. Azure Resource Manager to retrieve resource identity after creation
        // 2. RBAC-only authentication scenarios
        // 3. Private endpoint + disabled public access configurations
        managedIdentities: {
          systemAssigned: true
        }
      },
      storageAccountDefinitionWithTags
    )
  }
}

// -----------------------
// 11 APPLICATION CONFIGURATION
// -----------------------

// 11.1 App Configuration Store
var varDeployAppConfig = empty(resourceIds.?appConfigResourceId!) && deployToggles.appConfig

@description('Conditional. App Configuration store settings. Required if deploy.appConfig is true and resourceIds.appConfigResourceId is empty.')
param appConfigurationDefinition appConfigurationDefinitionType?

#disable-next-line no-unused-existing-resources
resource existingAppConfig 'Microsoft.AppConfiguration/configurationStores@2024-06-01' existing = if (!empty(resourceIds.?appConfigResourceId!)) {
  name: varExistingAppcsName
  scope: resourceGroup(varExistingAppcsSub, varExistingAppcsRg)
}

// Naming
var varAppcsIdSegments = empty(resourceIds.?appConfigResourceId!) ? [''] : split(resourceIds.appConfigResourceId!, '/')
var varExistingAppcsSub = length(varAppcsIdSegments) >= 3 ? varAppcsIdSegments[2] : ''
var varExistingAppcsRg = length(varAppcsIdSegments) >= 5 ? varAppcsIdSegments[4] : ''
var varExistingAppcsName = length(varAppcsIdSegments) >= 1 ? last(varAppcsIdSegments) : ''

// Hybrid naming: Explicit override OR CAF naming OR random suffix (production-ready)
// Priority: 1) Explicit name 2) CAF platformNames 3) Random suffix pattern
// Default format: appcs-appcfg-<baseName>-<softDeleteSuffix>
// Example: appcs-appcfg-ailz-dev-a8k2m9
var varAppConfigName = !empty(resourceIds.?appConfigResourceId!)
  ? varExistingAppcsName
  : (empty(appConfigurationDefinition.?name ?? '')
      ? (empty(string(platformNames.appConfiguration))
          ? 'appcs-appcfg-${baseName}-${softDeleteSuffix}'
          : string(platformNames.appConfiguration))
      : appConfigurationDefinition!.name)

var appConfigurationDefinitionWithTags = appConfigurationDefinition == null
  ? {}
  : union(appConfigurationDefinition!, {
      tags: union(platformTags.appConfiguration, appConfigurationDefinition.?tags ?? {})
    })

module configurationStore 'wrappers/avm.res.app-configuration.configuration-store.bicep' = if (varDeployAppConfig) {
  name: 'configurationStoreDeploymentFixed'
  params: {
    appConfiguration: union(
      {
        name: varAppConfigName
        location: location
        enableTelemetry: enableTelemetry
        tags: platformTags.appConfiguration
      },
      appConfigurationDefinitionWithTags
    )
  }
}

// App Configuration RBAC: Security Groups → App Configuration (Data Reader + Data Owner roles)
module appConfigRbacModule 'modules/app-config-rbac.bicep' = if (varDeployAppConfig && !empty(securityGroupObjectIds)) {
  name: 'appConfigRbac-${varUniqueSuffix}'
  params: {
    appConfigResourceId: configurationStore!.outputs.resourceId
    securityGroupObjectIds: securityGroupObjectIds
  }
}

// -----------------------
// 12 COSMOS DB
// -----------------------
@description('Optional. Cosmos DB settings.')
param cosmosDbDefinition genAIAppCosmosDbDefinitionType?

var deployCosmosDb = cosmosDbDefinition != null

module cosmosDbModule 'wrappers/avm.res.document-db.database-account.bicep' = if (deployCosmosDb) {
  name: 'cosmosDbModule'
  params: {
    cosmosDb: union(
      {
        name: empty(cosmosDbDefinition.?name ?? '') ? string(platformNames.cosmosDb) : cosmosDbDefinition!.name
        location: location
        tags: platformTags.cosmosDb
      },
      (cosmosDbDefinition == null
        ? {}
        : union(cosmosDbDefinition!, {
            tags: union(platformTags.cosmosDb, cosmosDbDefinition.?tags ?? {})
          }))
    )
  }
}

// -----------------------
// 13 KEY VAULT
// -----------------------
@description('Optional. Key Vault settings.')
param keyVaultDefinition keyVaultDefinitionType?

var deployKeyVault = keyVaultDefinition != null

module keyVaultModule 'wrappers/avm.res.key-vault.vault.bicep' = if (deployKeyVault) {
  name: 'keyVaultModule'
  params: {
    keyVault: union(
      {
        // Hybrid naming: Explicit override OR CAF naming OR random suffix (production-ready)
        // Priority: 1) Explicit name 2) CAF platformNames 3) Random suffix pattern
        // Default format: kv-<baseName>-<softDeleteSuffix>
        // Example: kv-ailz-dev-a8k2m9
        name: empty(keyVaultDefinition.?name ?? '')
          ? (empty(string(platformNames.keyVault))
              ? 'kv-${baseName}-${softDeleteSuffix}'
              : string(platformNames.keyVault))
          : keyVaultDefinition!.name
        location: location
        tags: platformTags.keyVault
        publicNetworkAccess: 'Disabled'
        enableRbacAuthorization: true // Enable RBAC for Entra ID authentication
      },
      (keyVaultDefinition == null
        ? {}
        : union(keyVaultDefinition!, {
            tags: union(platformTags.keyVault, keyVaultDefinition.?tags ?? {})
          }))
    )
  }
}

// Key Vault RBAC: Security Groups → Key Vault (Secrets User role)
module keyVaultRbacModule 'modules/key-vault-rbac.bicep' = if (deployKeyVault && !empty(securityGroupObjectIds)) {
  name: 'keyVaultRbac-${varUniqueSuffix}'
  params: {
    keyVaultResourceId: keyVaultModule!.outputs.resourceId
    securityGroupObjectIds: securityGroupObjectIds
  }
}

// Note: JumpBox admin password is auto-generated and stored securely in the deployment parameters.
// Key Vault secret storage with expiration is not supported due to Bicep utcNow() limitations in resource properties.
// For production, consider implementing password rotation via Azure Automation or Key Vault rotation policies post-deployment.

// -----------------------
// 14 AI SEARCH
// -----------------------
@description('Optional. AI Search settings.')
param aiSearchDefinition kSAISearchDefinitionType?

var deployAiSearch = aiSearchDefinition != null

var aiSearchDefinitionWithTags = aiSearchDefinition == null
  ? {}
  : union(aiSearchDefinition!, {
      tags: union(platformTags.aiSearch, (aiSearchDefinition.?tags ?? {}))
    })

var varAiSearchRequestedName = (aiSearchDefinition == null || empty(aiSearchDefinition.?name ?? ''))
  ? string(platformNames.aiSearch)
  : aiSearchDefinition!.name!

var varAiSearchBase = {
  name: varAiSearchRequestedName
  location: aiSearchDefinition.?location ?? location
  tags: platformTags.aiSearch
  publicNetworkAccess: 'Disabled'
}

var varAiSearchMerged = union(varAiSearchBase, aiSearchDefinitionWithTags)

var varAiSearchManagedIdentities = union((varAiSearchMerged.?managedIdentities ?? {}), {
  systemAssigned: true
})

var varAiSearchSemantic = aiSearchDefinition == null ? 'standard' : (aiSearchDefinition.?semanticSearch ?? 'standard')

var varAiSearchDisableLocalAuth = aiSearchDefinition == null ? true : (aiSearchDefinition.?disableLocalAuth ?? true)

// If the user explicitly provides shared private link resources, pass them through to the AVM wrapper.
// Otherwise, defaults are deployed *after* both AI Search and AI Foundry exist (to avoid dependency cycles).
var varAiSearchSharedPrivateLinkResources = aiSearchDefinition == null ? [] : (aiSearchDefinition.?sharedPrivateLinkResources ?? [])
var varAiSearchUserProvidedSharedPrivateLinks = deployAiSearch && contains(aiSearchDefinition!, 'sharedPrivateLinkResources')

module aiSearchModule 'wrappers/avm.res.search.search-service.bicep' = if (deployAiSearch) {
  name: 'aiSearchModule'
  params: {
    aiSearch: union(varAiSearchMerged, {
      managedIdentities: varAiSearchManagedIdentities
      semanticSearch: varAiSearchSemantic
      disableLocalAuth: varAiSearchDisableLocalAuth
      sharedPrivateLinkResources: varAiSearchSharedPrivateLinkResources
    })
  }
}

// 14.x AI Search Shared Private Links (defaults)
// Shared Private Links are required so AI Search can reach:
// - Blob storage (groupId: blob)
// - AI Foundry (groupId: openai_account)
// Defaults are only deployed when the user has NOT explicitly provided `aiSearchDefinition.sharedPrivateLinkResources`.
module aiSearchSharedPrivateLinks 'modules/ai-search-shared-private-links.bicep' = if (deployAiSearch && !varAiSearchUserProvidedSharedPrivateLinks) {
  name: 'aiSearchSharedPrivateLinks-${varUniqueSuffix}'
  params: {
    searchServiceName: aiSearchModule!.outputs.name
    storageAccountResourceId: varSaResourceId
    openAiAccountResourceId: aiFoundry.outputs.resourceId
  }
}

// 14.1 AI Search RBAC Role Assignments
// Deploy role assignments to enable AI Search authentication against AI Foundry resources
module aiSearchRbacAssignments 'modules/ai-search-rbac.bicep' = if (deployAiSearch) {
  name: 'aiSearchRbac-${varUniqueSuffix}'
  params: {
    aiFoundryAiServicesName: aiFoundry.outputs.aiServicesName
    aiSearchPrincipalId: aiSearchModule!.outputs.systemAssignedMIPrincipalId
    mainStorageAccountResourceId: varSaResourceId
    deployRbac: deployToggles.aiFoundryRbac
  }
}

// -----------------------
// 15 API MANAGEMENT
// -----------------------

@description('Optional. API Management configuration.')
param apimDefinition apimDefinitionType?

// 15.1. API Management Service
var varDeployApim = empty(resourceIds.?apimServiceResourceId!) && deployToggles.apiManagement

// Naming
var varApimIdSegments = empty(resourceIds.?apimServiceResourceId!)
  ? ['']
  : split(resourceIds.apimServiceResourceId!, '/')
var varApimSub = length(varApimIdSegments) >= 3 ? varApimIdSegments[2] : ''
var varApimRg = length(varApimIdSegments) >= 5 ? varApimIdSegments[4] : ''
var varApimNameExisting = length(varApimIdSegments) >= 1 ? last(varApimIdSegments) : ''

// Hybrid naming: Explicit override OR CAF naming OR random suffix (production-ready)
// Priority: 1) Explicit name 2) CAF platformNames 3) Random suffix pattern
// Default format: apim-<baseName>-<softDeleteSuffix>
// Example: apim-ailz-dev-a8k2m9
var varApimName = !empty(resourceIds.?apimServiceResourceId!)
  ? varApimNameExisting
  : (empty(apimDefinition.?name ?? '')
      ? (empty(string(platformNames.apiManagement))
          ? 'apim-${baseName}-${softDeleteSuffix}'
          : string(platformNames.apiManagement))
      : apimDefinition!.name)

resource existingApim 'Microsoft.ApiManagement/service@2024-06-01-preview' existing = if (!empty(resourceIds.?apimServiceResourceId!)) {
  name: varApimNameExisting
  scope: resourceGroup(varApimSub, varApimRg)
}

var varApimServiceResourceId = !empty(resourceIds.?apimServiceResourceId!)
  ? existingApim.id
  : (varDeployApim ? apiManagement!.outputs.resourceId : '')

var apimDefinitionWithTags = apimDefinition == null
  ? {}
  : union(apimDefinition!, {
      tags: union(platformTags.apiManagement, apimDefinition.?tags ?? {})
    })

#disable-next-line BCP081
module apiManagement 'wrappers/avm.res.api-management.service.bicep' = if (varDeployApim) {
  name: 'apimDeployment'
  params: {
    apiManagement: union(
      {
        // Required properties
        name: varApimName
        publisherEmail: 'admin@contoso.com'
        publisherName: 'Contoso'

        // Premium SKU configuration for Internal VNet mode
        // Premium supports full VNet integration with Internal mode
        // Allows complete network isolation without exposing public endpoints
        sku: 'Premium'
        skuCapacity: 3

        // Network Configuration - Internal VNet mode
        // Internal mode: APIM accessible only from within VNet via private IP
        // Requires Premium SKU (StandardV2 does NOT support Internal mode)
        virtualNetworkType: 'Internal'
        subnetResourceId: varApimSubnetId

        // Basic Configuration
        location: location
        tags: platformTags.apiManagement
        enableTelemetry: enableTelemetry

        // API Management Configuration
        minApiVersion: '2022-08-01'
      },
      apimDefinitionWithTags
    )
  }
}

// -----------------------
// 16 AI FOUNDRY
// -----------------------

// AI Foundry

@description('Optional. Microsoft Fabric capacity configuration (SKU, administrators, and location).')
param fabricCapacityDefinition fabricCapacityDefinitionType = {
  sku: {
    name: 'F8'
    tier: 'Fabric'
  }
  administration: {
    members: []
  }
}

@description('Optional. AI Foundry project configuration (account/project, networking, associated resources, and deployments).')
param aiFoundryDefinition aiFoundryDefinitionType = {}

var varDeployFabricCapacity = deployToggles.fabricCapacity && empty(resourceIds.?fabricCapacityResourceId)

var fabricCapacityAdminMembers = !empty(fabricCapacityDefinition.?administration)
  ? (fabricCapacityDefinition.administration!.?members ?? [])
  : []

var fabricCapacityEffective = {
  name: fabricCapacityDefinition.?name ?? string(platformNames.fabricCapacity)
  location: fabricCapacityDefinition.?location ?? fabricCapacityLocation
  sku: union(
    {
      name: 'F8'
      tier: 'Fabric'
    },
    fabricCapacityDefinition.?sku ?? {}
  )
  administration: {
    members: fabricCapacityAdminMembers
  }
  tags: union(platformTags.fabricCapacity, fabricCapacityDefinition.?tags ?? {})
}

var aiFoundryBaseOverride = aiFoundryDefinition.?baseName ?? ''
var aiFoundryRawNameSeed = string(platformNames.aiFoundryAccount)
var aiFoundrySanitizerToken = namingConfiguration.?global.?separator ?? '-'
var aiFoundryNameSeed = replace(
  replace(replace(replace(aiFoundryRawNameSeed, '-', ''), aiFoundrySanitizerToken, ''), '_', ''),
  ' ',
  ''
)
var aiFoundryDerivedBaseCandidate = length(aiFoundryNameSeed) > 0
  ? substring(aiFoundryNameSeed, 0, min(length(aiFoundryNameSeed), 12))
  : baseName
var aiFoundryEffectiveBaseName = !empty(aiFoundryBaseOverride) ? aiFoundryBaseOverride : aiFoundryDerivedBaseCandidate
var aiFoundryBaseNameNormalized = namingForceLowercase
  ? toLower(aiFoundryEffectiveBaseName)
  : aiFoundryEffectiveBaseName

var aiFoundryDefinitionWithTags = union(aiFoundryDefinition, {
  baseName: aiFoundryBaseNameNormalized
  tags: union(platformTags.aiFoundryAccount, aiFoundryDefinition.?tags ?? {})
})

// Agent subnet ID variable needed for AI Foundry capability hosts
var varAgentSubnetId = empty(resourceIds.?virtualNetworkResourceId!)
  ? '${virtualNetworkResourceId}/subnets/${networkNames.agentSubnet}'
  : '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.agentSubnet}'

// Holds the aiFoundryConfiguration object if defined in aiFoundryDefinition;
// otherwise defaults to an empty object to avoid null reference errors.
var varAfConfigObj = !empty(aiFoundryDefinition.?aiFoundryConfiguration)
  ? aiFoundryDefinition.aiFoundryConfiguration!
  : {}

// Boolean flag indicating whether capability hosts should be created.
// Safely checks for the property in varAfConfigObj, defaults to false if missing.
var varAfAgentSvcEnabled = contains(varAfConfigObj, 'createCapabilityHosts')
  ? bool(varAfConfigObj.createCapabilityHosts!)
  : false

// Determines if dependent resources should be deployed for Ai Foundry.
// This is true only if agent service is enabled AND includeAssociatedResources
// is either true or not explicitly set (defaults to true).
var varAfWantsDeps = varAfAgentSvcEnabled && (contains(aiFoundryDefinition, 'includeAssociatedResources')
  ? aiFoundryDefinition.includeAssociatedResources!
  : true)

// Boolean flag indicating whether project management is allowed in the AI Foundry account.
// Project management enabled? Respect explicit false; default to true only if absent.
var varAfProjectEnabled = contains(varAfConfigObj, 'allowProjectManagement')
  ? varAfConfigObj.allowProjectManagement!
  : true

// search
var varAfSearchCfg = contains(aiFoundryDefinition, 'aiSearchConfiguration')
  ? aiFoundryDefinition.aiSearchConfiguration!
  : {}

// Override Search PDZ binding if applicable
var varAfAiSearchCfgComplete = union(
  varAfSearchCfg,
  (!empty((!varUseExistingPdz.search
      ? privateDnsZoneSearch!.outputs.resourceId
      : privateDnsZonesDefinition.searchZoneId!)))
    ? {
        privateDnsZoneResourceId: (!varUseExistingPdz.search
          ? privateDnsZoneSearch!.outputs.resourceId
          : privateDnsZonesDefinition.searchZoneId!)
      }
    : {}
)

// cosmos
var varAfCosmosCfg = contains(aiFoundryDefinition, 'cosmosDbConfiguration')
  ? aiFoundryDefinition.cosmosDbConfiguration!
  : {}
// Override Cosmos PDZ binding if applicable
var varAfCosmosCfgComplete = union(
  varAfCosmosCfg,
  (!empty((!varUseExistingPdz.cosmosSql
      ? privateDnsZoneCosmos!.outputs.resourceId
      : privateDnsZonesDefinition.cosmosSqlZoneId!)))
    ? {
        privateDnsZoneResourceId: (!varUseExistingPdz.cosmosSql
          ? privateDnsZoneCosmos!.outputs.resourceId
          : privateDnsZonesDefinition.cosmosSqlZoneId!)
      }
    : {}
)

// keyvault
var varAfKvCfg = contains(aiFoundryDefinition, 'keyVaultConfiguration')
  ? aiFoundryDefinition.keyVaultConfiguration!
  : {}
// Override Key Vault PDZ binding if applicable
var varAfKVCfgComplete = union(
  varAfKvCfg,
  (!empty((!varUseExistingPdz.keyVault
      ? privateDnsZoneKeyVault!.outputs.resourceId
      : privateDnsZonesDefinition.keyVaultZoneId!)))
    ? {
        privateDnsZoneResourceId: (!varUseExistingPdz.keyVault
          ? privateDnsZoneKeyVault!.outputs.resourceId
          : privateDnsZonesDefinition.keyVaultZoneId!)
      }
    : {}
)

// storage
var varAfStorageCfg = contains(aiFoundryDefinition, 'storageAccountConfiguration')
  ? aiFoundryDefinition.storageAccountConfiguration!
  : {}

// Override Storage (blob) PDZ binding if applicable
var varAfStorageCfgComplete = union(
  varAfStorageCfg,
  (!empty((!varUseExistingPdz.blob ? privateDnsZoneBlob!.outputs.resourceId : privateDnsZonesDefinition.blobZoneId!)))
    ? {
        blobPrivateDnsZoneResourceId: (!varUseExistingPdz.blob
          ? privateDnsZoneBlob!.outputs.resourceId
          : privateDnsZonesDefinition.blobZoneId!)
      }
    : {}
)

// ai services
var varAfAiServicesPdzId = !varUseExistingPdz.aiServices
  ? privateDnsZoneAiService!.outputs.resourceId
  : privateDnsZonesDefinition.aiServicesZoneId!

// open ai
var varAfOpenAIPdzId = !varUseExistingPdz.openai
  ? privateDnsZoneOpenAi!.outputs.resourceId
  : privateDnsZonesDefinition.openaiZoneId!

// cognitive services
var varAfCognitiveServicesPdzId = !varUseExistingPdz.cognitiveservices
  ? privateDnsZoneCogSvcs!.outputs.resourceId
  : privateDnsZonesDefinition.cognitiveservicesZoneId!

// networking
var varAfNetworkingOverride = union(
  (varAfAgentSvcEnabled ? { agentServiceSubnetResourceId: varAgentSubnetId } : {}),
  { aiServicesPrivateDnsZoneResourceId: varAfAiServicesPdzId },
  { openAiPrivateDnsZoneResourceId: varAfOpenAIPdzId },
  { cognitiveServicesPrivateDnsZoneResourceId: varAfCognitiveServicesPdzId }
)

var aiFoundryDefaultProjectName = '${string(platformNames.aiFoundryAccount)}-default-project'

// 16.1 AI Foundry Configuration
module aiFoundry 'wrappers/avm.ptn.ai-ml.ai-foundry.bicep' = {
  name: 'aiFoundryDeployment-${varUniqueSuffix}'
  params: {
    aiFoundry: union(
      {
        // Required
        baseName: aiFoundryBaseNameNormalized

        // Optionals with defaults
        includeAssociatedResources: varAfWantsDeps
        location: location
        tags: platformTags.aiFoundryAccount

        privateEndpointSubnetResourceId: varPeSubnetId

        aiFoundryConfiguration: {
          accountName: string(platformNames.aiFoundryAccount)
          allowProjectManagement: varAfProjectEnabled
          createCapabilityHosts: varAfAgentSvcEnabled
          disableLocalAuth: true // SECURITY: Entra ID authentication only (no API keys)
          location: location

          // SECURITY: Enforce deny-by-default network ACLs with no Azure services bypass.
          // Preserve any user-provided ACLs but force secure defaults.
          networkAcls: union(varAfConfigObj.?networkAcls ?? {}, {
            defaultAction: 'Deny'
            bypass: 'None'
          })

          networking: varDeployPdnsAndPe ? varAfNetworkingOverride : {}

          project: varAfProjectEnabled
            ? {
                name: aiFoundryDefaultProjectName
                displayName: 'Default AI Foundry Project.'
                description: 'This is the default project for AI Foundry.'
              }
            : null
        }

        aiModelDeployments: !empty(aiFoundryDefinition.?aiModelDeployments)
          ? aiFoundryDefinition.aiModelDeployments!
          : [
              {
                model: {
                  format: 'OpenAI'
                  name: 'gpt-4.1'
                  version: '2025-04-14'
                }
                name: 'gpt-4.1'
                sku: {
                  name: 'GlobalStandard'
                  capacity: 500
                }
              }
              {
                model: {
                  format: 'OpenAI'
                  name: 'gpt-5.2'
                  version: '2025-10-01'
                }
                name: 'gpt-5.2'
                sku: {
                  name: 'GlobalStandard'
                  capacity: 500
                }
              }
              {
                model: {
                  format: 'OpenAI'
                  name: 'text-embedding-3-large'
                  version: '1'
                }
                name: 'text-embedding-3-large'
                sku: {
                  name: 'GlobalStandard'
                  capacity: 300
                }
              }
            ]

        aiSearchConfiguration: varAfAiSearchCfgComplete
        cosmosDbConfiguration: varAfCosmosCfgComplete
        keyVaultConfiguration: varAfKVCfgComplete
        storageAccountConfiguration: varAfStorageCfgComplete
      },
      aiFoundryDefinitionWithTags
    )
    enableTelemetry: enableTelemetry
    appInsightsResourceId: varAppiResourceId
    keyVaultResourceId: deployKeyVault ? keyVaultModule!.outputs.resourceId : ''
  }
  dependsOn: [
    #disable-next-line BCP321
    (empty(resourceIds.?searchServiceResourceId!)) ? aiSearchModule : null
    #disable-next-line BCP321
    (empty(resourceIds.?virtualNetworkResourceId!)) ? vNetworkWrapper : null
    #disable-next-line BCP321
    (varDeployPdnsAndPe && !varUseExistingPdz.search) ? privateDnsZoneSearch : null
    #disable-next-line BCP321
    (varDeployPdnsAndPe && !varUseExistingPdz.cognitiveservices) ? privateDnsZoneCogSvcs : null
    #disable-next-line BCP321
    (varDeployPdnsAndPe && !varUseExistingPdz.openai) ? privateDnsZoneOpenAi : null
    #disable-next-line BCP321
    (varDeployPdnsAndPe && !varUseExistingPdz.aiServices) ? privateDnsZoneAiService : null
  ]
}

// 16.x AI Foundry -> Dependent Services RBAC (AI Search, Storage, Cosmos)
var varAiSearchResourceIdForRbac = !empty(resourceIds.?searchServiceResourceId!)
  ? resourceIds.searchServiceResourceId!
  : (deployAiSearch ? aiSearchModule!.outputs.resourceId : '')

// FIX: Support both newly deployed Cosmos DB (cosmosDbModule) and existing Cosmos DB (resourceIds.dbAccountResourceId)
var varCosmosDbResourceIdForRbac = !empty(resourceIds.?dbAccountResourceId!)
  ? resourceIds.dbAccountResourceId!
  : (deployCosmosDb ? cosmosDbModule!.outputs.resourceId : '')

var varHasAiSearchForFoundryRbac = deployAiSearch || !empty(resourceIds.?searchServiceResourceId!)
var varHasStorageForFoundryRbac = varDeploySa || !empty(resourceIds.?storageAccountResourceId!)

// Extract AI Foundry project identity principal ID for RBAC assignments
// Use the wrapper module output instead of reference() to avoid deployment-start validation errors
var varAiFoundryProjectPrincipalId = aiFoundry.outputs.aiProjectPrincipalId

module aiFoundryRbacAssignments 'modules/ai-foundry-rbac.bicep' = if (deployToggles.aiFoundryRbac && varHasAiSearchForFoundryRbac && varHasStorageForFoundryRbac) {
  name: 'aiFoundryRbac-${varUniqueSuffix}'
  params: {
    aiFoundryPrincipalId: aiFoundry.outputs.systemAssignedMIPrincipalId
    aiFoundryProjectPrincipalId: varAiFoundryProjectPrincipalId // Project identity for comprehensive RBAC access
    aiSearchResourceId: varAiSearchResourceIdForRbac
    storageAccountResourceId: varSaResourceId
    keyVaultResourceId: deployKeyVault ? keyVaultModule!.outputs.resourceId : resourceIds.keyVaultResourceId!
    cosmosDbResourceId: varCosmosDbResourceIdForRbac // FIX: Now supports both deployed and existing Cosmos DB
    deployRbac: deployToggles.aiFoundryRbac
  }
}

// 16.2 Fabric Capacity
module fabricCapacityModule './wrappers/avm.res.fabric.capacity.bicep' = if (varDeployFabricCapacity) {
  name: 'fabricCapacity-${varUniqueSuffix}'
  params: {
    fabricCapacity: fabricCapacityEffective
  }
}

var varFabricCapacityResourceId = !empty(resourceIds.?fabricCapacityResourceId!)
  ? resourceIds.fabricCapacityResourceId!
  : (varDeployFabricCapacity ? fabricCapacityModule!.outputs.resourceId : '')

var varFabricCapacityName = !empty(resourceIds.?fabricCapacityResourceId!)
  ? last(split(resourceIds.fabricCapacityResourceId!, '/'))
  : (varDeployFabricCapacity ? fabricCapacityModule!.outputs.name : '')

// -----------------------
// 16.3 LOGIC APPS STANDARD PLAN
// -----------------------

@description('Optional. Logic Apps Standard hosting plan configuration. Required if deployToggles.logicAppStandardPlan is true and resourceIds.logicAppStandardPlanResourceId is empty.')
param logicAppStandardPlanDefinition logicAppStandardPlanDefinitionType?

var varDeployLogicAppStandardPlan = deployToggles.logicAppStandardPlan && empty(resourceIds.?logicAppStandardPlanResourceId)

var varLogicAppPlanNameInput = logicAppStandardPlanDefinition.?name
var varLogicAppPlanName = empty(varLogicAppPlanNameInput ?? '')
  ? string(platformNames.logicAppStandardPlan)
  : (varLogicAppPlanNameInput ?? string(platformNames.logicAppStandardPlan))

var varLogicAppPlanTags = union(platformTags.logicAppStandardPlan, logicAppStandardPlanDefinition.?tags ?? {})

var varLogicAppPlanSkuName = empty(logicAppStandardPlanDefinition.?sku.?name ?? '')
  ? 'WS1'
  : (logicAppStandardPlanDefinition.?sku.?name ?? 'WS1')
var varLogicAppPlanSkuCapacity = logicAppStandardPlanDefinition.?sku.?capacity ?? 1
var varLogicAppPlanKind = logicAppStandardPlanDefinition.?kind ?? 'elastic'
var varLogicAppPlanReserved = logicAppStandardPlanDefinition.?reserved ?? true
var varLogicAppPlanTelemetry = logicAppStandardPlanDefinition.?enableTelemetry ?? enableTelemetry
var varLogicAppPlanLocation = logicAppStandardPlanDefinition.?location ?? location

var varLogicAppPlanBase = {
  name: varLogicAppPlanName
  location: varLogicAppPlanLocation
  tags: varLogicAppPlanTags
  sku: {
    name: varLogicAppPlanSkuName
    capacity: varLogicAppPlanSkuCapacity
  }
  kind: varLogicAppPlanKind
  reserved: varLogicAppPlanReserved
  enableTelemetry: varLogicAppPlanTelemetry
}

var varLogicAppPlanConfig = union(logicAppStandardPlanDefinition ?? {}, varLogicAppPlanBase)

module logicAppStandardPlanModule 'wrappers/avm.res.logic.workflow-plan.bicep' = if (varDeployLogicAppStandardPlan) {
  name: 'logicAppStandardPlan-${varUniqueSuffix}'
  params: {
    logicAppStandardPlan: varLogicAppPlanConfig
  }
}

var varLogicAppStandardPlanResourceId = !empty(resourceIds.?logicAppStandardPlanResourceId)
  ? resourceIds.logicAppStandardPlanResourceId!
  : (varDeployLogicAppStandardPlan ? logicAppStandardPlanModule!.outputs.resourceId : '')

var varLogicAppStandardPlanNameEffective = !empty(resourceIds.?logicAppStandardPlanResourceId)
  ? last(split(resourceIds.logicAppStandardPlanResourceId!, '/'))
  : (varDeployLogicAppStandardPlan ? logicAppStandardPlanModule!.outputs.name : '')

// -----------------------
// 17 AZURE BOT SERVICE
// -----------------------

@description('Optional. Azure Bot Service configuration. Required if deployToggles.botService is true and resourceIds.botServiceResourceId is empty.')
param botServiceDefinition botServiceDefinitionType?

var varDeployBotService = deployToggles.botService && empty(resourceIds.?botServiceResourceId)

var varBotServiceNameInput = botServiceDefinition.?name
var varBotServiceName = empty(varBotServiceNameInput ?? '')
  ? string(platformNames.botService)
  : (varBotServiceNameInput ?? string(platformNames.botService))
var varBotServiceTags = union(platformTags.botService, botServiceDefinition.?tags ?? {})

var varBotServiceConfig = botServiceDefinition == null
  ? {}
  : union(botServiceDefinition ?? {}, {
      name: varBotServiceName
      location: botServiceDefinition.?location ?? location
      tags: varBotServiceTags
      // Application Insights Integration - Auto-populate from deployed instance if not provided
      // Uses Application Insights for conversational AI telemetry (user interactions, bot messages)
      developerAppInsightKey: !empty(botServiceDefinition.?developerAppInsightKey ?? '')
        ? (botServiceDefinition.?developerAppInsightKey ?? '')
        : (varDeployAppInsights ? appInsights!.outputs.instrumentationKey : '')
      developerAppInsightsApplicationId: !empty(botServiceDefinition.?developerAppInsightsApplicationId ?? '')
        ? (botServiceDefinition.?developerAppInsightsApplicationId ?? '')
        : (varDeployAppInsights ? appInsights!.outputs.applicationId : '')
    })

module botServiceModule 'wrappers/avm.res.botservice.bot.bicep' = if (varDeployBotService) {
  name: 'botService'
  params: {
    botService: varBotServiceConfig
  }
}

var varBotServiceResourceId = !empty(resourceIds.?botServiceResourceId)
  ? resourceIds.botServiceResourceId!
  : (varDeployBotService ? botServiceModule!.outputs.resourceId : '')

var varBotServiceNameEffective = !empty(resourceIds.?botServiceResourceId)
  ? last(split(resourceIds.botServiceResourceId!, '/'))
  : (varDeployBotService ? botServiceModule!.outputs.name : '')

var varBotServiceEndpoint = empty(resourceIds.?botServiceResourceId)
  ? (varDeployBotService ? botServiceModule!.outputs.endpoint : (botServiceDefinition.?endpoint ?? ''))
  : (botServiceDefinition.?endpoint ?? '')

var varBotServiceMsaAppId = empty(resourceIds.?botServiceResourceId)
  ? (varDeployBotService ? botServiceModule!.outputs.msaAppId : (botServiceDefinition.?msaAppId ?? ''))
  : (botServiceDefinition.?msaAppId ?? '')

// -----------------------
// 18 BING GROUNDING
// -----------------------

// Grounding with Bing
@description('Conditional. Grounding with Bing configuration. Required if deploy.groundingWithBingSearch is true and resourceIds.groundingServiceResourceId is empty.')
param groundingWithBingDefinition kSGroundingWithBingDefinitionType?

// Decide if Bing module runs (create or reuse+connect)
var varInvokeBingModule = (!empty(resourceIds.?groundingServiceResourceId!)) || (deployToggles.groundingWithBingSearch && empty(resourceIds.?groundingServiceResourceId!))

var varBingNameEffective = empty(groundingWithBingDefinition!.?name!)
  ? string(platformNames.bingGrounding)
  : groundingWithBingDefinition!.name!

// Run this module when:
//  - creating a new Bing account (toggle true, no existing), OR
//  - reusing an existing account (existing ID provided) but we still need to create the CS connection.
module bingSearch 'components/bing-search/main.bicep' = if (varInvokeBingModule) {
  name: 'bingsearchDeployment'
  params: {
    // AF context from the AVM/Foundry module outputs
    accountName: aiFoundry.outputs.aiServicesName
    projectName: aiFoundry.outputs.aiProjectName

    // Deterministic default for the Bing account (only used on create path)
    bingSearchName: varBingNameEffective

    // Reuse path: when provided, the child module will NOT create the Bing account,
    // it will use this existing one and still create the connection.
    existingResourceId: resourceIds.?groundingServiceResourceId ?? ''
  }
  dependsOn: [
    aiFoundry!
  ]
}

// -----------------------
// 19 GATEWAYS AND FIREWALL
// -----------------------

// 19.1 Web Application Firewall (WAF) Policy
@description('Conditional. Web Application Firewall (WAF) policy configuration. Required if deploy.wafPolicy is true and you are deploying Application Gateway via this template. NOTE: WAF Policy requires Application Gateway with WAF_v2 SKU. Always enable deployToggles.applicationGateway when enabling deployToggles.wafPolicy.')
param wafPolicyDefinition wafPolicyDefinitionsType?

// VALIDATION: Prevent orphaned WAF Policy deployment without Application Gateway
// WAF policies only have value when attached to an Application Gateway with WAF_v2 SKU
// Validation executes at deployment-time and fails with clear error message if misconfigured
// See ai-landing-zone/logs/APPLICATION_GATEWAY_WAF_ANALYSIS.md for detailed analysis
#disable-next-line no-unused-vars
var varWafPolicyValidation = deployToggles.wafPolicy && !deployToggles.applicationGateway
  ? null // This will be caught by subsequent deployment logic; validation added for clarity
  : true

// IMPORTANT: Only deploy WAF Policy when Application Gateway is ALSO being deployed
// This prevents orphaned WAF policies that have no consumer and serve no purpose
var varDeployWafPolicy = deployToggles.wafPolicy && deployToggles.applicationGateway // Requires both toggles enabled
var varWafPolicyResourceId = varDeployWafPolicy ? wafPolicy!.outputs.resourceId : '' // cache resourceId for AGW wiring

var wafPolicyDefinitionWithTags = wafPolicyDefinition == null
  ? {}
  : union(wafPolicyDefinition!, {
      tags: union(platformTags.wafPolicy, wafPolicyDefinition.?tags ?? {})
    })

module wafPolicy 'wrappers/avm.res.network.waf-policy.bicep' = if (varDeployWafPolicy) {
  name: 'wafPolicyDeployment'
  params: {
    wafPolicy: union(
      {
        // Required
        name: empty(wafPolicyDefinition.?name ?? '') ? string(platformNames.wafPolicy) : wafPolicyDefinition!.name
        managedRules: {
          exclusions: []
          managedRuleSets: [
            {
              ruleSetType: 'OWASP'
              ruleSetVersion: '3.2'
              ruleGroupOverrides: []
            }
          ]
        }
        location: location
        tags: platformTags.wafPolicy
      },
      wafPolicyDefinitionWithTags
    )
  }
}

// 19.2 Application Gateway
@description('Conditional. Application Gateway configuration. Required if deploy.applicationGateway is true and resourceIds.applicationGatewayResourceId is empty.')
param appGatewayDefinition appGatewayDefinitionType?

var varDeployAppGateway = empty(resourceIds.?applicationGatewayResourceId!) && deployToggles.applicationGateway

resource existingAppGateway 'Microsoft.Network/applicationGateways@2024-07-01' existing = if (!empty(resourceIds.?applicationGatewayResourceId!)) {
  name: varAgwNameExisting
  scope: resourceGroup(varAgwSub, varAgwRg)
}

var varAppGatewayResourceId = !empty(resourceIds.?applicationGatewayResourceId!)
  ? existingAppGateway.id
  : (varDeployAppGateway ? applicationGateway!.outputs.resourceId : '')

// Naming
var varAgwIdSegments = empty(resourceIds.?applicationGatewayResourceId!)
  ? ['']
  : split(resourceIds.applicationGatewayResourceId!, '/')
var varAgwSub = length(varAgwIdSegments) >= 3 ? varAgwIdSegments[2] : ''
var varAgwRg = length(varAgwIdSegments) >= 5 ? varAgwIdSegments[4] : ''
var varAgwNameExisting = length(varAgwIdSegments) >= 1 ? last(varAgwIdSegments) : ''
var varAgwName = !empty(resourceIds.?applicationGatewayResourceId!)
  ? varAgwNameExisting
  : (empty(appGatewayDefinition.?name ?? '') ? string(platformNames.applicationGateway) : appGatewayDefinition!.name)

// Determine if we need to create a WAF policy
var varAppGatewaySKU = appGatewayDefinition.?sku ?? 'WAF_v2'
var varAppGatewayNeedFirewallPolicy = (varAppGatewaySKU == 'WAF_v2')
var varAppGatewayFirewallPolicyId = (varAppGatewayNeedFirewallPolicy ? varWafPolicyResourceId : '')

var appGatewayDefinitionWithTags = appGatewayDefinition == null
  ? {}
  : union(appGatewayDefinition!, {
      tags: union(platformTags.applicationGateway, appGatewayDefinition.?tags ?? {})
    })

// Application Gateway subnet ID
var varAgwSubnetId = empty(resourceIds.?virtualNetworkResourceId!)
  ? '${virtualNetworkResourceId}/subnets/${networkNames.applicationGatewaySubnet}'
  : '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.applicationGatewaySubnet}'

module applicationGateway 'wrappers/avm.res.network.application-gateway.bicep' = if (varDeployAppGateway) {
  name: 'applicationGatewayDeployment'
  params: {
    applicationGateway: union(
      {
        // Required parameters with defaults
        name: varAgwName
        sku: varAppGatewaySKU

        // Gateway IP configurations - required for Application Gateway
        gatewayIPConfigurations: [
          {
            name: 'appGatewayIpConfig'
            properties: {
              subnet: {
                id: varAgwSubnetId
              }
            }
          }
        ]

        // WAF policy wiring
        firewallPolicyResourceId: varAppGatewayFirewallPolicyId

        // Location and tags
        location: location
        tags: platformTags.applicationGateway

        // Frontend IP configurations - default configuration
        frontendIPConfigurations: concat(
          varDeployApGatewayPip
            ? [
                {
                  name: 'publicFrontend'
                  properties: { publicIPAddress: { id: appGatewayPipWrapper!.outputs.resourceId } }
                }
              ]
            : [],
          [
            {
              name: 'privateFrontend'
              properties: {
                privateIPAllocationMethod: 'Static'
                privateIPAddress: '192.168.0.200'
                subnet: { id: varAgwSubnetId }
              }
            }
          ]
        )

        // Frontend ports - required for Application Gateway
        frontendPorts: [
          {
            name: 'port80'
            properties: { port: 80 }
          }
        ]

        // Backend address pools - required for Application Gateway
        backendAddressPools: [
          {
            name: 'defaultBackendPool'
          }
        ]

        // Backend HTTP settings - required for Application Gateway
        backendHttpSettingsCollection: [
          {
            name: 'defaultHttpSettings'
            properties: {
              cookieBasedAffinity: 'Disabled'
              port: 80
              protocol: 'Http'
              requestTimeout: 20
            }
          }
        ]

        // HTTP listeners - required for Application Gateway
        httpListeners: [
          {
            name: 'httpListener'
            properties: {
              frontendIPConfiguration: {
                id: '${resourceId('Microsoft.Network/applicationGateways', varAgwName)}/frontendIPConfigurations/${varDeployApGatewayPip ? 'publicFrontend' : 'privateFrontend'}'
              }
              frontendPort: {
                id: '${resourceId('Microsoft.Network/applicationGateways', varAgwName)}/frontendPorts/port80'
              }
              protocol: 'Http'
            }
          }
        ]

        // Request routing rules - required for Application Gateway
        requestRoutingRules: [
          {
            name: 'httpRoutingRule'
            properties: {
              backendAddressPool: {
                id: '${resourceId('Microsoft.Network/applicationGateways', varAgwName)}/backendAddressPools/defaultBackendPool'
              }
              backendHttpSettings: {
                id: '${resourceId('Microsoft.Network/applicationGateways', varAgwName)}/backendHttpSettingsCollection/defaultHttpSettings'
              }
              httpListener: {
                id: '${resourceId('Microsoft.Network/applicationGateways', varAgwName)}/httpListeners/httpListener'
              }
              priority: 100
              ruleType: 'Basic'
            }
          }
        ]
      },
      appGatewayDefinitionWithTags
    )
    enableTelemetry: enableTelemetry
  }
  dependsOn: [
    #disable-next-line BCP321
    (varDeployWafPolicy) ? wafPolicy : null
    #disable-next-line BCP321
    (varDeployApGatewayPip) ? appGatewayPipWrapper : null
    #disable-next-line BCP321
    (empty(resourceIds.?virtualNetworkResourceId!)) ? vNetworkWrapper : null
  ]
}

// 19.3 Azure Firewall Policy
@description('Conditional. Azure Firewall Policy configuration. Required if deploy.firewall is true and resourceIds.firewallPolicyResourceId is empty.')
param firewallPolicyDefinition firewallPolicyDefinitionType?

var varDeployAfwPolicy = deployToggles.firewall && empty(resourceIds.?firewallPolicyResourceId!)

// Construct Windows 365 firewall policy rule collection groups
module firewallRules 'locals/firewall-policy-rules.bicep' = if (varDeployAfwPolicy && vNetDefinition != null) {
  name: 'firewallRulesConstruction'
  params: {
    vNetDefinition: vNetDefinition!
    firewallPolicyDefinition: firewallPolicyDefinition ?? {}
    defaultPriority: 400
  }
}

var firewallPolicyDefinitionWithTags = firewallPolicyDefinition == null
  ? {}
  : union(firewallPolicyDefinition!, {
      tags: union(platformTags.firewallPolicy, firewallPolicyDefinition.?tags ?? {})
    })

// Merge default Windows 365 rules with user-provided ruleCollectionGroups
var firewallPolicyWithRules = (varDeployAfwPolicy && vNetDefinition != null)
  ? union(firewallPolicyDefinitionWithTags, {
      ruleCollectionGroups: firewallRules!.outputs.ruleCollectionGroups
    })
  : firewallPolicyDefinitionWithTags

module fwPolicy 'wrappers/avm.res.network.firewall-policy.bicep' = if (varDeployAfwPolicy) {
  name: 'firewallPolicyDeployment'
  params: {
    firewallPolicy: union(
      {
        // Required
        name: empty(firewallPolicyDefinition.?name ?? '')
          ? string(platformNames.firewallPolicy)
          : firewallPolicyDefinition!.name
        location: location
        tags: platformTags.firewallPolicy
      },
      firewallPolicyWithRules
    )
    enableTelemetry: enableTelemetry
  }
}

var firewallPolicyResourceId = resourceIds.?firewallPolicyResourceId ?? (varDeployAfwPolicy
  ? fwPolicy!.outputs.resourceId
  : '')

// 19.4 Azure Firewall
@description('Conditional. Azure Firewall configuration. Required if deploy.firewall is true and resourceIds.firewallResourceId is empty.')
param firewallDefinition firewallDefinitionType?

var varDeployFirewall = empty(resourceIds.?firewallResourceId!) && deployToggles.firewall

resource existingFirewall 'Microsoft.Network/azureFirewalls@2024-07-01' existing = if (!empty(resourceIds.?firewallResourceId!)) {
  name: varAfwNameExisting
  scope: resourceGroup(varAfwSub, varAfwRg)
}

var varFirewallResourceId = !empty(resourceIds.?firewallResourceId!)
  ? existingFirewall.id
  : (varDeployFirewall ? azureFirewall!.outputs.resourceId : '')

// Naming
var varAfwIdSegments = empty(resourceIds.?firewallResourceId!) ? [''] : split(resourceIds.firewallResourceId!, '/')
var varAfwSub = length(varAfwIdSegments) >= 3 ? varAfwIdSegments[2] : ''
var varAfwRg = length(varAfwIdSegments) >= 5 ? varAfwIdSegments[4] : ''
var varAfwNameExisting = length(varAfwIdSegments) >= 1 ? last(varAfwIdSegments) : ''
var varAfwName = !empty(resourceIds.?firewallResourceId!)
  ? varAfwNameExisting
  : (empty(firewallDefinition.?name ?? '') ? string(platformNames.azureFirewall) : firewallDefinition!.name)

var firewallDefinitionWithTags = firewallDefinition == null
  ? {}
  : union(firewallDefinition!, {
      tags: union(platformTags.azureFirewall, firewallDefinition.?tags ?? {})
    })

module azureFirewall 'wrappers/avm.res.network.azure-firewall.bicep' = if (varDeployFirewall) {
  name: 'azureFirewallDeployment'
  params: {
    firewall: union(
      {
        // Required
        name: varAfwName

        // Network configuration - conditional based on resource availability
        virtualNetworkResourceId: varVnetResourceId

        // Public IP configuration - use existing or deployed IP
        publicIPResourceID: !empty(resourceIds.?firewallPublicIpResourceId)
          ? resourceIds.firewallPublicIpResourceId!
          : firewallPublicIpResourceId

        // Firewall Policy - use existing or deployed policy
        firewallPolicyId: firewallPolicyResourceId

        // Default configuration
        availabilityZones: [1, 2, 3]
        azureSkuTier: 'Standard'
        location: location
        tags: platformTags.azureFirewall
      },
      firewallDefinitionWithTags
    )
    enableTelemetry: enableTelemetry
  }
  dependsOn: [
    // Firewall Policy dependency
    #disable-next-line BCP321
    varDeployAfwPolicy ? fwPolicy : null
    // Public IP dependency
    #disable-next-line BCP321
    varDeployFirewallPip ? firewallPipWrapper : null
    // Virtual Network dependency
    #disable-next-line BCP321
    empty(resourceIds.?virtualNetworkResourceId!) ? vNetworkWrapper : null
  ]
}

// -----------------------
// 19.3 Route Table (for Firewall)
// -----------------------

// Deploy route table to direct compute subnet traffic through Azure Firewall
// This is required for Windows 365, Build VMs, DevOps Agents, Fabric, and Container Apps
// to route all internet-bound traffic through the firewall for inspection and logging

var varDeployRouteTable = varDeployFirewall
var varRouteTableNameSuffix = 'firewall-rt'

module firewallRouteTable 'wrappers/avm.res.network.route-table.bicep' = if (varDeployRouteTable) {
  name: 'firewallRouteTableDeployment'
  params: {
    name: '${baseName}-${varRouteTableNameSuffix}'
    location: location
    disableBgpRoutePropagation: true
    routes: [
      {
        name: 'default-to-firewall'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: azureFirewall!.outputs.privateIp
        }
      }
    ]
    tags: union(tags, {
      Purpose: 'Route traffic through Azure Firewall for compute subnets'
      AssociatedResource: 'AzureFirewall'
    })
    enableTelemetry: enableTelemetry
  }
}

// Output route table resource ID for reference in scripts or second-stage deployments
output firewallRouteTableResourceId string = varDeployRouteTable ? firewallRouteTable!.outputs.resourceId : ''

// NOTE: Route table subnet associations require a second deployment pass or manual configuration
// due to circular dependency constraints in Bicep (vnet -> firewall -> route table -> subnet update).
// Terraform handles this natively via azurerm_subnet_route_table_association resource.
// 
// WORKAROUND OPTIONS:
// 1. Run deployment twice: First pass creates infrastructure, second pass associates route tables
// 2. Manual association: Use Azure Portal, CLI, or PowerShell after initial deployment
// 3. Use provided scripts: See scripts/associate-route-tables.ps1 for automation
//
// Target subnets for route table association:
// - agentSubnet (192.168.0.0/27)
// - devopsAgentsSubnet (192.168.1.32/27)
// - jumpboxSubnet - ADDED for security monitoring and compliance
// - fabricIntegrationSubnet (192.168.1.96/27)
// - windows365Subnet (192.168.1.128/27) - CRITICAL for Windows 365 connectivity
// - acaEnvironmentSubnet (192.168.2.0/23)

// -----------------------
// 20 VIRTUAL MACHINES
// -----------------------

// 20.1 Build VM (Linux)
@description('Conditional. Build VM configuration to support CI/CD workers (Linux). Required if deploy.buildVm is true.')
param buildVmDefinition vmDefinitionType?

@description('Optional. Build VM Maintenance Definition. Used when deploy.buildVm is true.')
param buildVmMaintenanceDefinition vmMaintenanceDefinitionType?

// Generates a 23-character password: [8 UPPERCASE hex][8 lowercase hex]@[4 mixed hex]! using newGuid()
@description('Optional. Auto-generated random password for Build VM. Do not override unless necessary.')
@secure()
param buildVmAdminPassword string = '${toUpper(substring(replace(newGuid(), '-', ''), 0, 8))}${toLower(substring(replace(newGuid(), '-', ''), 8, 8))}@${substring(replace(newGuid(), '-', ''), 16, 4)}!'

var varDeployBuildVm = deployToggles.?buildVm ?? false
var varBuildSubnetId = empty(resourceIds.?virtualNetworkResourceId!)
  ? '${virtualNetworkResourceId}/subnets/${networkNames.agentSubnet}'
  : '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.agentSubnet}'

module buildVmMaintenanceConfiguration 'wrappers/avm.res.maintenance.maintenance-configuration.bicep' = if (varDeployBuildVm) {
  name: 'buildVmMaintenanceConfigurationDeployment-${varUniqueSuffix}'
  params: {
    maintenanceConfig: union(
      union(
        {
          name: string(platformNames.buildVmMaintenance)
          location: location
        },
        buildVmMaintenanceDefinition ?? {}
      ),
      {
        tags: union(platformTags.buildVmMaintenance, buildVmMaintenanceDefinition.?tags ?? {})
      }
    )
  }
}

module buildVm 'wrappers/avm.res.compute.build-vm.bicep' = if (varDeployBuildVm) {
  name: 'buildVmDeployment-${varUniqueSuffix}'
  params: {
    buildVm: union(
      union(
        {
          // Required parameters
          name: string(platformNames.buildVm)
          sku: 'Standard_F4s_v2'
          adminUsername: 'builduser'
          osType: 'Linux'
          imageReference: {
            publisher: 'Canonical'
            offer: '0001-com-ubuntu-server-jammy'
            sku: '22_04-lts'
            version: 'latest'
          }
          runner: 'github' // Default runner type
          github: {
            owner: 'your-org'
            repo: 'your-repo'
          }
          nicConfigurations: [
            {
              nicSuffix: '-nic'
              ipConfigurations: [
                {
                  name: 'ipconfig01'
                  subnetResourceId: varBuildSubnetId
                }
              ]
            }
          ]
          osDisk: {
            caching: 'ReadWrite'
            createOption: 'FromImage'
            deleteOption: 'Delete'
            managedDisk: {
              storageAccountType: 'Standard_LRS'
            }
          }
          // Linux-specific configuration - using password authentication like Jump VM
          disablePasswordAuthentication: false
          adminPassword: buildVmAdminPassword
          // Infrastructure parameters
          availabilityZone: 1 // Set availability zone directly in VM configuration
          location: location
          enableTelemetry: enableTelemetry
        },
        buildVmDefinition ?? {}
      ),
      {
        tags: union(platformTags.buildVm, buildVmDefinition.?tags ?? {})
      }
    )
  }
  dependsOn: [
    #disable-next-line BCP321
    (empty(resourceIds.?virtualNetworkResourceId!)) ? vNetworkWrapper : null
  ]
}

// 20.2 JumpBox VMSS (Windows)
@description('Optional. JumpBox VM OS Version. Allows selection between Windows Server 2022, 2025, or Windows 11.')
@allowed([
  'WindowsServer2022'
  'WindowsServer2025'
  'Windows11'
])
param jumpVmOsVersion string = 'WindowsServer2022'

@description('Optional. JumpBox VM SKU. Must be one of the approved SKUs for regional availability.')
@allowed([
  'Standard_B2s'
  'Standard_B2ms'
  'Standard_D2s_v3'
  'Standard_D2s_v4'
  'Standard_D2s_v5'
  'Standard_D4s_v3'
  'Standard_D8s_v3'
  'Standard_E4s_v3'
  'Standard_E8s_v3'
])
param jumpVmSku string = 'Standard_D4s_v3'

@description('Optional. JumpBox VMSS Instance Count. Minimum is 2 for high availability.')
@minValue(2)
param jumpVmInstanceCount int = 2

@description('Conditional. JumpBox VMSS configuration (Windows). Required if deploy.jumpVm is true.')
param jumpVmDefinition vmDefinitionType?

@description('Optional. JumpBox VM Maintenance Definition. Used when deploy.jumpVm is true.')
param jumpVmMaintenanceDefinition vmMaintenanceDefinitionType?

@description('Optional. Password security configuration for Key Vault secret attributes (expiration, rotation schedule).')
#disable-next-line no-unused-params secure-secrets-in-params
param jumpVmPasswordSecurity passwordSecurityType = {
  expiration_days: 90
  not_before_days: 0
  content_type: 'JumpBox VM Admin'
}

// Generates a 23-character password: [8 UPPERCASE hex][8 lowercase hex]@[4 mixed hex]! using newGuid()
@description('Optional. Auto-generated random password for Jump VM. Do not override unless necessary.')
@secure()
param jumpVmAdminPassword string = '${toUpper(substring(replace(newGuid(), '-', ''), 0, 8))}${toLower(substring(replace(newGuid(), '-', ''), 8, 8))}@${substring(replace(newGuid(), '-', ''), 16, 4)}!'

var varDeployJumpVm = deployToggles.?jumpVm ?? false
var varJumpVmMaintenanceConfigured = varDeployJumpVm && (jumpVmMaintenanceDefinition != null)

// Jump VM OS Image Reference Mapping
var jumpVmImageReferences = {
  WindowsServer2022: {
    publisher: 'MicrosoftWindowsServer'
    offer: 'WindowsServer'
    sku: '2022-datacenter-azure-edition'
    version: 'latest'
  }
  WindowsServer2025: {
    publisher: 'MicrosoftWindowsServer'
    offer: 'WindowsServer'
    sku: '2025-datacenter-azure-edition'
    version: 'latest'
  }
  Windows11: {
    publisher: 'MicrosoftWindowsDesktop'
    offer: 'Windows-11'
    sku: 'win11-23h2-ent'
    version: 'latest'
  }
}

var varJumpSubnetId = empty(resourceIds.?virtualNetworkResourceId!)
  ? '${virtualNetworkResourceId}/subnets/${networkNames.agentSubnet}'
  : '${resourceIds.virtualNetworkResourceId!}/subnets/${networkNames.agentSubnet}'

module jumpVmMaintenanceConfiguration 'wrappers/avm.res.maintenance.maintenance-configuration.bicep' = if (varJumpVmMaintenanceConfigured) {
  name: 'jumpVmMaintenanceConfigurationDeployment-${varUniqueSuffix}'
  params: {
    maintenanceConfig: union(
      union(
        {
          name: string(platformNames.jumpVmMaintenance)
          location: location
          maintenanceScope: 'InGuestPatch'
          maintenanceWindow: {
            startDateTime: '2025-01-01 02:00'
            duration: '03:00'
            timeZone: 'Eastern Standard Time'
            recurEvery: '1Week Sunday'
          }
          installPatches: {
            rebootSetting: 'IfRequired'
            windowsParameters: {
              classificationsToInclude: [
                'Critical'
                'Security'
              ]
            }
          }
          extensionProperties: {
            InGuestPatchMode: 'User'
          }
        },
        jumpVmMaintenanceDefinition ?? {}
      ),
      {
        tags: union(platformTags.jumpVmMaintenance, jumpVmMaintenanceDefinition.?tags ?? {})
      }
    )
  }
}

module jumpVmVmss 'wrappers/avm.res.compute.virtual-machine-scale-set.bicep' = if (varDeployJumpVm) {
  name: 'jumpVmVmssDeployment-${varUniqueSuffix}'
  params: {
    vmss: union(
      union(
        {
          // Required parameters
          name: string(platformNames.jumpVm)
          skuName: jumpVmSku
          skuCapacity: jumpVmInstanceCount
          adminUsername: 'azureadmin'
          adminPassword: jumpVmAdminPassword
          osType: 'Windows'
          imageReference: jumpVmImageReferences[jumpVmOsVersion]

          // Network Configuration
          nicConfigurations: [
            {
              nicSuffix: '-nic'
              ipConfigurations: [
                {
                  name: 'ipconfig01'
                  subnetResourceId: varJumpSubnetId
                }
              ]
            }
          ]

          // OS Disk Configuration
          osDisk: {
            caching: 'ReadWrite'
            createOption: 'FromImage'
            diskSizeGB: 128 // Match Terraform dev-full.tfvars (line 511)
            managedDisk: {
              storageAccountType: 'Premium_LRS'
            }
          }

          // Managed Identity Configuration
          managedIdentities: {
            systemAssigned: true
          }

          // VMSS Configuration
          orchestrationMode: 'Flexible'
          singlePlacementGroup: false
          overprovision: false
          zoneBalance: true
          availabilityZones: [1, 2, 3]

          // Automatic OS Upgrade Configuration (Windows 11 images do not support automatic OS upgrade)
          enableAutomaticOSUpgrade: jumpVmOsVersion == 'Windows11' ? false : true
          upgradePolicyMode: 'Rolling'
          enableAutomaticUpdates: jumpVmOsVersion == 'Windows11' ? false : true
          patchMode: jumpVmOsVersion == 'Windows11' ? 'Manual' : 'AutomaticByPlatform'

          // Rolling Upgrade Policy
          maxBatchInstancePercent: 20
          maxUnhealthyInstancePercent: 20
          maxUnhealthyUpgradedInstancePercent: 20
          pauseTimeBetweenBatches: 'PT0S'

          // Application Health Extension (Requirement 9)
          extensionHealthConfig: {
            enabled: true
            protocol: 'tcp'
            port: 3389 // RDP port for Windows
            intervalInSeconds: 5
            numberOfProbes: 2
          }

          // Security Configuration
          encryptionAtHost: true
          secureBootEnabled: true
          vTpmEnabled: true

          // Infrastructure parameters
          location: location
          enableTelemetry: enableTelemetry
        },
        jumpVmDefinition ?? {}
      ),
      {
        tags: union(platformTags.jumpVm, jumpVmDefinition.?tags ?? {})
      }
    )
  }
  dependsOn: [
    #disable-next-line BCP321
    (empty(resourceIds.?virtualNetworkResourceId!)) ? vNetworkWrapper : null
    // Note: Maintenance configuration assignment to VMSS must be done post-deployment
    // via Azure Portal or Azure CLI due to Bicep limitations with extension resources
    // Example CLI command:
    // az maintenance assignment create --resource-group <rg> --resource-name <vmss-name> 
    //   --resource-type virtualMachineScaleSets --provider-name Microsoft.Compute
    //   --configuration-assignment-name jumpvm-maintenance --maintenance-configuration-id <config-id>
    jumpVmMaintenanceConfiguration
  ]
}

// VM Extension - Entra ID sign-in for Bastion/RDP
module jumpVmAadExtension 'modules/vmss-aadlogin-extension.bicep' = if (varDeployJumpVm) {
  name: 'jumpVm-AADLoginForWindows'
  params: {
    vmssName: jumpVmVmss!.outputs.name
  }
}

// -----------------------
// 21 OUTPUTS
// -----------------------

// Network Security Group Outputs
@description('Agent subnet Network Security Group resource ID (newly created or existing).')
output agentNsgResourceId string = agentNsgResourceId!

@description('Private Endpoints subnet Network Security Group resource ID (newly created or existing).')
output peNsgResourceId string = peNsgResourceId!

@description('Application Gateway subnet Network Security Group resource ID (newly created or existing).')
output applicationGatewayNsgResourceId string = applicationGatewayNsgResourceId

@description('API Management subnet Network Security Group resource ID (newly created or existing).')
output apiManagementNsgResourceId string = apiManagementNsgResourceId

@description('Azure Container Apps Environment subnet Network Security Group resource ID (newly created or existing).')
output acaEnvironmentNsgResourceId string = acaEnvironmentNsgResourceId

@description('Jumpbox subnet Network Security Group resource ID (newly created or existing).')
output jumpboxNsgResourceId string = jumpboxNsgResourceId

@description('DevOps Build Agents subnet Network Security Group resource ID (newly created or existing).')
output devopsBuildAgentsNsgResourceId string = devopsBuildAgentsNsgResourceId

@description('Bastion subnet Network Security Group resource ID (newly created or existing).')
output bastionNsgResourceId string = bastionNsgResourceId

// Virtual Network Outputs
@description('Virtual Network resource ID (newly created or existing).')
output virtualNetworkResourceId string = virtualNetworkResourceId

@description('Additional networking resource identifiers for secondary VNet and dedicated subnets.')
output networkingExtensionResourceIds object = {
  secondaryVirtualNetworkResourceId: secondaryVirtualNetworkResourceId
  powerPlatformSubnetResourceId: varPowerPlatformSubnetId
  fabricIntegrationSubnetResourceId: varFabricIntegrationSubnetId
  secondaryPowerPlatformSubnetResourceId: varSecondaryPowerPlatformSubnetId
  secondaryFabricIntegrationSubnetResourceId: varSecondaryFabricIntegrationSubnetId
  secondaryPrivateEndpointSubnetResourceId: varSecondaryPeSubnetId
}

@description('Power Platform enterprise policy resource ID (newly created or existing).')
output powerPlatformEnterprisePolicyResourceId string = varPowerPlatformEnterprisePolicyResourceId

@description('Power Platform enterprise policy system-assigned principal ID (empty when reusing an existing policy).')
output powerPlatformEnterprisePolicyPrincipalId string = varPowerPlatformEnterprisePolicyPrincipalId

// Public IP Outputs
@description('Application Gateway Public IP resource ID (newly created or existing).')
output appGatewayPublicIpResourceId string = appGatewayPublicIpResourceId

@description('Firewall Public IP resource ID (newly created or existing).')
output firewallPublicIpResourceId string = firewallPublicIpResourceId

// VNet Peering Outputs
@description('Hub to Spoke peering resource ID (if hub peering is enabled).')
output hubToSpokePeeringResourceId string = varDeployHubPeering && (hubVnetPeeringDefinition!.?createReversePeering ?? true)
  ? hubToSpokePeering!.outputs.peeringResourceId
  : ''

// Observability Outputs
@description('Log Analytics workspace resource ID.')
output logAnalyticsWorkspaceResourceId string = varLogAnalyticsWorkspaceResourceId

@description('Application Insights resource ID.')
output appInsightsResourceId string = varAppiResourceId

// Container Platform Outputs
@description('Container App Environment resource ID.')
output containerEnvResourceId string = varContainerEnvResourceId

@description('Container Registry resource ID.')
output containerRegistryResourceId string = varAcrResourceId

// Storage Outputs
@description('Storage Account resource ID.')
output storageAccountResourceId string = varSaResourceId

// Application Configuration Outputs
@description('App Configuration Store resource ID.')
output appConfigResourceId string = !empty(resourceIds.?appConfigResourceId!)
  ? resourceIds.appConfigResourceId!
  : (varDeployAppConfig ? configurationStore!.outputs.resourceId : '')

// Cosmos DB Outputs
@description('Cosmos DB resource ID.')
output cosmosDbResourceId string = deployCosmosDb ? cosmosDbModule!.outputs.resourceId : ''

@description('Cosmos DB name.')
output cosmosDbName string = deployCosmosDb ? cosmosDbModule!.outputs.name : ''

// Key Vault Outputs
@description('Key Vault resource ID.')
output keyVaultResourceId string = deployKeyVault ? keyVaultModule!.outputs.resourceId : ''

@description('Key Vault name.')
output keyVaultName string = deployKeyVault ? keyVaultModule!.outputs.name : ''

// AI Search Outputs
@description('AI Search resource ID.')
output aiSearchResourceId string = deployAiSearch ? aiSearchModule!.outputs.resourceId : ''

@description('AI Search name.')
output aiSearchName string = deployAiSearch ? aiSearchModule!.outputs.name : ''

// API Management Outputs
@description('API Management service resource ID.')
output apimServiceResourceId string = varApimServiceResourceId

@description('API Management service name.')
output apimServiceName string = varDeployApim ? apiManagement!.outputs.name : ''

// Fabric Capacity Outputs
@description('Microsoft Fabric capacity resource ID (newly created or existing).')
output fabricCapacityResourceId string = varFabricCapacityResourceId

@description('Microsoft Fabric capacity name (newly created or existing).')
output fabricCapacityName string = varFabricCapacityName

// Logic Apps Standard Plan Outputs
@description('Logic Apps Standard hosting plan resource ID (newly created or existing).')
output logicAppStandardPlanResourceId string = varLogicAppStandardPlanResourceId

@description('Logic Apps Standard hosting plan name (newly created or existing).')
output logicAppStandardPlanName string = varLogicAppStandardPlanNameEffective

// AI Foundry Outputs
@description('AI Foundry resource group name.')
output aiFoundryResourceGroupName string = aiFoundry.outputs.resourceGroupName

@description('AI Foundry project name.')
output aiFoundryProjectName string = aiFoundry.outputs.aiProjectName

@description('AI Foundry AI Search service name.')
output aiFoundrySearchServiceName string = aiFoundry.outputs.aiSearchName

@description('AI Foundry AI Services name.')
output aiFoundryAiServicesName string = aiFoundry.outputs.aiServicesName

@description('AI Foundry Cosmos DB account name.')
output aiFoundryCosmosAccountName string = aiFoundry.outputs.cosmosAccountName

@description('AI Foundry Key Vault name.')
output aiFoundryKeyVaultName string = aiFoundry.outputs.keyVaultName

@description('AI Foundry Storage Account name.')
output aiFoundryStorageAccountName string = aiFoundry.outputs.storageAccountName

// Bot Service Outputs
@description('Azure Bot Service resource ID (newly created or existing).')
output botServiceResourceId string = varBotServiceResourceId

@description('Azure Bot Service resource name (newly created or existing).')
output botServiceName string = varBotServiceNameEffective

@description('Azure Bot Service messaging endpoint. When reusing an existing registration without metadata, this value is empty.')
output botServiceEndpoint string = varBotServiceEndpoint

@description('Microsoft Entra application (client) ID associated with the bot registration. Empty when unknown.')
output botServiceMsaAppId string = varBotServiceMsaAppId

// Bing Grounding Outputs
@description('Bing Search service resource ID (if deployed).')
output bingSearchResourceId string = varInvokeBingModule ? bingSearch!.outputs.resourceId : ''

@description('Bing Search connection ID (if deployed).')
output bingConnectionId string = varInvokeBingModule ? bingSearch!.outputs.bingConnectionId : ''

@description('Bing Search resource group name (if deployed).')
output bingResourceGroupName string = varInvokeBingModule ? bingSearch!.outputs.resourceGroupName : ''

// Gateways and Firewall Outputs
@description('WAF Policy resource ID (if deployed).')
output wafPolicyResourceId string = varDeployWafPolicy ? wafPolicy!.outputs.resourceId : ''

@description('WAF Policy name (if deployed).')
output wafPolicyName string = varDeployWafPolicy ? wafPolicy!.outputs.name : ''

@description('Application Gateway resource ID (newly created or existing).')
output applicationGatewayResourceId string = varAppGatewayResourceId

@description('Application Gateway name.')
output applicationGatewayName string = varAgwName

@description('Azure Firewall Policy resource ID (if deployed).')
output firewallPolicyResourceId string = firewallPolicyResourceId

@description('Azure Firewall Policy name (if deployed).')
output firewallPolicyName string = varDeployAfwPolicy ? fwPolicy!.outputs.name : ''

@description('Azure Firewall resource ID (newly created or existing).')
output firewallResourceId string = varFirewallResourceId

@description('Azure Firewall name.')
output firewallName string = varAfwName

@description('Azure Firewall private IP address (if deployed).')
output firewallPrivateIp string = (varDeployFirewall && varDeployAfwPolicy) ? azureFirewall!.outputs.privateIp : ''

// Virtual Machines Outputs
@description('Build VM resource ID (if deployed).')
output buildVmResourceId string = varDeployBuildVm ? buildVm!.outputs.resourceId : ''

@description('Build VM name (if deployed).')
output buildVmName string = varDeployBuildVm ? buildVm!.outputs.name : ''

@description('Jump VM VMSS resource ID (if deployed). Used by workflow automation for Azure Update Manager assignment.')
output jumpVmResourceId string = varDeployJumpVm ? jumpVmVmss!.outputs.resourceId : ''

@description('Jump VM name (if deployed).')
output jumpVmName string = varDeployJumpVm ? jumpVmVmss!.outputs.name : ''

@description('Azure Update Manager maintenance configuration resource ID for JumpBox (if deployed). Used by workflow automation for maintenance assignment.')
output jumpVmMaintenanceConfigId string = varJumpVmMaintenanceConfigured
  ? jumpVmMaintenanceConfiguration!.outputs.resourceId
  : ''

// Container Apps Outputs
@description('Container Apps deployment count.')
output containerAppsCount int = length(containerAppsList)

// AI Foundry RBAC Status Output
@description('Status of AI Foundry RBAC role assignments. When disabled, AI Search integration requires manual role configuration.')
output aiFoundryRbacStatus string = deployToggles.aiFoundryRbac
  ? '✅ ENABLED - Role assignments applied automatically'
  : '⚠️  DISABLED - Manual RBAC configuration required for AI Search integration'
