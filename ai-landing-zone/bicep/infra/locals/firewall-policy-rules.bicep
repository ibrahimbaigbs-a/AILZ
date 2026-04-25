// ============================================================================
// Firewall Policy Rule Collection Groups - Windows 365 Cloud PC Support
// ============================================================================
// This module constructs firewall policy rule collection groups with
// Windows 365 Cloud PC connectivity rules per Microsoft documentation
// Reference: https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network
// Reference: https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365

@description('Required. Virtual network definition to determine Windows 365 subnet configuration.')
param vNetDefinition object

@description('Optional. Firewall policy definition with optional custom network and application rules.')
param firewallPolicyDefinition object = {}

@description('Required. Default rule collection group priority.')
param defaultPriority int = 400

@description('Optional. Subnet address prefixes for Bastion and JumpBox connectivity rules.')
param subnetAddressPrefixes object = {
  bastionSubnet: '10.203.0.64/26'
  jumpboxSubnet: '10.203.96.0/20'
}

// ============================================================================
// Variables - Windows 365 Subnet Detection
// ============================================================================

// Find Windows 365 subnet in the subnets array
var windows365Subnet = contains(vNetDefinition, 'subnets')
  ? filter(vNetDefinition.subnets, subnet => toLower(subnet.name) == 'windows365subnet')
  : []

// Check if Windows 365 subnet exists and is enabled
var windows365SubnetEnabled = length(windows365Subnet) > 0 ? windows365Subnet[0].?enabled ?? true : false

// Get Windows 365 subnet address prefix for firewall source addresses
// Falls back to calculated subnet if not explicitly defined
var windows365SubnetPrefix = length(windows365Subnet) > 0
  ? windows365Subnet[0].addressPrefix
  : (contains(vNetDefinition, 'addressPrefixes') && length(vNetDefinition.addressPrefixes) > 0
      ? cidrSubnet(vNetDefinition.addressPrefixes[0], 20, 7) // /20 subnet at index 7
      : '10.0.112.0/20') // Default fallback

// ============================================================================
// Variables - Workload Subnets for Common Firewall Rules
// ============================================================================

// Get VNet address space for workload subnets
// This covers all subnets that route through the firewall (agent, jumpbox, aca, devops, fabric, w365)
var vnetAddressPrefix = contains(vNetDefinition, 'addressPrefixes') && length(vNetDefinition.addressPrefixes) > 0
  ? vNetDefinition.addressPrefixes[0]
  : '10.0.0.0/8'

// Environment-specific hostnames for firewall rules
// Bicep linting discourages hard-coded public cloud endpoints to maintain compatibility across Azure clouds.
var aadLoginHostWithSlash = replace(replace(environment().authentication.loginEndpoint, 'https://', ''), 'http://', '')
var aadLoginHost = replace(aadLoginHostWithSlash, '/', '')
var coreSuffix = environment().suffixes.storage

// ============================================================================
// Windows 365 Application Rules (FQDN-based filtering)
// ============================================================================

