// ==============================================================================
// AI Foundry Capability Hosts Module
// ==============================================================================
// This module creates capability hosts for AI Foundry Agent Service following the
// Azure AI Landing Zones pattern from CHANGELOG v0.1.5.
//
// The AVM pattern (br/public:avm/ptn/ai-ml/ai-foundry) has a race condition when
// using network injection (agent subnet) - it expects Azure to auto-create the
// account capability host, but this doesn't always happen.
//
// This module explicitly creates both account and project capability hosts with
// proper ordering and wait logic.
//
// Reference: https://github.com/Azure/AI-Landing-Zones/blob/main/bicep/CHANGELOG.md#0115
// ==============================================================================

@description('Required. Name of the AI Foundry (Cognitive Services) account.')
param accountName string

@description('Required. Name of the AI Foundry project.')
param projectName string

@description('Required. Resource group location.')
param location string = resourceGroup().location

@description('Required. Name of the Cosmos DB connection in the project.')
param cosmosDbConnectionName string

@description('Required. Name of the Azure Storage connection in the project.')
param storageConnectionName string

@description('Required. Name of the AI Search connection in the project.')
param aiSearchConnectionName string

@description('Optional. How long to wait (in seconds) before creating the project capability host. Default: 300 seconds (5 minutes).')
param capabilityHostWaitSeconds int = 300

@description('Optional. Whether to enable the delay script before project capability host creation.')
param enableCapabilityHostDelayScript bool = true

@description('Optional. Name of the existing storage account to use for deployment scripts. Required when enableCapabilityHostDelayScript is true.')
param storageAccountName string = ''

@description('Optional. Name for the account-level capability host. When skipAccountCapabilityHost is true, this should match the existing host name.')
param accountCapabilityHostName string = 'caphostacc'

@description('Optional. Name for the project-level capability host. Default: caphostproj.')
param projectCapabilityHostName string = 'caphostproj'

@description('Optional. Resource ID of the agent subnet for VNet injection. When specified, capability hosts will use this subnet for network connectivity, enabling access to private resources like Cosmos DB.')
param agentSubnetResourceId string = ''

@description('Optional. Skip account capability host creation if Azure auto-created one. Set to true when capability host already exists (e.g., Azure auto-creates one named <account>@aml_aiagentservice). Default: false.')
param skipAccountCapabilityHost bool = false

@description('Optional. Skip project capability host creation if it already exists. Capability hosts are immutable and cannot be updated once deployed. Set to true on re-runs when the project capability host already exists to avoid deployment failures. Default: false.')
param skipProjectCapabilityHost bool = false

@description('Optional. Name of the existing project capability host to reference when skipProjectCapabilityHost is true. Default: caphostproj.')
param existingProjectCapabilityHostName string = 'caphostproj'

// ==============================================================================
// Variables
// ==============================================================================

// Determine if we can deploy the wait script (requires storage account for managed identity auth)
var canDeployWaitScript = !skipAccountCapabilityHost && enableCapabilityHostDelayScript && capabilityHostWaitSeconds > 0 && !empty(storageAccountName)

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

// Reference existing account capability host when skipping creation
// This is used for dependency ordering of the project capability host
resource existingAccountCapabilityHost 'Microsoft.CognitiveServices/accounts/capabilityHosts@2025-04-01-preview' existing = if (skipAccountCapabilityHost) {
  name: accountCapabilityHostName
  parent: foundryAccount
}

// Reference existing project capability host when skipping creation
// Capability hosts are immutable - referencing the existing one avoids PUT on an immutable resource
resource existingProjectCapabilityHost 'Microsoft.CognitiveServices/accounts/projects/capabilityHosts@2025-04-01-preview' existing = if (skipProjectCapabilityHost) {
  name: existingProjectCapabilityHostName
  parent: foundryProject
}

// Reference existing storage account for deployment script (Phase 1 storage)
resource existingStorageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' existing = if (canDeployWaitScript) {
  name: storageAccountName
}

// ==============================================================================
// Account Capability Host
// ==============================================================================
// Creates the account-level capability host required for Agent Service.
// This must exist before the project capability host can be created.
// When agentSubnetResourceId is provided, the capability host uses VNet injection
// to enable access to private resources (Cosmos DB, Storage, AI Search).
// Note: Only account-level capability hosts support customerSubnet; project-level
// capability hosts inherit the network configuration from their parent account.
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
// Wait Script Infrastructure (Managed Identity for Enterprise Policy Compliance)
// ==============================================================================
// Enterprise Azure subscriptions often block shared key access on storage accounts.
// Microsoft.Resources/deploymentScripts requires storage, so we use:
// 1. A user-assigned managed identity for the deployment script
// 2. RBAC assignment on the existing Phase 1 storage account
// 3. Configure the script to use managed identity authentication
//
// This avoids the "KeyBasedAuthenticationNotPermitted" error from enterprise policies.

