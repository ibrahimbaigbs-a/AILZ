# Power Platform Dedicated Network Configuration

**Version**: 1.0  
**Last Updated**: February 4, 2026  
**Implementation Status**: Fully Implemented (Bicep + Terraform)

This document describes the dedicated network configuration for Power Platform environments with Network Injection support for Copilot Studio Agents.

## Overview

The Power Platform dedicated network configuration provides **completely independent** primary and secondary virtual networks exclusively for Power Platform environments that require Network Injection. This architecture enables Copilot Studio Agents to communicate via private endpoints while maintaining complete isolation from the main AI Landing Zone deployment.

## Architecture

### Network Topology

```
┌─────────────────────────────────────────────────────────────────┐
│ Power Platform Dedicated Infrastructure (Isolated)              │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Primary VNet (westus)              Secondary VNet (eastus)     │
│  ├─ 10.210.0.0/16                   ├─ 10.211.0.0/16           │
│  │  └─ PowerPlatformSubnet          │  └─ SecondaryPowerPlatform│
│  │     10.210.1.0/24 (251 IPs)      │     10.211.1.0/24 (251 IPs)│
│  │                                   │                           │
│  ├─ NAT Gateway (Zone-redundant)    ├─ NAT Gateway (Zone-redund)│
│  ├─ NSG (Power Platform rules)      ├─ NSG (Power Platform rules)│
│  └─ Enterprise Policy (Network Injection)                       │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│ Main AI Landing Zone (Separate)                                 │
├─────────────────────────────────────────────────────────────────┤
│  Primary VNet: 10.200.0.0/16       Secondary VNet: 10.201.0.0/16│
│  (AI Foundry, Azure AI Search, Storage, etc.)                   │
└─────────────────────────────────────────────────────────────────┘
```

### Key Design Principles

1. **Complete Isolation**: Power Platform VNets are completely independent from main AI Landing Zone VNets
2. **No IP Conflicts**: Address spaces chosen to avoid conflicts (10.210.x.x / 10.211.x.x vs 10.200.x.x / 10.201.x.x)
3. **Paired Regions**: westus ↔ eastus for high availability and disaster recovery
4. **Private Endpoints Only**: Network Injection enforces all Copilot Studio Agent traffic through private endpoints
5. **Outbound Connectivity**: NAT Gateway enables internet connectivity while maintaining private endpoint communication

## Configuration Files

### Terraform Configuration

**File**: `terraform/power-platform.tfvars`

This configuration file deploys dedicated Power Platform infrastructure using Terraform.

#### Key Parameters

| Parameter                                  | Default Value                          | Description                                            |
| ------------------------------------------ | -------------------------------------- | ------------------------------------------------------ |
| `primary_vnet_location`                    | `westus`                               | Primary region for Power Platform VNet                 |
| `secondary_vnet_location`                  | `eastus`                               | Paired region for DR (westus ↔ eastus)                 |
| `resource_group_name`                      | `rg-powerplatform-vnet-westus-dev-001` | Resource group for Power Platform networks             |
| `vnet_definition.address_space`            | `10.210.0.0/16`                        | Primary VNet address space (avoids conflicts)          |
| `secondary_vnet_definition.address_space`  | `10.211.0.0/16`                        | Secondary VNet address space (consistent with primary) |
| `caf_naming_configuration.global.workload` | `pp`                                   | Power Platform abbreviation for CAF naming             |
| `caf_naming_configuration.global.version`  | `v1`                                   | Version segment in resource names                      |

#### Enabled Components

- ✅ Primary Virtual Network with PowerPlatformSubnet
- ✅ Secondary Virtual Network with SecondaryPowerPlatformSubnet
- ✅ Network Security Groups (Power Platform rules)
- ✅ NAT Gateway (primary and secondary, zone-redundant)
- ✅ Power Platform Enterprise Policy (Network Injection)
- ✅ Power Platform Environment (optional, Sandbox type)

#### Disabled Components

All AI services are disabled (use main AI Landing Zone deployment):

- ❌ Application Gateway / WAF
- ❌ Azure Firewall
- ❌ Azure Bastion
- ❌ AI Foundry Account
- ❌ Azure AI Search
- ❌ Cosmos DB
- ❌ Key Vault
- ❌ Storage Account
- ❌ Container Registry
- ❌ Log Analytics
- ❌ Application Insights
- ❌ Fabric Capacity
- ❌ Bot Service
- ❌ Logic App Standard Plan

