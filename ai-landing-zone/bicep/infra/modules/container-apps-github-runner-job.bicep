// =============================================================================
// Container Apps Job - GitHub Actions Runner
// AI Landing Zone - Serverless Self-Hosted Runner
//
// This module deploys an event-driven Container Apps Job that runs GitHub Actions
// as ephemeral self-hosted runners. The job scales to zero when idle and
// automatically spins up runners when workflows are queued.
//
// Key features:
// - Event-driven scaling via KEDA github-runner scaler
// - Ephemeral runners (single job execution, then exit)
// - VNet integration for private endpoint access
// - Managed identity for ACR image pull
// - Pay-per-execution billing model
//
// Reference: https://learn.microsoft.com/en-us/azure/container-apps/tutorial-ci-cd-runners-jobs
// =============================================================================

// =============================================================================
// Parameters
// =============================================================================

@description('Name of the Container Apps Job for GitHub Runner.')
param name string

@description('Location for the Container Apps Job.')
param location string = resourceGroup().location

@description('Resource ID of the Container Apps Environment.')
param containerAppsEnvironmentId string

@description('Container registry login server (e.g., myacr.azurecr.io).')
param containerRegistryLoginServer string

@description('Container image name and tag (e.g., github-actions-runner:1.0).')
param containerImage string = 'github-actions-runner:latest'

@description('GitHub repository owner (organization or username).')
param githubOwner string

@description('GitHub repository name. For org-level runners, use the organization name.')
param githubRepo string

// =============================================================================
// Hybrid Authentication Parameters
// =============================================================================
// KEDA Scaler: Uses PAT (long-lived) to poll GitHub queue for workflow runs
// Container: Uses GitHub App (generates fresh tokens) for runner registration
//
// Why hybrid? GitHub App installation tokens expire in 1 hour, too short for
// KEDA's continuous polling. PAT only needs read access, so no admin required.
// =============================================================================

@description('PAT for KEDA scaler to poll GitHub Actions queue. Only needs repo read access (NOT admin). This is your existing PAT with repo scope.')
@secure()
param kedaAuthToken string

@description('GitHub App ID for container runner registration. Required for authentication.')
param githubAppId string

@description('GitHub App private key (PEM format) for container runner registration. Required for authentication.')
@secure()
param githubAppPrivateKey string

@description('Runner scope: "repo" for repository-level, "org" for organization-level.')
@allowed([
  'repo'
  'org'
])
param runnerScope string = 'repo'

@description('Maximum concurrent job executions.')
@minValue(1)
@maxValue(50)
param maxExecutions int = 10

@description('Minimum job executions (set to 0 for scale-to-zero).')
@minValue(0)
@maxValue(10)
param minExecutions int = 0

@description('Polling interval in seconds for checking GitHub queue. Lower values = faster job pickup.')
@minValue(15)
@maxValue(300)
param pollingInterval int = 15

@description('Maximum job execution time in seconds (default: 2 hours = 7200 seconds). Increase for long-running CI/CD workflows.')
@minValue(60)
@maxValue(86400)
param replicaTimeout int = 7200

@description('CPU allocation per job execution.')
@allowed([
  '0.25'
  '0.5'
  '1.0'
  '2.0'
  '4.0'
])
param cpu string = '2.0'

@description('Memory allocation per job execution.')
@allowed([
  '0.5Gi'
  '1Gi'
  '2Gi'
  '4Gi'
  '8Gi'
  '16Gi'
])
param memory string = '4Gi'

@description('Optional. User-assigned managed identity resource ID for ACR pull. If not provided, system-assigned identity is used.')
param userAssignedIdentityId string = ''

@description('Optional. Runner name prefix for identification.')
param runnerNamePrefix string = 'aca-runner'

@description('Optional. Custom runner labels (comma-separated).')
param runnerLabels string = 'self-hosted,linux,x64,azure,container-apps,ai-landing-zone'

@description('Optional. Runner group name.')
param runnerGroup string = 'Default'

@description('Tags to apply to the job.')
param tags object = {}

@description('Optional. Workload profile name for dedicated compute. Leave empty for Consumption profile. IMPORTANT: When using a dedicated workload profile with event-driven (KEDA) triggers, the profile MUST have min-nodes >= 1. With min-nodes=0, a deadlock occurs where triggered jobs cannot provision dedicated nodes, causing jobs to remain inactive until manual suspend/resume.')
param workloadProfileName string = ''

// =============================================================================
// Variables
// =============================================================================

// Compute GitHub API URLs based on runner scope
var githubApiUrl = 'https://api.github.com'
var ghUrl = runnerScope == 'org'
  ? 'https://github.com/${githubOwner}'
  : 'https://github.com/${githubOwner}/${githubRepo}'
