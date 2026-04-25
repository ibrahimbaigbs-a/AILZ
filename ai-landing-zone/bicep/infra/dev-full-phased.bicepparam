using './phase-1-minimal-v2.bicep'

// ============================================================================
// AI LANDING ZONE - PHASED DEPLOYMENT CONFIGURATION (ALL PHASES)
// ============================================================================
// This parameter file configures Phase 1 deployment with CAF naming and tagging.
// For Phases 2-6: Parameters are passed via workflow runtime overrides.
//
// NOTE: The "using" declaration points to phase-1-minimal-v2.bicep (required by Bicep).
//       Phases 2-6 use workflow-generated JSON parameters instead of this file.
//
// Phase 1: VNet, Log Analytics, Key Vault, Storage Account, AI Search, App Insights (frontend + backend)
// Phase 2: AI Foundry, Cosmos DB, Container Apps, ACR, NSGs (references Phase 1's App Insights outputs)
// Phase 3: JumpVM, Bastion, Management services
// Phase 4: Firewall, Network Security
// Phase 5: Application Gateway, WAF
// Phase 6: Bot Service, Power Platform, API Management
//
// Usage (Phase 1 only):
//   az deployment group create \
//     --resource-group <rg-name> \
//     --template-file phase-1-minimal-v2.bicep \
//     --parameters dev-full-phased.bicepparam \
//     --parameters location=<location>

// ============================================================================
// DEPLOYMENT TOGGLES
// ============================================================================
// Phase 1-6 service deployment controls. Set to 'true' to enable, 'false' to skip.
// Each phase template reads these toggles to determine which services to deploy.
//
// DIAGNOSTIC SETTINGS NOTE:
// Set 'diagnosticSettings: false' if your organization has an Azure Policy that
// automatically configures diagnostic settings for Azure resources. This prevents
// deployment conflicts where both Bicep and Azure Policy attempt to create the
// same diagnostic setting, causing "already exists" errors.

