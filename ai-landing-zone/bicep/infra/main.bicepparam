using './main.bicep'

// NOTE: The following parameters can be overridden via GitHub workflow inputs:
//       - location: Workflow input 'location' (global deployment location)
//       - resourceGroupName: Workflow input 'resource-group-name'
//       - primaryVNetLocation: Workflow input 'primary-vnet-location'
//       - secondaryVNetLocation: Workflow input 'secondary-vnet-location'
//       - fabricCapacityLocation: Workflow input 'fabric-capacity-location' (Azure region with preview API support)
//       - powerPlatformLocation: Workflow input 'power-platform-location' (geography-based: unitedstates, europe, asia, etc.)
// These defaults are used when workflow parameters are not provided.

param deployToggles = {
  // === PHASE 1: MINIMAL DEPLOYMENT (Network + AI Foundry Only) ===
  // WARNING: Template size limit exceeded with 14 services enabled
  // STRATEGY: Deploy ABSOLUTE MINIMUM first, add services incrementally later

  // === NETWORKING (MINIMAL - ONLY VNET) ===
  virtualNetwork: true // REQUIRED: Core networking
  peNsg: false // DISABLED: Can be added in Phase 2
  bastionHost: false // DISABLED: Can be added in Phase 3
  bastionNsg: false // DISABLED: Can be added in Phase 3
  firewall: false // DISABLED: Can be added in Phase 4
  // Phase 5: Application Gateway + WAF (for public-facing AI applications)
  // NOTE: Enable TOGETHER when deploying internet-facing chat apps or APIM gateway pattern
  // Cost: ~$200-300/month - only enable if needed for production workloads
  applicationGateway: false // DISABLED: Enable in Phase 5 for public-facing apps
  applicationGatewayNsg: false // DISABLED: Required when Application Gateway enabled
  applicationGatewayPublicIp: false // DISABLED: Required when Application Gateway enabled
  wafPolicy: false // DISABLED: Enable ONLY with Application Gateway (WAF_v2 SKU required)
  agentNsg: false // DISABLED: Can be added in Phase 2
  acaEnvironmentNsg: false // DISABLED: Can be added in Phase 2
  devopsBuildAgentsNsg: false // DISABLED: Can be added later
  jumpboxNsg: false // DISABLED: Can be added in Phase 3
  secondaryVirtualNetwork: false // DISABLED: Not needed

  // === AI/ML CORE (MINIMAL) ===
  searchService: true // REQUIRED: Azure AI Search for AI Foundry
  aiFoundryRbac: true // REQUIRED: RBAC for AI Search integration
  groundingWithBingSearch: false // DISABLED: Can be added in Phase 2

  // === DATA & STORAGE (MINIMAL) ===
  storageAccount: true // REQUIRED: Storage for AI models
  cosmosDb: false // DISABLED: Can be added in Phase 2
  keyVault: true // REQUIRED: Secrets management
  appConfig: false // DISABLED: Can be added in Phase 2

  // === COMPUTE (DISABLED - ADD LATER) ===
  containerApps: false // DISABLED: Can be added in Phase 2
  containerEnv: false // DISABLED: Can be added in Phase 2
  containerRegistry: false // DISABLED: Can be added in Phase 2
  jumpVm: false // DISABLED: Can be added in Phase 3
  buildVm: false // DISABLED: Can be added later

  // === MONITORING (MINIMAL) ===
  logAnalytics: true // REQUIRED: Centralized logging
  appInsights: false // DISABLED: Can be added in Phase 2

  // === OPTIONAL SERVICES (ALL DISABLED) ===
  apiManagement: false // DISABLED: Can be added later
  apiManagementNsg: false // DISABLED: Can be added later
  botService: false // DISABLED: Can be added later
  logicAppStandardPlan: false // DISABLED: Can be added later
  fabricCapacity: false // DISABLED: Not available on tenant
  powerPlatformEnterprisePolicy: false // DISABLED: Can be added later
}

param primaryVNetLocation = 'eastus2' // Matches Terraform default location

param secondaryVNetLocation = 'westus'

// Virtual Network Address Space Configuration (Matches Terraform defaults)
// Override these values to customize VNet and subnet addressing
param primaryVNetAddressSpace = '10.203.0.0/16' // 65,536 IPs - Consistent with Terraform dev-full.tfvars

