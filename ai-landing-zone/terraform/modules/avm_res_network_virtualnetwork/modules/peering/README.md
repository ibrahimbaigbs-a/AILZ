<!-- BEGIN_TF_DOCS -->

# Azure Virtual Network Peering Module

This module is used to manage Azure Virtual Network Peerings.

## Features

This module supports managing virtual networks peerings.

The module supports:

- Creating a new peering
- Optionally creating a reverse peering

## Usage

To use this module in your Terraform configuration, you'll need to provide values for the required variables.

### Example - Basic Subnet

This example shows the basic usage of the module. It creates a new bi-directional peering.

```terraform
module "avm-res-network-virtualnetwork-subnet" {
  source = "Azure/avm-res-network-virtualnetwork/azurerm//modules/peering"

  virtual_network = {
    resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/myResourceGroupSpoke/providers/Microsoft.Network/virtualNetworks/myVNetLocal"
  }
  remote_virtual_network = {
    resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/myResourceGroupHub/providers/Microsoft.Network/virtualNetworks/myVNetRemote"
  }
  name                                 = "local-to-remote"
  allow_forwarded_traffic              = true
  allow_gateway_transit                = true
  allow_virtual_network_access         = true
  use_remote_gateways                  = false
  create_reverse_peering               = true
  reverse_name                         = "remote-to-local"
  reverse_allow_forwarded_traffic      = false
  reverse_allow_gateway_transit        = false
  reverse_use_remote_gateways          = false
}
```

<!-- markdownlint-disable MD033 -->

## Requirements

The following requirements are needed by this module:

