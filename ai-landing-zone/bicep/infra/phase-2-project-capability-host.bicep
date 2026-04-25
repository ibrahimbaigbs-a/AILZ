// ==============================================================================
// Phase 2.5: AI Foundry Project Capability Host Deployment
// ==============================================================================
// This template is called by deploy-phase-2.sh AFTER the main Phase 2 deployment
// and a 5-minute wait period. It creates only the project-level capability host.
//
// DEPLOYMENT ORDER (managed by deploy-phase-2.sh):
//   1. Main Phase 2 deployment (includes account capability host)
//   2. Wait 5 minutes for account capability host to be fully ready
//   3. This deployment (project capability host only)
//
// REASON FOR SEPARATION:
// Enterprise Azure policies block shared key access on storage accounts, which
// prevents using Microsoft.Resources/deploymentScripts for in-template delays.
// ==============================================================================

// Required parameters - passed from workflow
@description('Required. Name of the AI Foundry (Cognitive Services) account.')
param accountName string

@description('Required. Name of the AI Foundry project.')
param projectName string

@description('Required. Name of the Cosmos DB account (used as connection name).')
param cosmosDbAccountName string

@description('Required. Name of the Storage Account (used as connection name).')
param storageAccountName string

@description('Required. Name of the AI Search service (used as connection name).')
param searchServiceName string

@description('Optional. Name for the project-level capability host. Default: caphostproj.')
param projectCapabilityHostName string = 'caphostproj'

// ==============================================================================
// Deploy Project Capability Host
// ==============================================================================

module projectCapabilityHost 'modules/ai-foundry-project-capability-host.bicep' = {
  name: 'aiFoundryProjectCapabilityHost-phase2-step2'
  params: {
    accountName: accountName
    projectName: projectName
    cosmosDbConnectionName: cosmosDbAccountName
    storageConnectionName: storageAccountName
    aiSearchConnectionName: searchServiceName
    projectCapabilityHostName: projectCapabilityHostName
  }
}

// ==============================================================================
// Outputs
// ==============================================================================

@description('The resource ID of the project capability host.')
output projectCapabilityHostId string = projectCapabilityHost.outputs.projectCapabilityHostId

@description('The name of the project capability host.')
output projectCapabilityHostName string = projectCapabilityHost.outputs.projectCapabilityHostName
