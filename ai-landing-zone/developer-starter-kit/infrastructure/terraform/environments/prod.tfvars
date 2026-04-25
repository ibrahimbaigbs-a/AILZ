# Production environment configuration

project_name             = "hello-world-agent"
environment              = "prod"
location                 = "eastus2"
resource_group_name      = "rg-hello-world-agent-prod"
security_group_object_id = "YOUR_SECURITY_GROUP_OBJECT_ID" # Replace with actual GUID

# Cosmos DB configuration
existing_cosmos_db_account_name    = "YOUR_COSMOS_DB_ACCOUNT_NAME" # Use shared Cosmos DB account
existing_cosmos_db_resource_group  = "YOUR_COSMOS_DB_RESOURCE_GROUP"

# Storage configuration
storage_sku                = "Standard_GRS" # Geo-redundant for production
storage_access_tier        = "Hot"
storage_minimum_tls_version = "TLS1_2"

# Cosmos DB settings
cosmos_partition_key_path = "/conversationId"
cosmos_throughput         = 1000 # Higher throughput for production

# Tags
tags = {
  Environment = "prod"
  Project     = "hello-world-agent"
  ManagedBy   = "Terraform"
  Owner       = "Operations Team"
  CostCenter  = "Engineering"
  Compliance  = "Required"
}
