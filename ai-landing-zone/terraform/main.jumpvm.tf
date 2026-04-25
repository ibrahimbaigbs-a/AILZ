resource "random_integer" "zone_index" {
  count = length(local.region_zones) > 0 ? 1 : 0

  max = length(local.region_zones)
  min = 1
}

# Generate random password for JumpBox VMSS admin account
resource "random_password" "jumpvm_admin" {
  count   = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0
  length  = 24
  special = true

  # Password lifecycle behavior:
  # - random_password with no keepers or other configurable arguments produces a stable password
  # - Password only regenerates when resource is tainted or recreated
  # - No ignore_changes needed (result is provider-computed, cannot be configured)
  # 
  # To rotate password explicitly:
  #   terraform taint 'random_password.jumpvm_admin[0]'
  #   terraform apply
  # 
  # Azure VMSS does not support in-place admin password updates - password changes force replacement
}

locals {
  # AADLoginForWindows extension settings
  # Default mdmId to empty to skip Intune/MDM auto-enrollment unless explicitly provided
  aad_login_mdm_id = try(var.jumpvm_definition.aad_login.mdm_id, null)

  aad_login_extension_settings = {
    mdmId = local.aad_login_mdm_id == null ? "" : local.aad_login_mdm_id
  }

  # Prevent Entra device join collisions by ensuring the VMSS computer name prefix can be varied
  # via soft_delete_suffix_version (shared knob already used to resolve soft-delete name conflicts).
  # Azure VMSS appends a 6-digit instance ID; keep prefix <= 9 chars.
  jumpvm_computer_name_prefix = (
    length(try(trimspace(var.soft_delete_suffix_version), "")) > 0
    ? substr(replace(lower("jump${var.soft_delete_suffix_version}"), "-", ""), 0, 9)
    : "jumpvm"
  )
}

# User Assigned Managed Identity for JumpBox VMSS
resource "azurerm_user_assigned_identity" "jumpvm_vmss" {
  count               = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0
  location            = local.primary_vnet_location
  name                = "${local.jump_vm_name}-identity"
  resource_group_name = azurerm_resource_group.this.name

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.jumpVm, {}),
    coalesce(var.jumpvm_definition.tags, {})
  )
}

module "jumpvm_vmss" {
  source  = "Azure/avm-res-compute-virtualmachinescaleset/azurerm"
  version = "~> 0.9"
  count   = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0

  location  = local.primary_vnet_location
  name      = local.jump_vm_name
  parent_id = azurerm_resource_group.this.id

  # Required empty parameters for the module
  extension_protected_setting = {}
  user_data_base64            = null

  # VM SKU and Instance Configuration
  sku_name  = var.jumpvm_definition.sku
  instances = var.jumpvm_definition.instance_count

  # Admin Password
  admin_password = random_password.jumpvm_admin[0].result

  # OS Image Configuration
  source_image_reference = {
    publisher = local.jumpvm_os_images[var.jumpvm_definition.os_version].publisher
    offer     = local.jumpvm_os_images[var.jumpvm_definition.os_version].offer
    sku       = local.jumpvm_os_images[var.jumpvm_definition.os_version].sku
    version   = local.jumpvm_os_images[var.jumpvm_definition.os_version].version
  }

  # OS Profile Configuration (Windows)
  os_profile = {
    windows_configuration = {
      admin_username       = "azureadmin"
      computer_name_prefix = local.jumpvm_computer_name_prefix
      # When patch_mode is Manual, enable_automatic_updates must be false per Azure API requirements
      enable_automatic_updates = var.jumpvm_definition.os_version == "Windows11" ? false : true
      # Windows 11 images don't support AutomaticByPlatform patch mode
      patch_mode         = var.jumpvm_definition.os_version == "Windows11" ? "Manual" : "AutomaticByPlatform"
      provision_vm_agent = true
    }
  }

  # Network Interface Configuration
  network_interface = [{
    name                          = "${local.jump_vm_name}-nic"
    enable_accelerated_networking = false
    ip_configuration = [{
      name      = "${local.jump_vm_name}-ipconfig"
      subnet_id = module.ai_lz_vnet.subnets["JumpboxSubnet"].resource_id
    }]
  }]

