# Test environment configuration

project_name             = "hello-world-agent"
environment              = "test"
location                 = "westus2"
resource_group_name      = "rg-hello-world-agent-test"
security_group_object_id = "YOUR_SECURITY_GROUP_OBJECT_ID" # Replace with actual GUID

# Cosmos DB configuration
existing_cosmos_db_account_name    = "" # Leave empty to use existing in RG or create new
existing_cosmos_db_resource_group  = ""

# Storage configuration
storage_sku                = "Standard_LRS"
storage_access_tier        = "Hot"
storage_minimum_tls_version = "TLS1_2"

# Cosmos DB settings
cosmos_partition_key_path = "/conversationId"
cosmos_throughput         = 400

# Tags
tags = {
  Environment = "test"
  Project     = "hello-world-agent"
  ManagedBy   = "Terraform"
  Owner       = "QA Team"
}
