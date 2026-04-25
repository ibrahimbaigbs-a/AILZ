// ==============================================================================
// AI Foundry Account Capability Host Module
// ==============================================================================
// This module creates ONLY the account-level capability host for AI Foundry Agent
// Service. The project capability host should be deployed separately (after a wait
// period) using the ai-foundry-project-capability-host.bicep module.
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

@description('Optional. Name for the account-level capability host. Default: caphostacc.')
param accountCapabilityHostName string = 'caphostacc'

@description('Optional. Resource ID of the agent subnet for VNet injection. When specified, capability hosts will use this subnet for network connectivity, enabling access to private resources like Cosmos DB.')
param agentSubnetResourceId string = ''

@description('Optional. Skip account capability host creation if Azure auto-created one. Set to true when capability host already exists (e.g., Azure auto-creates one named <account>@aml_aiagentservice). Default: false.')
param skipAccountCapabilityHost bool = false

// ==============================================================================
// Existing Resources
// ==============================================================================

resource foundryAccount 'Microsoft.CognitiveServices/accounts@2025-04-01-preview' existing = {
  name: accountName
}

// Reference existing account capability host when skipping creation
resource existingAccountCapabilityHost 'Microsoft.CognitiveServices/accounts/capabilityHosts@2025-04-01-preview' existing = if (skipAccountCapabilityHost) {
  name: accountCapabilityHostName
  parent: foundryAccount
}

// ==============================================================================
// Account Capability Host
// ==============================================================================
// Creates the account-level capability host required for Agent Service.
// This must exist before the project capability host can be created.
// When agentSubnetResourceId is provided, the capability host uses VNet injection
// to enable access to private resources (Cosmos DB, Storage, AI Search).
//
// SKIP LOGIC: If Azure auto-creates a capability host (e.g., when enabling Agent Service),
// set skipAccountCapabilityHost=true to avoid conflict. Azure names these hosts as
// <accountName>@aml_aiagentservice and only ONE can exist per account.

resource accountCapabilityHost 'Microsoft.CognitiveServices/accounts/capabilityHosts@2025-04-01-preview' = if (!skipAccountCapabilityHost) {
  name: accountCapabilityHostName
  parent: foundryAccount
  properties: {
    capabilityHostKind: 'Agents'
    customerSubnet: !empty(agentSubnetResourceId) ? agentSubnetResourceId : null
  }
}

// ==============================================================================
// Outputs
// ==============================================================================

@description('The resource ID of the account capability host.')
output accountCapabilityHostId string = skipAccountCapabilityHost ? existingAccountCapabilityHost.id : accountCapabilityHost.id

@description('The name of the account capability host.')
output accountCapabilityHostName string = skipAccountCapabilityHost ? existingAccountCapabilityHost.name : accountCapabilityHost.name