var registrationTokenApiUrl = runnerScope == 'org'
  ? '${githubApiUrl}/orgs/${githubOwner}/actions/runners/registration-token'
  : '${githubApiUrl}/repos/${githubOwner}/${githubRepo}/actions/runners/registration-token'

// Determine identity configuration
var useUserAssignedIdentity = !empty(userAssignedIdentityId)
var identityType = useUserAssignedIdentity ? 'UserAssigned' : 'SystemAssigned'

// Determine workload profile configuration (Phase 2 compliance: D4 dedicated profile)
var useWorkloadProfile = !empty(workloadProfileName)

// =============================================================================
// Resources
// =============================================================================

resource containerAppsJob 'Microsoft.App/jobs@2024-03-01' = {
  name: name
  location: location
  tags: union(tags, {
    'ailz-component': 'github-runner'
    'ailz-type': 'container-apps-job'
  })
  identity: useUserAssignedIdentity ? {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${userAssignedIdentityId}': {}
    }
  } : {
    type: 'SystemAssigned'
  }
  properties: {
    environmentId: containerAppsEnvironmentId
    configuration: {
      triggerType: 'Event'
      replicaTimeout: replicaTimeout
      replicaRetryLimit: 0 // Ephemeral runners should not retry
      eventTriggerConfig: {
        replicaCompletionCount: 1
        parallelism: 1
        scale: {
          minExecutions: minExecutions
          maxExecutions: maxExecutions
          pollingInterval: pollingInterval
          rules: [
            {
              name: 'github-runner'
              type: 'github-runner'
              metadata: {
                githubAPIURL: githubApiUrl
                owner: githubOwner
                runnerScope: runnerScope
                repos: runnerScope == 'repo' ? githubRepo : ''
                // Labels must match workflow's runs-on labels for KEDA to detect queued jobs
                // Pass the same labels configured for the runner registration
                labels: runnerLabels
                targetWorkflowQueueLength: '1'
              }
              auth: [
                {
                  secretRef: 'keda-auth-token'
                  triggerParameter: 'personalAccessToken'
                }
              ]
            }
          ]
        }
      }
      // Secrets configuration:
      // - keda-auth-token: PAT for KEDA to poll queue (long-lived, read-only)
      // - github-app-id: App ID for container to generate tokens
      // - github-app-private-key: Private key for container to generate tokens
      secrets: [
        {
          name: 'keda-auth-token'
          value: kedaAuthToken
        }
        {
          name: 'github-app-id'
          value: githubAppId
        }
        {
          name: 'github-app-private-key'
          value: githubAppPrivateKey
        }
      ]
      registries: [
        {
          server: containerRegistryLoginServer
          identity: useUserAssignedIdentity ? userAssignedIdentityId : 'system'
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'github-runner'
          image: '${containerRegistryLoginServer}/${containerImage}'
          resources: {
            cpu: json(cpu)
            memory: memory
          }
          // Container environment uses GitHub App for runner registration
          // The entrypoint.sh will generate a fresh installation token at runtime
          env: [
            {
              name: 'GITHUB_APP_ID'
              secretRef: 'github-app-id'
            }
            {
              name: 'GITHUB_APP_PRIVATE_KEY'
              secretRef: 'github-app-private-key'
            }
            {
              name: 'GH_URL'
              value: ghUrl
            }
            {
              name: 'REGISTRATION_TOKEN_API_URL'
              value: registrationTokenApiUrl
            }
            {
              name: 'RUNNER_NAME_PREFIX'
              value: runnerNamePrefix
            }
            {
              name: 'RUNNER_LABELS'
              value: runnerLabels
            }
            {
              name: 'RUNNER_GROUP'
              value: runnerGroup
            }
            {
              name: 'GITHUB_OWNER'
              value: githubOwner
            }
            {
              name: 'GITHUB_REPO'
              value: githubRepo
            }
          ]
        }
      ]
    }
    // Phase 2 Compliance: Use dedicated workload profile for predictable performance
    workloadProfileName: useWorkloadProfile ? workloadProfileName : null
  }
}

// =============================================================================
// Outputs
// =============================================================================

@description('Resource ID of the Container Apps Job.')
output resourceId string = containerAppsJob.id

@description('Name of the Container Apps Job.')
output name string = containerAppsJob.name

@description('Principal ID of the job identity (for RBAC assignments).')
output principalId string = useUserAssignedIdentity ? '' : containerAppsJob.identity.principalId

@description('GitHub URL configured for the runner.')
output githubUrl string = ghUrl

@description('Runner labels configured for targeting in workflows.')
output runnerLabels string = runnerLabels
