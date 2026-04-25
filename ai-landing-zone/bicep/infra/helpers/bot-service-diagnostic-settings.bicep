@description('Required. The name of the Bot Service resource to configure diagnostic settings for.')
param botServiceName string

@description('Required. The resource ID of the Log Analytics workspace to send diagnostic data to.')
param logAnalyticsWorkspaceResourceId string

// Reference the existing Bot Service resource
// This is safe because this module is only deployed AFTER the Bot Service module completes
// and the botServiceName is passed from the module output (not computed from reference())
resource botServiceResource 'Microsoft.BotService/botServices@2022-09-15' existing = {
  name: botServiceName
}

resource botServiceDiagnosticSettings 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'sendToLogAnalytics-botService'
  scope: botServiceResource
  properties: {
    workspaceId: logAnalyticsWorkspaceResourceId
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
        retentionPolicy: {
          enabled: false
          days: 0
        }
      }
    ]
    metrics: [
      {
        category: 'AllMetrics'
        enabled: true
        retentionPolicy: {
          enabled: false
          days: 0
        }
      }
    ]
  }
}

@description('The resource ID of the diagnostic settings.')
output diagnosticSettingsId string = botServiceDiagnosticSettings.id