// Phase 1: Core Infrastructure
param deployToggles = {
  // Phase 1: Core Infrastructure Services
  virtualNetwork: true
  logAnalytics: true
  diagnosticSettings: false // Set to false if Azure Policy auto-enables diagnostic settings
  keyVault: true
  storageAccount: true
  searchService: true

  // Azure AI Search: Shared Private Links (SPL)
  // Shared Private Links are created on Azure AI Search, but approval happens on the target resources
  // (Storage Account + AI Foundry/OpenAI) and is therefore executed after Phase 2.
  // When true, the phased workflow will attempt best-effort approval after Phase 2.
  aiSearchSharedPrivateLinksAutoApprove: true

  privateDnsZones: true // Deploy Private DNS Zones for private endpoint DNS resolution
  createDnsVnetLinks: true // Create VNet links to enable DNS resolution in VNet
  privateEndpoints: true // Deploy private endpoints for Key Vault, Storage Account, AI Search
  windows365: true // Deploy Windows 365 subnet conditionally in Phase 1 VNet
  appInsights: true // App Insights (frontend + backend) - deployed in Phase 1, referenced by Phase 2+

  // Phase 2: AI/Data Platform (add these when deploying Phase 2)
  // NOTE: AI Foundry is CORE service (always deployed in Phase 2, not toggleable)
  aiFoundry: true // Azure AI Foundry - CORE service (always true, provides gpt-4o + text-embedding-3-large)
  aiFoundryRbac: true // AI Foundry <-> AI Search RBAC assignments (Phase 2) - set false to skip RBAC for manual config
  bingGrounding: false // Bing Search grounding (optional knowledge source for AI Foundry)
  cosmosDb: true
  containerAppsEnvironment: true
  containerRegistry: true
  appConfiguration: true
  networkSecurityGroups: true
  // NOTE: GitHub Runner Job is deployed via standalone workflow (not part of phased deployment)
  // See: .github/workflows/deploy-aca-github-runner.yml

  // Phase 3: Management & Bastion (add these when deploying Phase 3)
  jumpVm: true  // Deploy JumpBox VMSS
  buildVm: false  // DISABLED: Using ACA runners instead (deploy-aca-github-runner.yml)
  bastion: true  // Deploy Bastion host
  bastionNsg: true  // Deploy Bastion NSG with required security rules (CRITICAL for connectivity)
  jumpboxNsg: true  // Deploy JumpBox NSG
  devopsBuildAgentsNsg: false  // DISABLED: Not needed without Build VM (using ACA runners)
  updateManager: true  // Enable Update Manager for JumpBox VMSS
  // PenTest NSG + Subnet — JIT-compatible (no Firewall route table on PenTestSubnet).
  // Resolves: InvalidFirewallResource JIT error when Firewall is Firewall Policy-managed.
  penTest: true  // Deploy PenTestSubnet in Phase 1 VNet (required for pen-test VM JIT access)
  penTestNsg: true  // Deploy dedicated NSG for PenTestSubnet (JIT injects Allow rules here)

  // Phase 4: Network Security (add these when deploying Phase 4)
  firewall: true
  firewallPolicy: true
  routeTable: true // Route Table to force traffic through Firewall for security inspection

  // Phase 5: Application Gateway + WAF (DISABLED by default - enable for public-facing apps)
  // NOTE: REQUIRED TOGETHER - WAF Policy requires Application Gateway with WAF_v2 SKU
  // Use Case: Public-facing AI chat applications, APIM generative AI gateway pattern
  // Cost: ~$200-300/month (only enable if deploying internet-facing applications)
  // Current Environment: Backend-only AI platform - NOT NEEDED
  // See: ai-landing-zone/logs/APPLICATION_GATEWAY_WAF_ANALYSIS.md
  applicationGateway: false  // DISABLED: Enable for public-facing apps (App Gateway with WAF_v2 SKU)
  applicationGatewayNsg: false  // DISABLED: Enable with Application Gateway (NSG for App Gateway subnet)
  applicationGatewayPublicIp: false  // DISABLED: Enable with Application Gateway (Public IP for internet traffic)
  wafPolicy: false  // DISABLED: Enable with Application Gateway (OWASP 3.2 ruleset protection)

  // Phase 6: Optional Services (GRANULAR CONTROL EXAMPLE)
  // Set only the services you want for Phase 6:
  apiManagement: false // Skip API Management
  apiManagementNsg: false // Skip APIM NSG
  botService: true // Deploy ONLY Bot Service
  fabricCapacity: false // Skip Fabric Capacity
  logicAppsWorkflowStandard: false // Skip Logic Apps (property name matches Phase 6 template)
}

// ============================================================================
// APPLICATION INSIGHTS CONFIGURATION
// ============================================================================
// Controls frontend and backend Application Insights instances independently.
// Note: deployToggles.appInsights must be true for either instance to deploy.
//
// Frontend: Used by web applications, Bot Service, Application Gateway telemetry
// Backend: Used by Azure AI Foundry, serverless functions, backend services
//
// Set deploy: false to skip individual instances while keeping the other enabled.
param appInsightsDefinitions = {
  frontend: {
    deploy: true               // Set to false to skip frontend App Insights
    applicationType: 'web'     // Type: 'web' for frontend applications
    retentionInDays: 90        // Data retention period (30, 60, 90, 120, 180, 270, 365, 550, 730)
    samplingPercentage: 100    // Percentage of telemetry to sample (100 = no sampling)
    disableIpMasking: false    // Privacy: Mask IP addresses in telemetry
    disableLocalAuth: false    // Bot Service requires key-based auth (cannot use managed identity)
    tags: {}
  }
  backend: {
    deploy: false               // Set to false to skip backend App Insights
    applicationType: 'other'   // Type: 'other' for backend services
    retentionInDays: 90        // Data retention period
    samplingPercentage: 100    // Percentage of telemetry to sample
    disableIpMasking: false    // Privacy: Mask IP addresses in telemetry
    disableLocalAuth: true     // Backend services use managed identity for RBAC authentication
    tags: {}
  }
}

// ============================================================================
// PERFORMANCE CONFIGURATION (AI Workload Optimization)
// ============================================================================
// Centralized performance settings for AI workloads. Optimized defaults for production.
// These settings enable high performance while controlling costs through autoscaling.
// See: ai-landing-zone/docs/AI_WORKLOAD_PERFORMANCE_OPTIMIZATION.md