  # OS Disk Configuration
  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS" # Match existing disk type to avoid upgrade conflicts
  }

  # Managed Identity Configuration
  # CRITICAL: system_assigned MUST be true for AADLoginForWindows extension to work
  # The AADLoginForWindows extension requires a system-assigned managed identity to:
  # 1. Query the Azure Instance Metadata Service (IMDS) for tenant information
  # 2. Obtain OAuth tokens for Azure AD join operations
  # 3. Register the device with Microsoft Entra ID (Azure AD)
  # Without system-assigned identity, the extension fails with error code -2145648526
  # Reference: https://learn.microsoft.com/en-us/entra/identity/devices/howto-vm-sign-in-azure-ad-windows#troubleshoot-deployment-problems
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = [azurerm_user_assigned_identity.jumpvm_vmss[0].id]
  }

  # Automatic OS Upgrade Configuration (Requirement 4)
  upgrade_policy = {
    upgrade_mode = "Rolling"
    rolling_upgrade_policy = {
      max_batch_instance_percent              = 20
      max_unhealthy_instance_percent          = 20
      max_unhealthy_upgraded_instance_percent = 20
      pause_time_between_batches              = "PT0S"
    }
  }

  # Application Health Extension Configuration (Requirement 9) + AADLoginForWindows for Bastion
  extension = toset([
    {
      name                       = "HealthExtension"
      publisher                  = "Microsoft.ManagedServices"
      type                       = "ApplicationHealthWindows"
      type_handler_version       = "1.0"
      auto_upgrade_minor_version = true
      settings = jsonencode({
        protocol          = "tcp"
        port              = 3389
        intervalInSeconds = 5
        numberOfProbes    = 2
      })
    },
    {
      name                       = "AADLoginForWindows"
      publisher                  = "Microsoft.Azure.ActiveDirectory"
      type                       = "AADLoginForWindows"
      type_handler_version       = "1.0"
      auto_upgrade_minor_version = true
      settings                   = jsonencode(local.aad_login_extension_settings)
    }
  ])

  # VMSS Configuration
  single_placement_group = false
  zone_balance           = length(local.region_zones) > 0 ? true : false
  # Deploy only to zones 1 and 3, excluding Zone 2 which is commonly restricted in eastus2
  # This prevents SkuNotAvailable errors caused by attempting to deploy to restricted zones
  zones = length(local.region_zones) > 0 ? ["1", "3"] : []

  # Encryption and Security
  encryption_at_host_enabled = true

  # Enable Telemetry
  enable_telemetry = var.jumpvm_definition.enable_telemetry

  # Tags
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.jumpVm, {}),
    coalesce(var.jumpvm_definition.tags, {})
  )

  depends_on = [module.avm_res_keyvault_vault, azurerm_role_assignment.deployment_user_kv_admin]
}

# Key Vault RBAC for VMSS User Assigned Identity
resource "azurerm_role_assignment" "jumpvm_vmss_kv_secrets_user" {
  count                = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0
  scope                = module.avm_res_keyvault_vault.resource_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.jumpvm_vmss[0].principal_id
}

# Store admin password in Key Vault with configurable expiration
resource "azurerm_key_vault_secret" "jumpvm_admin_password" {
  count        = var.flag_platform_landing_zone && var.jumpvm_definition.deploy ? 1 : 0
  name         = "jumpvm-admin-password"
  value        = random_password.jumpvm_admin[0].result
  key_vault_id = module.avm_res_keyvault_vault.resource_id

  # Password security configuration
  content_type = try(var.jumpvm_definition.password_security.content_type, "JumpBox VM Admin")
  expiration_date = try(
    var.jumpvm_definition.password_security.expiration_days,
    null
  ) != null ? timeadd(timestamp(), format("%dh", try(var.jumpvm_definition.password_security.expiration_days, 90) * 24)) : null
  not_before_date = try(
    var.jumpvm_definition.password_security.not_before_days,
    0
  ) > 0 ? timeadd(timestamp(), format("%dh", try(var.jumpvm_definition.password_security.not_before_days, 0) * 24)) : null

  depends_on = [
    azurerm_role_assignment.deployment_user_kv_admin,
    module.jumpvm_vmss
  ]
}

# Azure Update Manager - Maintenance Configuration
resource "azurerm_maintenance_configuration" "jumpvm_updates" {
  count                    = var.flag_platform_landing_zone && var.jumpvm_definition.deploy && try(var.jumpvm_definition.update_management.enabled, true) ? 1 : 0
  name                     = "${local.jump_vm_name}-updates"
  resource_group_name      = azurerm_resource_group.this.name
  location                 = local.primary_vnet_location
  scope                    = "InGuestPatch"
  in_guest_user_patch_mode = "User"

  window {
    start_date_time = try(var.jumpvm_definition.update_management.maintenance_window_start, "2025-01-01 02:00")
    duration        = try(var.jumpvm_definition.update_management.maintenance_window_duration, "03:00")
    time_zone       = try(var.jumpvm_definition.update_management.maintenance_window_timezone, "Eastern Standard Time")
    recur_every     = try(var.jumpvm_definition.update_management.recurrence, "1Week Saturday")
  }

  install_patches {
    reboot = try(var.jumpvm_definition.update_management.reboot_setting, "IfRequired")
    windows {
      classifications_to_include = try(var.jumpvm_definition.update_management.classifications, ["Critical", "Security", "UpdateRollup"])
    }
  }

  properties = {
    "maintenanceScope" = "InGuestPatch"
  }

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.jumpVm, {}),
    coalesce(var.jumpvm_definition.tags, {})
  )
}

# Azure Update Manager - Maintenance Assignment to VMSS
# NOTE: Only supported when patch_orchestration_mode is set to "AutomaticByPlatform"
# Windows 11 requires "Manual" patch mode, so maintenance assignment is not compatible
# This resource is conditionally created only for OS versions that support AutomaticByPlatform
resource "azurerm_maintenance_assignment_virtual_machine_scale_set" "jumpvm_updates" {
  count = (
    var.flag_platform_landing_zone &&
    var.jumpvm_definition.deploy &&
    try(var.jumpvm_definition.update_management.enabled, true) &&
    var.jumpvm_definition.os_version != "Windows11" # Exclude Windows 11 which uses Manual patch mode
  ) ? 1 : 0

  location                     = local.primary_vnet_location
  maintenance_configuration_id = azurerm_maintenance_configuration.jumpvm_updates[0].id
  virtual_machine_scale_set_id = module.jumpvm_vmss[0].resource_id
}
