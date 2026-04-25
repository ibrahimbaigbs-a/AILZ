metadata name = 'AI/ML Landing Zone - Phase 3 (Management & Bastion)'
metadata description = 'Phase 3: JumpBox VMs, Azure Bastion, DevOps Build Agents, Management NSGs. Depends on Phase 1 (VNet, Log Analytics, Storage).'

targetScope = 'resourceGroup'

// ============================================================================
// TYPE IMPORTS
// ============================================================================

import {
  cafNamingConfigurationType
  tagsType
} from './common/types.bicep'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Required. Per-service deployment toggles.')
param deployToggles object = {
  jumpVm: true
  bastionHost: true
  bastionNsg: true
  jumpboxNsg: true
  devopsBuildAgentsNsg: false // Optional
  buildVm: false // Optional
  penTestNsg: false // Optional — JIT-compatible NSG for pen-test VMs on PenTestSubnet (no Firewall UDR)
}

@description('Optional. Azure region for Phase 3 resources. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Optional. CAF naming configuration with global settings and per-resource overrides.')
param namingConfiguration cafNamingConfigurationType

@description('Optional. Tags to apply to all deployed resources.')
param tags tagsType = {}

@description('Optional. Microsoft Entra security group Object IDs used by workflows to derive RBAC role assignments. Included for centralized phased-parameter compatibility; may be unused within this phase template.')
#disable-next-line no-unused-params
param securityGroupObjectIds array = []

@description('Optional. Resource ID of the Log Analytics workspace created in Phase 1. When provided, Phase 3 will deploy diagnostic settings for supported resources (e.g., Bastion Public IP) into this workspace.')
param logAnalyticsWorkspaceResourceId string = ''

@description('Optional. VMSS hostname version suffix for generating unique computerNamePrefix values. Bump this (e.g., v1 -> v2) when encountering Microsoft Entra device hostname collisions. Independent of softDeleteSuffixVersion to prevent duplicate Key Vault/Storage resources on redeployment.')
param vmssHostnameVersion string = 'v1'

@description('Optional. Unique deployment identifier (e.g., GitHub run ID) to ensure VMSS hostname uniqueness across redeployments. Prevents Entra device hostname collisions when VMSS instances are deleted/recreated. Leave empty to use resource group + VMSS name only.')
param deploymentId string = ''

@description('Required. Resource ID of the Virtual Network created in Phase 1.')
param virtualNetworkResourceId string

@description('Required. Resource ID of the Jumpbox Subnet created in Phase 1.')
param jumpboxSubnetResourceId string

@description('Optional. Resource ID of the DevOps Build Agents Subnet created in Phase 1. Required when deploying Build VM.')
param devOpsBuildSubnetResourceId string = ''

@description('Optional. Operating system version for JumpBox Virtual Machine Scale Set.')
@allowed([
  'WindowsServer2022'
  'WindowsServer2025'
  'Windows11'
])
param jumpboxOsVersion string = 'WindowsServer2022'

@description('Optional. Virtual machine SKU (size) for JumpBox instances.')
param jumpboxSku string = 'Standard_D4s_v3'

@description('Optional. Enable accelerated networking on JumpBox VMSS NICs. Defaults to false to avoid SKU incompatibility errors (e.g., B-series).')
param jumpboxAcceleratedNetworking bool = false

@description('Optional. Number of virtual machine instances in the JumpBox scale set.')
param jumpboxInstanceCount int = 2

@description('Optional. MDM enrollment identifier for AADLoginForWindows. Leave empty for standard Azure AD join without MDM enrollment (recommended for Azure VMs). Only set this if you require Intune MDM auto-enrollment with your tenant MDM App ID.')
param jumpboxMdmId string = ''

@description('Optional. RBAC role assignments for users to sign in to JumpBox VMSS. Required for Entra ID authentication. Users need either "Virtual Machine Administrator Login" or "Virtual Machine User Login" role to RDP into the VMs.')
param jumpboxRoleAssignments array = [
  {
    principalId: 'ab164b42-9ed9-40ce-ab12-fdabb92e232c'
    roleDefinitionIdOrName: 'Virtual Machine Administrator Login'
    principalType: 'Group'
  }
]

