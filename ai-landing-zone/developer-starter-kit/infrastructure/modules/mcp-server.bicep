// MCP Server Deployment Module for Azure Container Apps
// Deploys Model Context Protocol (MCP) servers as separate Container Apps instances

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Name of the MCP server (e.g., "azure-pricing", "github", "azure-devops")')
param mcpServerName string

@description('Project name for resource naming')
param projectName string

@description('Environment name (dev, test, prod)')
param environment string

@description('Azure region for deployment')
param location string = resourceGroup().location

@description('Tags to apply to resources')
param tags object = {}

@description('Container Apps Environment resource ID')
param containerAppsEnvironmentId string

@description('Azure Container Registry login server')
param acrLoginServer string

@description('Docker image name for the MCP server')
param dockerImageName string

@description('Docker image tag (default: latest)')
param dockerImageTag string = 'latest'

@description('Enable managed identity for the Container App')
param enableManagedIdentity bool = true

@description('Environment variables for the MCP server')
param environmentVariables array = []

@description('Secrets for the MCP server (stored securely)')
param secrets array = []

@description('CPU cores allocated to the container (0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0)')
param cpuCores string = '0.5'

@description('Memory allocated to the container (e.g., "1.0Gi")')
param memorySize string = '1.0Gi'

@description('Minimum number of replicas')
param minReplicas int = 1

@description('Maximum number of replicas for auto-scaling')
@minValue(1)
@maxValue(10)
param maxReplicas int = 3

@description('Enable external ingress (public HTTPS). Set to false for VNet-only access.')
param enableExternalIngress bool = false

@description('Target port for the container (default: 8080)')
param targetPort int = 8080

@description('Enable CORS for cross-origin requests')
param enableCors bool = true

@description('Allowed CORS origins (empty = all origins)')
param corsAllowedOrigins array = []

@description('Application Insights connection string for telemetry')
@secure()
param applicationInsightsConnectionString string = ''

// ====================
// Variables
// ====================

// Resource naming following CAF conventions
var containerAppName = 'mcp-${mcpServerName}-${projectName}-${environment}'
var fullImageReference = '${acrLoginServer}/${dockerImageName}:${dockerImageTag}'

// CORS configuration
var corsPolicy = enableCors
  ? {
      allowedOrigins: empty(corsAllowedOrigins) ? ['*'] : corsAllowedOrigins
      allowedMethods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS']
      allowedHeaders: ['*']
      exposeHeaders: []
      maxAge: 3600
      allowCredentials: false
    }
  : null

// Combine environment variables with Application Insights if provided
var baseEnvironmentVariables = [
  {
    name: 'MCP_SERVER_NAME'
    value: mcpServerName
  }
  {
    name: 'MCP_HOST'
    value: '0.0.0.0'
  }
  {
    name: 'MCP_PORT'
    value: string(targetPort)
  }
  {
    name: 'ENVIRONMENT'
    value: environment
  }
]

var appInsightsEnvVars = !empty(applicationInsightsConnectionString)
  ? [
      {
        name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
        secretRef: 'app-insights-connection-string'
      }
    ]
  : []

var allEnvironmentVariables = concat(baseEnvironmentVariables, environmentVariables, appInsightsEnvVars)

// Prepare secrets array
var appInsightsSecrets = !empty(applicationInsightsConnectionString)
  ? [
      {
        name: 'app-insights-connection-string'
        value: applicationInsightsConnectionString
      }
    ]
  : []

var allSecrets = concat(secrets, appInsightsSecrets)

// ====================
// Resources
// ====================

// Container App for MCP Server
resource containerApp 'Microsoft.App/containerApps@2023-05-01' = {
  name: containerAppName
  location: location
  tags: tags
  identity: enableManagedIdentity
    ? {
        type: 'SystemAssigned'
      }
    : null
  properties: {
    managedEnvironmentId: containerAppsEnvironmentId
    configuration: {
      activeRevisionsMode: 'Single'
      ingress: {
        external: enableExternalIngress // True for public HTTPS, false for VNet-only
        targetPort: targetPort
        transport: 'auto'
        allowInsecure: false
        corsPolicy: enableCors ? corsPolicy : null
        traffic: [
          {
            latestRevision: true
            weight: 100
          }
        ]
      }
      secrets: allSecrets
      registries: [
        {
          server: acrLoginServer
          identity: 'system'
        }
      ]
    }
    template: {
      containers: [
        {
          name: mcpServerName
          image: fullImageReference
          resources: {
            cpu: json(cpuCores)
            memory: memorySize
          }
          env: allEnvironmentVariables
          probes: [
            {
              type: 'Liveness'
              httpGet: {
                path: '/health'
                port: targetPort
                scheme: 'HTTP'
              }
              initialDelaySeconds: 30
              periodSeconds: 10
              timeoutSeconds: 5
              failureThreshold: 3
            }
            {
              type: 'Readiness'
              httpGet: {
                path: '/health'
                port: targetPort
                scheme: 'HTTP'
              }
              initialDelaySeconds: 10
              periodSeconds: 5
              timeoutSeconds: 3
              successThreshold: 1
              failureThreshold: 3
            }
          ]
        }
      ]
      scale: {
        minReplicas: minReplicas
        maxReplicas: maxReplicas
        rules: [
          {
            name: 'http-scaling-rule'
            http: {
              metadata: {
                concurrentRequests: '100'
              }
            }
          }
        ]
      }
    }
  }
}

// ====================
// Outputs
// ====================

@description('Name of the deployed Container App')
output containerAppName string = containerApp.name

@description('Fully qualified domain name (FQDN) of the Container App')
output fqdn string = enableExternalIngress ? containerApp.properties.configuration.ingress.fqdn : ''

@description('MCP server endpoint URL (HTTPS)')
output mcpServerUrl string = enableExternalIngress
  ? 'https://${containerApp.properties.configuration.ingress.fqdn}'
  : ''

@description('System-assigned managed identity principal ID')
output managedIdentityPrincipalId string = enableManagedIdentity ? containerApp.identity.principalId : ''

@description('System-assigned managed identity tenant ID')
output managedIdentityTenantId string = enableManagedIdentity ? containerApp.identity.tenantId : ''

@description('Resource ID of the Container App')
output resourceId string = containerApp.id

@description('MCP server health endpoint')
output healthEndpoint string = enableExternalIngress
  ? 'https://${containerApp.properties.configuration.ingress.fqdn}/health'
  : ''
