# Power Platform Dedicated Network Infrastructure - Bicep Deployment

**Version**: 1.0  
**Last Updated**: February 4, 2026  
**Estimated Deployment Time**: 15-25 minutes  
**Difficulty Level**: ⭐⭐ Intermediate

This directory contains Bicep templates for deploying dedicated virtual network infrastructure for Power Platform environments with Network Injection support.

## Overview

This deployment creates completely independent primary and secondary virtual networks exclusively for Power Platform environments, separate from the main AI Landing Zone deployment.

### Architecture

- **Primary VNet**: 10.210.0.0/16 (westus) with Power Platform subnet /24 (251 usable IPs)
- **Secondary VNet**: 10.211.0.0/16 (eastus) with Power Platform subnet /24 (251 usable IPs)
- **Paired Azure Regions**: westus ↔ eastus for high availability and disaster recovery
- **NAT Gateways**: Zone-redundant for outbound internet connectivity
- **Network Security Groups**: Applied to Power Platform subnets in both regions
- **CAF Naming**: Workload 'pp', version 'v1', environment-specific
- **CAF Tagging**: Comprehensive compliance tags (CIS-Azure-2.0, MCSB)

## Files

- `power-platform.bicep` - Main deployment template (subscription scope)
- `power-platform.bicepparam` - Parameters file with default configuration
- `infra/wrappers/avm.res.network.nat-gateway.bicep` - NAT Gateway AVM wrapper

## Prerequisites

- Azure CLI 2.50.0 or later
- Bicep CLI 0.20.0 or later
- Azure subscription with appropriate permissions
- Owner or Contributor role at subscription level

## Deployment

### 1. Validate the Template

```bash
cd ai-landing-zone/bicep
az bicep build --file power-platform.bicep
```

### 2. Deploy to Azure

```bash
# Using parameters file
az deployment sub create \
  --name power-platform-deployment \
  --location westus \
  --template-file power-platform.bicep \
  --parameters power-platform.bicepparam

# Or with inline parameters
az deployment sub create \
  --name power-platform-deployment \
  --location westus \
  --template-file power-platform.bicep \
  --parameters resourceGroupName='rg-powerplatform-vnet-westus-dev-001' \
               primaryVnetLocation='westus' \
               secondaryVnetLocation='eastus'
```

### 3. View Deployment Status

```bash
az deployment sub show \
  --name power-platform-deployment \
  --query properties.outputs
```

## Configuration

### Key Parameters

| Parameter                       | Description                                        | Default                                |
| ------------------------------- | -------------------------------------------------- | -------------------------------------- |
| `resourceGroupName`             | Resource group for Power Platform infrastructure   | `rg-powerplatform-vnet-westus-dev-001` |
| `primaryVnetLocation`           | Primary virtual network location                   | `westus`                               |
| `secondaryVnetLocation`         | Secondary virtual network location (paired region) | `eastus`                               |
| `deploySecondaryVirtualNetwork` | Deploy secondary VNet for HA/DR                    | `true`                                 |
| `deployNSGs`                    | Deploy Network Security Groups                     | `true`                                 |
| `deployNATGateways`             | Deploy NAT Gateways                                | `true`                                 |
| `primaryVnetAddressSpace`       | Primary VNet address space                         | `10.210.0.0/16`                        |
| `secondaryVnetAddressSpace`     | Secondary VNet address space                       | `10.211.0.0/16`                        |
| `enableTelemetry`               | Enable telemetry for deployed resources            | `true`                                 |

### Network Configuration

**Primary Region (westus):**

- VNet Address Space: 10.210.0.0/16
- Power Platform Subnet: 10.210.1.0/24 (251 usable IPs)
- NAT Gateway: Zone 1
- NSG: Applied to Power Platform subnet

**Secondary Region (eastus):**

- VNet Address Space: 10.211.0.0/16
- Power Platform Subnet: 10.211.1.0/24 (251 usable IPs)
- NAT Gateway: Zone 1
- NSG: Applied to Power Platform subnet

### CAF Naming Convention

Resources follow the Cloud Adoption Framework naming pattern:

```
{resourceType}-{workload}-{environment}-{version}-{locationCode}-{instance}
```

**Examples:**

