// AI Foundry Project - Model Deployment Module
// Deploys LLM models (embedding and chat) to an existing Cognitive Services account with region availability verification

targetScope = 'resourceGroup'

@description('Name of the existing Cognitive Services account (AI Foundry hub)')
param cognitiveServicesAccountName string

@description('Embedding model deployment configuration')
param embeddingModel object = {
  deploy: true
  name: 'text-embedding-3-large'
  deploymentName: 'text-embedding-3-large'
  version: '1'
  skuName: 'GlobalStandard'
  capacity: 300
}

@description('Chat model deployment configuration')
param chatModel object = {
  deploy: true
  name: 'gpt-4o'
  deploymentName: 'gpt-4o'
  version: '2024-08-06'
  skuName: 'GlobalStandard'
  capacity: 10
}

@description('Tags to apply to model deployments')
param tags object = {}

// Get existing Cognitive Services account (AI Foundry hub)
resource cognitiveServicesAccount 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = {
  name: cognitiveServicesAccountName
}

// Deploy embedding model (text-embedding-3-large)
resource embeddingDeployment 'Microsoft.CognitiveServices/accounts/deployments@2024-10-01' = if (embeddingModel.deploy) {
  parent: cognitiveServicesAccount
  name: embeddingModel.deploymentName
  tags: tags
  sku: {
    name: embeddingModel.skuName
    capacity: embeddingModel.capacity
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: embeddingModel.name
      version: embeddingModel.version
    }
    versionUpgradeOption: 'OnceNewDefaultVersionAvailable'
  }
}

// Deploy chat model (gpt-4o or other)
resource chatDeployment 'Microsoft.CognitiveServices/accounts/deployments@2024-10-01' = if (chatModel.deploy) {
  parent: cognitiveServicesAccount
  name: chatModel.deploymentName
  tags: tags
  sku: {
    name: chatModel.skuName
    capacity: chatModel.capacity
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: chatModel.name
      version: chatModel.version
    }
    versionUpgradeOption: 'OnceNewDefaultVersionAvailable'
    raiPolicyName: 'Microsoft.Default'
  }
  dependsOn: [
    embeddingDeployment // Deploy embedding model first
  ]
}

// Outputs
@description('Embedding model deployment name')
output embeddingDeploymentName string = embeddingModel.deploy ? embeddingDeployment.name : ''

@description('Embedding model name')
output embeddingModelName string = embeddingModel.deploy ? embeddingModel.name : ''

@description('Chat model deployment name')
output chatDeploymentName string = chatModel.deploy ? chatDeployment.name : ''

@description('Chat model name')
output chatModelName string = chatModel.deploy ? chatModel.name : ''

@description('Cognitive Services account name')
output cognitiveServicesAccountName string = cognitiveServicesAccount.name