param performanceConfiguration = {
  // ─────────────────────────────────────────────────────────────────────────────
  // Storage Account Performance (Phase 1)
  // ─────────────────────────────────────────────────────────────────────────────
  // SKU options (replication strategy):
  //   - Standard_LRS:  Locally redundant (3 copies in single datacenter) - Dev/Test
  //   - Standard_ZRS:  Zone redundant (3 copies across availability zones) - Production recommended
  //   - Standard_GRS:  Geo-redundant (6 copies: 3 local + 3 in paired region) - DR scenarios
  //   - Standard_GZRS: Geo-zone redundant (best durability) - Mission-critical
  //   - Premium_LRS:   Premium SSD, locally redundant - High-performance, low-latency
  //   - Premium_ZRS:   Premium SSD, zone redundant - High-performance + HA
  //
  // Performance tiers:
  //   - Standard: HDD-backed, cost-effective, sufficient for most AI workloads
  //   - Premium:  SSD-backed, sub-ms latency, 3-5x cost (use for real-time inference pipelines)
  storageAccount: {
    skuName: 'Standard_ZRS'        // PRODUCTION DEFAULT: Zone redundancy for HA without geo cost
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Azure AI Search Performance (Phase 1)
  // ─────────────────────────────────────────────────────────────────────────────
  // SKU tiers: basic, free, standard, standard2, standard3, storage_optimized_l1, storage_optimized_l2
  // Higher tiers = more replicas/partitions, faster queries, higher indexing throughput
  // Recommendations:
  //   - Dev/Test: 'standard' (1 replica, 1 partition)
  //   - Production RAG: 'standard2' or 'standard3' (3+ replicas for HA, 2+ partitions for large indexes)
  //   - Large document stores: 'storage_optimized_l2'
  //
  // REPLICA vs PARTITION guidance:
  //   - Replicas: Improve QUERY throughput and availability (3+ for 99.9% SLA)
  //   - Partitions: Improve INDEX capacity and indexing throughput
  //
  // PARTITION SCALING guide (increase partitionCount when index grows):
  //   - Index < 25 GB:  1 partition (default, sufficient for most scenarios)
  //   - Index 25-50 GB: 2 partitions
  //   - Index 50-100 GB: 3-4 partitions
  //   - Index > 100 GB: 6+ partitions
  //   - Cost impact: Each partition multiplies storage cost (1 partition × 3 replicas = 3 SUs)
  aiSearch: {
    sku: 'standard'              // SKU tier (standard = good balance of cost/performance)
    replicaCount: 3              // HIGH PERFORMANCE DEFAULT: 3 replicas for HA + query parallelism (SLA requires 3+)
    partitionCount: 1            // DEFAULT: 1 partition sufficient for indexes <25GB (see guide above)
    semanticSearch: 'standard'   // Semantic ranking: 'disabled', 'free' (1K/month), 'standard' (unlimited)
    hostingMode: 'default'       // 'default' or 'highDensity' (standard3 only, 1000 indexes per replica)
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Cosmos DB Performance (Phase 2)
  // ─────────────────────────────────────────────────────────────────────────────
  // NOTE: Autoscale throughput is configured at database/container level, not account level.
  // AI Foundry Agent Service creates its own databases with autoscale settings.
  // Developer projects should configure autoscale in their container definitions.
  //
  // Consistency levels (performance impact at account level):
  //   - Eventual: Fastest reads (1x RU), may return stale data
  //   - Session: RECOMMENDED default - reads your own writes (1x RU)
  //   - Strong: Slowest (2x RU cost), guarantees latest data globally
  cosmosDb: {
    defaultConsistencyLevel: 'Session'  // RECOMMENDED: Balance of performance and consistency for AI agents
    enableVectorSearch: true        // Enable NoSQL Vector Search capability for RAG scenarios
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Container Apps Performance (Phase 2)
  // ─────────────────────────────────────────────────────────────────────────────
  // Workload profiles determine compute resources for Container Apps (prices are approximate and may vary by region):
  //   - Consumption:    Shared resources, scale to zero, cost-effective for variable workloads
  //   General purpose D-series:
  //   - Dedicated-D4:  4 vCPU,  16 GiB RAM  - $224.808/month - production AI inference
  //   - Dedicated-D8:  8 vCPU,  32 GiB RAM  - $449.616/month - high-throughput scenarios
  //   - Dedicated-D16: 16 vCPU, 64 GiB RAM  - $899.232/month - large-scale AI workloads
  //   - Dedicated-D32: 32 vCPU, 128 GiB RAM - $1798.463/month - enterprise-scale workloads
  //   Memory optimized E-series:
  //   - Dedicated-E4:  4 vCPU,  32 GiB RAM  - $282.951/month - large model loading
  //   - Dedicated-E8:  8 vCPU,  64 GiB RAM  - $565.902/month - memory-intensive inference
  //   - Dedicated-E16: 16 vCPU, 128 GiB RAM - $1131.804/month - very large model serving
  //   - Dedicated-E32: 32 vCPU, 256 GiB RAM - $2263.607/month - maximum memory workloads
  // KEDA scaling: Event-driven autoscaling based on HTTP requests, CPU, memory, or custom metrics
  containerApps: {
    workloadProfileType: 'D4'       // HIGH PERFORMANCE DEFAULT: D4 dedicated profile for production AI
    minimumCount: 1                  // Minimum instances (0 = scale to zero, saves $ when idle)
    maximumCount: 5                  // Maximum instances for autoscaling spikes
    enableKedaScaling: true          // Enable KEDA event-driven autoscaling
    kedaScaleRules: {
      http: {
        enabled: true                // Scale on HTTP request count
        concurrentRequests: 50       // Target concurrent requests per replica before scaling out
      }
      cpu: {
        enabled: true                // Scale on CPU utilization
        utilizationPercentage: 70    // Target CPU % before scaling out
      }
      memory: {
        enabled: true                // Scale on memory utilization
        utilizationPercentage: 75    // Target memory % before scaling out
      }
    }
  }
}

// ============================================================================
// GITHUB RUNNER JOB CONFIGURATION (Container Apps Jobs - Serverless)
// ============================================================================
// Serverless GitHub Actions runner using Azure Container Apps Jobs
// Replaces VMSS-based runners to eliminate VM quota constraints
// Features: Scale-to-zero, pay-per-execution, ~85% cost reduction
//
// DEDICATED INFRASTRUCTURE (isolated from AI workloads):
// - Dedicated ACR (Basic SKU, ~$5/month) - isolated from AI workload images
// - Dedicated Container Apps Environment - independent scaling, no noisy neighbor
// - Event-driven job scaling via KEDA github-runner scaler
//
// DEPLOYMENT: Use the standalone workflow (NOT part of phased deployment)
//   Workflow: .github/workflows/deploy-aca-github-runner.yml
//
// PREREQUISITES:
// 1. Phase 1 deployed (VNet with subnets)
// 2. Create classic PAT with: admin:org, repo (full), workflow scopes
// 3. Authorize SSO for your org (e.g., mcaps-microsoft) via Configure SSO dropdown
// 4. Store PAT as RUNNER_GITHUB_PAT secret in THIS repo (ai-first-migrate-ailz)
//
// USAGE:
// 1. Run workflow: Deploy ACA GitHub Runner
//    - resource-group: rg-ai-lz-bicep-int-eastus2-v1_9_7
//    - target-repo: mcaps-microsoft/ai-first-migrate-insights-agent
//    - cpu: 2.0
//    - memory: 4Gi
//
// 2. In target repo workflows:
//    runs-on: [self-hosted, aca-runner]
//
// COST: ~$55-80/month (CAE idle + ACR Basic) + per-execution costs
//
// LIMITATION: Docker-in-Docker NOT supported - use 'az acr build' for container builds
// See: ai-landing-zone/docs/CONTAINER_APPS_JOBS_GITHUB_RUNNER_FEASIBILITY.md

// ============================================================================
// SECURITY GROUP CONFIGURATION
// ============================================================================
// Security Group Object IDs to grant RBAC access to Key Vault, Storage Account, Container Apps, App Configuration, and AI Foundry
// When specified, these groups receive:
//   - Key Vault: "Key Vault Secrets User" role (read secrets)
//   - Storage Account: "Storage Blob Data Contributor" role (read/write/delete blobs - REQUIRED for AI Foundry File search)
//   - Container Apps Environment: "Container Apps Contributor" role (manage Container Apps)
//   - App Configuration: "App Configuration Data Reader" + "Data Owner" roles (read/write config)
//   - AI Foundry: "Cognitive Services OpenAI User" role (access agents, playgrounds, inference APIs)
//
// To get Object IDs:
//   Azure Portal: Microsoft Entra ID > Groups > [Select Group] > Copy Object ID
//   Azure CLI: az ad group show --group "GroupName" --query id -o tsv
//
// Example:
//   param securityGroupObjectIds = [
//     'a1b2c3d4-e5f6-7890-abcd-ef1234567890'  // AI-Platform-Developers
//     'b2c3d4e5-f6a7-8901-bcde-f12345678901'  // AI-Platform-Admins
//   ]

param securityGroupObjectIds = [
  'dd9060a5-6a64-4308-acdb-5559a8611d16' // AIFirst-Migrate-POD1
  '6f391a07-9e9f-42b4-9e30-8dd7618ec93c' // AIFirst-Migrate-POD2
  '62bf969d-aba5-45fd-8682-32d6270b21e4' // AIFirst-Migrate-POD3
  '52d9ec35-09d9-437b-a5c1-a782bfc5b397' // AIFirst-Migrate-POD4
]

// ============================================================================
// LOCATION AND NETWORK CONFIGURATION
// ============================================================================

param location = 'eastus2' // Primary Azure region for all phases

param primaryVNetAddressSpace = '10.203.0.0/16' // VNet address space (65,536 IPs)

param subnetAddressPrefixes = {
  agentSubnet: '10.203.0.0/27' // 32 IPs - AI Foundry/Agent delegation (Phase 2)
  privateEndpointSubnet: '10.203.4.0/22' // 1,024 IPs - Private endpoints (All phases) - EXPANDED from /27 to support 100s of PEs
  bastionSubnet: '10.203.0.64/26' // 64 IPs - Azure Bastion (Phase 3) - Name: AzureBastionSubnet (system-defined, cannot be changed)
  firewallSubnet: '10.203.0.128/26' // 64 IPs - Azure Firewall (Phase 4) - Name: AzureFirewallSubnet (system-defined, cannot be changed)
  appGatewaySubnet: '10.203.0.192/27' // 32 IPs - Application Gateway (Phase 5)
  apimSubnet: '10.203.0.224/27' // 32 IPs - API Management (Phase 6)
  jumpboxSubnet: '10.203.96.0/20' // 4,096 IPs - JumpBox VMs (Phase 3)
  acaEnvironmentSubnet: '10.203.128.0/23' // 512 IPs - Azure Container Apps (Phase 2)
  devopsAgentsSubnet: '10.203.1.32/27' // 32 IPs - DevOps build agents
  fabricIntegrationSubnet: '10.203.1.96/27' // 32 IPs - Fabric & Logic Apps
  windows365Subnet: '10.203.112.0/20' // 4,096 IPs - Windows 365 Cloud PCs
  // PenTestSubnet: no Firewall UDR — required for Defender for Cloud JIT VM Access compatibility.
  // Fixes: InvalidFirewallResource — JIT cannot write DNAT rules into Firewall Policy-managed (Firewall Manager) firewalls.
  penTestSubnet: '10.203.160.0/20' // 4,096 IPs - Pen-test VMs (JIT-compatible, index 10, no overlap)
}

// ============================================================================
// PHASE 1: AMPLS PRIVATE ENDPOINT SUBNET (DEPLOYMENT UNBLOCKER)
// ============================================================================
// If the shared private endpoint subnet is at/near platform scale limits (SubnetIsFull),
// deploy a dedicated subnet for the Azure Monitor Private Link Scope (AMPLS) private endpoint.
// NOTE: Both parameters must be set for the dedicated subnet to be used.
param deployAmplsPrivateEndpointSubnet = true
param amplsPrivateEndpointSubnetAddressPrefix = '10.203.1.64/27'

// ============================================================================
// MICROSOFT DEFENDER FOR CLOUD CONFIGURATION
// ============================================================================
// Enable subscription-level security monitoring and vulnerability scanning
// Provides automated threat detection for AI services, Storage, Container Registry, and Key Vault
param enableDefenderForAI = true

// ============================================================================
// NETWORK SECURITY PERIMETER (NSP) CONFIGURATION
// ============================================================================
// Network Security Perimeter for Log Analytics Workspace (Phase 1)
// Provides granular public network access control following Microsoft best practices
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
    DeploymentPhase: 'Phase1'
  }
}

// ============================================================================
// CAF NAMING CONFIGURATION
// ============================================================================
// Naming configuration for the Integration environment using CAF conventions.
// Customize global and resource-specific naming settings below.
// param namingConfiguration = {
//   global: {
//     workload: 'ailz' // Workload identifier
//     environment: 'int' // Environment: dev, int, demo, test, stg, prod
//     version: '1-9-7' // Version identifier
//     instance: '001' // Instance number
//     separator: '-' // Separator character
//     suffix: '' // Global suffix
//     prefix: '' // Global prefix
//     forceLowercase: true // Force lowercase names
//   }
//   resources: {
//     // Soft-delete resources and length-constrained resources use forced random suffix
//     keyVault: {
//       name: '' // Force random suffix: prevents soft-delete conflicts + ensures <= 24 char limit
//     }
//     appConfiguration: {
//       name: '' // Force random suffix to prevent soft-delete conflicts
//     }
//     apiManagement: {
//       name: '' // Force random suffix to prevent soft-delete conflicts
//     }
//     storageAccount: {
//       name: '' // Force random suffix: ensures <= 24 char limit (alphanumeric only)
//     }
//     // Windows VM names have 15-character limit - force short random suffix
//     jumpVm: {
//       name: '' // Force random suffix: ensures <= 15 char limit (Windows VM naming constraint)
//     }
//     buildVm: {
//       name: '' // Force random suffix: ensures <= 15 char limit (Windows VM naming constraint)
//     }
//     // AI Foundry subdomain: 12-character limit with optional random suffix for soft-delete conflicts
//     aiFoundry: {
//       useRandomSuffix: true // Set true to add 5-char random suffix (e.g., aifoundryail -> aifoundryai4x9k2)
//     }
//     // All other resources use automatic CAF naming from global configuration
//   }
// }

// Naming configuration for the Demo environment using CAF conventions.
// Customize global and resource-specific naming settings below.
// param namingConfiguration = {
//   global: {
//     workload: 'ailz' // Workload identifier
//     environment: 'demo' // Environment: dev, int, demo, test, stg, prod
//     version: '' // Version identifier
//     instance: '001' // Instance number
//     separator: '-' // Separator character
//     suffix: '' // Global suffix
//     prefix: '' // Global prefix
//     forceLowercase: true // Force lowercase names
//   }
//   resources: {
//     // Soft-delete resources and length-constrained resources use forced random suffix
//     keyVault: {
//       name: '' // Force random suffix: prevents soft-delete conflicts + ensures <= 24 char limit
//     }
//     appConfiguration: {
//       name: '' // Force random suffix to prevent soft-delete conflicts
//     }
//     apiManagement: {
//       name: '' // Force random suffix to prevent soft-delete conflicts
//     }
//     storageAccount: {
//       name: '' // Force random suffix: ensures <= 24 char limit (alphanumeric only)
//     }
//     // Windows VM names have 15-character limit - force short random suffix
//     jumpVm: {
//       name: '' // Force random suffix: ensures <= 15 char limit (Windows VM naming constraint)
//     }
//     buildVm: {
//       name: '' // Force random suffix: ensures <= 15 char limit (Windows VM naming constraint)
//     }
//     // AI Foundry subdomain: 12-character limit with optional random suffix for soft-delete conflicts
//     aiFoundry: {
//       useRandomSuffix: true // Set true to add 5-char random suffix (e.g., aifoundryail -> aifoundryai4x9k2)
//     }
//     // All other resources use automatic CAF naming from global configuration
//   }
// }

// Naming configuration for the Test environment using CAF conventions.
// Customize global and resource-specific naming settings below.
param namingConfiguration = {
  global: {
    workload: 'ailz' // Workload identifier
    environment: 'test' // Environment: dev, int, demo, test, stg, prod
    version: '' // Version identifier
    instance: '001' // Instance number
    separator: '-' // Separator character
    suffix: '' // Global suffix
    prefix: '' // Global prefix
    forceLowercase: true // Force lowercase names
  }
  resources: {
    // Soft-delete resources and length-constrained resources use forced random suffix
    keyVault: {
      name: '' // Force random suffix: prevents soft-delete conflicts + ensures <= 24 char limit
    }
    appConfiguration: {
      name: '' // Force random suffix to prevent soft-delete conflicts
    }
    apiManagement: {
      name: '' // Force random suffix to prevent soft-delete conflicts
    }
    storageAccount: {
      name: '' // Force random suffix: ensures <= 24 char limit (alphanumeric only)
    }
    // Windows VM names have 15-character limit - force short random suffix
    jumpVm: {
      name: '' // Force random suffix: ensures <= 15 char limit (Windows VM naming constraint)
    }
    buildVm: {
      name: '' // Force random suffix: ensures <= 15 char limit (Windows VM naming constraint)
    }
    // AI Foundry subdomain: 12-character limit with optional random suffix for soft-delete conflicts
    aiFoundry: {
      useRandomSuffix: true // Set true to add 5-char random suffix (e.g., aifoundryail -> aifoundryai4x9k2)
    }
    // All other resources use automatic CAF naming from global configuration
  }
}
// ============================================================================
// SOFT-DELETE NAMING STRATEGY
// ============================================================================
// Controls random suffix for resources with soft-delete (APIM, App Config, Key Vault)
// Change this value (e.g., "v10" -> "v11" -> "v12") only when encountering soft-delete conflicts
// See: ai-landing-zone/docs/SOFT_DELETE_NAMING_STRATEGY.md

// Soft Delete Suffix Version for the Integration environment
// param softDeleteSuffixVersion = 'v3' // Soft-delete suffix version for conflicting resources (bumped to avoid Entra device hostname collisions from deleted VMSS)

// Soft Delete Suffix Version for the Demo environment
// param softDeleteSuffixVersion = 'v1' // Soft-delete suffix version for conflicting resources (bumped to avoid Entra device hostname collisions from deleted VMSS)

// Soft Delete Suffix Version for the Test environment
param softDeleteSuffixVersion = 'v1' // Soft-delete suffix version for conflicting resources (bumped to avoid Entra device hostname collisions from deleted VMSS)


// ============================================================================
// TAGS
// ============================================================================
// Tags settings for the Integration environment
// Customize global tags applied to all resources here.
// param tags = {
//   Environment: 'Integration'
//   Agent: 'All'
//   Owner: 'POD 4'
//   Workstream: 'All'
//   Version: '1.9.7'
//   DeploymentMethod: 'Bicep'
// }

// Tags settings for the Demo environment
// Customize global tags applied to all resources here.
// param tags = {
//   Environment: 'Demo'
//   Agent: 'All'
//   Owner: 'POD 4'
//   Workstream: 'All'
//   Version: '0.1'
//   DeploymentMethod: 'Bicep'
// }

// Tags settings for the Test environment
// Customize global tags applied to all resources here.
param tags = {
  Environment: 'Test'
  Agent: 'All'
  Owner: 'POD 4'
  Workstream: 'All'
  Version: '0.1'
  DeploymentMethod: 'Bicep'
}

// ============================================================================
// PHASE 6: BOT SERVICE CONFIGURATION
// ============================================================================

// NOTE: Bot Service configuration is now passed dynamically via workflow inputs
// This removes the BCP259 parameter validation error while maintaining centralized config
// To deploy Bot Service:
// 1. Create Azure AD App Registration in Azure Portal
// 2. Copy Application (client) ID
// 3. Configure bot messaging endpoint URL
// 4. Pass values via workflow inputs during Phase 6 deployment

// ============================================================================
// PHASE 3: VMSS HOSTNAME VERSIONING
// ============================================================================

// NOTE: vmssHostnameVersion is passed dynamically via Phase 3 workflow inputs
// This removes the BCP259 parameter validation error (Phase 1 template doesn't declare this parameter)
// Controls VMSS computerNamePrefix uniqueness for Azure AD device registration
// To resolve Azure AD device join conflicts:
// 1. Delete existing VMSS: az vmss delete --name <vmss-name> --resource-group <rg> --no-wait
// 2. Bump vmssHostnameVersion (e.g., 'v1' -> 'v2') in Phase 3 workflow inputs
// 3. Redeploy Phase 3 with new vmssHostnameVersion value
// Current value: 'v2' (prevents Azure AD conflicts without affecting Phase 1-2 resources)
