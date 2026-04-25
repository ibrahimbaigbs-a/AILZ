import { botServiceDefinitionType } from '../common/types.bicep'

@description('Required. Azure Bot Service configuration object.')
param botService botServiceDefinitionType

var botName = botService.name!
// Bot Service only supports select regions; default to global when not provided
// Bot Service is scoped to the global region; force to 'global' to avoid empty/invalid inputs
var location = 'global'
var tags = botService.?tags ?? {}
var kind = botService.?kind ?? 'azurebot'
var skuName = empty(botService.?sku.?name ?? '') ? 'F0' : botService.sku!.name
var displayName = empty(botService.?displayName ?? '') ? botName : botService.displayName!
// Multitenant bots are deprecated; default to SingleTenant to comply with current Bot Service requirements
var msaAppType = botService.?msaAppType ?? 'SingleTenant'
var disableLocalAuth = botService.?disableLocalAuth ?? true
var publicNetworkAccess = botService.?publicNetworkAccess ?? 'Enabled'
var isStreamingSupported = botService.?isStreamingSupported ?? false
var additionalProperties = botService.?additionalProperties ?? {}
// Default tenant to current deployment tenant when not supplied
var effectiveMsaAppTenantId = empty(botService.?msaAppTenantId ?? '') ? tenant().tenantId : botService.msaAppTenantId!

var botProperties = union(
  {
    displayName: displayName
    endpoint: botService.endpoint
    msaAppId: botService.msaAppId
    msaAppType: msaAppType
    disableLocalAuth: disableLocalAuth
    publicNetworkAccess: publicNetworkAccess
    isStreamingSupported: isStreamingSupported
    msaAppTenantId: effectiveMsaAppTenantId
  },
  empty(botService.?description ?? '') ? {} : { description: botService.description! },
  empty(botService.?iconUrl ?? '') ? {} : { iconUrl: botService.iconUrl! },
  empty(botService.?msaAppMSIResourceId ?? '') ? {} : { msaAppMSIResourceId: botService.msaAppMSIResourceId! },
  empty(botService.?appPasswordHint ?? '') ? {} : { appPasswordHint: botService.appPasswordHint! },
  empty(botService.?cmekKeyVaultUrl ?? '') ? {} : { cmekKeyVaultUrl: botService.cmekKeyVaultUrl! },
  botService.?isCmekEnabled == null ? {} : { isCmekEnabled: botService.isCmekEnabled! },
  empty(botService.?developerAppInsightKey ?? '') ? {} : { developerAppInsightKey: botService.developerAppInsightKey! },
  empty(botService.?developerAppInsightsApplicationId ?? '')
    ? {}
    : { developerAppInsightsApplicationId: botService.developerAppInsightsApplicationId! },
  additionalProperties
)

var defaultChannels = [
  {
    name: 'MsTeamsChannel'
    properties: {
      isEnabled: true
    }
  }
  {
    name: 'M365Extensions'
  }
]

var channelDefinitions = length(botService.?channels ?? []) > 0 ? botService.channels! : defaultChannels

resource botResource 'Microsoft.BotService/botServices@2022-09-15' = {
  name: botName
  location: location
  kind: kind
  sku: {
    name: skuName
  }
  tags: tags
  properties: botProperties
}

resource botChannels 'Microsoft.BotService/botServices/channels@2022-09-15' = [
  for channel in channelDefinitions: {
    parent: botResource
    name: channel.name
    location: location // Required by Azure API - channels inherit bot's location
    properties: union(
      {
        channelName: channel.name
      },
      channel.?properties == null ? {} : { properties: channel.properties! }
    )
  }
]

@description('Azure Bot Service resource ID.')
output resourceId string = botResource.id

@description('Azure Bot Service resource name.')
output name string = botResource.name

@description('Bot messaging endpoint configured for the registration.')
output endpoint string = botService.endpoint

@description('Microsoft Entra application (client) ID linked to the bot.')
output msaAppId string = botService.msaAppId
