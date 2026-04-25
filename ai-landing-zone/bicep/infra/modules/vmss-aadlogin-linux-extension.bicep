targetScope = 'resourceGroup'

@description('Name of the VMSS to attach the AADSSHLoginForLinux extension to.')
param vmssName string

@description('Optional MDM enrollment identifier for AADSSHLoginForLinux. Leave empty to skip Intune/MDM auto-enrollment.')
param mdmId string = ''

resource aadLoginExtension 'Microsoft.Compute/virtualMachineScaleSets/extensions@2024-03-01' = {
  name: '${vmssName}/AADSSHLoginForLinux'
  properties: {
    publisher: 'Microsoft.Azure.ActiveDirectory'
    type: 'AADSSHLoginForLinux'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    enableAutomaticUpgrade: false
    settings: empty(mdmId) ? {} : {
      mdmId: mdmId
    }
  }
}