- VNet: `vnet-pp-dev-v1-wus-001`
- NSG: `nsg-pp-dev-v1-wus-001`
- NAT Gateway: `ng-pp-dev-v1-wus-001`
- Public IP: `pip-nat-pp-dev-v1-wus-001`

### Location Codes

| Region    | Code |
| --------- | ---- |
| westus    | wus  |
| eastus    | eus  |
| westus2   | wus2 |
| eastus2   | eus2 |
| centralus | cus  |

## Outputs

The deployment provides the following outputs:

- `resourceGroupName` - Resource group name
- `resourceGroupId` - Resource group ID
- `primaryVnetId` - Primary VNet resource ID
- `primaryVnetName` - Primary VNet name
- `secondaryVnetId` - Secondary VNet resource ID
- `secondaryVnetName` - Secondary VNet name
- `primaryNatGatewayId` - Primary NAT Gateway resource ID
- `secondaryNatGatewayId` - Secondary NAT Gateway resource ID
- `primaryNsgId` - Primary NSG resource ID
- `secondaryNsgId` - Secondary NSG resource ID
- `deploymentSummary` - Comprehensive deployment summary object

## Customization

### Change VNet Address Spaces

Edit `power-platform.bicepparam`:

```bicep
param primaryVnetAddressSpace = '10.220.0.0/16'
param primaryPowerPlatformSubnetPrefix = '10.220.1.0/24'

param secondaryVnetAddressSpace = '10.221.0.0/16'
param secondaryPowerPlatformSubnetPrefix = '10.221.1.0/24'
```

### Change Azure Regions

Edit `power-platform.bicepparam`:

```bicep
param primaryVnetLocation = 'westus2'
param secondaryVnetLocation = 'eastus2'
```

**Note**: Ensure regions are paired for optimal disaster recovery support.

### Disable Secondary VNet

Edit `power-platform.bicepparam`:

```bicep
param deploySecondaryVirtualNetwork = false
```

## Cleanup

To remove all deployed resources:

```bash
az group delete --name rg-powerplatform-vnet-westus-dev-001 --yes
```

## Troubleshooting

### Deployment Fails with "Location not available"

**Cause**: Selected region doesn't support required resources.

**Solution**: Choose a different region or verify resource availability:

```bash
az provider show --namespace Microsoft.Network --query "resourceTypes[?resourceType=='natGateways'].locations"
```

### NSG Rules Not Applied

**Cause**: NSG association happens after subnet creation.

**Solution**: Wait for deployment to complete. Verify with:

```bash
az network vnet subnet show \
  --resource-group rg-powerplatform-vnet-westus-dev-001 \
  --vnet-name vnet-pp-dev-v1-wus-001 \
  --name PowerPlatformSubnet \
  --query networkSecurityGroup
```

### NAT Gateway Not Attached

**Cause**: Timing issue with resource creation.

**Solution**: Verify NAT Gateway association:

```bash
az network vnet subnet show \
  --resource-group rg-powerplatform-vnet-westus-dev-001 \
  --vnet-name vnet-pp-dev-v1-wus-001 \
  --name PowerPlatformSubnet \
  --query natGateway
```

## Integration with Main AI Landing Zone

This deployment is **completely independent** from the main AI Landing Zone. However, you can:

1. **Peer VNets**: Create VNet peering between Power Platform VNets and main AI LZ VNets
2. **Share Private DNS Zones**: Configure DNS zone linking if needed
3. **Centralized Monitoring**: Route logs to the same Log Analytics workspace

## Next Steps

1. **Deploy Power Platform Environment**: Use the deployed VNets for Power Platform Environment with Network Injection
2. **Configure Enterprise Policy**: Link the Power Platform Enterprise Policy to the deployed subnets
3. **Set Up Copilot Studio**: Configure Copilot Studio Agents to use the private endpoints
4. **Monitor Resources**: Enable diagnostic settings and route logs to Log Analytics

## Support

For issues or questions:

- Review Microsoft documentation: [Power Platform VNet Support](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure)
- Check deployment logs: `az deployment sub show --name power-platform-deployment`
- Verify resource status in Azure Portal

## Related Documentation

- [Power Platform Configuration Guide](../../docs/POWER_PLATFORM_CONFIGURATION.md)
- [Main AI Landing Zone README](../README.md)
- [Network Architecture](../../docs/Networking.md)
- [Security Compliance](../../docs/Security.md)
