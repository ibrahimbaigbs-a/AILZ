location                   = "eastus"
resource_group_name        = "rg-ai-lz-dev"
enable_telemetry           = false
flag_platform_landing_zone = true

# Microsoft Defender for Cloud - Security Configuration
enable_defender_for_cloud      = true # Enable Microsoft Defender for AI, Storage, and Container Registry vulnerability scanning
enable_defender_for_key_vault  = true # Enable Microsoft Defender for Key Vault threat detection
enable_defender_for_containers = true # Enable Microsoft Defender for Containers (ACR image vulnerability scanning with CVE detection)

vnet_definition = {
  address_space = "10.200.0.0/16"
}

app_gateway_definition = {
  deploy                = false
  backend_address_pools = {}
  backend_http_settings = {}
  frontend_ports        = {}
  http_listeners        = {}
  request_routing_rules = {}
}

apim_definition = {
  deploy          = false
  publisher_email = "DoNotReply@exampleEmail.com"
  publisher_name  = "Azure API Management"
}

bastion_definition = {
  deploy = false
}

buildvm_definition = {
  deploy = false
}

jumpvm_definition = {
  deploy = false
}

container_app_environment_definition = {
  deploy = false
}

genai_app_configuration_definition = {
  deploy = false
}

genai_container_registry_definition = {
  deploy = false
}

bot_service_definition = {
  deploy = false
}

genai_cosmosdb_definition = {
  deploy = false
}

genai_storage_account_definition = {
  deploy = false
}

ks_ai_search_definition = {
  deploy = false
}

ks_bing_grounding_definition = {
  deploy = false
}