- <a name="requirement_terraform"></a> [terraform](#requirement_terraform) (>= 1.9, < 2.0)

- <a name="requirement_azapi"></a> [azapi](#requirement_azapi) (~> 2.0)

## Providers

The following providers are used by this module:

- <a name="provider_azapi"></a> [azapi](#provider_azapi) (~> 2.0)

## Resources

The following resources are used by this module:

- [azapi_resource.address_space_peering](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) (resource)
- [azapi_resource.reverse](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) (resource)
- [azapi_resource.reverse_address_space_peering](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) (resource)
- [azapi_resource.reverse_subnet_peering](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) (resource)
- [azapi_resource.subnet_peering](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) (resource)
- [azapi_resource.this](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/resource) (resource)
- [azapi_update_resource.allow_multiple_peering_links_between_vnets](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/update_resource) (resource)
- [azapi_update_resource.remote_allow_multiple_peering_links_between_vnets](https://registry.terraform.io/providers/azure/azapi/latest/docs/resources/update_resource) (resource)

<!-- markdownlint-disable MD013 -->

## Required Inputs

The following input variables are required:

### <a name="input_name"></a> [name](#input_name)

Description: The name of the Azure Virtual Network Peering

Type: `string`

### <a name="input_remote_virtual_network"></a> [remote_virtual_network](#input_remote_virtual_network)

Description: (Required) The Remote Virtual Network, which will be peered to and the optional reverse peering will be created in.

- resource_id - The ID of the Virtual Network.

Type:

```hcl
object({
    resource_id = string
  })
```

### <a name="input_virtual_network"></a> [virtual_network](#input_virtual_network)

Description: (Required) The local Virtual Network, into which the peering will be created and that will be peered with the optional reverse peering.

- resource_id - The ID of the Virtual Network.

Type:

```hcl
object({
    resource_id = string
  })
```

## Optional Inputs

The following input variables are optional (have default values):

### <a name="input_allow_forwarded_traffic"></a> [allow_forwarded_traffic](#input_allow_forwarded_traffic)

Description: Allow forwarded traffic between the virtual networks

Type: `bool`

Default: `false`

### <a name="input_allow_gateway_transit"></a> [allow_gateway_transit](#input_allow_gateway_transit)

Description: Allow gateway transit between the virtual networks

Type: `bool`

Default: `false`

### <a name="input_allow_virtual_network_access"></a> [allow_virtual_network_access](#input_allow_virtual_network_access)

Description: Allow access from the local virtual network to the remote virtual network

Type: `bool`

Default: `true`

### <a name="input_create_reverse_peering"></a> [create_reverse_peering](#input_create_reverse_peering)

Description: Create a reverse peering from the remote virtual network to the local virtual network

Type: `bool`

Default: `false`

### <a name="input_do_not_verify_remote_gateways"></a> [do_not_verify_remote_gateways](#input_do_not_verify_remote_gateways)

Description: Do not verify remote gateways for the virtual network peering

Type: `bool`

Default: `false`

### <a name="input_enable_only_ipv6_peering"></a> [enable_only_ipv6_peering](#input_enable_only_ipv6_peering)

Description: Enable only IPv6 peering for the virtual network peering

Type: `bool`

Default: `false`

### <a name="input_local_peered_address_spaces"></a> [local_peered_address_spaces](#input_local_peered_address_spaces)

Description: The address space of the local virtual network to peer. Only relevant if peer_complete_vnets is false

Type:

```hcl
list(object({
    address_prefix = string
  }))
```

Default: `[]`

### <a name="input_local_peered_subnets"></a> [local_peered_subnets](#input_local_peered_subnets)

Description: The subnets of the local virtual network to peer. Only relevant if peer_complete_vnets is false

Type:

```hcl
list(object({
    subnet_name = string
  }))
```

Default: `[]`

### <a name="input_peer_complete_vnets"></a> [peer_complete_vnets](#input_peer_complete_vnets)

Description: Peer complete virtual networks for the virtual network peering

Type: `bool`

Default: `true`

### <a name="input_remote_peered_address_spaces"></a> [remote_peered_address_spaces](#input_remote_peered_address_spaces)

Description: The address space of the remote virtual network to peer. Only relevant if peer_complete_vnets is false

Type:

```hcl
list(object({
    address_prefix = string
  }))
```

Default: `[]`

### <a name="input_remote_peered_subnets"></a> [remote_peered_subnets](#input_remote_peered_subnets)

Description: The subnets of the remote virtual network to peer. Only relevant if peer_complete_vnets is false

Type:

```hcl
list(object({
    subnet_name = string
  }))
```

Default: `[]`

### <a name="input_retry"></a> [retry](#input_retry)

Description: Retry configuration for the resource operations

Type:

```hcl
object({
    error_message_regex  = optional(list(string), ["ReferencedResourceNotProvisioned"])
    interval_seconds     = optional(number, 10)
    max_interval_seconds = optional(number, 180)
  })
```

Default: `{}`

### <a name="input_reverse_allow_forwarded_traffic"></a> [reverse_allow_forwarded_traffic](#input_reverse_allow_forwarded_traffic)

Description: Allow forwarded traffic for the reverse peering

Type: `bool`

Default: `false`

### <a name="input_reverse_allow_gateway_transit"></a> [reverse_allow_gateway_transit](#input_reverse_allow_gateway_transit)

Description: Allow gateway transit for the reverse peering

Type: `bool`

Default: `false`

### <a name="input_reverse_allow_virtual_network_access"></a> [reverse_allow_virtual_network_access](#input_reverse_allow_virtual_network_access)

Description: Allow access from the remote virtual network to the local virtual network for the reverse peering

Type: `bool`

Default: `true`

### <a name="input_reverse_do_not_verify_remote_gateways"></a> [reverse_do_not_verify_remote_gateways](#input_reverse_do_not_verify_remote_gateways)

Description: Do not verify remote gateways for the reverse peering

Type: `bool`

Default: `false`

### <a name="input_reverse_enable_only_ipv6_peering"></a> [reverse_enable_only_ipv6_peering](#input_reverse_enable_only_ipv6_peering)

Description: Enable only IPv6 peering for the reverse peering

Type: `bool`

Default: `false`

### <a name="input_reverse_local_peered_address_spaces"></a> [reverse_local_peered_address_spaces](#input_reverse_local_peered_address_spaces)

Description: The address space of the remote virtual network to peer. Only relevant if reverse_peer_complete_vnets is false

Type:

```hcl
list(object({
    address_prefix = string
  }))
```

Default: `[]`

### <a name="input_reverse_local_peered_subnets"></a> [reverse_local_peered_subnets](#input_reverse_local_peered_subnets)

Description: The subnets of the local remote network to peer. Only relevant if reverse_peer_complete_vnets is false

Type:

```hcl
list(object({
    subnet_name = string
  }))
```

Default: `[]`

### <a name="input_reverse_name"></a> [reverse_name](#input_reverse_name)

Description: The name of the reverse peering

Type: `string`

Default: `null`

### <a name="input_reverse_peer_complete_vnets"></a> [reverse_peer_complete_vnets](#input_reverse_peer_complete_vnets)

Description: Peer complete virtual networks for the reverse peering

Type: `bool`

Default: `true`

### <a name="input_reverse_remote_peered_address_spaces"></a> [reverse_remote_peered_address_spaces](#input_reverse_remote_peered_address_spaces)

Description: The address space of the local virtual network to peer. Only relevant if reverse_peer_complete_vnets is false

Type:

```hcl
list(object({
    address_prefix = string
  }))
```

Default: `[]`

### <a name="input_reverse_remote_peered_subnets"></a> [reverse_remote_peered_subnets](#input_reverse_remote_peered_subnets)

Description: The subnets of the remote local network to peer. Only relevant if reverse_peer_complete_vnets is false

Type:

```hcl
list(object({
    subnet_name = string
  }))
```

Default: `[]`

### <a name="input_reverse_use_remote_gateways"></a> [reverse_use_remote_gateways](#input_reverse_use_remote_gateways)

Description: Use remote gateways for the reverse peering

Type: `bool`

Default: `false`

### <a name="input_subscription_id"></a> [subscription_id](#input_subscription_id)

Description: (Optional) The subscription ID to use for the feature registration.

Type: `string`

Default: `null`

### <a name="input_timeouts"></a> [timeouts](#input_timeouts)

Description: Timeouts for the resource operations

Type:

```hcl
object({
    create = optional(string, "30m")
    read   = optional(string, "5m")
    update = optional(string, "30m")
    delete = optional(string, "30m")
  })
```

Default: `{}`

### <a name="input_use_remote_gateways"></a> [use_remote_gateways](#input_use_remote_gateways)

Description: Use remote gateways for the virtual network peering

Type: `bool`

Default: `false`

## Outputs

The following outputs are exported:

### <a name="output_name"></a> [name](#output_name)

Description: The name of the peering resource

### <a name="output_resource_id"></a> [resource_id](#output_resource_id)

Description: The resource ID of the peering resource.

### <a name="output_reverse_name"></a> [reverse_name](#output_reverse_name)

Description: The name of the reverse peering resource

### <a name="output_reverse_resource_id"></a> [reverse_resource_id](#output_reverse_resource_id)

Description: The resource ID of the reverse peering resource.

## Modules

No modules.

<!-- markdownlint-disable-next-line MD041 -->

## Data Collection

The software may collect information about you and your use of the software and send it to Microsoft. Microsoft may use this information to provide services and improve our products and services. You may turn off the telemetry as described in the repository. There are also some features in the software that may enable you and Microsoft to collect data from users of your applications. If you use these features, you must comply with applicable law, including providing appropriate notices to users of your applications together with a copy of Microsoft’s privacy statement. Our privacy statement is located at <https://go.microsoft.com/fwlink/?LinkID=824704>. You can learn more about data collection and use in the help documentation and our privacy statement. Your use of the software operates as your consent to these practices.

<!-- END_TF_DOCS -->
