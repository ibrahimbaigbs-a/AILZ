locals {
  caf_naming_resources = coalesce(try(var.caf_naming_configuration.resources, null), {})
  caf_naming_override_names = {
    for alias, override in local.caf_naming_resources : alias => override.name
    if try(override.name, null) != null
  }

  caf_naming_override_prefixes = {
    for alias, override in local.caf_naming_resources : alias => override.prefix
    if try(override.prefix, null) != null
  }

  caf_naming_override_abbreviations = {
    for alias, override in local.caf_naming_resources : alias => override.abbreviation
    if try(override.abbreviation, null) != null
  }

  caf_naming_override_components = {
    for alias, override in local.caf_naming_resources : alias => override.component
    if try(override.component, null) != null
  }

  caf_naming_override_workloads = {
    for alias, override in local.caf_naming_resources : alias => override.workload
    if try(override.workload, null) != null
  }

  caf_naming_override_environments = {
    for alias, override in local.caf_naming_resources : alias => override.environment
    if try(override.environment, null) != null
  }

  caf_naming_override_versions = {
    for alias, override in local.caf_naming_resources : alias => override.version
    if try(override.version, null) != null
  }

  caf_naming_override_location_codes = {
    for alias, override in local.caf_naming_resources : alias => override.locationCode
    if try(override.locationCode, null) != null
  }

  caf_naming_override_instances = {
    for alias, override in local.caf_naming_resources : alias => override.instance
    if try(override.instance, null) != null
  }

  caf_naming_override_suffixes = {
    for alias, override in local.caf_naming_resources : alias => override.suffix
    if try(override.suffix, null) != null
  }

  caf_naming_override_separators = {
    for alias, override in local.caf_naming_resources : alias => override.separator
    if try(override.separator, null) != null
  }

  caf_naming_global_defaults = coalesce(try(var.caf_naming_configuration.global, null), {})
  # CRITICAL: forceLowercase defaults to TRUE to prevent case-sensitivity conflicts in Azure
  # Azure resource names are case-insensitive but case-preserving, which can cause Terraform state issues
  # if resources are created with different casing (e.g., NSG-AGENT vs nsg-agent)
  # Always explicitly set forceLowercase = true in tfvars to ensure consistent naming
  caf_naming_force_lowercase   = coalesce(try(local.caf_naming_global_defaults.forceLowercase, null), true)
  caf_naming_default_separator = coalesce(try(local.caf_naming_global_defaults.separator, null), "-")

  caf_location_code_map = {
    australiacentral   = "auc"
    australiacentral2  = "auc2"
    australiaeast      = "aue"
    australiasoutheast = "ause"
    brazilsouth        = "brs"
    brazilsoutheast    = "brse"
    canadacentral      = "cac"
    canadaeast         = "cae"
    centralindia       = "inc"
    centralus          = "cus"
    eastasia           = "eas"
    eastus             = "eus"
    eastus2            = "eus2"
    francecentral      = "frc"
    francesouth        = "frs"
    germanynorth       = "den"
    germanywestcentral = "gwc"
    japaneast          = "jpe"
    japanwest          = "jpw"
    koreacentral       = "krc"
    koreasouth         = "krs"
    northeurope        = "neu"
    northcentralus     = "ncus"
    norwayeast         = "noe"
    norwaywest         = "now"
    qatarcentral       = "qac"
    southafricanorth   = "san"
    southafricawest    = "saw"
    southcentralus     = "scus"
    southeastasia      = "sea"
    southindia         = "ins"
    swedencentral      = "sec"
    switzerlandnorth   = "swn"
    switzerlandwest    = "sww"
    uaecentral         = "uac"
    uaenorth           = "uan"
    uksouth            = "uks"
    ukwest             = "ukw"
    westcentralus      = "wcus"
    westeurope         = "weu"
    westindia          = "inw"
    westus             = "wus"
    westus2            = "wus2"
    westus3            = "wus3"
  }

  caf_naming_location_input          = coalesce(try(local.caf_naming_global_defaults.location, null), var.location)
  caf_naming_location_lower          = lower(local.caf_naming_location_input)
  caf_naming_location_code_candidate = lookup(local.caf_location_code_map, local.caf_naming_location_lower, substr(local.caf_naming_location_lower, 0, min(3, length(local.caf_naming_location_lower))))
  caf_naming_location_code           = coalesce(try(local.caf_naming_global_defaults.locationCode, null), local.caf_naming_location_code_candidate)

  caf_unique_seed         = substr(lower(md5(format("%s:%s:%s", data.azurerm_client_config.current.subscription_id, var.resource_group_name, var.location))), 0, 12)
  caf_default_workload    = coalesce(try(local.caf_naming_global_defaults.workload, null), var.name_prefix, local.caf_unique_seed)
  caf_default_environment = try(local.caf_naming_global_defaults.environment != null ? local.caf_naming_global_defaults.environment : "", "")
  caf_default_version     = try(local.caf_naming_global_defaults.version != null ? local.caf_naming_global_defaults.version : "", "")
  caf_default_instance    = try(local.caf_naming_global_defaults.instance != null ? local.caf_naming_global_defaults.instance : "", "")
  caf_default_suffix      = try(local.caf_naming_global_defaults.suffix != null ? local.caf_naming_global_defaults.suffix : "", "")
  caf_workload_short      = substr(local.caf_default_workload, 0, min(6, length(local.caf_default_workload)))

  caf_tagging_global_tags = merge(
    coalesce(var.tags, {}),
    coalesce(try(var.caf_tagging_configuration.global.tags, {}), {})
  )

  caf_tagging_resource_overrides = {
    for alias, override in coalesce(try(var.caf_tagging_configuration.resources, null), {}) : alias => override.tags
    if try(override.tags, null) != null
  }
}