@description('Optional. Availability zones for JumpBox VMSS. Dynamically determined by workflow based on region and SKU availability. Empty array disables zonal deployment.')
param availabilityZones array = ['1', '2', '3']

@description('Optional. Auto-generated random password for JumpBox VMSS admin user.')
@secure()
param jumpboxAdminPassword string = '${toUpper(substring(replace(newGuid(), '-', ''), 0, 8))}${toLower(substring(replace(newGuid(), '-', ''), 8, 8))}@${substring(replace(newGuid(), '-', ''), 16, 4)}!'

// ----------------------------------------------------------------------------
// Build VM Parameters
// ----------------------------------------------------------------------------

@description('Optional. Operating system version for Build VM Virtual Machine Scale Set.')
@allowed([
  'Ubuntu2004LTS'
  'Ubuntu2204LTS'
])
param buildVmOsVersion string = 'Ubuntu2204LTS'

@description('Optional. Virtual machine SKU (size) for Build VM instances.')
param buildVmSku string = 'Standard_D4s_v3'

@description('Optional. Enable accelerated networking on Build VM VMSS NICs. Defaults to false to avoid SKU incompatibility errors (e.g., B-series).')
param buildVmAcceleratedNetworking bool = false

@description('Optional. Number of virtual machine instances in the Build VM scale set.')
param buildVmInstanceCount int = 2

@description('Optional. MDM enrollment identifier for AADSSHLoginForLinux. Leave empty to skip Intune/MDM auto-enrollment for Build VM VMSS.')
param buildVmMdmId string = ''

@description('Optional. RBAC role assignments for users to sign in to Build VM VMSS. Required for Entra ID authentication. Users need either "Virtual Machine Administrator Login" or "Virtual Machine User Login" role to SSH into the VMs.')
param buildVmRoleAssignments array = [
  {
    principalId: 'ab164b42-9ed9-40ce-ab12-fdabb92e232c'
    roleDefinitionIdOrName: 'Virtual Machine Administrator Login'
    principalType: 'Group'
  }
]

@description('Optional. Auto-generated random password for Build VM VMSS admin user.')
@secure()
param buildVmAdminPassword string = '${toUpper(substring(replace(newGuid(), '-', ''), 0, 8))}${toLower(substring(replace(newGuid(), '-', ''), 8, 8))}@${substring(replace(newGuid(), '-', ''), 16, 4)}!'

// ----------------------------------------------------------------------------
// Build VM - GitHub Runner Configuration
// ----------------------------------------------------------------------------

@description('Optional. Enable GitHub Runner installation on Build VM VMSS.')
param buildVmEnableGitHubRunner bool = false

@description('Conditional. GitHub organization or user name. Required if buildVmEnableGitHubRunner is true.')
param buildVmGitHubOwner string = ''

@description('Conditional. GitHub repository name for runner registration. For org-level runners, use organization name. Required if buildVmEnableGitHubRunner is true.')
param buildVmGitHubRepo string = ''

@description('Conditional. GitHub PAT with repo or admin:org scope. Required if buildVmEnableGitHubRunner is true.')
@secure()
param buildVmGitHubToken string = ''

@description('Optional. GitHub runner group name.')
param buildVmGitHubRunnerGroup string = 'Default'

@description('Optional. Custom runner labels (comma-separated).')
param buildVmGitHubRunnerLabels string = 'azure,linux,x64,ai-landing-zone'

@description('Optional. Runner name prefix.')
param buildVmGitHubRunnerNamePrefix string = 'ailz-runner'

@description('Optional. GitHub Actions runner version (e.g., "2.311.0" or "latest").')
param buildVmGitHubRunnerVersion string = 'latest'

@description('Optional. Enable runner auto-update.')
param buildVmGitHubRunnerAutoUpdate bool = true