// Windows 365 Cloud PC specific firewall application rules per Microsoft documentation
// Uses FQDN tags maintained by Microsoft for Windows 365 and Intune endpoints
var windows365FirewallApplicationRules = [
  {
    name: 'Windows365-FQDNTags'
    description: 'Allow Windows 365 Cloud PC to required Microsoft services via FQDN tags'
    ruleType: 'ApplicationRule'
    fqdnTags: [
      'Windows365'
      'MicrosoftIntune'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'Windows365-InfraEndpoints'
    description: 'Allow Windows 365 Cloud PC infrastructure endpoints'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      '*.infra.windows365.microsoft.com'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'Windows365-CmdAgentEndpoints'
    description: 'Allow Windows 365 Cloud PC command agent and registration endpoints'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      '*.cmdagent.trafficmanager.net'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'Windows365-RegistrationEndpoints'
    description: 'Allow Windows 365 Cloud PC registration endpoints'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      aadLoginHost
      'login.live.com'
      'enterpriseregistration.windows.net'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'Windows365-DevicePlatformService'
    description: 'Allow Windows 365 Cloud PC device platform service'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      '*.agent.deviceplatform.service.windows-static.microsoft'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'DefenderEndpoint-Telemetry'
    description: 'Allow Windows 365 Cloud PC to Microsoft Defender for Endpoint telemetry service'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      'sense.microsoft.com'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'DefenderEndpoint-SecurityCenter'
    description: 'Allow Windows 365 Cloud PC to Microsoft Defender Security Center portal'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      '*.securitycenter.microsoft.com'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'DefenderEndpoint-WindowsDefenderUpdates'
    description: 'Allow Windows 365 Cloud PC to Windows Defender update and telemetry services'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      '*.wd.microsoft.com'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
]

// ============================================================================
// Windows 365 Network Rules (Non-standard ports)
// ============================================================================

// Windows 365 Cloud PC specific firewall network rules for non-standard ports
var windows365FirewallNetworkRules = [
  {
    name: 'Windows365-WindowsActivation'
    description: 'Allow Windows 365 Cloud PC to Windows Activation (KMS) service'
    ruleType: 'NetworkRule'
    destinationFqdns: [
      'azkms.${coreSuffix}'
    ]
    destinationPorts: [
      '1688'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    ipProtocols: [
      'TCP'
    ]
  }
  {
    name: 'Windows365-IoTHubRegistration-Complete'
    description: 'Allow Windows 365 Cloud PC to all Azure IoT Hub endpoints for device registration (ports 443 and 5671)'
    ruleType: 'NetworkRule'
    destinationFqdns: [
      'global.azure-devices-provisioning.net'
      'hm-iot-in-prod-prap01.azure-devices.net'
      'hm-iot-in-prod-prau01.azure-devices.net'
      'hm-iot-in-prod-preu01.azure-devices.net'
      'hm-iot-in-prod-prna01.azure-devices.net'
      'hm-iot-in-prod-prna02.azure-devices.net'
      'hm-iot-in-2-prod-preu01.azure-devices.net'
      'hm-iot-in-2-prod-prna01.azure-devices.net'
      'hm-iot-in-3-prod-preu01.azure-devices.net'
      'hm-iot-in-3-prod-prna01.azure-devices.net'
      'hm-iot-in-4-prod-prna01.azure-devices.net'
    ]
    destinationPorts: [
      '443'
      '5671'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    ipProtocols: [
      'TCP'
    ]
  }
  {
    name: 'Windows365-TURN-UDP'
    description: 'Allow Windows 365 Cloud PC UDP connectivity for TURN relay'
    ruleType: 'NetworkRule'
    destinationAddresses: [
      '51.5.0.0/16'
    ]
    destinationPorts: [
      '3478'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    ipProtocols: [
      'UDP'
    ]
  }
  {
    name: 'Windows365-RDPShortpath-STUN'
    description: 'Allow Windows 365 Cloud PC RDP Shortpath (public networks) STUN connectivity - uses IP range for WindowsVirtualDesktop service tag (UDP requires IP addresses, not FQDNs)'
    ruleType: 'NetworkRule'
    destinationAddresses: [
      'WindowsVirtualDesktop' // Service tag for Windows 365 and AVD infrastructure (includes STUN servers)
    ]
    destinationPorts: [
      '3478'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    ipProtocols: [
      'UDP'
    ]
  }
  {
    name: 'Windows365-NTP'
    description: 'Allow Windows 365 Cloud PC to Network Time Protocol (NTP) service'
    ruleType: 'NetworkRule'
    destinationFqdns: [
      'time.windows.com'
    ]
    destinationPorts: [
      '123'
    ]
    sourceAddresses: [
      windows365SubnetPrefix
    ]
    ipProtocols: [
      'UDP'
    ]
  }
]

// ============================================================================
// Bastion-to-JumpBox Network Rules (RDP/SSH Connectivity)
// ============================================================================

// Azure Bastion requires bidirectional connectivity to JumpBox subnets for RDP/SSH sessions
// Reference: https://learn.microsoft.com/en-us/azure/bastion/bastion-nsg
var bastionToJumpboxNetworkRules = [
  {
    name: 'BastionToJumpbox-RDP-SSH'
    description: 'Allow Azure Bastion to reach JumpBox VMs for RDP and SSH sessions'
    ruleType: 'NetworkRule'
    destinationAddresses: [
      subnetAddressPrefixes.jumpboxSubnet
    ]
    destinationPorts: [
      '3389' // RDP
      '22'   // SSH
    ]
    sourceAddresses: [
      subnetAddressPrefixes.bastionSubnet
    ]
    ipProtocols: [
      'TCP'
    ]
  }
  {
    name: 'JumpboxToBastion-Management'
    description: 'Allow JumpBox VMs to respond to Bastion management connections'
    ruleType: 'NetworkRule'
    destinationAddresses: [
      subnetAddressPrefixes.bastionSubnet
    ]
    destinationPorts: [
      '443'   // HTTPS
      '8080'  // Web connections
      '5701'  // Bastion host communication
    ]
    sourceAddresses: [
      subnetAddressPrefixes.jumpboxSubnet
    ]
    ipProtocols: [
      'TCP'
    ]
  }
]

// ============================================================================
// Default Outbound Application Rules (All Workloads)
// ============================================================================

// Microsoft Defender for Endpoint rules for ALL Windows workloads (jumpbox, build VMs, Cloud PCs)
// Reference: https://learn.microsoft.com/en-us/defender-endpoint/configure-environment
// Reference: https://learn.microsoft.com/en-us/defender-endpoint/configure-proxy-internet
var defaultDefenderEndpointApplicationRules = [
  {
    name: 'DefenderEndpoint-Telemetry-AllWorkloads'
    description: 'Allow all Windows workloads to Microsoft Defender for Endpoint telemetry service'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      'sense.microsoft.com'
    ]
    sourceAddresses: [
      vnetAddressPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'DefenderEndpoint-SecurityCenter-AllWorkloads'
    description: 'Allow all Windows workloads to Microsoft Defender Security Center portal'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      '*.securitycenter.microsoft.com'
    ]
    sourceAddresses: [
      vnetAddressPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
  {
    name: 'DefenderEndpoint-WindowsDefenderUpdates-AllWorkloads'
    description: 'Allow all Windows workloads to Windows Defender update and telemetry services'
    ruleType: 'ApplicationRule'
    targetFqdns: [
      '*.wd.microsoft.com'
    ]
    sourceAddresses: [
      vnetAddressPrefix
    ]
    protocols: [
      {
        port: 443
        protocolType: 'Https'
      }
    ]
  }
]

// ============================================================================
// Default Outbound Network Rules
// ============================================================================

// Common network rules for ALL workload subnets that route through the firewall
// This includes: jumpbox, agent, aca, devops, fabric, and optionally windows365
var defaultOutboundNetworkRuleset = [
  {
    name: 'OutboundToInternet'
    description: 'Allow traffic outbound to the Internet'
    ruleType: 'NetworkRule'
    destinationAddresses: [
      '*'
    ]
    destinationPorts: [
      '443'
      '80'
    ]
    sourceAddresses: [
      '10.0.0.0/8'
      '172.16.0.0/12'
      '192.168.0.0/16'
    ]
    ipProtocols: [
      'TCP'
      'UDP'
    ]
  }
  {
    name: 'WindowsActivation-KMS'
    description: 'Allow Windows VMs (jumpbox, devops agents, etc.) to reach Azure KMS for Windows activation'
    ruleType: 'NetworkRule'
    destinationFqdns: [
      'azkms.${coreSuffix}'
      'kms.${coreSuffix}'
    ]
    destinationPorts: [
      '1688'
    ]
    sourceAddresses: [
      vnetAddressPrefix
    ]
    ipProtocols: [
      'TCP'
    ]
  }
  {
    name: 'NTP-TimeSync'
    description: 'Allow all workload subnets to reach NTP service for time synchronization'
    ruleType: 'NetworkRule'
    destinationFqdns: [
      'time.windows.com'
      'time.azure.com'
    ]
    destinationPorts: [
      '123'
    ]
    sourceAddresses: [
      vnetAddressPrefix
    ]
    ipProtocols: [
      'UDP'
    ]
  }
  {
    name: 'AzureMonitor-Telemetry'
    description: 'Allow workload subnets to send telemetry to Azure Monitor using Service Tag'
    ruleType: 'NetworkRule'
    // Use Service Tag instead of wildcard FQDNs - Network Rules don't support wildcard FQDNs
    destinationAddresses: [
      'AzureMonitor'
    ]
    destinationPorts: [
      '443'
    ]
    sourceAddresses: [
      vnetAddressPrefix
    ]
    ipProtocols: [
      'TCP'
    ]
  }
]

// ============================================================================
// Rule Collection Assembly
// ============================================================================

// Conditionally include Windows 365 firewall network rules when Windows365Subnet is enabled
// Always include Bastion-to-JumpBox rules for Azure Bastion connectivity
var firewallPolicyNetworkRuleset = concat(
  defaultOutboundNetworkRuleset,
  bastionToJumpboxNetworkRules,
  windows365SubnetEnabled ? windows365FirewallNetworkRules : [],
  firewallPolicyDefinition.?network_rules ?? []
)

// Conditionally include Windows 365 firewall application rules when Windows365Subnet is enabled
// Always include default Defender Endpoint application rules for all workloads
var firewallPolicyApplicationRuleset = concat(
  defaultDefenderEndpointApplicationRules,
  windows365SubnetEnabled ? windows365FirewallApplicationRules : [],
  firewallPolicyDefinition.?application_rules ?? []
)

// ============================================================================
// Rule Collection Group Construction
// ============================================================================

var firewallPolicyRuleCollectionGroupName = firewallPolicyDefinition.?network_policy_rule_collection_group_name ?? 'NetworkRuleCollectionGroup'

// Network rule collection for IP-based and port-based filtering
var firewallPolicyRuleCollectionGroupNetworkRuleCollection = [
  {
    ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
    action: {
      type: 'Allow'
    }
    name: firewallPolicyRuleCollectionGroupName
    priority: defaultPriority
    rules: firewallPolicyNetworkRuleset
  }
]

// Application rule collection for FQDN-based filtering (Windows 365 FQDN tags)
// Azure Firewall requires: DNAT rules (lowest number) > Network rules > Application rules (highest number)
// Network rules must have LOWER priority numbers than Application rules
var firewallPolicyRuleCollectionGroupApplicationRuleCollection = !empty(firewallPolicyApplicationRuleset)
  ? [
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        action: {
          type: 'Allow'
        }
        name: 'ApplicationRuleCollection'
        priority: defaultPriority + 100 // Lower priority (higher number) than network rules
        rules: firewallPolicyApplicationRuleset
      }
    ]
  : []

// ============================================================================
// Final Rule Collection Groups Output
// ============================================================================

// Combine network and application rule collections into a single rule collection group
var ruleCollectionGroups = [
  {
    name: firewallPolicyRuleCollectionGroupName
    priority: defaultPriority
    ruleCollections: concat(
      firewallPolicyRuleCollectionGroupNetworkRuleCollection,
      firewallPolicyRuleCollectionGroupApplicationRuleCollection
    )
  }
]

// ============================================================================
// Outputs
// ============================================================================

@description('Rule collection groups for the firewall policy with Windows 365 Cloud PC support.')
output ruleCollectionGroups array = ruleCollectionGroups

@description('Indicates whether Windows 365 subnet is enabled and rules are included.')
output windows365SubnetEnabled bool = windows365SubnetEnabled

@description('Windows 365 subnet address prefix used in firewall rules.')
output windows365SubnetPrefix string = windows365SubnetPrefix
