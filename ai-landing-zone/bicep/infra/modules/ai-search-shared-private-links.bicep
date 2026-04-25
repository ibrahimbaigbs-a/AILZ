@description('Required. Name of the Azure AI Search service that will own the shared private link resources.')
param searchServiceName string

@description('Required. Resource ID of the target Storage Account to link (groupId: blob).')
param storageAccountResourceId string

@description('Required. Resource ID of the target AI Foundry / OpenAI account to link (groupId: openai_account).')
param openAiAccountResourceId string

var storageTargetReady = !empty(storageAccountResourceId)
var openAiTargetReady = !empty(openAiAccountResourceId)

resource searchService 'Microsoft.Search/searchServices@2023-11-01' existing = {
  name: searchServiceName
}

var storageSplName = 'spl-blob-${substring(uniqueString(searchServiceName, storageAccountResourceId), 0, 6)}'
var openAiSplName = 'spl-openai-${substring(uniqueString(searchServiceName, openAiAccountResourceId), 0, 6)}'

resource sharedPrivateLinkStorage 'Microsoft.Search/searchServices/sharedPrivateLinkResources@2025-05-01' = if (storageTargetReady) {
  parent: searchService
  name: storageSplName
  properties: {
    privateLinkResourceId: storageAccountResourceId
    groupId: 'blob'
    requestMessage: 'AI Landing Zone: allow Azure AI Search access to Storage Blob via shared private link.'
  }
}

resource sharedPrivateLinkOpenAi 'Microsoft.Search/searchServices/sharedPrivateLinkResources@2025-05-01' = if (openAiTargetReady) {
  parent: searchService
  name: openAiSplName
  properties: {
    privateLinkResourceId: openAiAccountResourceId
    groupId: 'openai_account'
    requestMessage: 'AI Landing Zone: allow Azure AI Search access to AI Foundry OpenAI account via shared private link.'
  }
}
