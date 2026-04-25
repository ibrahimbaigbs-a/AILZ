locals {
  build_vm_name = coalesce(
    try(var.buildvm_definition.name, null),
    lookup(local.caf_resource_names, "buildVmss", lookup(local.caf_resource_names, "buildVm", format("buildvmss-%s", local.caf_unique_seed)))
  )

  # Build VM VMSS OS Image Reference Mapping
  buildvm_os_images = {
    Ubuntu2004LTS = {
      publisher = "Canonical"
      offer     = "0001-com-ubuntu-server-focal"
      sku       = "20_04-lts-gen2"
      version   = "latest"
    }
    Ubuntu2204LTS = {
      publisher = "Canonical"
      offer     = "0001-com-ubuntu-server-jammy"
      sku       = "22_04-lts-gen2"
      version   = "latest"
    }
  }

  # AADSSHLoginForLinux extension settings
  # Default mdmId to empty to skip Intune/MDM auto-enrollment unless explicitly provided
  buildvm_aad_login_mdm_id = try(var.buildvm_definition.aad_login.mdm_id, null)

  buildvm_aad_login_extension_settings = {
    mdmId = local.buildvm_aad_login_mdm_id == null ? "" : local.buildvm_aad_login_mdm_id
  }

  # Prevent Entra device join collisions by ensuring the VMSS computer name prefix can be varied
  # via soft_delete_suffix_version (shared knob already used to resolve soft-delete name conflicts).
  # Azure VMSS appends a 6-digit instance ID; keep prefix <= 9 chars.
  buildvm_computer_name_prefix = (
    length(try(trimspace(var.soft_delete_suffix_version), "")) > 0
    ? substr(replace(lower("build${var.soft_delete_suffix_version}"), "-", ""), 0, 9)
    : "buildvm"
  )
}
