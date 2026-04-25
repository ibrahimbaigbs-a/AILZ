variable "buildvm_definition" {
  type = object({
    deploy                 = optional(bool, true)
    name                   = optional(string)
    os_version             = optional(string, "Ubuntu2204LTS")
    sku                    = optional(string, "Standard_D4s_v3")
    instance_count         = optional(number, 2)
    accelerated_networking = optional(bool, false)
    tags                   = optional(map(string), {})
    enable_telemetry       = optional(bool, true)
    aad_login = optional(object({
      mdm_id = optional(string, null)
    }), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Build VM Virtual Machine Scale Set to be created for CI/CD build agents.
- `deploy` - (Optional) Deploy the Build VM VMSS. Default is true.
- `name` - (Optional) The Azure resource name of the Build VM VMSS. If not provided, CAF naming will be applied.
- `os_version` - (Optional) Linux distribution version. Options: Ubuntu2004LTS, Ubuntu2204LTS. Default is Ubuntu2204LTS.
- `sku` - (Optional) The VM size/SKU for the Build VM instances. Default is "Standard_D4s_v3".
- `instance_count` - (Optional) Number of VM instances in the scale set. Default is 2 (minimum recommended for high availability).
- `accelerated_networking` - (Optional) Enable accelerated networking on the VMSS NICs. Default is false. Note: Not all VM SKUs support this feature.
- `tags` - (Optional) Map of tags to assign to the Build VM VMSS.
- `enable_telemetry` - (Optional) Whether telemetry is enabled for the Build VM module. Default is true.
- `aad_login` - (Optional) Azure AD (Entra ID) login configuration for SSH authentication.
  - `mdm_id` - (Optional) MDM enrollment identifier for Intune. If null, auto-enrollment is skipped.
DESCRIPTION

  validation {
    condition     = can(regex("^(Ubuntu2004LTS|Ubuntu2204LTS)$", var.buildvm_definition.os_version))
    error_message = "os_version must be one of: Ubuntu2004LTS, Ubuntu2204LTS"
  }

  validation {
    condition     = var.buildvm_definition.instance_count >= 1
    error_message = "instance_count must be at least 1"
  }

  validation {
    condition     = can(regex("^(Standard_B2s|Standard_B2ms|Standard_D2s_v5|Standard_D4s_v3|Standard_D4s_v5|Standard_D8s_v3|Standard_E4s_v3|Standard_E8s_v3)$", var.buildvm_definition.sku))
    error_message = "sku must be one of: Standard_B2s, Standard_B2ms, Standard_D2s_v5, Standard_D4s_v3, Standard_D4s_v5, Standard_D8s_v3, Standard_E4s_v3, Standard_E8s_v3"
  }
}
