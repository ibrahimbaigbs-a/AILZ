locals {
  # Check if Windows 365 subnet is enabled for conditional firewall rules
  windows365_subnet_enabled = try(var.vnet_definition.subnets["Windows365Subnet"].enabled, false)

  # Get Windows 365 subnet address prefix for firewall source addresses
  windows365_subnet_prefix = try(
    var.vnet_definition.subnets["Windows365Subnet"].address_prefix,
    cidrsubnet(var.vnet_definition.address_space, 4, 7)
  )

  # Windows 365 Cloud PC specific firewall application rules per Microsoft documentation
  # Reference: https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network
  # Reference: https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365
  # Uses FQDN tags maintained by Microsoft for Windows 365 and Intune endpoints
  windows365_firewall_application_rules = [
    {
      name                  = "Windows365-FQDNTags"
      description           = "Allow Windows 365 Cloud PC to required Microsoft services via FQDN tags"
      destination_fqdn_tags = ["Windows365", "MicrosoftIntune"]
      source_addresses      = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "Windows365-InfraEndpoints"
      description = "Allow Windows 365 Cloud PC infrastructure endpoints"
      destination_fqdns = [
        "*.infra.windows365.microsoft.com"
      ]
      source_addresses = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "Windows365-CmdAgentEndpoints"
      description = "Allow Windows 365 Cloud PC command agent and registration endpoints"
      destination_fqdns = [
        "*.cmdagent.trafficmanager.net"
      ]
      source_addresses = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "Windows365-RegistrationEndpoints"
      description = "Allow Windows 365 Cloud PC registration endpoints"
      destination_fqdns = [
        "login.microsoftonline.com",
        "login.live.com",
        "enterpriseregistration.windows.net"
      ]
      source_addresses = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "Windows365-DevicePlatformService"
      description = "Allow Windows 365 Cloud PC device platform service"
      destination_fqdns = [
        "*.agent.deviceplatform.service.windows-static.microsoft"
      ]
      source_addresses = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "DefenderEndpoint-Telemetry"
      description = "Allow Windows 365 Cloud PC to Microsoft Defender for Endpoint telemetry service"
      destination_fqdns = [
        "sense.microsoft.com"
      ]
      source_addresses = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "DefenderEndpoint-SecurityCenter"
      description = "Allow Windows 365 Cloud PC to Microsoft Defender Security Center portal"
      destination_fqdns = [
        "*.securitycenter.microsoft.com"
      ]
      source_addresses = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "DefenderEndpoint-WindowsDefenderUpdates"
      description = "Allow Windows 365 Cloud PC to Windows Defender update and telemetry services"
      destination_fqdns = [
        "*.wd.microsoft.com"
      ]
      source_addresses = [local.windows365_subnet_prefix]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    }
  ]

  # Windows 365 Cloud PC specific firewall network rules for non-standard ports per Microsoft documentation
  # Reference: https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network
  # Reference: https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365
  windows365_firewall_network_rules = [
    {
      name              = "Windows365-WindowsActivation"
      description       = "Allow Windows 365 Cloud PC to Windows Activation (KMS) service"
      destination_fqdns = ["azkms.core.windows.net"]
      destination_ports = ["1688"]
      source_addresses  = [local.windows365_subnet_prefix]
      protocols         = ["TCP"]
    },
    {
      name        = "Windows365-IoTHubRegistration-Complete"
      description = "Allow Windows 365 Cloud PC to all Azure IoT Hub endpoints for device registration (ports 443 and 5671)"
      destination_fqdns = [
        "global.azure-devices-provisioning.net",
        "hm-iot-in-prod-prap01.azure-devices.net",
        "hm-iot-in-prod-prau01.azure-devices.net",
        "hm-iot-in-prod-preu01.azure-devices.net",
        "hm-iot-in-prod-prna01.azure-devices.net",
        "hm-iot-in-prod-prna02.azure-devices.net",
        "hm-iot-in-2-prod-preu01.azure-devices.net",
        "hm-iot-in-2-prod-prna01.azure-devices.net",
        "hm-iot-in-3-prod-preu01.azure-devices.net",
        "hm-iot-in-3-prod-prna01.azure-devices.net",
        "hm-iot-in-4-prod-prna01.azure-devices.net"
      ]
      destination_ports = ["443", "5671"]
      source_addresses  = [local.windows365_subnet_prefix]
      protocols         = ["TCP"]
    },
    {
      name                  = "Windows365-TURN-UDP"
      description           = "Allow Windows 365 Cloud PC UDP connectivity for TURN relay"
      destination_addresses = ["51.5.0.0/16"]
      destination_ports     = ["3478"]
      source_addresses      = [local.windows365_subnet_prefix]
      protocols             = ["UDP"]
    },
    {
      name                  = "Windows365-RDPShortpath-STUN"
      description           = "Allow Windows 365 Cloud PC RDP Shortpath (public networks) STUN connectivity - uses service tag for WindowsVirtualDesktop (UDP requires IP addresses, not FQDNs)"
      destination_addresses = ["WindowsVirtualDesktop"]
      destination_ports     = ["3478"]
      source_addresses      = [local.windows365_subnet_prefix]
      protocols             = ["UDP"]
    },
    {
      name              = "Windows365-NTP"
      description       = "Allow Windows 365 Cloud PC to Network Time Protocol (NTP) service"
      destination_fqdns = ["time.windows.com"]
      destination_ports = ["123"]
      source_addresses  = [local.windows365_subnet_prefix]
      protocols         = ["UDP"]
    }
  ]

  # Microsoft Defender for Endpoint rules for ALL Windows workloads (jumpbox, build VMs, Cloud PCs)
  # Reference: https://learn.microsoft.com/en-us/defender-endpoint/configure-environment
  # Reference: https://learn.microsoft.com/en-us/defender-endpoint/configure-proxy-internet
  default_defender_endpoint_application_rules = [
    {
      name        = "DefenderEndpoint-Telemetry-AllWorkloads"
      description = "Allow all Windows workloads to Microsoft Defender for Endpoint telemetry service"
      destination_fqdns = [
        "sense.microsoft.com"
      ]
      source_addresses = [var.vnet_definition.address_space]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "DefenderEndpoint-SecurityCenter-AllWorkloads"
      description = "Allow all Windows workloads to Microsoft Defender Security Center portal"
      destination_fqdns = [
        "*.securitycenter.microsoft.com"
      ]
      source_addresses = [var.vnet_definition.address_space]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    },
    {
      name        = "DefenderEndpoint-WindowsDefenderUpdates-AllWorkloads"
      description = "Allow all Windows workloads to Windows Defender update and telemetry services"
      destination_fqdns = [
        "*.wd.microsoft.com"
      ]
      source_addresses = [var.vnet_definition.address_space]
      protocols = [
        {
          port = 443
          type = "Https"
        }
      ]
    }
  ]

  default_outbound_network_ruleset = [
    {
      name                  = "OutboundToInternet"
      description           = "Allow traffic outbound to the Internet"
      destination_addresses = ["0.0.0.0/0"]
      destination_ports     = ["443", "80"]
      source_addresses      = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
      protocols             = ["TCP", "UDP"]
    }
  ]

  # Conditionally include Windows 365 firewall network rules when Windows365Subnet is enabled
  # Use separate list building to avoid Terraform type consistency errors with conditional expressions
  firewall_policy_network_ruleset = concat(
    local.default_outbound_network_ruleset,
    [for rule in local.windows365_firewall_network_rules : rule if local.windows365_subnet_enabled],
    coalesce(var.firewall_policy_definition.network_rules, [])
  )

  # Conditionally include Windows 365 firewall application rules when Windows365Subnet is enabled
  # Always include default Defender Endpoint application rules for all workloads
  firewall_policy_application_ruleset = concat(
    local.default_defender_endpoint_application_rules,
    [for rule in local.windows365_firewall_application_rules : rule if local.windows365_subnet_enabled],
    coalesce(var.firewall_policy_definition.application_rules, [])
  )

  firewall_policy_rule_collection_group_name = var.firewall_policy_definition.network_policy_rule_collection_group_name != null ? var.firewall_policy_definition.network_policy_rule_collection_group_name : "NetworkRuleCollectionGroup"
  firewall_policy_rule_collection_group_network_rule_collection = [
    {
      action   = "Allow"
      name     = local.firewall_policy_rule_collection_group_name
      priority = local.firewall_policy_rule_collection_group_priority
      rule     = local.firewall_policy_network_ruleset
    }
  ]

  # Application rule collection for FQDN-based filtering (Windows 365 FQDN tags)
  # Azure Firewall requires: DNAT rules (lowest number) > Network rules > Application rules (highest number)
  # Network rules must have LOWER priority numbers than Application rules
  firewall_policy_rule_collection_group_application_rule_collection = length(local.firewall_policy_application_ruleset) > 0 ? [
    {
      action   = "Allow"
      name     = "ApplicationRuleCollection"
      priority = local.firewall_policy_rule_collection_group_priority + 100 # Lower priority (higher number) than network rules
      rule     = local.firewall_policy_application_ruleset
    }
  ] : []

  firewall_policy_rule_collection_group_priority = var.firewall_policy_definition.network_policy_rule_collection_group_priority != null ? var.firewall_policy_definition.network_policy_rule_collection_group_priority : 400
}
