# Generate random password for Build VM VMSS admin account
resource "random_password" "buildvm_admin" {
  count   = var.flag_platform_landing_zone && var.buildvm_definition.deploy ? 1 : 0
  length  = 24
  special = true

  # Password lifecycle behavior:
  # - random_password with no keepers or other configurable arguments produces a stable password
  # - Password only regenerates when resource is tainted or recreated
  # - No ignore_changes needed (result is provider-computed, cannot be configured)
  # 
  # To rotate password explicitly:
  #   terraform taint 'random_password.buildvm_admin[0]'
  #   terraform apply
  # 
  # Azure VMSS does not support in-place admin password updates - password changes force replacement
}

# User Assigned Managed Identity for Build VM VMSS
resource "azurerm_user_assigned_identity" "buildvm_vmss" {
  count               = var.flag_platform_landing_zone && var.buildvm_definition.deploy ? 1 : 0
  location            = local.primary_vnet_location
  name                = "${local.build_vm_name}-identity"
  resource_group_name = azurerm_resource_group.this.name

  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.buildVm, {}),
    coalesce(var.buildvm_definition.tags, {})
  )
}

module "buildvm_vmss" {
  source  = "Azure/avm-res-compute-virtualmachinescaleset/azurerm"
  version = "~> 0.9"
  count   = var.flag_platform_landing_zone && var.buildvm_definition.deploy ? 1 : 0

  location  = local.primary_vnet_location
  name      = local.build_vm_name
  parent_id = azurerm_resource_group.this.id

  # Required empty parameters for the module
  extension_protected_setting = {}
  user_data_base64            = null

  # VM SKU and Instance Configuration
  sku_name  = var.buildvm_definition.sku
  instances = var.buildvm_definition.instance_count

  # Admin Password
  admin_password = random_password.buildvm_admin[0].result

  # OS Image Configuration
  source_image_reference = {
    publisher = local.buildvm_os_images[var.buildvm_definition.os_version].publisher
    offer     = local.buildvm_os_images[var.buildvm_definition.os_version].offer
    sku       = local.buildvm_os_images[var.buildvm_definition.os_version].sku
    version   = local.buildvm_os_images[var.buildvm_definition.os_version].version
  }

  # OS Profile Configuration (Linux)
  os_profile = {
    linux_configuration = {
      admin_username                  = "azureuser"
      computer_name_prefix            = local.buildvm_computer_name_prefix
      disable_password_authentication = false
      patch_mode                      = "AutomaticByPlatform"
      provision_vm_agent              = true
    }
  }

  # Network Interface Configuration
  network_interface = [{
    name                          = "${local.build_vm_name}-nic"
    enable_accelerated_networking = var.buildvm_definition.accelerated_networking
    ip_configuration = [{
      name      = "${local.build_vm_name}-ipconfig"
      subnet_id = module.ai_lz_vnet.subnets["DevOpsBuildSubnet"].resource_id
    }]
  }]

  # OS Disk Configuration
  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }

  # Managed Identity Configuration
  # CRITICAL: system_assigned MUST be true for AADSSHLoginForLinux extension to work
  # The AADSSHLoginForLinux extension requires a system-assigned managed identity to:
  # 1. Query the Azure Instance Metadata Service (IMDS) for tenant information
  # 2. Obtain OAuth tokens for Azure AD join operations
  # 3. Register the device with Microsoft Entra ID (Azure AD)
  # Without system-assigned identity, the extension fails during Entra ID device registration
  # Reference: https://learn.microsoft.com/en-us/entra/identity/devices/howto-vm-sign-in-azure-ad-linux
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = [azurerm_user_assigned_identity.buildvm_vmss[0].id]
  }

  # Automatic OS Upgrade Configuration
  upgrade_policy = {
    upgrade_mode = "Rolling"
    rolling_upgrade_policy = {
      max_batch_instance_percent              = 20
      max_unhealthy_instance_percent          = 20
      max_unhealthy_upgraded_instance_percent = 20
      pause_time_between_batches              = "PT0S"
    }
  }

  # Application Health Extension Configuration + AADSSHLoginForLinux for Bastion
  extension = toset([
    {
      name                       = "HealthExtension"
      publisher                  = "Microsoft.ManagedServices"
      type                       = "ApplicationHealthLinux"
      type_handler_version       = "1.0"
      auto_upgrade_minor_version = true
      settings = jsonencode({
        protocol          = "tcp"
        port              = 22
        intervalInSeconds = 5
        numberOfProbes    = 2
      })
    },
    {
      name                       = "AADSSHLoginForLinux"
      publisher                  = "Microsoft.Azure.ActiveDirectory.LinuxSSH"
      type                       = "AADSSHLoginForLinux"
      type_handler_version       = "1.0"
      auto_upgrade_minor_version = true
      settings                   = jsonencode(local.buildvm_aad_login_extension_settings)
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
  enable_telemetry = var.buildvm_definition.enable_telemetry

  # Tags
  tags = merge(
    local.caf_tagging_global_tags,
    try(local.caf_tagging_resource_overrides.buildVm, {}),
    coalesce(var.buildvm_definition.tags, {})
  )

  depends_on = [module.avm_res_keyvault_vault, azurerm_role_assignment.deployment_user_kv_admin]
}

# Key Vault RBAC for VMSS User Assigned Identity
resource "azurerm_role_assignment" "buildvm_vmss_kv_secrets_user" {
  count                = var.flag_platform_landing_zone && var.buildvm_definition.deploy ? 1 : 0
  scope                = module.avm_res_keyvault_vault.resource_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.buildvm_vmss[0].principal_id
}

# Store admin password in Key Vault
resource "azurerm_key_vault_secret" "buildvm_admin_password" {
  count        = var.flag_platform_landing_zone && var.buildvm_definition.deploy ? 1 : 0
  name         = "buildvm-admin-password"
  value        = random_password.buildvm_admin[0].result
  key_vault_id = module.avm_res_keyvault_vault.resource_id

  # Password security configuration
  content_type = "Build VM Admin Password"

  depends_on = [
    azurerm_role_assignment.deployment_user_kv_admin,
    module.buildvm_vmss
  ]
}

# RBAC for Build VM User Assigned Identity on Resource Group
# Note: Using user assigned identity instead of system assigned for RBAC
# The system assigned identity is used for AADSSHLoginForLinux extension only
resource "azurerm_role_assignment" "buildvm_vmss_rg_owner" {
  count                = var.flag_platform_landing_zone && var.buildvm_definition.deploy ? 1 : 0
  scope                = azurerm_resource_group.this.id
  role_definition_name = "Owner"
  principal_id         = azurerm_user_assigned_identity.buildvm_vmss[0].principal_id
  description          = "Assign the owner role to the build machine's user assigned identity on the resource group."
}