param secondaryVNetAddressSpace = '10.204.0.0/16' // 65,536 IPs - Consistent with Terraform dev-full.tfvars

// Subnet Address Prefixes (Matches Terraform subnet calculations)
// All subnets are within primaryVNetAddressSpace range
param subnetAddressPrefixes = {
  agentSubnet: '10.203.0.0/27' // 32 IPs - AI Foundry/Agent delegation
  privateEndpointSubnet: '10.203.4.0/22' // 1,024 IPs - Private endpoints - EXPANDED from /27 to support 100s of PEs
  bastionSubnet: '10.203.0.64/26' // 64 IPs - Azure Bastion (required /26)
  firewallSubnet: '10.203.0.128/26' // 64 IPs - Azure Firewall (required /26)
  appGatewaySubnet: '10.203.0.192/27' // 32 IPs - Application Gateway
  apimSubnet: '10.203.0.224/27' // 32 IPs - API Management
  jumpboxSubnet: '10.203.96.0/20' // 4,096 IPs - JumpBox VMs (matches Terraform cidrsubnet calculation)
  acaEnvironmentSubnet: '10.203.128.0/23' // 512 IPs - Azure Container Apps (required /23)
  devopsAgentsSubnet: '10.203.1.32/27' // 32 IPs - DevOps build agents
  powerPlatformSubnet: '10.203.1.64/27' // 32 IPs - Power Platform integration
  fabricIntegrationSubnet: '10.203.1.96/27' // 32 IPs - Fabric & Logic Apps
  windows365Subnet: '10.203.112.0/20' // 4,096 IPs - Windows 365 Cloud PCs
}

// Secondary VNet Subnet Address Prefixes
param secondarySubnetAddressPrefixes = {
  secondaryPrivateEndpointSubnet: '10.204.4.0/22' // 1,024 IPs - EXPANDED from /27 for high-scale private endpoints
  secondaryPowerPlatformSubnet: '10.204.1.64/27' // 32 IPs - Secondary Power Platform
  secondaryFabricIntegrationSubnet: '10.204.1.96/27' // 32 IPs - Secondary Fabric & Logic Apps
}

param resourceIds = {}

param flagPlatformLandingZone = true // Set to true to create private DNS zones

// Network Security Perimeter (NSP) Configuration for Log Analytics Workspace
// BEST PRACTICE: Start with "Transition" mode to analyze access patterns before enforcing
// See: ai-landing-zone/docs/NETWORK_SECURITY_PERIMETER_IMPLEMENTATION_GUIDE.md
param networkSecurityPerimeterConfig = {
  // Access Mode: "Transition" (logs only, no blocking) or "Enforced" (blocks unauthorized traffic)
  // RECOMMENDATION: Use "Transition" for 30 days minimum, analyze logs, then move to "Enforced"
  accessMode: 'Transition'

  // Inbound Access Rules: Define allowed sources (leave empty in Transition mode)
  // Populate after analyzing NspPublicInboundPerimeterRulesAllowed logs in Log Analytics
  inboundAccessRules: [
    // Example rule structure (uncomment and configure after log analysis):
    // {
    //   name: 'allow-corporate-network'
    //   direction: 'Inbound'
    //   addressPrefixes: ['203.0.113.0/24', '198.51.100.0/24']
    //   description: 'Allow inbound from corporate IP ranges'
    // }
    // {
    //   name: 'allow-subscription-access'
    //   direction: 'Inbound'
    //   subscriptions: ['<subscription-id>']
    //   description: 'Allow all resources in specific Azure subscription'
    // }
  ]

  // Outbound Access Rules: Define allowed destinations (leave empty in Transition mode)
  // Populate after analyzing NspPublicOutboundPerimeterRulesAllowed logs
  outboundAccessRules: [
    // Example rule structure (uncomment and configure after log analysis):
    // {
    //   name: 'allow-monitoring-endpoints'
    //   direction: 'Outbound'
    //   fqdn: 'monitoring.azure.com'
    //   description: 'Allow outbound to Azure Monitor endpoints'
    // }
  ]

  // Diagnostic Logs: Enable access logging for Transition mode analysis
  // CRITICAL: Required for Transition mode to analyze access patterns
  enableDiagnosticLogs: true

  // Tags for NSP resources
  tags: {
    NSP: 'LogAnalyticsWorkspace'
    SecurityMode: 'Transition'
  }
}

