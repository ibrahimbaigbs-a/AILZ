// MCP Server Deployment Module using Azure Verified Module (AVM)
// Follows AI Landing Zone design pattern with AVM wrappers
// Reference: ai-landing-zone/bicep/infra/wrappers/avm.res.app.container-app.bicep

targetScope = 'resourceGroup'

// ====================
// Parameters
// ====================

@description('Name of the MCP server (e.g., "azure-pricing", "github", "azure-devops")')
param mcpServerName string

@description('Project name for resource naming')
param projectName string

@description('Environment name (dev, test, prod)')
@allowed(['dev', 'test', 'prod'])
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

@description('Enable external ingress (HTTPS access from internet)')
param enableExternalIngress bool = true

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
// Azure Verified Module
// ====================

// Use official AVM for Container App
// https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/app/container-app
module containerApp 'br/public:avm/res/app/container-app:0.18.1' = {
  name: 'ca-avm-${containerAppName}'
  params: {
    name: containerAppName
    location: location
    tags: tags
    environmentResourceId: containerAppsEnvironmentId
    managedIdentities: enableManagedIdentity
      ? {
          systemAssigned: true
        }
      : null
    registries: [
      {
        server: acrLoginServer
        identity: 'system'
      }
    ]
    secrets: !empty(allSecrets) ? allSecrets : null
    containers: [
      {
        name: mcpServerName
        image: fullImageReference
        resources: {
          cpu: cpuCores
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
    scaleSettings: {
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
    ingressExternal: enableExternalIngress
    ingressTargetPort: targetPort
    ingressTransport: 'auto'
    ingressAllowInsecure: false
    corsPolicy: corsPolicy
  }
}

// ====================
// Outputs
// ====================

@description('Name of the deployed Container App')
output containerAppName string = containerApp.outputs.name

@description('Container App resource ID')
output containerAppId string = containerApp.outputs.resourceId

@description('Container App FQDN')
output fqdn string = enableExternalIngress ? containerApp.outputs.fqdn : ''

@description('MCP Server URL')
output mcpServerUrl string = enableExternalIngress ? 'https://${containerApp.outputs.fqdn}' : ''

@description('System-assigned managed identity principal ID')
output principalId string = enableManagedIdentity ? (containerApp.outputs.?systemAssignedMIPrincipalId ?? '') : ''

@description('Health check endpoint')
output healthEndpoint string = enableExternalIngress ? 'https://${containerApp.outputs.fqdn}/health' : ''
