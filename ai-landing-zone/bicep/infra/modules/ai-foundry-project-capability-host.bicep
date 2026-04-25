// ==============================================================================
// AI Foundry Project Capability Host Module
// ==============================================================================
// This module creates ONLY the project-level capability host for AI Foundry Agent
// Service. The account capability host MUST be deployed and fully provisioned
// BEFORE this module is called.
//
// DEPLOYMENT ORDER:
// 1. Deploy ai-foundry-account-capability-host.bicep
// 2. Wait 5 minutes (at workflow level) for account host to be fully ready
// 3. Deploy this module (ai-foundry-project-capability-host.bicep)
//
// SEPARATION RATIONALE:
// Enterprise Azure policies block shared key access on storage accounts, which
// prevents using Microsoft.Resources/deploymentScripts for in-template delays.
// By splitting account and project capability hosts into separate modules, the
// workflow can implement the wait period at the shell level.
//
// Reference: https://github.com/Azure/AI-Landing-Zones/blob/main/bicep/CHANGELOG.md#0115
// ==============================================================================

@description('Required. Name of the AI Foundry (Cognitive Services) account.')
param accountName string

@description('Required. Name of the AI Foundry project.')
param projectName string

@description('Required. Name of the Cosmos DB connection in the project.')
param cosmosDbConnectionName string

@description('Required. Name of the Azure Storage connection in the project.')
param storageConnectionName string

@description('Required. Name of the AI Search connection in the project.')
param aiSearchConnectionName string

@description('Optional. Name for the project-level capability host. Default: caphostproj.')
param projectCapabilityHostName string = 'caphostproj'

// ==============================================================================
// Existing Resources
// ==============================================================================

resource foundryAccount 'Microsoft.CognitiveServices/accounts@2025-04-01-preview' existing = {
  name: accountName
}

resource foundryProject 'Microsoft.CognitiveServices/accounts/projects@2025-04-01-preview' existing = {
  name: projectName
  parent: foundryAccount
}

// ==============================================================================
// Project Capability Host
// ==============================================================================
// Creates the project-level capability host that enables Agent Service features.
// PREREQUISITE: The account capability host must already exist and be in
// 'Succeeded' state before this resource can be created.
//
// Note: Project capability hosts do NOT support customerSubnet - VNet injection
// is configured only on the account-level capability host. The project inherits
// the network configuration from its parent account.

resource projectCapabilityHost 'Microsoft.CognitiveServices/accounts/projects/capabilityHosts@2025-04-01-preview' = {
  name: projectCapabilityHostName
  parent: foundryProject
  properties: {
    capabilityHostKind: 'Agents'
    // customerSubnet is NOT supported on project capability hosts per Azure API
    // VNet injection is configured on the account-level capability host only
    vectorStoreConnections: [
      aiSearchConnectionName
    ]
    storageConnections: [
      storageConnectionName
    ]
    threadStorageConnections: [
      cosmosDbConnectionName
    ]
  }
}

// ==============================================================================
// Outputs
// ==============================================================================

@description('The resource ID of the project capability host.')
output projectCapabilityHostId string = projectCapabilityHost.id

@description('The name of the project capability host.')
output projectCapabilityHostName string = projectCapabilityHost.name
