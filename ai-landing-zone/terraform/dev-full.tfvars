# =====================================================================================================================
# AI Landing Zone - Full Deployment Configuration
# =====================================================================================================================
# This tfvars file enables ALL modules for a complete AI/ML landing zone deployment.
# Includes networking, monitoring, AI services, security gateways, and compute resources.
# =====================================================================================================================

# ---------------------------------------------------------------------------------------------------------------------
# Global Configuration
# ---------------------------------------------------------------------------------------------------------------------
# NOTE: location and resource_group_name can be overridden via GitHub workflow parameters:
#       - location: Workflow input 'location'
#       - resource_group_name: Workflow input 'resource-group-name'
# These defaults are used when workflow parameters are not provided.
location                   = "eastus2"                     # Default: Changed from westus for Fabric/Power Platform/Firewall zones support
resource_group_name        = "rg-ai-lz-tf-eastus2-dev-001" # Default resource group name
enable_telemetry           = false
flag_platform_landing_zone = true # Set to true to create private DNS zones within this deployment

# ---------------------------------------------------------------------------------------------------------------------
# Microsoft Defender for Cloud - Security Configuration
# ---------------------------------------------------------------------------------------------------------------------
enable_defender_for_cloud      = true # Enable Microsoft Defender for AI, Storage, and Container Registry vulnerability scanning
enable_defender_for_key_vault  = true # Enable Microsoft Defender for Key Vault threat detection
enable_defender_for_containers = true # Enable Microsoft Defender for Containers (ACR image vulnerability scanning with CVE detection)

# ---------------------------------------------------------------------------------------------------------------------
# Diagnostic Settings - Global Toggle
# ---------------------------------------------------------------------------------------------------------------------
# Controls deployment of Azure Monitor Diagnostic Settings for ALL resources.
# When true (default): Diagnostic settings are created for VNet, Firewall, Key Vault, Storage, CosmosDB, AI Search, etc.
# When false: No diagnostic settings are deployed by Terraform.
#
# AZURE POLICY SCENARIO:
# If your organization has an Azure Policy that automatically configures diagnostic settings
# (e.g., "Deploy Diagnostic Settings for Key Vault to Log Analytics"), set this to FALSE.
# This prevents Terraform from creating duplicate settings that conflict with policy-managed settings,
# avoiding "already exists" deployment errors.
#
# Per-resource diagnostic toggles (e.g., container_app_environment_definition.enable_diagnostic_settings)
# only take effect when this global toggle is also enabled.
enable_diagnostic_settings = true

# ---------------------------------------------------------------------------------------------------------------------
# Soft-Delete Naming Strategy (Production-Ready Solution)
# ---------------------------------------------------------------------------------------------------------------------
# Controls random suffix for resources with soft-delete (APIM, App Config, Key Vault)
# Default: Uses random 6-character suffix to prevent naming conflicts with soft-deleted resources
# Change this value (e.g., "v1" -> "v2" -> "v3") only when encountering soft-delete conflicts
# See: ai-landing-zone/docs/SOFT_DELETE_NAMING_STRATEGY.md for complete documentation
soft_delete_suffix_version = "v12" # Incremented from v7 to force new random suffix for Container Registry and Storage Account conflicts (Nov 18, 2025)

# Optional: Add custom tags for resource organization
tags = {
  Environment      = "Integration"
  Agent            = "All"
  Owner            = "POD 4"
  Workstream       = "All"
  Version          = "1.9.4"
  DeploymentMethod = "Terraform"
}

