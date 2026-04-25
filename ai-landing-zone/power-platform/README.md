# Power Platform Dedicated Network Infrastructure

**Version**: 1.0  
**Last Updated**: February 4, 2026  
**Estimated Deployment Time**: 15-25 minutes  
**Difficulty Level**: ⭐⭐ Intermediate

This Terraform root module deploys **completely independent** primary and secondary virtual networks exclusively for Power Platform environments with Network Injection support for Copilot Studio Agents.

## Overview

This infrastructure is **separate** from the main AI Landing Zone deployment and provides isolated networking for Power Platform scenarios requiring private endpoint connectivity.

## Architecture

- **Primary VNet**: westus (default) - `10.210.0.0/16`
- **Secondary VNet**: eastus (default) - `10.211.0.0/16`
- **Power Platform Subnets**: `/24` CIDR blocks per region
- **NAT Gateways**: Zone-redundant in both regions
- **NSGs**: Power Platform-specific security rules
- **Enterprise Policy**: Network Injection enforcement (planned)

## Prerequisites

Before deploying, ensure:

1. Azure subscription with appropriate permissions
2. Terraform ~> 1.9 installed
3. Azure CLI authenticated
4. AVM modules available (symlink from `../terraform/modules` or copy)

## Setup

### 1. Module Dependencies

The Power Platform infrastructure references Azure Verified Modules (AVMs) from the main AI Landing Zone terraform directory. Create a symbolic link:

**Windows (PowerShell as Administrator)**:

```powershell
cd ai-landing-zone/power-platform
New-Item -ItemType SymbolicLink -Path ".\modules" -Target "..\terraform\modules"
```

**Linux/Mac**:

```bash
cd ai-landing-zone/power-platform
ln -s ../terraform/modules ./modules
```

**Alternative**: Copy the modules directory:

```bash
cp -r ../terraform/modules ./modules
```

### 2. Configuration

The `power-platform.tfvars` file is located in `../terraform/` directory. Move it to this directory or reference it:

```bash
cp ../terraform/power-platform.tfvars ./terraform.tfvars
```

Or specify the var-file path during deployment:

```bash
terraform plan -var-file="../terraform/power-platform.tfvars"
```

## Deployment

### Initialize Terraform

```bash
terraform init
```

### Review the Plan

```bash
terraform plan -var-file="terraform.tfvars"
```

### Deploy Infrastructure

```bash
terraform apply -var-file="terraform.tfvars"
```

### Destroy Infrastructure

```bash
terraform destroy -var-file="terraform.tfvars"
```

## Configuration

### Key Variables

| Variable                                  | Description               | Default                                |
| ----------------------------------------- | ------------------------- | -------------------------------------- |
| `resource_group_name`                     | Resource group name       | `rg-powerplatform-vnet-westus-dev-001` |
| `primary_vnet_location`                   | Primary region            | `westus`                               |
| `secondary_vnet_location`                 | Secondary region (paired) | `eastus`                               |
| `vnet_definition.address_space`           | Primary VNet CIDR         | `10.210.0.0/16`                        |
| `secondary_vnet_definition.address_space` | Secondary VNet CIDR       | `10.211.0.0/16`                        |
| `deploy_secondary_virtual_network`        | Enable DR VNet            | `true`                                 |
| `nat_gateway_definition.deploy`           | Enable NAT Gateway        | `true`                                 |
| `nsgs_definition.deploy`                  | Enable NSGs               | `true`                                 |

### CAF Naming

Resources follow Azure CAF naming conventions:

```hcl
caf_naming_configuration = {
  global = {
    workload       = "pp"     # Power Platform
    environment    = "dev"
    version        = "v1"
    instance       = "001"
    forceLowercase = true
  }
}
```

**Example Names**:

- VNet: `vnet-pp-dev-v1-wus-001`
- NAT Gateway: `natgw-pp-dev-v1-wus-001`
- NSG: `nsg-pp-pp-dev-v1-wus-001`

## Outputs

After successful deployment, Terraform outputs:

```bash
terraform output
```

Key outputs:

- `primary_vnet_id`: Primary VNet resource ID
- `secondary_vnet_id`: Secondary VNet resource ID
- `primary_power_platform_subnet_id`: Primary subnet for Power Platform
- `secondary_power_platform_subnet_id`: Secondary subnet for Power Platform
- `primary_nat_gateway_id`: Primary NAT Gateway resource ID
- `secondary_nat_gateway_id`: Secondary NAT Gateway resource ID
- `deployment_summary`: Complete deployment summary

## Integration with Main AI Landing Zone

While this infrastructure is isolated, Power Platform environments can connect to AI services in the main AI Landing Zone via private endpoints:

```
Power Platform Environment (this deployment)
  ↓ (via private endpoint)
  ├─→ Azure AI Foundry (main AI LZ)
  ├─→ Azure AI Search (main AI LZ)
  └─→ Azure Storage (main AI LZ)
```

## File Structure

```
power-platform/
├── main.tf                 # Main infrastructure resources
├── variables.tf            # Variable definitions
├── locals.tf              # Local variables and CAF naming
├── outputs.tf             # Output values
├── terraform.tfvars       # Configuration values
├── README.md              # This file
└── modules/               # Symlink to ../terraform/modules
```

## Troubleshooting

### Issue: Module not found

**Error**: `Module not found: ./modules/avm_res_network_virtualnetwork`

**Solution**: Create symbolic link to modules directory (see Setup section above)

### Issue: IP address conflicts

**Error**: Address space overlaps with existing VNet

**Solution**: Adjust `address_space` in tfvars to avoid conflicts with:

- Main AI LZ: `10.200.0.0/16`, `10.201.0.0/16`
- Other deployments in subscription

### Issue: Region doesn't support NAT Gateway

**Error**: NAT Gateway deployment fails

**Solution**: Check region support and adjust `zones` parameter or choose different region

## Security Considerations

- **Network Isolation**: Complete separation from main AI Landing Zone
- **Private Endpoints Only**: NSGs enforce traffic through private endpoints
- **Zone Redundancy**: NAT Gateways deployed across availability zones
- **CAF Compliance**: Naming and tagging follow Cloud Adoption Framework

## Next Steps

After deploying infrastructure:

1. **Deploy Power Platform Enterprise Policy** (Phase 3)
2. **Create Power Platform Environment** with Network Injection
3. **Configure Copilot Studio Agents** to use the environment
4. **Test connectivity** to AI services in main AI Landing Zone
5. **Enable monitoring** (NSG Flow Logs, NAT Gateway metrics)

## References

- [Power Platform VNet Support Overview](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-overview)
- [Configure VNet Support for Agents](https://learn.microsoft.com/en-us/power-platform/admin/vnet-support-setup-configure)
- [Azure CAF Naming](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
- [Main Documentation](../docs/POWER_PLATFORM_CONFIGURATION.md)

## Support

For issues:

1. Check [Troubleshooting](#troubleshooting) section
2. Review main AI LZ documentation
3. File issue in repository with logs