locals {
  caf_resource_descriptors = {
    agentNsg = {
      abbreviation = "nsg"
      component    = "agent"
      fallback     = "nsg-agent-fallback"
    }
    secondaryAgentNsg = {
      abbreviation = "nsg"
      component    = "agent-dr"
      fallback     = "nsg-agent-dr-fallback"
    }
    peNsg = {
      abbreviation = "nsg"
      component    = "pe"
      fallback     = "nsg-pe-fallback"
    }
    applicationGatewayNsg = {
      abbreviation = "nsg"
      component    = "appgw"
      fallback     = "nsg-appgw-fallback"
    }
    apiManagementNsg = {
      abbreviation = "nsg"
      component    = "apim"
      fallback     = "nsg-apim-fallback"
    }
    acaEnvironmentNsg = {
      abbreviation = "nsg"
      component    = "aca-env"
      fallback     = "nsg-aca-env-fallback"
    }
    jumpboxNsg = {
      abbreviation = "nsg"
      component    = "jumpbox"
      fallback     = "nsg-jumpbox-fallback"
    }
    penTestNsg = {
      abbreviation = "nsg"
      component    = "pentest"
      fallback     = "nsg-pentest-fallback"
    }
    devopsBuildAgentsNsg = {
      abbreviation = "nsg"
      component    = "devops-agents"
      fallback     = "nsg-devops-agents-fallback"
    }
    bastionNsg = {
      abbreviation = "nsg"
      component    = "bastion"
      fallback     = "nsg-bastion-fallback"
    }
    azureBastion = {
      abbreviation = "bst"
      component    = "bastion"
      fallback     = "ai-alz-bastion"
    }
    bastionHost = {
      abbreviation = "bst"
      component    = "bastion"
      fallback     = "ai-alz-bastion"
    }
    applicationGatewayPublicIp = {
      abbreviation = "pip"
      component    = "appgw"
      fallback     = "pip-appgw-fallback"
    }
    firewallPublicIp = {
      abbreviation = "pip"
      component    = "fw"
      fallback     = "pip-fw-fallback"
    }
    virtualNetwork = {
      abbreviation = "vnet"
      component    = "core"
      fallback     = "vnet-core-fallback"
    }
    secondaryVirtualNetwork = {
      abbreviation = "vnet"
      component    = "core-dr"
      fallback     = "vnet-secondary-fallback"
    }
    hubToSpokePeering = {
      abbreviation = "prn"
      component    = "hubspoke"
      fallback     = "prn-hubspoke-fallback"
    }
    agentSubnet = {
      abbreviation = "snet"
      component    = "agent"
      fallback     = "agent-subnet"
    }
    privateEndpointSubnet = {
      abbreviation = "snet"
      component    = "pe"
      fallback     = "pe-subnet"
    }
    secondaryPrivateEndpointSubnet = {
      abbreviation = "snet"
      component    = "pe-dr"
      fallback     = "pe-secondary-subnet"
    }
    applicationGatewaySubnet = {
      abbreviation = "snet"
      component    = "appgw"
      fallback     = "appgw-subnet"
    }
    apiManagementSubnet = {
      abbreviation = "snet"
      component    = "apim"
      fallback     = "apim-subnet"
    }
    jumpboxSubnet = {
      abbreviation = "snet"
      component    = "jumpbox"
      fallback     = "jumpbox-subnet"
    }
    acaEnvironmentSubnet = {
      abbreviation = "snet"
      component    = "aca-env"
      fallback     = "aca-env-subnet"
    }
    devopsAgentsSubnet = {
      abbreviation = "snet"
      component    = "devops-agents"
      fallback     = "devops-agents-subnet"
    }
    aiFoundrySubnet = {
      abbreviation = "snet"
      component    = "foundry"
      fallback     = "ai-foundry-subnet"
    }
    powerPlatformSubnet = {
      abbreviation = "snet"
      component    = "pwrplt"
      fallback     = "power-platform-subnet"
    }
    fabricIntegrationSubnet = {
      abbreviation = "snet"
      component    = "fabric"
      fallback     = "fabric-integration-subnet"
    }
    windows365Subnet = {
      abbreviation = "snet"
      component    = "w365"
      fallback     = "windows365-subnet"
    }
    penTestSubnet = {
      abbreviation = "snet"
      component    = "pentest"
      fallback     = "pentest-subnet"
    }
    secondaryPowerPlatformSubnet = {
      abbreviation = "snet"
      component    = "pwrplt-dr"
      fallback     = "power-platform-dr-subnet"
    }
    secondaryFabricIntegrationSubnet = {
      abbreviation = "snet"
      component    = "fabric-dr"
      fallback     = "fabric-dr-subnet"
    }
    azureBastionSubnet = {
      abbreviation = "snet"
      component    = "bastion"
      fallback     = "AzureBastionSubnet"
    }
    azureFirewallSubnet = {
      abbreviation = "snet"
      component    = "fw"
      fallback     = "AzureFirewallSubnet"
    }
    apimPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "apim"
      fallback     = "vnet-apim-link-fallback"
    }
    cognitiveServicesPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "cogsvcs"
      fallback     = "vnet-cogsvcs-link-fallback"
    }
    openAiPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "openai"
      fallback     = "vnet-openai-link-fallback"
    }
    aiServicesPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "aiservices"
      fallback     = "vnet-aiservices-link-fallback"
    }
    searchPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "search"
      fallback     = "vnet-search-std-link-fallback"
    }
    cosmosPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "cosmos"
      fallback     = "vnet-cosmos-std-link-fallback"
    }
    blobPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "blob"
      fallback     = "vnet-blob-std-link-fallback"
    }
    keyVaultPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "kv"
      fallback     = "vnet-kv-link-fallback"
    }
    appConfigPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "appcfg"
      fallback     = "vnet-appcfg-link-fallback"
    }
    containerAppsPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "containerapps"
      fallback     = "vnet-containerapps-link-fallback"
    }
    acrPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "acr"
      fallback     = "vnet-acr-link-fallback"
    }
    appInsightsPrivateDnsZoneLink = {
      abbreviation = "lnk"
      component    = "ai"
      fallback     = "vnet-ai-link-fallback"
    }
    appConfigPrivateEndpoint = {
      abbreviation = "pe"
      component    = "appcs"
      fallback     = "pe-appcs-fallback"
    }
    apiManagementPrivateEndpoint = {
      abbreviation = "pe"
      component    = "apim"
      fallback     = "pe-apim-fallback"
    }
    containerAppsPrivateEndpoint = {
      abbreviation = "pe"
      component    = "cae"
      fallback     = "pe-cae-fallback"
    }
    containerRegistryPrivateEndpoint = {
      abbreviation = "pe"
      component    = "acr"
      fallback     = "pe-acr-fallback"
    }
    storagePrivateEndpoint = {
      abbreviation = "pe"
      component    = "st"
      fallback     = "pe-st-fallback"
    }
    cosmosPrivateEndpoint = {
      abbreviation = "pe"
      component    = "cos"
      fallback     = "pe-cos-fallback"
    }
    searchPrivateEndpoint = {
      abbreviation = "pe"
      component    = "srch"
      fallback     = "pe-srch-fallback"
    }
    keyVaultPrivateEndpoint = {
      abbreviation = "pe"
      component    = "kv"
      fallback     = "pe-kv-fallback"
    }
    logAnalyticsWorkspace = {
      abbreviation = "log"
      component    = "monitor"
      fallback     = "log-monitor-fallback"
    }
    appInsights = {
      abbreviation = "appi"
      component    = "monitor"
      fallback     = "appi-monitor-fallback"
    }
    containerAppEnvironment = {
      abbreviation = "cae"
      component    = "app"
      fallback     = "cae-app-fallback"
    }
    containerRegistry = {
      abbreviation = "acr"
      separator    = ""
      workload     = local.caf_workload_short
      fallback     = "acrfallback"
    }
    storageAccount = {
      abbreviation = "st"
      separator    = ""
      workload     = local.caf_workload_short
      fallback     = "stfallback"
    }
    appConfiguration = {
      abbreviation = "appcs"
      component    = "appcfg"
      fallback     = "appcs-fallback"
    }
    cosmosDb = {
      abbreviation = "cos"
      separator    = ""
      workload     = local.caf_workload_short
      fallback     = "cosfallback"
    }
    keyVault = {
      abbreviation = "kv"
      component    = "sec"
      fallback     = "kv-fallback"
    }
    aiSearch = {
      abbreviation = "srch"
      separator    = ""
      workload     = local.caf_workload_short
      fallback     = "srchfallback"
    }
    apiManagement = {
      abbreviation = "apim"
      component    = "apim"
      fallback     = "apim-fallback"
    }
    wafPolicy = {
      abbreviation = "afwp"
      component    = "network"
      fallback     = "waf-policy-fallback"
    }
    firewallPolicy = {
      abbreviation = "afwp"
      component    = "network"
      fallback     = "firewall-policy-fallback"
    }
    applicationGateway = {
      abbreviation = "agw"
      component    = "network"
      fallback     = "agw-fallback"
    }
    azureFirewall = {
      abbreviation = "afw"
      component    = "network"
      fallback     = "afw-fallback"
    }
    aiFoundryAccount = {
      abbreviation = "ai"
      component    = "foundry"
      fallback     = "ai-foundry-fallback"
    }
    fabricCapacity = {
      abbreviation = "fbc"
      component    = "fabric"
      fallback     = "fabric-capacity-fallback"
    }
    powerPlatformEnterprisePolicy = {
      abbreviation = "ppep"
      component    = "powerplatform"
      fallback     = "ppep-fallback"
    }
    logicAppStandardPlan = {
      abbreviation = "asp"
      component    = "logicapps"
      fallback     = "logicapp-plan-fallback"
    }
    bingGrounding = {
      abbreviation = "bing"
      component    = "bing"
      fallback     = "bing-fallback"
    }
    botService = {
      abbreviation = "bot"
      component    = "bots"
      fallback     = "bot-fallback"
    }
    buildVmMaintenance = {
      abbreviation = "mc"
      suffix       = "build"
      fallback     = "mc-build-fallback"
    }
    jumpVmMaintenance = {
      abbreviation = "mc"
      suffix       = "jump"
      fallback     = "mc-jump-fallback"
    }
    buildVm = {
      abbreviation = "vm"
      workload     = local.caf_workload_short
      suffix       = "bld"
      fallback     = "vm-bld-fallback"
    }
    jumpVm = {
      abbreviation = "vm"
      workload     = local.caf_workload_short
      suffix       = "jmp"
      fallback     = "vm-jmp-fallback"
    }
  }

  caf_descriptor_aliases = keys(local.caf_resource_descriptors)
}

