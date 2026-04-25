// AI Foundry User RBAC Role Assignments Module
// This module deploys RBAC role assignments for security groups to access Azure AI Foundry
//
// PURPOSE: Grant security group members the ability to:
//   - Access AI Foundry Agents portal and create/manage agents
//   - Use Chat, Completions, and DALL-E playground experiences
//   - Make inference API calls with Microsoft Entra ID
//   - View deployed models and model deployments
//
// ROLES ASSIGNED:
//   - Cognitive Services OpenAI User (5e0bd9bd-7b93-4f28-af87-19fc36ad61bd)
//     Allows data plane access: inference, chat, agents, playgrounds
//
// SCOPE: AI Foundry account (Microsoft.CognitiveServices/accounts)
//
// GUID PATTERN: guid(principalId, roleDefinitionId, resourceId)
// This ensures role assignments are idempotent across deployments.

targetScope = 'resourceGroup'

@description('Required. Security Group Object IDs to grant AI Foundry access.')
param securityGroupObjectIds array = []

@description('Required. AI Foundry account resource ID.')
param aiFoundryResourceId string

@description('Optional. Flag to control RBAC deployment. Default is true.')
param deployRbac bool = true

// ============================================================================
// ROLE DEFINITION REFERENCES
// ============================================================================

// Cognitive Services OpenAI User
// Allows: inference API calls, chat/completions playground, agents, view models
// Does NOT allow: create/edit deployments, fine-tuning, regenerate keys
resource cognitiveServicesOpenAIUserRole 'Microsoft.Authorization/roleDefinitions@2022-04-01' existing = {
  name: '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd' // Cognitive Services OpenAI User
  scope: subscription()
}

// ============================================================================
// EXISTING RESOURCES
// ============================================================================

resource aiFoundry 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = {
  name: last(split(aiFoundryResourceId, '/'))
}

// ============================================================================
// SECURITY GROUP -> AI FOUNDRY (Cognitive Services OpenAI User)
// ============================================================================
// Grant each security group the ability to use AI Foundry for inference and agent creation.
// This role is required for users to access the Agents portal and create agents.

resource securityGroupToAiFoundryUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for (objectId, index) in securityGroupObjectIds: if (deployRbac && !empty(objectId) && !empty(aiFoundryResourceId)) {
    name: guid(objectId, cognitiveServicesOpenAIUserRole.id, aiFoundry.id)
    scope: aiFoundry
    properties: {
      roleDefinitionId: cognitiveServicesOpenAIUserRole.id
      principalId: objectId
      principalType: 'Group'
      description: 'Grants security group members access to AI Foundry for inference, chat, and agent creation.'
    }
  }
]

// ============================================================================
// OUTPUTS
// ============================================================================

@description('Number of role assignments created for security groups.')
output roleAssignmentCount int = deployRbac && !empty(securityGroupObjectIds) ? length(securityGroupObjectIds) : 0

@description('Role assignments created for Cognitive Services OpenAI User.')
output roleAssignmentIds array = [
  for (objectId, index) in securityGroupObjectIds: deployRbac && !empty(objectId) && !empty(aiFoundryResourceId)
    ? securityGroupToAiFoundryUser[index].id
    : ''
]