### Bicep Configuration

**File**: `bicep/infra/power-platform.bicepparam`

This parameter file provides the same Power Platform infrastructure using Bicep.

#### Key Parameters

| Parameter                                              | Default Value   | Description                            |
| ------------------------------------------------------ | --------------- | -------------------------------------- |
| `primaryVNetLocation`                                  | `westus`        | Primary region for Power Platform VNet |
| `secondaryVNetLocation`                                | `eastus`        | Paired region for DR                   |
| `virtualNetworkDefinition.addressPrefixes[0]`          | `10.210.0.0/16` | Primary VNet address space             |
| `secondaryVirtualNetworkDefinition.addressPrefixes[0]` | `10.211.0.0/16` | Secondary VNet address space           |
| `namingConfiguration.global.workload`                  | `pp`            | Power Platform abbreviation            |
| `namingConfiguration.global.version`                   | `v1`            | Version segment in names               |

#### Deployment Toggles

```bicep
deployToggles = {
  // Network components - ENABLED
  virtualNetwork: true
  secondaryVirtualNetwork: true
  agentNsg: true
  peNsg: true
  powerPlatformEnterprisePolicy: true
  natGateway: true
  secondaryNatGateway: true

  // All other components - DISABLED
  // (AI services, monitoring, security gateways, etc.)
}
```

## Deployment Instructions

### Prerequisites

1. Azure subscription with permissions to create resources
2. Power Platform admin permissions (for enterprise policy and environments)
3. Azure CLI or Terraform installed
4. Main AI Landing Zone already deployed (for AI services)

### Terraform Deployment

```bash
# Navigate to Terraform directory
cd ai-landing-zone/terraform

# Initialize Terraform
terraform init

# Review deployment plan
terraform plan -var-file="power-platform.tfvars"

# Deploy Power Platform infrastructure
terraform apply -var-file="power-platform.tfvars"
```

### Bicep Deployment

```bash
# Navigate to Bicep directory
cd ai-landing-zone/bicep/infra

# Deploy using Azure CLI
az deployment group create \
  --resource-group rg-powerplatform-vnet-westus-dev-001 \
  --template-file main.bicep \
  --parameters power-platform.bicepparam \
  --location westus
```

### GitHub Actions Deployment

**Note**: Dedicated GitHub Actions workflows for Power Platform deployment are planned in Phase 3.

The workflows will:

- Use `power-platform.tfvars` (Terraform) or `power-platform.bicepparam` (Bicep)
- Remove VNet location workflow parameters (replaced by dedicated config files)
- Follow same structure as main AI Landing Zone workflows
- Support manual triggers with optional parameter overrides

## Network Configuration Details

### Subnet Sizing

| Subnet                       | CIDR          | Usable IPs | Purpose                                    |
| ---------------------------- | ------------- | ---------- | ------------------------------------------ |
| PowerPlatformSubnet          | 10.210.1.0/24 | 251        | Primary region Power Platform environments |
| SecondaryPowerPlatformSubnet | 10.211.1.0/24 | 251        | DR region Power Platform environments      |

**Sizing Rationale**: `/24` CIDR blocks provide 251 usable IP addresses per region, sufficient for:

- Multiple Power Platform environments
- Private endpoint network interfaces
- Future growth and scale scenarios

### NAT Gateway Configuration

Both primary and secondary NAT Gateways are configured with:

- **Idle Timeout**: 10 minutes (default)
- **Zones**: [1, 2, 3] (zone-redundant for high availability)
- **Purpose**: Enable outbound internet connectivity for Power Platform while maintaining private endpoint communication

Per Microsoft Power Platform Network Injection guidance, NAT Gateway is **required** for:

- Outbound connectivity to Power Platform services
- Internet access for connectors and APIs
- DNS resolution for external services

### Network Security Groups

NSGs are configured with rules aligned to Microsoft Power Platform VNet support documentation:

#### Agent NSG (PowerPlatformSubnet)

- **AllowPowerPlatformOutbound**: Allows TCP 443/80 outbound to Internet for Power Platform connectivity