// Optional: Add custom tags for resource organization (matches Terraform tags variable)
param tags = {
  Environment: 'Integration'
  Agent: 'All'
  Owner: 'POD 4'
  Workstream: 'All'
  Version: '1.9.3'
  DeploymentMethod: 'Bicep'
}

param namingConfiguration = {
  // FULL CAF NAMING SUPPORT - All 11 components available (100% parity with Terraform)
  global: {
    // Global CAF naming components (applied to all resources unless overridden per-resource)
    workload: 'ailz' // Workload identifier (e.g., 'ailz', 'platform', 'app')
    environment: 'int' // Environment (e.g., 'dev', 'int', 'stg', 'prod') - MATCHES TERRAFORM
    version: '1-9-3' // Version identifier (e.g., '1-0-0', '2-1-5')
    instance: '001' // Instance number (e.g., '001', '002' for multi-region)
    // locationCode: 'eus2'       // Location code override (default: auto-mapped from location, e.g., eastus2 → eus2)
    separator: '-' // Separator character (default: '-')
    suffix: '' // Global suffix for all resources
    prefix: '' // Global prefix for all resources
    forceLowercase: true // Force all names to lowercase (default: true) - prevents Azure case-sensitivity conflicts
  }
  resources: {
    // Soft-delete resources use empty name to force random suffix (matches Terraform pattern)
    keyVault: {
      name: '' // Force random suffix fallback to prevent soft-delete conflicts
    }
    appConfiguration: {
      name: '' // Force random suffix fallback to prevent soft-delete conflicts
    }
    apiManagement: {
      name: '' // Force random suffix fallback to prevent soft-delete conflicts
    }
    // All other resources use automatic CAF naming from global configuration
    // Example results:
    //   - virtualNetwork → vnet-ailz-dev-1-9-2-eus2-001
    //   - jumpVm → vm-ailz-dev-1-9-2-eus2-001
    //   - storageAccount → stailzdev192eus2001 (CAF naming with alphanumeric constraints)
    //   - containerRegistry → cracailzdev192eus2001 (CAF naming with alphanumeric constraints)
    //   - keyVault → kv-ailz-dev-1-9-2-eus2-001-<random-suffix>
    //   - logAnalytics → log-ailz-dev-1-9-2-eus2-001

    // Optional: Per-resource CAF component overrides (uncomment to customize):
    // virtualNetwork: {
    //   component: 'hub'         // Result: vnet-hub-ailz-dev-1-9-2-eus2-001
    // }
  }
}

// Soft-Delete Naming Strategy (Production-Ready)
// Controls random suffix for resources with soft-delete (APIM, App Config, Key Vault)
// Change this value (e.g., "v10" -> "v11" -> "v12") only when encountering soft-delete conflicts
// See: ai-landing-zone/docs/SOFT_DELETE_NAMING_STRATEGY.md
param softDeleteSuffixVersion = 'v11' // Matches Terraform: Incremented for Container Registry and Storage Account conflicts (Dec 5, 2025)

param botServiceDefinition = {
  location: 'global' // Bot Service only supports: global, westeurope, westus, centralindia
  endpoint: 'https://contoso-bot.invalid/api/messages'
  msaAppId: '1f905e66-4559-4b0b-a151-e2cdcd8a102c'
}

// JumpBox Password Security Configuration
// Configures automated password expiration and rotation for Key Vault secrets
param jumpVmPasswordSecurity = {
  expiration_days: 90 // Password expires after 90 days (security best practice)
  not_before_days: 0 // Password valid immediately (set to future value for scheduled rotation)
  content_type: 'JumpBox VM Admin' // Descriptive label for Key Vault secret
}

param fabricCapacityDefinition = {
  sku: {
    name: 'F2' // Minimum SKU for development
    tier: 'Fabric'
  }
  administration: {
    members: [
      'd7b307cd-9f13-4d8c-9dce-c926d03427a0' // maestra@AIFirstDelivery.microsoft.com (required: at least one admin)
    ]
  }
}