@description('REQUIRED for GitHub Runner deployment. Script storage location URL for GitHub runner installation. MUST use Azure Storage Blob with private endpoint URL and SAS token for security compliance. Example: https://<storage-account>.blob.core.windows.net/scripts/install-github-runner.sh?<sas-token>. Do NOT use public GitHub raw URLs in production.')
param buildVmGitHubRunnerScriptUrl string = ''

// ============================================================================
// CAF NAMING MODULE
// ============================================================================

// Define Phase 3 resource descriptors for CAF naming
var phase3NamingDescriptors = [
  { alias: 'jumpVm', prefix: '', abbreviation: 'vmss', component: 'jump', fallback: 'vmss-jump-${location}' }
  { alias: 'buildVm', prefix: '', abbreviation: 'vmss', component: 'build', fallback: 'vmss-build-${location}' }
  { alias: 'bastionHost', prefix: '', abbreviation: 'bas', component: '', fallback: 'bas-${location}-phase3' }
  {
    alias: 'bastionPublicIp'
    prefix: ''
    abbreviation: 'pip'
    component: 'bastion'
    fallback: 'pip-bastion-${location}'
  }
  {
    alias: 'bastionNsg'
    prefix: ''
    abbreviation: 'nsg'
    component: 'bastion'
    fallback: 'nsg-bastion-${location}'
  }
  {
    alias: 'jumpboxNsg'
    prefix: ''
    abbreviation: 'nsg'
    component: 'jumpbox'
    fallback: 'nsg-jumpbox-${location}'
  }
  {
    alias: 'devopsNsg'
    prefix: ''
    abbreviation: 'nsg'
    component: 'devops'
    fallback: 'nsg-devops-${location}'
  }
  {
    alias: 'penTestNsg'
    prefix: ''
    abbreviation: 'nsg'
    component: 'pentest'
    fallback: 'nsg-pentest-${location}'
  }
]

module cafNaming './helpers/caf-naming/main.bicep' = {
  name: 'cafNaming-phase3-deployment'
  params: {
    baseName: namingConfiguration.?global.?workload ?? 'ailz'
    location: location
    namingConfiguration: namingConfiguration
    taggingConfiguration: {}
    defaultTags: tags
    resourceDescriptors: phase3NamingDescriptors
  }
}

// ============================================================================
// VARIABLES
// ============================================================================

var enableDiagnosticSettings = (deployToggles.?diagnosticSettings ?? true) && !empty(logAnalyticsWorkspaceResourceId)

var bastionPipDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
      }
    ]
  }
] : []

var bastionNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${bastionNsgName}'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: [
      {
        categoryGroup: 'allLogs'
      }
    ]
    metricCategories: [
      {
        category: 'AllMetrics'
      }
    ]
  }
] : []

var jumpboxNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${jumpboxNsgName}'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: [
      {
        categoryGroup: 'allLogs'
      }
    ]
    metricCategories: [
      {
        category: 'AllMetrics'
      }
    ]
  }
] : []

var devopsNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${devopsNsgName}'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: [
      {
        categoryGroup: 'allLogs'
      }
    ]
    metricCategories: [
      {
        category: 'AllMetrics'
      }
    ]
  }
] : []

var penTestNsgDiagnosticSettings = enableDiagnosticSettings ? [
  {
    name: 'sendToLogAnalytics-${penTestNsgName}'
    workspaceResourceId: logAnalyticsWorkspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    logCategoriesAndGroups: [
      {
        categoryGroup: 'allLogs'
      }
    ]
    metricCategories: [
      {
        category: 'AllMetrics'
      }
    ]
  }
] : []

// Extract CAF-generated names from the naming helper module
var networkAliasList = cafNaming.outputs.resourceAliases
var networkNameList = cafNaming.outputs.resourceNames

// Create index mapping for name lookups
var networkAliasIndex = {
  jumpVm: indexOf(networkAliasList, 'jumpVm')
  buildVm: indexOf(networkAliasList, 'buildVm')
  bastionHost: indexOf(networkAliasList, 'bastionHost')
  bastionPublicIp: indexOf(networkAliasList, 'bastionPublicIp')
  bastionNsg: indexOf(networkAliasList, 'bastionNsg')
  jumpboxNsg: indexOf(networkAliasList, 'jumpboxNsg')
  devopsNsg: indexOf(networkAliasList, 'devopsNsg')
  penTestNsg: indexOf(networkAliasList, 'penTestNsg')
}

