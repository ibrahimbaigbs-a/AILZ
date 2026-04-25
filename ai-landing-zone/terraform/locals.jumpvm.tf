locals {
  jump_vm_name = coalesce(
    try(var.jumpvm_definition.name, null),
    lookup(local.caf_resource_names, "jumpVmss", lookup(local.caf_resource_names, "jumpVm", format("jumpvmss-%s", local.caf_unique_seed)))
  )

  # JumpBox VMSS OS Image Reference Mapping
  jumpvm_os_images = {
    WindowsServer2022 = {
      publisher = "MicrosoftWindowsServer"
      offer     = "WindowsServer"
      sku       = "2022-datacenter-azure-edition"
      version   = "latest"
    }
    WindowsServer2025 = {
      publisher = "MicrosoftWindowsServer"
      offer     = "WindowsServer"
      sku       = "2025-datacenter-azure-edition"
      version   = "latest"
    }
    Windows11 = {
      publisher = "MicrosoftWindowsDesktop"
      offer     = "Windows-11"
      sku       = "win11-23h2-ent"
      version   = "latest"
    }
  }
}