# Optional: Configure CAF naming conventions
caf_naming_configuration = {
  global = {
    workload       = "ailz"
    environment    = "int"
    version        = "1-9-4" # Clean incremental versioning, still semantic - dots not allowed in Azure resource names
    instance       = "001"
    forceLowercase = true # CRITICAL: Explicitly enforce lowercase to prevent case-sensitivity conflicts
  }
  # Exclude soft-delete resources from CAF fixed naming to force random suffix fallback
  # This prevents naming conflicts with soft-deleted Key Vaults, App Config, and APIM
  # Setting name = "" creates an empty CAF name which coalesce() treats as falsy, triggering random suffix
  resources = {
    keyVault = {
      name = "" # Force random suffix fallback
    }
    appConfiguration = {
      name = "" # Force random suffix fallback
    }
    apiManagement = {
      name = "" # Force random suffix fallback
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Networking - Virtual Network
# ---------------------------------------------------------------------------------------------------------------------
vnet_definition = {
  address_space = "10.204.0.0/16"
  deploy        = true
  subnets = {
    PrivateEndpointSubnet = {
      enabled        = true
      address_prefix = "10.204.4.0/22" # EXPANDED from /27 to /22 (1,024 IPs) for high-scale private endpoints
    }
    # PowerPlatformSubnet REMOVED: Now deployed via dedicated workflow (deploy-powerplatform-terraform.yml)
    # Power Platform requires separate VNet infrastructure per Microsoft best practices
    # See: ai-landing-zone/power-platform/terraform.tfvars for Power Platform network configuration
    FabricIntegrationSubnet = {
      enabled        = true # Enabled: Consistent with secondary VNet configuration
      address_prefix = "10.204.1.96/27"
    }
    Windows365Subnet = {
      enabled        = true              # Enabled: Supports Windows 365 Cloud PCs for secure agent development
      address_prefix = "10.204.112.0/20" # /20 provides 4,094 usable IPs for Cloud PC deployments
    }
    # PenTestSubnet: No Firewall route table — required for JIT VM access to work.
    # Azure Firewall controlled by Firewall Policy (Azure Firewall Manager) is unsupported by JIT.
    # JIT injects temporary Allow rules directly into this NSG (pentest_nsg), bypassing the Firewall.
    # Resolution for: InvalidFirewallResource JIT error on pen-test VMs.
    PenTestSubnet = {
      enabled        = true
      address_prefix = "10.204.160.0/20" # /20 provides 4,094 usable IPs; index 10 — no overlap with existing subnets
    }
  }
}

# Optional: Secondary VNet for multi-region deployment
deploy_secondary_virtual_network = false # Disabled while testing single-VNet topology
secondary_vnet_definition = {
  address_space = "10.205.0.0/16"
  # NOTE: Location is controlled by var.secondary_vnet_location which defaults to paired region
  #       Can be overridden via GitHub workflow parameter: secondary-vnet-location
  deploy = false
  subnets = {
    SecondaryPrivateEndpointSubnet = {
      enabled        = true
      address_prefix = "10.205.4.0/22" # EXPANDED from /27 to /22 for consistency with primary
    }
    # SecondaryPowerPlatformSubnet REMOVED: Now deployed via dedicated workflow (deploy-powerplatform-terraform.yml)
    # Power Platform requires separate VNet infrastructure per Microsoft best practices
    # See: ai-landing-zone/power-platform/terraform.tfvars for Power Platform network configuration
    SecondaryFabricIntegrationSubnet = {
      enabled        = true # Re-enabled with Fabric Capacity
      address_prefix = "10.205.1.96/27"
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Networking - Network Security Groups
# ---------------------------------------------------------------------------------------------------------------------
# Network Security Groups (NSGs) Configuration
# - deploy: Enable/disable NSG deployment
# - security_rules: (Optional) Additional custom NSG rules beyond base rules
# Note: Windows 365 Cloud PC connectivity is managed by Azure Firewall Application Rules and Network Rules per Microsoft best practices.
#       See ai-landing-zone/docs/WINDOWS_365_NSG_ANALYSIS.md for detailed architecture guidance.
nsgs_definition = {
  deploy = true
}

# ---------------------------------------------------------------------------------------------------------------------
# Networking - Application Gateway & WAF
# ---------------------------------------------------------------------------------------------------------------------
app_gateway_definition = {
  deploy = true
  backend_address_pools = {
    default = {
      name = "default-backend-pool"
    }
  }
  backend_http_settings = {
    default = {
      name                  = "default-http-settings"
      cookie_based_affinity = "Disabled"
      port                  = 80
      protocol              = "Http"
      request_timeout       = 60
    }
  }
  frontend_ports = {
    http = {
      name = "frontend-port-80"
      port = 80
    }
    https = {
      name = "frontend-port-443"
      port = 443
    }
  }
  http_listeners = {
    http = {
      name               = "http-listener"
      frontend_port_name = "frontend-port-80"
      protocol           = "Http"
      require_sni        = false
      # frontend_ip_configuration_name is optional and defaults to "${app_gateway_name}-feip"
    }
  }
  request_routing_rules = {
    default = {
      name                       = "default-routing-rule"
      rule_type                  = "Basic"
      http_listener_name         = "http-listener"
      backend_address_pool_name  = "default-backend-pool"
      backend_http_settings_name = "default-http-settings"
      priority                   = 100
    }
  }
}

waf_policy_definition = {
  deploy = true
}

# ---------------------------------------------------------------------------------------------------------------------
# Networking - Firewall
# ---------------------------------------------------------------------------------------------------------------------
firewall_definition = {
  deploy = true
  zones  = [1, 3] # Zone 2 excluded: NotAvailableForSubscription restriction in eastus2
}

firewall_policy_definition = {
  deploy = true
}

# ---------------------------------------------------------------------------------------------------------------------
# Networking - Azure Bastion
# ---------------------------------------------------------------------------------------------------------------------
# Azure Bastion provides secure RDP/SSH access to VMs via Azure Portal (no public IPs needed)
# ENABLED: Required for secure connectivity to JumpBox VMSS instances
# Provides secure RDP access without exposing public IPs
# Cost: ~$140-180/month (~$1,680-2,160/year)
bastion_definition = {
  deploy = false # Enabled: JumpBox VMSS requires Bastion for secure RDP access
}

# ---------------------------------------------------------------------------------------------------------------------
# ---------------------------------------------------------------------------------------------------------------------
# Power Platform Enterprise Policy - REMOVED
# ---------------------------------------------------------------------------------------------------------------------
# Power Platform network infrastructure is now deployed separately via dedicated workflows:
# - Bicep: .github/workflows/deploy-powerplatform-bicep.yml
# - Terraform: .github/workflows/deploy-powerplatform-terraform.yml
# 
# Configuration file: ai-landing-zone/power-platform/terraform.tfvars
# 
# Rationale: Power Platform requires isolated VNet infrastructure with specific subnet delegation
# and enterprise policy configuration per Microsoft best practices. Separating this deployment
# ensures proper network isolation and follows the principle of separation of concerns.
# 
# Reference: https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure

# ---------------------------------------------------------------------------------------------------------------------
# Monitoring & Observability-------------------------------------------------------------------------------------------
law_definition = {
  deploy                             = true
  retention_in_days                  = 30
  sku                                = "PerGB2018"
  daily_quota_gb                     = 10
  internet_ingestion_enabled         = true
  internet_query_enabled             = true
  reservation_capacity_in_gb_per_day = null
}

# Network Security Perimeter (NSP) configuration for Log Analytics Workspace
# Deployed in Transition mode (non-disruptive) to log access patterns without blocking traffic
enable_network_security_perimeter = false # Set to true to enable NSP in Transition mode
network_security_perimeter_config = {
  access_mode = "Transition" # Transition mode: logs access patterns without blocking (recommended for initial deployment)
  # access_mode = "Enforced" # Enforced mode: blocks unauthorized traffic (enable after reviewing Transition logs)

  # Inbound rules (empty in Transition mode - analyze logs first to determine required rules)
  inbound_access_rules = [
    # Example: Uncomment and customize after reviewing Transition mode logs
    # {
    #   name             = "allow-azure-monitor-agents"
    #   subscriptions    = ["<your-subscription-id>"] # Replace with your subscription ID
    #   description      = "Allow Azure Monitor Agents from this subscription"
    # },
    # {
    #   name             = "allow-corporate-network"
    #   address_prefixes = ["10.0.0.0/8"] # Replace with your corporate IP ranges
    #   description      = "Allow queries from corporate network"
    # }
  ]

  # Outbound rules (empty in Transition mode - analyze logs first)
  outbound_access_rules = [
    # Example: Uncomment after reviewing Transition mode logs
    # {
    #   name        = "allow-azure-services"
    #   fqdn        = "*.azure.com"
    #   description = "Allow Log Analytics to communicate with Azure services"
    # }
  ]

  enable_diagnostic_logs = true # Enable NSP access logs for compliance and analysis
  tags = {
    "Purpose"    = "Network security perimeter for Log Analytics Workspace"
    "AccessMode" = "Transition" # Update to "Enforced" when ready
  }
}

# Application Insights configuration - Dual instances for frontend and backend telemetry separation
app_insights_definitions = {
  frontend = {
    deploy                        = true
    application_type              = "web" # Frontend applications (Web Apps, App Gateway)
    retention_in_days             = 90
    daily_data_cap_in_gb          = 10
    sampling_percentage           = 100
    disable_ip_masking            = false
    local_authentication_disabled = false # Bot Service requires key-based authentication (no managed identity support)
  }
  backend = {
    deploy                        = true
    application_type              = "other" # Backend services (AI Foundry, Functions, Logic Apps)
    retention_in_days             = 90
    daily_data_cap_in_gb          = 10
    sampling_percentage           = 100
    disable_ip_masking            = false
    local_authentication_disabled = true # Backend services use managed identity for RBAC authentication
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Container Platform
# ---------------------------------------------------------------------------------------------------------------------
# PERFORMANCE OPTIMIZATION: Configured for production MCP servers and AI workloads
# - D4 Dedicated profile: 4 vCPU, 16 GiB RAM per replica
# - Increased max count to 5 for better burst handling
# - Internal load balancer for secure VNet-only access
container_app_environment_definition = {
  deploy                             = true
  infrastructure_subnet_name         = "snet-aca-env"
  infrastructure_resource_group_name = null # Uses same RG
  internal_load_balancer_enabled     = true # Internal VIP - Container Apps accessible only within VNet or via private endpoint
  peer_authentication_enabled        = true # Security baseline: Require mTLS for all intra-environment traffic
  peer_traffic_encryption_enabled    = true # Security baseline: Encrypt all peer-to-peer traffic between container apps
  workload_profiles = [
    {
      name                  = "default"
      workload_profile_type = "D4" # Dedicated compute (4 vCPU, 16 GiB RAM)
      minimum_count         = 1    # At least 1 replica for availability
      maximum_count         = 5    # HIGH PERFORMANCE: Increased from 3 to 5 for burst scaling
    }
  ]
}

genai_container_registry_definition = {
  deploy = true
  # name removed - using automatic random suffix (production-ready)
  # Format: genaicr<caf_unique_seed> (e.g., genaicraílzdev) - alphanumeric only
  sku                           = "Premium"
  admin_enabled                 = false
  public_network_access_enabled = false
  zone_redundancy_enabled       = true
}

# ---------------------------------------------------------------------------------------------------------------------
# Container Apps GitHub Runner Job (Serverless Self-Hosted Runners)
# ---------------------------------------------------------------------------------------------------------------------
# Serverless GitHub Actions runner using Azure Container Apps Jobs
# Replaces VMSS-based runners to eliminate VM quota constraints
# Features: Scale-to-zero, pay-per-execution, ~85% cost reduction
#
# DEDICATED INFRASTRUCTURE (isolated from AI workloads):
# - Dedicated ACR (Basic SKU, ~$5/month) - isolated from AI workload images
# - Dedicated Container Apps Environment - independent scaling, no noisy neighbor
# - Event-driven job scaling via KEDA github-runner scaler
#
# DEPLOYMENT: Use the standalone workflow (NOT part of phased Terraform deployment)
#   Workflow: .github/workflows/deploy-aca-github-runner.yml
#
# PREREQUISITES:
# 1. Phase 1 deployed (VNet with subnets)
# 2. Create classic PAT with: admin:org, repo (full), workflow scopes
# 3. Authorize SSO for your org (e.g., mcaps-microsoft) via Configure SSO dropdown
# 4. Store PAT as RUNNER_GITHUB_PAT secret in THIS repo (ai-first-migrate-ailz)
#
# USAGE:
# 1. Run workflow: Deploy ACA GitHub Runner
#    - resource-group: rg-ai-lz-tf-int-eastus2-v1_9_7
#    - target-repo: mcaps-microsoft/ai-first-migrate-insights-agent
#    - cpu: 2.0
#    - memory: 4Gi
#
# 2. In target repo workflows:
#    runs-on: [self-hosted, aca-runner]
#
# COST: ~$55-80/month (CAE idle + ACR Basic) + per-execution costs
#
# LIMITATION: Docker-in-Docker NOT supported - use 'az acr build' for container builds
# See: ai-landing-zone/docs/CONTAINER_APPS_JOBS_GITHUB_RUNNER_FEASIBILITY.md
#
# NOTE: This configuration block is kept for documentation purposes.
# The actual deployment uses the standalone workflow which reads inputs directly.

# ---------------------------------------------------------------------------------------------------------------------
# AI/ML Services - App Configuration
# ---------------------------------------------------------------------------------------------------------------------
genai_app_configuration_definition = {
  deploy = true
  # name removed - using automatic random suffix (production-ready)
  # Format: appcs-appcfg-<caf_unique_seed>-<random6> (e.g., appcs-appcfg-ailz-dev-a8k2m9)
  sku                           = "standard"
  public_network_access_enabled = false
  local_auth_enabled            = false
}

# ---------------------------------------------------------------------------------------------------------------------
# AI/ML Services - Key Vault
# ---------------------------------------------------------------------------------------------------------------------
genai_key_vault_definition = {
  deploy = true
  # name removed - using automatic random suffix (production-ready)
  # Format: kv-<caf_unique_seed>-<random6> (e.g., kv-ailz-dev-a8k2m9)
  sku_name                        = "premium"
  enabled_for_deployment          = true
  enabled_for_disk_encryption     = true
  enabled_for_template_deployment = true
  enable_rbac_authorization       = true
  public_network_access_enabled   = true # GitHub workflow will disable public access during post-deployment hardening
  purge_protection_enabled        = true
  soft_delete_retention_days      = 90
}

# ---------------------------------------------------------------------------------------------------------------------
# AI/ML Services - Storage Account (Performance Configuration)
# ---------------------------------------------------------------------------------------------------------------------
# PERFORMANCE TIERS:
#   - Standard: HDD-backed, cost-effective, sufficient for most AI workloads
#   - Premium:  SSD-backed, sub-ms latency, 3-5x cost (use for real-time inference pipelines)
#
# REPLICATION OPTIONS:
#   - LRS:  Locally redundant (3 copies in single datacenter) - Dev/Test
#   - ZRS:  Zone redundant (3 copies across availability zones) - Production recommended
#   - GRS:  Geo-redundant (6 copies: 3 local + 3 in paired region) - DR scenarios
#   - GZRS: Geo-zone redundant (best durability) - Mission-critical
#
# Combined SKU equivalents (Bicep format):
#   Standard + LRS  = Standard_LRS
#   Standard + ZRS  = Standard_ZRS (PRODUCTION DEFAULT - zone redundancy without geo cost)
#   Premium  + LRS  = Premium_LRS
#   Premium  + ZRS  = Premium_ZRS
# ---------------------------------------------------------------------------------------------------------------------
genai_storage_account_definition = {
  deploy = true
  # name removed - using automatic random suffix (production-ready)
  # Format: genaisa<caf_unique_seed> (e.g., genaisaailzdev) - lowercase alphanumeric only (3-24 chars)
  account_tier                    = "Standard" # PRODUCTION: Standard sufficient for AI workloads
  account_replication_type        = "ZRS"      # PRODUCTION DEFAULT: Zone redundancy for HA
  account_kind                    = "StorageV2"
  access_tier                     = "Hot"
  enable_https_traffic_only       = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  public_network_access_enabled   = false
  # Private endpoints for all Storage Account services (security requirement)
  # Each service requires a separate private endpoint and DNS zone
  endpoint_types = ["blob", "table", "queue", "file"]
  # Terraform azurerm provider requires key-based auth during creation to verify Data Plane
  # Automated hardening: GitHub workflow automatically disables this after deployment via Azure CLI
  # Post-deployment state: RBAC-only authentication (Microsoft Entra ID)
  # Reference: https://learn.microsoft.com/en-us/azure/storage/common/shared-key-authorization-prevent
  shared_access_key_enabled = true
  blob_properties = {
    versioning_enabled       = true
    change_feed_enabled      = true
    last_access_time_enabled = true
    delete_retention_policy = {
      days = 7
    }
    container_delete_retention_policy = {
      days = 7
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# AI/ML Services - Cosmos DB
# ---------------------------------------------------------------------------------------------------------------------
# PERFORMANCE OPTIMIZATION: Configured for AI Foundry Agent Service workloads
# - Session consistency: Optimal balance of performance and consistency for AI agents
# - Vector search enabled for RAG scenarios (semantic search over embeddings)
# - Serverless mode for cost-effective development (switch to provisioned for production)
genai_cosmosdb_definition = {
  deploy                        = true
  offer_type                    = "Standard"
  kind                          = "GlobalDocumentDB"
  automatic_failover_enabled    = false # Single region for now
  public_network_access_enabled = false
  capabilities = [
    {
      name = "EnableServerless"
    },
    {
      name = "EnableNoSQLVectorSearch" # PERFORMANCE: Enable vector search for RAG scenarios
    }
  ]
  consistency_policy = {
    consistency_level       = "Session" # RECOMMENDED: Optimal for AI agent workloads
    max_interval_in_seconds = 5
    max_staleness_prefix    = 100
  }
  geo_location = {
    location          = "eastus2" # Changed to match primary location
    failover_priority = 0
    zone_redundant    = false
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Knowledge Sources - AI Search
# ---------------------------------------------------------------------------------------------------------------------
# PERFORMANCE OPTIMIZATION: High-performance defaults for production AI workloads
# - 3 replicas for 99.9% SLA and query parallelism (recommended for production)
# - Semantic search enabled (standard tier) for enhanced AI relevance
# - Standard SKU provides good balance of cost/performance
ks_ai_search_definition = {
  deploy                        = true
  sku                           = "standard"
  replica_count                 = 3          # HIGH PERFORMANCE: 3+ replicas required for 99.9% SLA
  partition_count               = 1          # Increase for indexes >25GB
  semantic_search_sku           = "standard" # Enable semantic ranking (included in standard pricing)
  public_network_access_enabled = false
  local_authentication_enabled  = false
  authentication_failure_mode   = "http401WithBearerChallenge"
  managed_identities = {
    system_assigned = true
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Knowledge Sources - Bing Grounding
# ---------------------------------------------------------------------------------------------------------------------
ks_bing_grounding_definition = {
  deploy = true
}

# ---------------------------------------------------------------------------------------------------------------------
# AI Foundry Services
# ---------------------------------------------------------------------------------------------------------------------
ai_foundry_definition = {
  deploy                        = true
  kind                          = "Hub"
  public_network_access_enabled = false
  ai_foundry = {
    disable_local_auth = true # Moved to correct nesting level inside ai_foundry object
  }
  storage_account = {
    sku_name = "Standard_ZRS"
  }
  # AI Model Deployments - Embedding model for AI Search indexing
  ai_model_deployments = {
    embedding = {
      name                   = "text-embedding-3-large"
      version_upgrade_option = "OnceNewDefaultVersionAvailable"
      model = {
        format  = "OpenAI"
        name    = "text-embedding-3-large"
        version = "1"
      }
      scale = {
        type     = "GlobalStandard"
        capacity = 300 # Tokens per minute (thousands) - 300K TPM
      }
    }
    gpt_chat = {
      name                   = "gpt-4.1"
      version_upgrade_option = "OnceNewDefaultVersionAvailable"
      model = {
        format  = "OpenAI"
        name    = "gpt-4.1"
        version = "2025-04-14"
      }
      scale = {
        type     = "GlobalStandard"
        capacity = 500 # Tokens per minute (thousands) - 500K TPM
      }
    }
    gpt_52 = {
      name                   = "gpt-5.2"
      version_upgrade_option = "OnceNewDefaultVersionAvailable"
      model = {
        format  = "OpenAI"
        name    = "gpt-5.2"
        version = "2025-10-01"
      }
      scale = {
        type     = "GlobalStandard"
        capacity = 500 # Tokens per minute (thousands) - 500K TPM
      }
    }
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# AI Foundry RBAC Configuration
# ---------------------------------------------------------------------------------------------------------------------
# Control whether AI Foundry role assignments are created during deployment
# When true (default): Terraform polls AI Foundry for managed identity and creates RBAC assignments to AI Search
# When false: Skip RBAC assignments (useful for troubleshooting identity polling failures or multi-stage deployments)
# Security Note: AI Search integration requires these role assignments - configure manually or via subsequent apply if disabled
enable_ai_foundry_rbac_assignments = true

# ---------------------------------------------------------------------------------------------------------------------
# Microsoft Fabric Capacity
# ---------------------------------------------------------------------------------------------------------------------
fabric_capacity_definition = {
  deploy   = false                  # Disabled: Fabric trials not available on tenant (requires admin enablement or paid license)
  name     = "fbcfabricailzdeveus2" # Alphanumeric only, no hyphens (Fabric Capacity naming requirement)
  location = "eastus2"              # Explicit location to ensure it deploys to correct region
  sku = {
    name = "F2" # Minimum SKU for development (trial provides F64 equivalent)
    tier = "Fabric"
  }
  administration = {
    members = [
      "d7b307cd-9f13-4d8c-9dce-c926d03427a0" # maestra@AIFirstDelivery.microsoft.com (required: at least one admin)
    ]
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Logic Apps (Workflow Orchestration)
# ---------------------------------------------------------------------------------------------------------------------
logic_app_standard_plan_definition = {
  deploy = false # Disabled: Not needed for current deployment
  sku = {
    name     = "WS1"
    capacity = 1
  }
  reserved         = false # Windows
  per_site_scaling = false
  zone_redundant   = false
}

# ---------------------------------------------------------------------------------------------------------------------
# Bot Service (Conversational AI)
# ---------------------------------------------------------------------------------------------------------------------
# Application Insights Integration: The Bot Service automatically links to the frontend Application Insights instance
# for conversational AI telemetry (user interactions, bot messages, channel activity).
# When developer_app_insights_key and developer_app_insights_application_id are null (as shown below),
# the deployment automatically populates these values from the frontend Application Insights instance.
# This ensures proper telemetry routing without manual configuration.
bot_service_definition = {
  deploy   = true     # Re-enabled with SingleTenant authentication
  location = "global" # Bot Service only supports: global, westeurope, westus, centralindia
  sku = {
    name = "S1"
  }
  endpoint                              = "https://example-bot.azurewebsites.net/api/messages"
  msa_app_id                            = "81bd6379-88b4-4a8d-8d0c-9e52c217107d" # Microsoft Entra App ID (created manually)
  msa_app_tenant_id                     = "93efb6f2-d09d-41e3-8a3b-eae9550df4ce" # Required for SingleTenant authentication
  msa_app_type                          = "SingleTenant"                         # Fixed: Changed from deprecated MultiTenant to SingleTenant
  developer_app_insights_key            = null                                   # Auto-populated from frontend App Insights instrumentation key
  developer_app_insights_api_key        = null
  developer_app_insights_application_id = null # Auto-populated from frontend App Insights application ID
  public_network_access_enabled         = false
}

# ---------------------------------------------------------------------------------------------------------------------
# API Management
# ---------------------------------------------------------------------------------------------------------------------
apim_definition = {
  deploy = false # Disabled for fast deployment testing (APIM takes 30-45 minutes to provision)
  # name removed - using automatic random suffix (production-ready)
  # Format: apim-<caf_unique_seed>-<random6> (e.g., apim-ailz-dev-eus2-a8k2m9)
  sku_name                      = "Developer_1" # Use Developer for non-prod, Premium_1 for prod
  publisher_name                = "AI Landing Zone"
  publisher_email               = "admin@example.com"
  virtual_network_type          = "Internal"
  public_network_access_enabled = false
}

# ---------------------------------------------------------------------------------------------------------------------
# Compute - Build VM (DevOps Agents)
# ---------------------------------------------------------------------------------------------------------------------
buildvm_definition = {
  deploy = false
  size   = "Standard_D4s_v5"
  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = 128
  }
  source_image_reference = {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }
  admin_username                  = "azureuser"
  disable_password_authentication = true
  # Note: You'll need to provide admin_ssh_key with your public key
}

# ---------------------------------------------------------------------------------------------------------------------
# Compute - JumpBox VMSS (Bastion Access)
# ---------------------------------------------------------------------------------------------------------------------
# JumpBox deployed as VMSS for high availability with automatic OS upgrades
# Requirements: Minimum 2 instances, configurable OS and SKU, health monitoring
jumpvm_definition = {
  deploy         = false               # Enabled: JumpBox VMSS with HA and auto-upgrades
  instance_count = 2                   # Minimum 2 instances for high availability (validated >= 2)
  sku            = "Standard_B2ms"     # Approved SKU: 2 vCPU, 8 GB RAM (B-series burstable) - Best quota availability (4/100 vCPUs used)
  os_version     = "WindowsServer2022" # Options: WindowsServer2022, WindowsServer2025, Windows11
  # VMSS Configuration (handled by module):
  # - Orchestration Mode: Flexible
  # - Zone Balance: true (when zones available)
  # - Automatic OS Upgrades: Rolling policy (20% max batch)
  # - Health Extension: TCP RDP monitoring (port 3389)
  # - Encryption at Host: enabled
  # - System Assigned Identity: enabled with Key Vault RBAC

  # Password Security - Key Vault Secret Configuration
  password_security = {
    expiration_days = 90                 # Password expires after 90 days (security best practice)
    not_before_days = 0                  # Password valid immediately (set to future value for scheduled rotation)
    content_type    = "JumpBox VM Admin" # Descriptive label for Key Vault secret
  }

  # Azure Update Manager - Automated Patch Management
  update_management = {
    enabled                     = false                                    # Enable Azure Update Manager for centralized patching
    maintenance_window_duration = "03:00"                                  # 3-hour maintenance window
    maintenance_window_start    = "2025-01-01 02:00"                       # Start date/time for first maintenance window
    maintenance_window_timezone = "Eastern Standard Time"                  # Timezone for maintenance schedule
    recurrence                  = "1Week Saturday"                         # Weekly on Saturday (low-impact time)
    reboot_setting              = "IfRequired"                             # Reboot only if required by updates (Options: IfRequired, Never, Always)
    classifications             = ["Critical", "Security", "UpdateRollup"] # Update types to install
    # Note: For Windows 11, this is essential since AutomaticByPlatform patch mode is not supported
    # For Windows Server, this provides centralized control and compliance reporting
  }
}

# =====================================================================================================================
# IMPORTANT NOTES:
# =====================================================================================================================
# 1. Bot Service: Replace the microsoft_app_id with your actual Azure AD App Registration ID
#    - Create an App Registration in Azure AD first
#    - Grant it necessary API permissions for bot communication
#
# 2. VMs: You must provide SSH keys or passwords:
#    - For Build VM: Add `admin_ssh_key = [{ public_key = "ssh-rsa AAAA..." }]`
#    - For Jump VM: Add `admin_password = "SecurePassword123!"` or SSH key
#
# 3. APIM: The Developer SKU is for non-production only. Use Premium for production workloads.
#
# 4. Fabric Capacity: F2 is the minimum SKU. Review pricing and scale up as needed.
#
# 5. Private Endpoints: Most services have public_network_access_enabled = false
#    - Ensure your deployment environment has access to the VNet
#    - Private DNS zones will be created automatically
#
# 6. Costs: This full deployment includes premium/production-grade SKUs
#    - Estimated monthly cost: $3,000-$5,000+ depending on usage
#    - Consider starting with lower SKUs for dev/test environments
#
# 7. Deployment Time: Full deployment takes 45-70 minutes
#    - Networking: ~15 minutes
#    - Platform services: ~10 minutes
#    - AI services: ~15 minutes
#    - Gateways: ~15 minutes
#    - Compute: ~10 minutes
#
# 8. Resource Dependencies: Terraform handles these automatically:
#    - VNets → Subnets → NSGs → Services → Private Endpoints
#    - Log Analytics → App Insights → Diagnostics
#    - Key Vault → Secrets → Service configurations
# =====================================================================================================================
