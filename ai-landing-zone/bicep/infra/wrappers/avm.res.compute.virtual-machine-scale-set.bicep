// AVM Virtual Machine Scale Set wrapper (pass-through)
targetScope = 'resourceGroup'

@description('VMSS configuration.')
param vmss object

module innerWindows 'br/public:avm/res/compute/virtual-machine-scale-set:0.8.0' = if (vmss.osType == 'Windows') {
  name: 'vmss-avm-${vmss.name!}'
  params: {
    // Required parameters
    name: vmss.name!
    adminUsername: vmss.adminUsername!
    adminPassword: vmss.adminPassword!
    skuName: vmss.skuName!
    imageReference: vmss.imageReference!
    osType: vmss.osType!
    nicConfigurations: vmss.nicConfigurations!
    // Ensure diskSizeGB is always supplied to avoid AVM validation failures (Flexible VMSS requires explicit OS disk size)
    osDisk: union(vmss.osDisk!, {
      diskSizeGB: vmss.osDisk.?diskSizeGB ?? 128
    })

    // VMSS-specific required parameters
    skuCapacity: vmss.?skuCapacity ?? 2

    // Explicitly control VM computer name prefix to avoid Entra ID hostname conflicts.
    // If not provided, use a deterministic prefix derived from the VMSS name.
    vmNamePrefix: !empty(vmss.?vmNamePrefix ?? '')
      ? vmss.vmNamePrefix
      : take(replace(toLower(vmss.name!), '-', ''), 9)

    // Optional parameters
    location: vmss.?location
    tags: vmss.?tags
    enableTelemetry: vmss.?enableTelemetry

    // Managed Identity
    managedIdentities: vmss.?managedIdentities

    // VMSS Configuration
    orchestrationMode: vmss.?orchestrationMode ?? 'Flexible'
    singlePlacementGroup: vmss.?singlePlacementGroup ?? false
    overprovision: vmss.?overprovision ?? false
    zoneBalance: vmss.?zoneBalance ?? false
    availabilityZones: vmss.?availabilityZones ?? []

    // Automatic OS Upgrade Configuration
    enableAutomaticOSUpgrade: vmss.?enableAutomaticOSUpgrade ?? true
    upgradePolicyMode: vmss.?upgradePolicyMode ?? 'Rolling'
    enableAutomaticUpdates: vmss.?enableAutomaticUpdates ?? true
    // NOTE: Some VMSS API versions reject windowsConfiguration.patchSettings.patchMode.
    // Default to empty string to prevent emitting windowsConfiguration.patchSettings.* from the AVM module.
    patchMode: vmss.?patchMode ?? ''

    // Rolling Upgrade Policy
    maxBatchInstancePercent: vmss.?maxBatchInstancePercent ?? 20
    maxUnhealthyInstancePercent: vmss.?maxUnhealthyInstancePercent ?? 20
    maxUnhealthyUpgradedInstancePercent: vmss.?maxUnhealthyUpgradedInstancePercent ?? 20
    pauseTimeBetweenBatches: vmss.?pauseTimeBetweenBatches ?? 'PT0S'

    // Application Health Extension (enabled by default)
    extensionHealthConfig: vmss.?extensionHealthConfig ?? {
      enabled: true
      protocol: 'tcp'
      port: 3389
      intervalInSeconds: 5
      numberOfProbes: 2
    }

    // VM Extensions (DSC, custom scripts, etc.)
    extensionDSCConfig: vmss.?extensionDSCConfig

    // Security
    encryptionAtHost: vmss.?encryptionAtHost ?? true
    secureBootEnabled: vmss.?secureBootEnabled ?? true
    vTpmEnabled: vmss.?vTpmEnabled ?? true

    // Additional optional parameters
    lock: vmss.?lock
    roleAssignments: vmss.?roleAssignments
    diagnosticSettings: vmss.?diagnosticSettings
  }
}

