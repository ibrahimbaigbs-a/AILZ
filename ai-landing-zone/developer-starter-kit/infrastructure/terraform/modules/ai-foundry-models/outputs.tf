# Output Values for AI Foundry Model Deployment Module

output "embedding_deployment_name" {
  description = "Embedding model deployment name"
  value       = var.embedding_model.deploy && length(azurerm_cognitive_deployment.embedding) > 0 ? azurerm_cognitive_deployment.embedding[0].name : ""
}

output "embedding_model_name" {
  description = "Embedding model name"
  value       = var.embedding_model.deploy ? var.embedding_model.name : ""
}

output "chat_deployment_name" {
  description = "Chat model deployment name"
  value       = var.chat_model.deploy && length(azurerm_cognitive_deployment.chat) > 0 ? azurerm_cognitive_deployment.chat[0].name : ""
}

output "chat_model_name" {
  description = "Chat model name"
  value       = var.chat_model.deploy ? var.chat_model.name : ""
}

output "cognitive_services_account_name" {
  description = "Cognitive Services account name"
  value       = data.azurerm_cognitive_account.ai_foundry.name
}

output "cognitive_services_account_id" {
  description = "Cognitive Services account ID"
  value       = data.azurerm_cognitive_account.ai_foundry.id
}

output "models_deployed" {
  description = "Indicates which models were deployed (embedding, chat, or both)"
  value = join(",", compact([
    var.embedding_model.deploy ? "embedding" : "",
    var.chat_model.deploy ? "chat" : ""
  ]))
}
