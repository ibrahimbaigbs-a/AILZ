variable "jumpvm_definition" {
  type = object({
    deploy           = optional(bool, true)
    name             = optional(string)
    sku              = optional(string, "Standard_D4s_v3")
    os_version       = optional(string, "WindowsServer2022")
    instance_count   = optional(number, 2)
    tags             = optional(map(string), {})
    enable_telemetry = optional(bool, true)
    aad_login = optional(object({
      mdm_id = optional(string)
    }), {})
    # Password security configuration for Key Vault secret
    password_security = optional(object({
      expiration_days = optional(number, 90)                 # Days until password expires (default: 90 days)
      not_before_days = optional(number, 0)                  # Days from creation before password is valid (default: immediate)
      content_type    = optional(string, "JumpBox VM Admin") # Content type label for the Key Vault secret
    }), {})
    # Azure Update Manager configuration
    update_management = optional(object({
      enabled                     = optional(bool, true)
      maintenance_window_duration = optional(string, "03:00") # HH:MM format
      maintenance_window_start    = optional(string, "2025-01-01 02:00")
      maintenance_window_timezone = optional(string, "Eastern Standard Time")
      recurrence                  = optional(string, "1Week Saturday")
      reboot_setting              = optional(string, "IfRequired") # IfRequired, Never, Always
      classifications             = optional(list(string), ["Critical", "Security", "UpdateRollup"])
    }), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the JumpBox Virtual Machine Scale Set (VMSS) to be created for managing the implementation services.
- `deploy` - (Optional) Deploy the JumpBox VMSS. Default is true.
- `name` - (Optional) The Azure resource name of the JumpBox VMSS. If not provided, CAF naming will be applied.
- `sku` - (Optional) The VM size/SKU for the JumpBox VMSS instances. Must be one of: Standard_B2ms, Standard_D2s_v3, Standard_D4s_v3, Standard_D8s_v3, Standard_E4s_v3, Standard_E8s_v3. Default is "Standard_D4s_v3".
- `os_version` - (Optional) The OS version for the JumpBox VMSS instances. Must be one of: WindowsServer2022, WindowsServer2025, Windows11. Default is "WindowsServer2022".
- `instance_count` - (Optional) The number of VM instances in the scale set. Minimum is 2 for high availability. Default is 2.
- `tags` - (Optional) Map of tags to assign to the JumpBox VMSS.
- `enable_telemetry` - (Optional) Whether telemetry is enabled for the JumpBox VMSS module. Default is true.
- `aad_login` - (Optional) Azure AD login extension settings.
  - `mdm_id` - (Optional) Intune/MDM enrollment identifier for the AADLoginForWindows extension. Leave null/empty to skip Intune/MDM auto-enrollment; set only when you intend to enroll with Intune.
- `password_security` - (Optional) Password security configuration for Key Vault secret storage.
  - `expiration_days` - (Optional) Number of days until the password expires. Default is 90 days. Set to null to disable expiration.
  - `not_before_days` - (Optional) Number of days from secret creation before the password is valid. Default is 0 (immediate). Useful for scheduled password rotations.
  - `content_type` - (Optional) Content type label for the Key Vault secret. Default is "JumpBox VM Admin".
- `update_management` - (Optional) Azure Update Manager configuration for automated patching.
  - `enabled` - (Optional) Enable Azure Update Manager for the VMSS. Default is true.
  - `maintenance_window_duration` - (Optional) Duration of the maintenance window in HH:MM format. Default is "03:00" (3 hours).
  - `maintenance_window_start` - (Optional) Start date and time for the maintenance window. Default is "2025-01-01 02:00".
  - `maintenance_window_timezone` - (Optional) Timezone for the maintenance window. Default is "Eastern Standard Time".
  - `recurrence` - (Optional) Recurrence pattern for the maintenance window. Default is "1Week Saturday" (every Saturday).
  - `reboot_setting` - (Optional) Reboot behavior after updates. Options: IfRequired, Never, Always. Default is "IfRequired".
  - `classifications` - (Optional) List of update classifications to include. Default is ["Critical", "Security", "UpdateRollup"].
DESCRIPTION

  validation {
    condition = contains(
      ["Standard_B2ms", "Standard_D2s_v3", "Standard_D4s_v3", "Standard_D8s_v3", "Standard_E4s_v3", "Standard_E8s_v3"],
      var.jumpvm_definition.sku
    )
    error_message = "JumpBox SKU must be one of: Standard_B2ms, Standard_D2s_v3, Standard_D4s_v3, Standard_D8s_v3, Standard_E4s_v3, Standard_E8s_v3. These SKUs ensure regional availability."
  }

  validation {
    condition = contains(
      ["WindowsServer2022", "WindowsServer2025", "Windows11"],
      var.jumpvm_definition.os_version
    )
    error_message = "JumpBox OS version must be one of: WindowsServer2022, WindowsServer2025, Windows11."
  }

  validation {
    condition     = var.jumpvm_definition.instance_count >= 2
    error_message = "JumpBox instance_count must be at least 2 for high availability requirements."
  }
}
