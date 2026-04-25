output "resource_id" {
  description = "Resource ID of the Microsoft Fabric capacity."
  value       = azapi_resource.fabric_capacity.id
}

output "name" {
  description = "Name of the Microsoft Fabric capacity."
  value       = azapi_resource.fabric_capacity.name
}

output "location" {
  description = "Azure region where the Fabric capacity is deployed."
  value       = azapi_resource.fabric_capacity.location
}

output "sku" {
  description = "SKU configuration applied to the Fabric capacity."
  value = {
    name = var.sku.name
    tier = local.sku_tier
  }
}