#### Private Endpoint NSG (PE Subnet)

- **AllowPrivateEndpointInbound**: Allows all VNet-to-VNet traffic for private endpoint communication

### Enterprise Policy Configuration

The Power Platform Enterprise Policy enforces Network Injection with:

- **Network Injection Enabled**: `true` (enforces private endpoints)
- **Description**: Documents purpose (private endpoint connectivity for Copilot Studio Agents)
- **Subnet Links**: Automatically links to PowerPlatformSubnet and SecondaryPowerPlatformSubnet
- **Scope**: Applies to all Power Platform environments in the tenant

## CAF Naming Conventions

### Naming Pattern

Resources follow Azure Cloud Adoption Framework naming with Power Platform-specific workload abbreviation:

```
<resourceTypeAbbreviation>-<workload>-<environment>-<version>-<locationCode>-<instance>
```

**Example Resource Names**:

- Virtual Network: `vnet-pp-dev-v1-wus-001`
- Subnet: `snet-powerplatform-pp-dev-v1-wus-001`
- NSG: `nsg-agent-pp-dev-v1-wus-001`
- NAT Gateway: `natgw-pp-dev-v1-wus-001`
- Enterprise Policy: `ppep-pp-dev-v1-001`

### CAF Configuration

```hcl
caf_naming_configuration = {
  global = {
    workload       = "pp"      # Power Platform abbreviation
    environment    = "dev"     # Environment code (dev/staging/prod)
    version        = "v1"      # Version segment
    instance       = "001"     # Instance number
    forceLowercase = true      # Enforce lowercase (prevents case-sensitivity issues)
  }
}
```

## Customization Options

### Changing Address Spaces

To modify VNet address spaces (e.g., to fit existing network architecture):

**Terraform** (`power-platform.tfvars`):

```hcl
vnet_definition = {
  address_space = "10.220.0.0/16"  # Change primary VNet
  subnets = {
    PowerPlatformSubnet = {
      address_prefix = "10.220.1.0/24"  # Change subnet
    }
  }
}

secondary_vnet_definition = {
  address_space = "10.221.0.0/16"  # Change secondary VNet
  subnets = {
    SecondaryPowerPlatformSubnet = {
      address_prefix = "10.221.1.0/24"  # Change secondary subnet
    }
  }
}
```

**Bicep** (`power-platform.bicepparam`):

```bicep
param virtualNetworkDefinition = {
  addressPrefixes: [
    '10.220.0.0/16'  // Change primary VNet
  ]
  subnets: [
    {
      name: 'PowerPlatformSubnet'
      addressPrefix: '10.220.1.0/24'  // Change subnet
    }
  ]
}
```

### Changing Regions

To deploy to different Azure paired regions:

**Terraform**:

```hcl
primary_vnet_location   = "eastus"
secondary_vnet_location = "westus"  # Paired region
```

**Bicep**:

```bicep
param primaryVNetLocation = 'eastus'
param secondaryVNetLocation = 'westus'
```

### Changing Environment

To deploy to production:

**Terraform**:

```hcl
caf_naming_configuration = {
  global = {
    environment = "prod"  # Change from dev to prod
    version     = "v1"
  }
}

tags = {
  Environment = "Production"
  Agent       = "Power Platform"
}
```

**Bicep**:

```bicep
param namingConfiguration = {
  global: {
    environment: 'prod'  // Change from dev to prod
    version: 'v1'
  }
}

param tags = {
  Environment: 'Production'
  Agent: 'Power Platform'
}
```

## Integration with Main AI Landing Zone

While the Power Platform infrastructure is isolated, it integrates with the main AI Landing Zone for AI services:

### Reference Architecture

```
Copilot Studio Agent (Power Platform Environment)
  ↓ (via private endpoint - Network Injection)
  ├─→ Azure AI Foundry (Main AI LZ)
  ├─→ Azure AI Search (Main AI LZ)
  ├─→ Azure Storage (Main AI LZ)
  └─→ Azure Cosmos DB (Main AI LZ)
```

### Service Dependencies