// CAF-generated resource names
var jumpVmName = networkAliasIndex.jumpVm >= 0
  ? networkNameList[networkAliasIndex.jumpVm]
  : 'vm-jump-${location}-fallback'
var buildVmName = networkAliasIndex.buildVm >= 0
  ? networkNameList[networkAliasIndex.buildVm]
  : 'vmss-build-${location}-fallback'
var bastionName = networkAliasIndex.bastionHost >= 0
  ? networkNameList[networkAliasIndex.bastionHost]
  : 'bas-${location}-fallback'
var bastionPipName = networkAliasIndex.bastionPublicIp >= 0
  ? networkNameList[networkAliasIndex.bastionPublicIp]
  : 'pip-bastion-${location}-fallback'
var bastionNsgName = networkAliasIndex.bastionNsg >= 0
  ? networkNameList[networkAliasIndex.bastionNsg]
  : 'nsg-bastion-${location}-fallback'
var jumpboxNsgName = networkAliasIndex.jumpboxNsg >= 0
  ? networkNameList[networkAliasIndex.jumpboxNsg]
  : 'nsg-jumpbox-${location}-fallback'
var devopsNsgName = networkAliasIndex.devopsNsg >= 0
  ? networkNameList[networkAliasIndex.devopsNsg]
  : 'nsg-devops-${location}-fallback'
var penTestNsgName = networkAliasIndex.penTestNsg >= 0
  ? networkNameList[networkAliasIndex.penTestNsg]
  : 'nsg-pentest-${location}-fallback'
// VMSS computerNamePrefix must be <= 15 chars (Windows) and unique within the Entra tenant.
// Use a deterministic uniqueString based on resource group + VMSS name + vmssHostnameVersion.
// vmssHostnameVersion enables controlled hostname rotation (e.g., v1 -> v2) without touching Phase 1-2 resources.
// NOTE: deploymentId (GitHub run ID) intentionally EXCLUDED — computerNamePrefix is immutable on existing VMSS;
//       including a per-run value would cause PropertyChangeNotAllowed on every re-deployment.
// Windows computerNamePrefix max length is 9, so keep prefix length within limit.
var jumpboxVmNamePrefix = take('jmp${uniqueString(resourceGroup().id, jumpVmName, vmssHostnameVersion)}', 9)

