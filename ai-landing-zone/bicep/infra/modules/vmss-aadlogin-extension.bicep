targetScope = 'resourceGroup'

@description('Name of the VMSS to attach the AADLoginForWindows extension to.')
param vmssName string

@description('MDM enrollment identifier for AADLoginForWindows extension. Use empty string for Azure AD join without MDM enrollment. The mdmId key MUST always be present in settings (extension validates its existence).')
param mdmId string = ''

// CRITICAL: The AADLoginForWindows extension explicitly checks for the 'mdmId' key in settings.
// Error if missing: "'mdmId' setting was not found. Please input the 'mdmId' setting."
// Solution: Always include the mdmId key, with empty string value for non-MDM scenarios.
var extensionSettings = { mdmId: mdmId }

// Reference the existing VMSS to create a dependency
resource vmss 'Microsoft.Compute/virtualMachineScaleSets@2024-03-01' existing = {
  name: vmssName
}

resource aadLoginExtension 'Microsoft.Compute/virtualMachineScaleSets/extensions@2024-03-01' = {
  parent: vmss
  name: 'AADLoginForWindows'
  properties: {
    publisher: 'Microsoft.Azure.ActiveDirectory'
    type: 'AADLoginForWindows'
    typeHandlerVersion: '1.0' // Use v1.0 for Azure VMs (stable release)
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: false
    settings: extensionSettings
  }
}