| Service            | Deployment                | Purpose                         |
| ------------------ | ------------------------- | ------------------------------- |
| Virtual Networks   | **Power Platform Config** | Isolated network infrastructure |
| Power Platform Env | **Power Platform Config** | Copilot Studio Agent runtime    |
| Azure AI Foundry   | **Main AI LZ**            | AI model orchestration          |
| Azure AI Search    | **Main AI LZ**            | Knowledge retrieval             |
| Azure Storage      | **Main AI LZ**            | Document storage                |
| Cosmos DB          | **Main AI LZ**            | Vector database                 |
| Key Vault          | **Main AI LZ**            | Secrets management              |

## Troubleshooting

### Common Issues

#### Issue: IP Address Conflicts

**Symptom**: Deployment fails with "address space overlaps" error

**Solution**:

1. Verify no overlap with main AI LZ (10.200.x.x, 10.201.x.x)
2. Check existing VNets in subscription: `az network vnet list -o table`
3. Adjust `address_space` in configuration files

#### Issue: Region Not Supporting Power Platform Network Injection

**Symptom**: Power Platform environment deployment fails with region error

**Solution**:

1. Verify region supports Power Platform Network Injection
2. Check Microsoft documentation: https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-overview
3. Use supported region pairs (westus/eastus, northeurope/westeurope, etc.)

#### Issue: NAT Gateway Not Associated with Subnet

**Symptom**: Outbound connectivity fails from Power Platform environments

**Solution**:

1. Verify NAT Gateway deployed: `az network nat gateway list -o table`
2. Check subnet association in configuration
3. Ensure `natGatewayResourceId` set in subnet definition

#### Issue: Enterprise Policy Not Linking to Subnets

**Symptom**: Power Platform environment doesn't enforce Network Injection

**Solution**:

1. Verify enterprise policy created: Check Power Platform admin portal
2. Confirm subnet IDs correctly referenced in policy definition
3. Ensure Power Platform admin permissions for policy creation

## Security Considerations

### Network Isolation

- **Zero Trust**: All traffic through private endpoints
- **No Public IPs**: Copilot Studio Agents cannot be accessed from internet
- **NSG Controls**: Network Security Groups enforce traffic policies
- **NAT Gateway**: Controlled outbound internet access

### Compliance

- **CIS Azure Foundations Benchmark**: Network isolation aligns with CIS controls
- **Microsoft Cloud Security Benchmark**: Follows MCSB network security guidance
- **Secure Future Initiative (SFI)**: Implements SFI patterns for network security

### Monitoring

Recommended monitoring configuration (deploy separately):

1. **Network Watcher**: Enable in both regions for traffic analysis
2. **NSG Flow Logs**: Capture traffic flows to Storage Account
3. **Azure Monitor**: Track NAT Gateway metrics (SNAT port exhaustion, connection failures)
4. **Log Analytics**: Centralized logging for network events

## References

### Microsoft Documentation

- [Power Platform Virtual Network support overview](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-overview)
- [Configure Virtual Network support for outbound connections from agents](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure)
- [Azure CAF Naming Conventions](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
- [Azure NAT Gateway Design Guidance](https://learn.microsoft.com/en-us/azure/nat-gateway/nat-gateway-resource)

### Related Documentation

- [AI Landing Zone Requirements](../.github/instructions/AI_Landing_Zone_Requirements.instructions.md)
- [CAF Governance Audit](../logs/CAF-Governance-Audit.md)
- [Soft-Delete Naming Strategy](./SOFT_DELETE_NAMING_STRATEGY.md)
- [Implementation Feasibility Analysis](./IMPLEMENTATION_FEASIBILITY_ANALYSIS.md)

## Next Steps

After deploying Power Platform dedicated infrastructure:

1. **Deploy Power Platform Environment** (if not auto-deployed)
2. **Configure Copilot Studio Agents** to use the dedicated environment
3. **Test Private Endpoint Connectivity** to Azure AI services in main AI LZ
4. **Enable Monitoring** (Network Watcher, NSG Flow Logs, Azure Monitor)
5. **Implement Backup/DR Strategy** leveraging secondary region infrastructure
6. **Document Custom Configurations** specific to your organization

## Support

For issues or questions:

1. Check [Troubleshooting](#troubleshooting) section above
2. Review [Microsoft Power Platform documentation](https://learn.microsoft.com/en-us/power-platform/)
3. File issue in repository with detailed error logs
4. Contact Azure support for subscription/quota issues