// JumpBox OS Image Reference Mapping (matches main.bicep)
var jumpboxImageReferences = {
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

// Build VM OS Image Reference Mapping
var buildVmImageReferences = {
  Ubuntu2004LTS: {
    publisher: 'Canonical'
    offer: '0001-com-ubuntu-server-focal'
    sku: '20_04-lts-gen2'
    version: 'latest'
  }
  Ubuntu2204LTS: {
    publisher: 'Canonical'
    offer: '0001-com-ubuntu-server-jammy'
    sku: '22_04-lts-gen2'
    version: 'latest'
  }
}

// VMSS computerNamePrefix for Build VM (Linux) - same uniqueString pattern as JumpBox
// Uses vmssHostnameVersion to rotate hostnames without touching Phase 1-2 resources
// NOTE: deploymentId intentionally EXCLUDED — see jumpboxVmNamePrefix comment above.
// Keep prefix length within Windows limit for consistency
var buildVmVmNamePrefix = take('bld${uniqueString(resourceGroup().id, buildVmName, vmssHostnameVersion)}', 9)

// ============================================================================
// 1. NETWORK SECURITY GROUPS
// ============================================================================

module bastionNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployToggles.bastionNsg) {
  name: 'bastion-nsg-deployment'
  params: {
    name: bastionNsgName
    location: location
    tags: tags
    diagnosticSettings: bastionNsgDiagnosticSettings
    // Required security rules for Azure Bastion per Microsoft documentation
    // https://learn.microsoft.com/en-us/azure/bastion/bastion-nsg
    securityRules: [
      // Inbound: Allow HTTPS from Internet (users connecting to Bastion)
      {
        name: 'AllowHttpsInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 120
          direction: 'Inbound'
        }
      }
      // Inbound: Allow GatewayManager (Azure infrastructure)
      {
        name: 'AllowGatewayManagerInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'GatewayManager'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 130
          direction: 'Inbound'
        }
      }
      // Inbound: Allow AzureLoadBalancer health probes
      {
        name: 'AllowAzureLoadBalancerInbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 140
          direction: 'Inbound'
        }
      }
      // Inbound: Allow Bastion Host Communication (control plane)
      {
        name: 'AllowBastionHostCommunication'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRanges: [
            '8080'
            '5701'
          ]
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: 'VirtualNetwork'
          access: 'Allow'
          priority: 150
          direction: 'Inbound'
        }
      }
      // Outbound: Allow SSH/RDP to target VMs in VirtualNetwork
      {
        name: 'AllowSshRdpOutbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRanges: [
            '22'
            '3389'
          ]
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'VirtualNetwork'
          access: 'Allow'
          priority: 100
          direction: 'Outbound'
        }
      }
      // Outbound: Allow Azure Cloud communication
      {
        name: 'AllowAzureCloudOutbound'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'AzureCloud'
          access: 'Allow'
          priority: 110
          direction: 'Outbound'
        }
      }
      // Outbound: Allow Bastion Host Communication (control plane)
      {
        name: 'AllowBastionCommunication'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRanges: [
            '8080'
            '5701'
          ]
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: 'VirtualNetwork'
          access: 'Allow'
          priority: 120
          direction: 'Outbound'
        }
      }
      // Outbound: Allow GetSessionInformation
      {
        name: 'AllowGetSessionInformation'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '80'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: 'Internet'
          access: 'Allow'
          priority: 130
          direction: 'Outbound'
        }
      }
    ]
  }
}

module jumpboxNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployToggles.jumpboxNsg) {
  name: 'jumpbox-nsg-deployment'
  params: {
    name: jumpboxNsgName
    location: location
    tags: tags
    diagnosticSettings: jumpboxNsgDiagnosticSettings
    // JumpBox NSG requires inbound RDP/SSH rule from Bastion subnet for connectivity
    securityRules: [
      {
        name: 'AllowBastionRdpSsh'
        properties: {
          description: 'Allow RDP and SSH inbound from Azure Bastion subnet for secure remote access'
          access: 'Allow'
          direction: 'Inbound'
          priority: 100
          protocol: 'Tcp'
          sourceAddressPrefix: 'VirtualNetwork' // Bastion is within VNet; use VirtualNetwork tag for flexibility
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRanges: [
            '3389' // RDP
            '22'   // SSH
          ]
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          description: 'Deny all other inbound traffic for security'
          access: 'Deny'
          direction: 'Inbound'
          priority: 4096
          protocol: '*'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

module devopsNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployToggles.devopsBuildAgentsNsg) {
  name: 'devops-nsg-deployment'
  params: {
    name: devopsNsgName
    location: location
    tags: tags
    diagnosticSettings: devopsNsgDiagnosticSettings
  }
}

// PenTest NSG — JIT-compatible: PenTestSubnet has no Firewall route table so JIT injects temporary
// Allow rules directly into this NSG (NSG-rule injection mode). The DenyAllInbound baseline rule keeps
// the subnet closed; JIT carves time-limited opens per approved access request.
// This resolves: InvalidFirewallResource when using JIT on VMs behind a Firewall Policy-managed Azure Firewall.
module penTestNsg 'br/public:avm/res/network/network-security-group:0.5.0' = if (deployToggles.?penTestNsg ?? false) {
  name: 'pentest-nsg-deployment'
  params: {
    name: penTestNsgName
    location: location
    tags: tags
    diagnosticSettings: penTestNsgDiagnosticSettings
    securityRules: [
      {
        name: 'AllowVNetInbound'
        properties: {
          description: 'Allow internal VNet communication for pen-test tool workflows'
          access: 'Allow'
          direction: 'Inbound'
          priority: 1000
          protocol: '*'
          sourceAddressPrefix: 'VirtualNetwork'
          sourcePortRange: '*'
          destinationAddressPrefix: 'VirtualNetwork'
          destinationPortRange: '*'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          description: 'Deny all inbound by default. JIT (Defender for Cloud) inserts temporary Allow rules above this at access-request time.'
          access: 'Deny'
          direction: 'Inbound'
          priority: 4096
          protocol: '*'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// ============================================================================
// 2. BASTION PUBLIC IP
// ============================================================================

module bastionPublicIp 'br/public:avm/res/network/public-ip-address:0.6.0' = if (deployToggles.bastionHost) {
  name: 'bastion-pip-deployment'
  params: {
    name: bastionPipName
    location: location
    tags: tags
    diagnosticSettings: bastionPipDiagnosticSettings
    skuName: 'Standard'
    publicIPAllocationMethod: 'Static'
  }
}

// ============================================================================
// 3. AZURE BASTION
// ============================================================================

module bastionHost 'br/public:avm/res/network/bastion-host:0.8.0' = if (deployToggles.bastionHost) {
  name: 'bastion-deployment'
  params: {
    name: bastionName
    location: location
    tags: tags
    virtualNetworkResourceId: virtualNetworkResourceId
    bastionSubnetPublicIpResourceId: bastionPublicIp.?outputs.?resourceId ?? ''
    // Standard SKU required for Microsoft Entra ID authentication (Basic SKU doesn't support it)
    skuName: 'Standard'
    // Enable features for enhanced security and Entra ID auth support
    enableFileCopy: true
    enableShareableLink: false
    // Enable IP-based connection for VMSS connectivity (required for connecting to VMSS instances)
    enableIpConnect: true
    // NOTE: enableTunneling is not yet supported in AVM module 0.8.0 - configure post-deployment via:
    // az network bastion update -g <rg> -n <bastion-name> --enable-tunneling true
  }
}

// ============================================================================
// 4. JUMPBOX VMSS (Windows) - VMSS with Entra ID Authentication
// ============================================================================

module jumpVmVmss './wrappers/avm.res.compute.virtual-machine-scale-set.bicep' = if (deployToggles.jumpVm) {
  name: 'jumpvm-vmss-deployment'
  params: {
    vmss: {
      // Required parameters
      name: jumpVmName
      skuName: jumpboxSku
      skuCapacity: jumpboxInstanceCount
      adminUsername: 'azureadmin'
      adminPassword: jumpboxAdminPassword
      osType: 'Windows'
      imageReference: jumpboxImageReferences[jumpboxOsVersion]

      // Network Configuration
      nicConfigurations: [
        {
          nicSuffix: '-nic'
          enableAcceleratedNetworking: jumpboxAcceleratedNetworking
          ipConfigurations: [
            {
              name: 'ipconfig01'
              // ARM expects subnet under properties for VMSS NIC IP configs
              properties: {
                subnet: {
                  id: jumpboxSubnetResourceId
                }
                primary: true
              }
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

      // Managed Identity Configuration (Requirement: System-Assigned Identity for Entra ID authentication)
      managedIdentities: {
        systemAssigned: true
      }

      // VMSS Configuration
      // Use Uniform to allow System Assigned Managed Identity (Flexible disallows SystemAssigned)
      orchestrationMode: 'Uniform'

      // Entra ID device hostname control (prevents AADLoginForWindows join collisions)
      // Use unique prefix to avoid conflicts with previous Azure AD device registrations
      // Uses vmssHostnameVersion (independent of softDeleteSuffixVersion) to prevent duplicate KV/Storage on redeploy
      vmNamePrefix: !empty(jumpboxVmNamePrefix) ? jumpboxVmNamePrefix : 'jmp${uniqueString(resourceGroup().id, jumpVmName, vmssHostnameVersion)}'
      singlePlacementGroup: false
      overprovision: false
      zoneBalance: true
      availabilityZones: availabilityZones

      // Automatic OS Upgrade Configuration (Windows 11 images do not support automatic OS upgrade)
      enableAutomaticOSUpgrade: jumpboxOsVersion == 'Windows11' ? false : true
      upgradePolicyMode: 'Rolling'
      enableAutomaticUpdates: jumpboxOsVersion == 'Windows11' ? false : true
      // NOTE: Some VMSS API versions reject windowsConfiguration.patchSettings.patchMode.
      // Use empty string to prevent emitting windowsConfiguration.patchSettings.* from the AVM module.
      patchMode: ''

      // Rolling Upgrade Policy
      // NOTE: High thresholds (100%) allow initial extension deployments to proceed
      // even when instances are still stabilizing. Safe for management VMs.
      maxBatchInstancePercent: 20
      maxUnhealthyInstancePercent: 100
      maxUnhealthyUpgradedInstancePercent: 100
      pauseTimeBetweenBatches: 'PT0S'

      // Application Health Extension (monitors instance health for rolling upgrades)
      extensionHealthConfig: {
        enabled: true
        protocol: 'tcp'
        port: 3389 // RDP port for Windows
        intervalInSeconds: 5
        numberOfProbes: 2
      }

      // Security Configuration (Requirement: Encryption, Secure Boot, vTPM)
      encryptionAtHost: true
      secureBootEnabled: true
      vTpmEnabled: true

      // RBAC Role Assignments (Required for user sign-in via Entra ID)
      roleAssignments: jumpboxRoleAssignments

      // Infrastructure parameters
      location: location
      tags: tags
    }
  }
}

// VM Extension - Entra ID sign-in for Bastion/RDP
module jumpVmAadExtension 'modules/vmss-aadlogin-extension.bicep' = if (deployToggles.jumpVm) {
  name: 'jumpVm-AADLoginForWindows'
  params: {
    // Use VMSS module output to create an implicit dependency and avoid ParentResourceNotFound
    vmssName: jumpVmVmss!.outputs.name
    mdmId: jumpboxMdmId
  }
}

// ============================================================================
// 5. BUILD VM (Linux) - VMSS with Entra ID Authentication
// ============================================================================

module buildVmVmss './wrappers/avm.res.compute.virtual-machine-scale-set.bicep' = if (deployToggles.buildVm) {
  name: 'buildvm-vmss-deployment'
  params: {
    vmss: {
      // Required parameters
      name: buildVmName
      skuName: buildVmSku
      skuCapacity: buildVmInstanceCount
      adminUsername: 'azureuser'
      adminPassword: buildVmAdminPassword
      osType: 'Linux'
      imageReference: buildVmImageReferences[buildVmOsVersion]

      // Network Configuration
      nicConfigurations: [
        {
          nicSuffix: '-nic'
          enableAcceleratedNetworking: buildVmAcceleratedNetworking
          ipConfigurations: [
            {
              name: 'ipconfig01'
              // ARM expects subnet under properties for VMSS NIC IP configs
              properties: {
                subnet: {
                  id: !empty(devOpsBuildSubnetResourceId) ? devOpsBuildSubnetResourceId : jumpboxSubnetResourceId
                }
                primary: true
              }
            }
          ]
        }
      ]

      // OS Disk Configuration
      osDisk: {
        caching: 'ReadWrite'
        createOption: 'FromImage'
        diskSizeGB: 128
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
      }

      // Managed Identity Configuration (Requirement: System-Assigned Identity for Entra ID authentication)
      managedIdentities: {
        systemAssigned: true
      }

      // VMSS Configuration
      // Use Uniform to allow System Assigned Managed Identity (Flexible disallows SystemAssigned)
      orchestrationMode: 'Uniform'

      // Entra ID device hostname control (prevents AADSSHLoginForLinux join collisions)
      // Use unique prefix to avoid conflicts with previous Azure AD device registrations
      // Uses vmssHostnameVersion (independent of softDeleteSuffixVersion) to prevent duplicate KV/Storage on redeploy
      vmNamePrefix: !empty(buildVmVmNamePrefix) ? buildVmVmNamePrefix : 'bld${uniqueString(resourceGroup().id, buildVmName, vmssHostnameVersion)}'
      singlePlacementGroup: false
      overprovision: false
      zoneBalance: true
      availabilityZones: availabilityZones

      // Automatic OS Upgrade Configuration (Linux supports automatic OS upgrade)
      enableAutomaticOSUpgrade: true
      upgradePolicyMode: 'Rolling'
      // NOTE: enableAutomaticUpdates and patchMode are Windows-only properties
      // Linux VMs use automatic OS upgrades via upgradePolicyMode instead

      // Rolling Upgrade Policy
      // NOTE: High thresholds (100%) allow initial extension deployments to proceed
      // even when instances are still stabilizing. Safe for management VMs.
      maxBatchInstancePercent: 20
      maxUnhealthyInstancePercent: 100
      maxUnhealthyUpgradedInstancePercent: 100
      pauseTimeBetweenBatches: 'PT0S'

      // Application Health Extension (monitors instance health for rolling upgrades)
      extensionHealthConfig: {
        enabled: true
        protocol: 'tcp'
        port: 22 // SSH port for Linux
        intervalInSeconds: 5
        numberOfProbes: 2
      }

      // Security Configuration (Requirement: Encryption, Secure Boot, vTPM)
      encryptionAtHost: true
      secureBootEnabled: true
      vTpmEnabled: true

      // RBAC Role Assignments (Required for user sign-in via Entra ID)
      roleAssignments: buildVmRoleAssignments

      // Infrastructure parameters
      location: location
      tags: tags
    }
  }
}

// VM Extension - Entra ID sign-in for SSH
module buildVmAadExtension 'modules/vmss-aadlogin-linux-extension.bicep' = if (deployToggles.buildVm) {
  name: 'buildVm-AADSSHLoginForLinux'
  params: {
    // Use VMSS module output to create an implicit dependency and avoid ParentResourceNotFound
    vmssName: buildVmVmss!.outputs.name
    mdmId: buildVmMdmId
  }
}

// VM Extension - GitHub Actions Runner (Conditional)
module buildVmGitHubRunnerExtension 'modules/vmss-github-runner-extension.bicep' = if (deployToggles.buildVm && buildVmEnableGitHubRunner) {
  name: 'buildVm-GitHubRunnerInstall'
  dependsOn: [
    buildVmAadExtension // Install after Entra ID extension
  ]
  params: {
    vmssName: buildVmVmss!.outputs.name
    githubOwner: buildVmGitHubOwner
    githubRepo: buildVmGitHubRepo
    githubToken: buildVmGitHubToken
    runnerGroup: buildVmGitHubRunnerGroup
    runnerLabels: buildVmGitHubRunnerLabels
    runnerNamePrefix: buildVmGitHubRunnerNamePrefix
    runnerVersion: buildVmGitHubRunnerVersion
    enableAutoUpdate: buildVmGitHubRunnerAutoUpdate
    scriptUrl: buildVmGitHubRunnerScriptUrl
  }
}

// ============================================================================
// 6. OUTPUTS
// ============================================================================

output jumpVmResourceId string = deployToggles.jumpVm ? (jumpVmVmss.?outputs.?resourceId ?? '') : ''
output buildVmResourceId string = deployToggles.buildVm ? (buildVmVmss.?outputs.?resourceId ?? '') : ''
output bastionResourceId string = deployToggles.bastionHost ? (bastionHost.?outputs.?resourceId ?? '') : ''
output bastionPublicIpResourceId string = deployToggles.bastionHost ? (bastionPublicIp.?outputs.?resourceId ?? '') : ''
output bastionNsgResourceId string = deployToggles.bastionNsg ? (bastionNsg.?outputs.?resourceId ?? '') : ''
output jumpboxNsgResourceId string = deployToggles.jumpboxNsg ? (jumpboxNsg.?outputs.?resourceId ?? '') : ''
output devopsNsgResourceId string = deployToggles.devopsBuildAgentsNsg ? (devopsNsg.?outputs.?resourceId ?? '') : ''
output penTestNsgResourceId string = (deployToggles.?penTestNsg ?? false) ? (penTestNsg.?outputs.?resourceId ?? '') : ''