locals {
  caf_effective_prefixes = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_prefixes,
      alias,
      lookup(
        descriptor,
        "prefix",
        try(local.caf_naming_global_defaults.prefix, null)
      )
    )
  }

  caf_effective_abbreviations = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_abbreviations,
      alias,
      lookup(descriptor, "abbreviation", null)
    )
  }

  caf_effective_components = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_components,
      alias,
      lookup(descriptor, "component", null)
    )
  }

  caf_effective_workloads = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_workloads,
      alias,
      lookup(descriptor, "workload", local.caf_default_workload)
    )
  }

  caf_effective_environments = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_environments,
      alias,
      lookup(descriptor, "environment", local.caf_default_environment)
    )
  }

  caf_effective_versions = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_versions,
      alias,
      lookup(descriptor, "version", local.caf_default_version)
    )
  }

  caf_effective_location_codes = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_location_codes,
      alias,
      lookup(descriptor, "locationCode", local.caf_naming_location_code)
    )
  }

  caf_effective_instances = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_instances,
      alias,
      lookup(descriptor, "instance", local.caf_default_instance)
    )
  }

  caf_effective_suffixes = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(
      local.caf_naming_override_suffixes,
      alias,
      lookup(descriptor, "suffix", local.caf_default_suffix)
    )
  }

  caf_effective_separators = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => coalesce(
      lookup(local.caf_naming_override_separators, alias, null),
      lookup(descriptor, "separator", null),
      local.caf_naming_default_separator
    )
  }

  caf_resource_fallbacks = {
    for alias, descriptor in local.caf_resource_descriptors :
    alias => lookup(descriptor, "fallback", "")
  }

  caf_normalized_prefixes = {
    for alias, value in local.caf_effective_prefixes :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_abbreviations = {
    for alias, value in local.caf_effective_abbreviations :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_components = {
    for alias, value in local.caf_effective_components :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_workloads = {
    for alias, value in local.caf_effective_workloads :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_environments = {
    for alias, value in local.caf_effective_environments :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_versions = {
    for alias, value in local.caf_effective_versions :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_location_codes = {
    for alias, value in local.caf_effective_location_codes :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_instances = {
    for alias, value in local.caf_effective_instances :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_normalized_suffixes = {
    for alias, value in local.caf_effective_suffixes :
    alias => (value != null && trimspace(value) != "" ? (local.caf_naming_force_lowercase ? lower(value) : value) : null)
  }

  caf_resource_segments = {
    for alias in local.caf_descriptor_aliases :
    alias => compact([
      local.caf_normalized_prefixes[alias],
      local.caf_normalized_abbreviations[alias],
      local.caf_normalized_components[alias],
      local.caf_normalized_workloads[alias],
      local.caf_normalized_environments[alias],
      local.caf_normalized_versions[alias],
      local.caf_normalized_location_codes[alias],
      local.caf_normalized_instances[alias],
      local.caf_normalized_suffixes[alias]
    ])
  }

  caf_descriptor_names = {
    for alias in local.caf_descriptor_aliases :
    alias => (
      lookup(local.caf_naming_override_names, alias, null) != null
      ? (local.caf_naming_force_lowercase ? lower(local.caf_naming_override_names[alias]) : local.caf_naming_override_names[alias])
      : (
        length(local.caf_resource_segments[alias]) > 0
        ? join(local.caf_effective_separators[alias], local.caf_resource_segments[alias])
        : (local.caf_naming_force_lowercase ? lower(local.caf_resource_fallbacks[alias]) : local.caf_resource_fallbacks[alias])
      )
    )
  }

  caf_additional_override_names = {
    for alias, name in local.caf_naming_override_names :
    alias => (local.caf_naming_force_lowercase ? lower(name) : name)
    if !contains(local.caf_descriptor_aliases, alias)
  }

  caf_resource_names = merge(local.caf_descriptor_names, local.caf_additional_override_names)

  caf_resource_tags = {
    for alias in distinct(concat(local.caf_descriptor_aliases, keys(local.caf_tagging_resource_overrides))) :
    alias => merge(
      local.caf_tagging_global_tags,
      lookup(local.caf_tagging_resource_overrides, alias, {})
    )
  }
}
