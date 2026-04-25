output "resource_id" {
  description = "Resource ID of the Power Platform enterprise policy."
  value       = azapi_resource.enterprise_policy.id
}

output "name" {
  description = "Name of the Power Platform enterprise policy."
  value       = azapi_resource.enterprise_policy.name
}

output "location" {
  description = "Azure region where the enterprise policy is deployed."
  value       = azapi_resource.enterprise_policy.location
}

output "principal_id" {
  description = "Principal ID of the system-assigned identity when enabled."
  value       = try(azapi_resource.enterprise_policy.output.identity.systemAssignedIdentityPrincipalId, "")
}