// User-assigned managed identity for the deployment script
resource scriptIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = if (canDeployWaitScript) {
  name: 'id-${projectName}-caphost-script'
  location: location
}

// RBAC: Storage Blob Data Contributor for the script identity on the storage account
// Required for deployment scripts to store script files and logs
resource storageBlobRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (canDeployWaitScript) {
  name: guid(existingStorageAccount.id, scriptIdentity.id, 'Storage Blob Data Contributor')
  scope: existingStorageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe') // Storage Blob Data Contributor
    // Non-null assertion safe: scriptIdentity deploys under same condition (canDeployWaitScript)
    principalId: scriptIdentity!.properties.principalId
    principalType: 'ServicePrincipal'
  }
}

// ==============================================================================
// Wait Script (Best-effort mitigation for transient race conditions)
// ==============================================================================
// The account capability host may take time to fully provision even after ARM
// reports "Succeeded". This script adds a delay before project capability host
// creation to improve reliability.
//
// Uses managed identity + existing storage account to comply with enterprise
// policies that block shared key access on storage accounts.

resource waitForAccountCapabilityHost 'Microsoft.Resources/deploymentScripts@2023-08-01' = if (canDeployWaitScript) {
  name: '${projectName}-wait-capabilityhost'
  location: location
  kind: 'AzurePowerShell'
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${scriptIdentity.id}': {}
    }
  }
  dependsOn: [
    accountCapabilityHost
    storageBlobRoleAssignment // Wait for RBAC to propagate
  ]
  properties: {
    azPowerShellVersion: '11.0'
    scriptContent: '''
      param (
        [int]$WaitSeconds
      )
      Write-Host "Waiting $WaitSeconds seconds for account capability host to be fully ready..."
      Start-Sleep -Seconds $WaitSeconds
      Write-Host "Wait complete. Proceeding with project capability host creation."
    '''
    arguments: '-WaitSeconds ${capabilityHostWaitSeconds}'
    forceUpdateTag: guid(projectCapabilityHostName, string(capabilityHostWaitSeconds))
    timeout: 'PT30M'
    cleanupPreference: 'OnSuccess'
    retentionInterval: 'P1D'
    storageAccountSettings: {
      storageAccountName: storageAccountName
    }
  }
}

// ==============================================================================
// Project Capability Host
// ==============================================================================
// Creates the project-level capability host that enables Agent Service features.
// This depends on the account capability host being ready (either created by this
// module or referenced as existing when skipAccountCapabilityHost=true).
// Note: Project capability hosts do NOT support customerSubnet - VNet injection
// is configured only on the account-level capability host. The project inherits
// the network configuration from its parent account.
//
// SKIP LOGIC: Capability hosts are IMMUTABLE — they cannot be updated once deployed.
// ARM will reject PUT on an existing capability host. On re-runs where capability
// hosts already exist, set skipProjectCapabilityHost=true to avoid failures.

resource projectCapabilityHost 'Microsoft.CognitiveServices/accounts/projects/capabilityHosts@2025-04-01-preview' = if (!skipProjectCapabilityHost) {
  name: projectCapabilityHostName
  parent: foundryProject
  // Dependency: Use existing host reference when skipping, otherwise depend on created host
  dependsOn: skipAccountCapabilityHost ? [
    existingAccountCapabilityHost
  ] : [
    accountCapabilityHost
    waitForAccountCapabilityHost
  ]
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

@description('The resource ID of the account capability host.')
output accountCapabilityHostId string = skipAccountCapabilityHost ? existingAccountCapabilityHost.id : accountCapabilityHost.id

@description('The name of the account capability host.')
output accountCapabilityHostName string = skipAccountCapabilityHost ? existingAccountCapabilityHost.name : accountCapabilityHost.name

@description('The resource ID of the project capability host.')
output projectCapabilityHostId string = skipProjectCapabilityHost ? existingProjectCapabilityHost.id : projectCapabilityHost.id

@description('The name of the project capability host.')
output projectCapabilityHostName string = skipProjectCapabilityHost ? existingProjectCapabilityHost.name : projectCapabilityHost.name
