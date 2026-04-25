import { powerPlatformEnterprisePolicyDefinitionType } from '../common/types.bicep'

@description('Required. Power Platform enterprise policy configuration object.')
param enterprisePolicy powerPlatformEnterprisePolicyDefinitionType

var identityInput = enterprisePolicy.?identity ?? {
  type: 'SystemAssigned'
}

var identityType = identityInput.?type ?? 'SystemAssigned'

var virtualNetworks = enterprisePolicy.?virtualNetworks ?? []

var lockboxSettings = enterprisePolicy.?lockbox

var encryptionSettings = enterprisePolicy.?encryption

var encryptionKeyVersion = encryptionSettings.?keyVersion ?? ''

var encryptionKeyConfig = encryptionSettings == null
  ? null
  : union(
      {
        name: encryptionSettings!.keyName
      },
      empty(encryptionKeyVersion)
        ? {}
        : {
            version: encryptionKeyVersion
          }
    )

var encryptionConfig = encryptionSettings == null
  ? null
  : {
      keyVault: {
        id: encryptionSettings!.keyVaultResourceId
        key: encryptionKeyConfig!
      }
    }

var resolvedVirtualNetworkBindings = [
  for vn in virtualNetworks: {
    id: vn.id
    subnet: {
      name: vn.subnetName
    }
  }
]

resource enterprisePolicyResource 'Microsoft.PowerPlatform/enterprisePolicies@2020-10-30-preview' = {
  name: enterprisePolicy.name
  location: enterprisePolicy.?location ?? resourceGroup().location
  kind: 'NetworkInjection'
  tags: enterprisePolicy.?tags
  identity: {
    type: identityType
  }
  properties: union(
    {
      networkInjection: {
        virtualNetworks: resolvedVirtualNetworkBindings
      }
    },
    lockboxSettings == null ? {} : {
      lockbox: lockboxSettings
    },
    encryptionConfig == null ? {} : {
      encryption: encryptionConfig
    }
  )
}

@description('Power Platform enterprise policy resource ID.')
output resourceId string = enterprisePolicyResource.id

@description('Power Platform enterprise policy name.')
output name string = enterprisePolicyResource.name

@description('Principal ID of the system-assigned identity (blank when identity type is None).')
output principalId string = identityType == 'SystemAssigned'
  ? (enterprisePolicyResource.identity.systemAssignedIdentityPrincipalId ?? '')
  : ''