module innerLinux 'br/public:avm/res/compute/virtual-machine-scale-set:0.8.0' = if (vmss.osType != 'Windows') {
  name: 'vmss-avm-${vmss.name!}'
  params: {
    // Required parameters
    name: vmss.name!
    adminUsername: vmss.adminUsername!
    adminPassword: vmss.adminPassword!
    skuName: vmss.skuName!
    imageReference: vmss.imageReference!
    osType: vmss.osType!
    nicConfigurations: vmss.nicConfigurations!
    // Ensure diskSizeGB is always supplied to avoid AVM validation failures (Flexible VMSS requires explicit OS disk size)
    osDisk: union(vmss.osDisk!, {
      diskSizeGB: vmss.osDisk.?diskSizeGB ?? 128
    })

    // VMSS-specific required parameters
    skuCapacity: vmss.?skuCapacity ?? 2

    // Explicitly control VM computer name prefix to avoid Entra ID hostname conflicts.
    // If not provided, use a deterministic prefix derived from the VMSS name.
    vmNamePrefix: !empty(vmss.?vmNamePrefix ?? '')
      ? vmss.vmNamePrefix
      : take(replace(toLower(vmss.name!), '-', ''), 9)

    // Optional parameters
    location: vmss.?location
    tags: vmss.?tags
    enableTelemetry: vmss.?enableTelemetry

    // Managed Identity
    managedIdentities: vmss.?managedIdentities

    // VMSS Configuration
    orchestrationMode: vmss.?orchestrationMode ?? 'Flexible'
    singlePlacementGroup: vmss.?singlePlacementGroup ?? false
    overprovision: vmss.?overprovision ?? false
    zoneBalance: vmss.?zoneBalance ?? false
    availabilityZones: vmss.?availabilityZones ?? []

    // Automatic OS Upgrade Configuration
    enableAutomaticOSUpgrade: vmss.?enableAutomaticOSUpgrade ?? true
    upgradePolicyMode: vmss.?upgradePolicyMode ?? 'Rolling'
    // NOTE: Do NOT pass patchMode / enableAutomaticUpdates for Linux VMSS.
    // The underlying template may emit linuxConfiguration.patchSettings.patchMode,
    // which ARM rejects for VMSS in some API versions.
    // AVM defaults patchMode to 'AutomaticByPlatform' which triggers Linux patchSettings.
    // Override to empty string to prevent emitting linuxConfiguration.patchSettings.*
    patchMode: ''

    // Rolling Upgrade Policy
    maxBatchInstancePercent: vmss.?maxBatchInstancePercent ?? 20
    maxUnhealthyInstancePercent: vmss.?maxUnhealthyInstancePercent ?? 20
    maxUnhealthyUpgradedInstancePercent: vmss.?maxUnhealthyUpgradedInstancePercent ?? 20
    pauseTimeBetweenBatches: vmss.?pauseTimeBetweenBatches ?? 'PT0S'

    // Application Health Extension (enabled by default)
    extensionHealthConfig: vmss.?extensionHealthConfig ?? {
      enabled: true
      protocol: 'tcp'
      port: 3389
      intervalInSeconds: 5
      numberOfProbes: 2
    }

    // VM Extensions (DSC, custom scripts, etc.)
    extensionDSCConfig: vmss.?extensionDSCConfig

    // Security
    encryptionAtHost: vmss.?encryptionAtHost ?? true
    secureBootEnabled: vmss.?secureBootEnabled ?? true
    vTpmEnabled: vmss.?vTpmEnabled ?? true

    // Additional optional parameters
    lock: vmss.?lock
    roleAssignments: vmss.?roleAssignments
    diagnosticSettings: vmss.?diagnosticSettings
  }
}

output resourceId string = innerWindows.?outputs.?resourceId ?? innerLinux.?outputs.?resourceId ?? ''
output name string = innerWindows.?outputs.?name ?? innerLinux.?outputs.?name ?? ''
output location string = innerWindows.?outputs.?location ?? innerLinux.?outputs.?location ?? ''
output resourceGroupName string = innerWindows.?outputs.?resourceGroupName ?? innerLinux.?outputs.?resourceGroupName ?? ''
output systemAssignedMIPrincipalId string = innerWindows.?outputs.?systemAssignedMIPrincipalId ?? innerLinux.?outputs.?systemAssignedMIPrincipalId ?? ''
