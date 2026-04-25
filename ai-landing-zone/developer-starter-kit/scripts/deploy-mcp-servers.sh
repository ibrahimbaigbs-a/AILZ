#!/bin/bash
# MCP Server Deployment Orchestrator
# Deploys selected MCP servers to Azure Container Apps based on comma-separated input

set -e

# ========================================
# Configuration
# ========================================

MCP_SERVERS_INPUT="${1:-}"
PROJECT_NAME="${2:-}"
ENVIRONMENT="${3:-dev}"
RESOURCE_GROUP="${4:-}"
LOCATION="${5:-eastus}"
CONTAINER_APPS_ENV_ID="${6:-}"
ACR_LOGIN_SERVER="${7:-}"
APP_INSIGHTS_CONN_STRING="${8:-}"
KEY_VAULT_NAME="${9:-}"
GITHUB_PAT="${10:-}"
AZURE_DEVOPS_PAT="${11:-}"

# Deployment tracking
declare -a DEPLOYED_SERVERS=()
declare -a FAILED_SERVERS=()
declare -A FAILURE_REASONS=()
declare -A SERVER_URLS=()

# Retry configuration (exponential backoff: 5s, 15s, 45s)
MAX_DEPLOYMENT_RETRIES=3
INITIAL_RETRY_DELAY=5

# PERFORMANCE TUNING: Shared MCP Server Resource Allocation
# Since MCP servers are now shared across projects, increase resources to handle aggregate load
MCP_CPU_CORES="${MCP_CPU_CORES:-1.0}"          # Default 1.0 cores (2x higher than before)
MCP_MEMORY_GB="${MCP_MEMORY_GB:-2.0Gi}"        # Default 2.0GB (2x higher than before)
MCP_MIN_REPLICAS="${MCP_MIN_REPLICAS:-2}"      # Default 2 replicas (high availability)
MCP_MAX_REPLICAS="${MCP_MAX_REPLICAS:-10}"     # Default 10 replicas (scale for aggregate demand)
MCP_SCALE_RULE="${MCP_SCALE_RULE:-http}"       # Default http-based scaling
MCP_CONCURRENT_REQUESTS="${MCP_CONCURRENT_REQUESTS:-50}"  # Concurrent requests per replica

# DEPLOYMENT MODE: Choose between shared and dedicated MCP servers
# - "shared": One MCP server per environment (cost-optimized, suitable for 1-20 projects)
# - "dedicated": One MCP server per project (performance-optimized, suitable for 20+ projects or critical workloads)
MCP_DEPLOYMENT_MODE="${MCP_DEPLOYMENT_MODE:-shared}"  # Default: shared (cost-optimized)

# MCP Server Secret Mapping (server-name => secret-name in Key Vault)
declare -A MCP_SERVER_SECRETS=(
  ["github"]="github-pat"
  ["azure-devops"]="azure-devops-pat"
)

# Supported MCP servers with their configurations
# Format: "server-name" => "type:source"
# Types:
#   - official-docker: Use official Docker image (docker pull)
#   - build: Build from local Dockerfile
declare -A MCP_SERVER_CONFIG=(
  # Official Microsoft/Community MCP Servers (use official Docker images)
  ["azure"]="official-docker:ghcr.io/azure/azure-mcp-server"
  ["azure-devops"]="official-docker:ghcr.io/mcaps-microsoft/mcp-azure-devops"
  ["github"]="official-docker:ghcr.io/github/github-mcp-server"
  ["microsoft-learn-docs"]="official-docker:ghcr.io/mcaps-microsoft/mcp-microsoft-learn-docs"
  
  # Azure Pricing MCP (build from developer-starter-kit)
  ["azure-pricing"]="build:developer-starter-kit/mcp-servers/azure-pricing:mcp-azure-pricing"
  
  # MCP Tier 2 Servers (Medium Priority - Implemented)
  ["markitdown"]="build:developer-starter-kit/mcp-servers/markitdown:mcp-markitdown"
  ["playwright"]="build:developer-starter-kit/mcp-servers/playwright:mcp-playwright"
  ["sql-server"]="build:developer-starter-kit/mcp-servers/sql-server:mcp-sql-server"
  ["terraform"]="build:developer-starter-kit/mcp-servers/terraform:mcp-terraform"
  
  # MCP Tier 3 Servers (Future Enhancement - Not Yet Implemented)
  # ["azure-ai-foundry"]="build:developer-starter-kit/mcp-servers/azure-ai-foundry:mcp-azure-ai-foundry"
  # ["m365-agents-toolkit"]="build:developer-starter-kit/mcp-servers/m365-agents-toolkit:mcp-m365-agents-toolkit"
)

# ========================================
# Functions
# ========================================

log_info() {
  echo "ℹ️  [INFO] $1"
}

log_success() {
  echo "✅ [SUCCESS] $1"
}

log_error() {
  echo "❌ [ERROR] $1" >&2
}

log_warning() {
  echo "⚠️  [WARNING] $1"
}

log_retry() {
  echo "🔄 [RETRY] $1"
}

log_remediation() {
  echo "💡 [REMEDIATION] $1"
}

# Setup Key Vault for MCP secrets
setup_key_vault() {
  log_info "=========================================="
  log_info "Setting up Key Vault for MCP Secrets"
  log_info "=========================================="
  
  # Use provided Key Vault or create default name
  if [ -z "$KEY_VAULT_NAME" ]; then
    KEY_VAULT_NAME="kv-mcp-${PROJECT_NAME}-${ENVIRONMENT}"
    log_info "Using default Key Vault name: $KEY_VAULT_NAME"
  fi
  
  # Check if Key Vault exists
  if az keyvault show --name "$KEY_VAULT_NAME" --resource-group "$RESOURCE_GROUP" &>/dev/null; then
    log_success "Key Vault already exists: $KEY_VAULT_NAME"
  else
    log_info "Creating Key Vault: $KEY_VAULT_NAME"
    
    if ! az keyvault create \
      --name "$KEY_VAULT_NAME" \
      --resource-group "$RESOURCE_GROUP" \
      --location "$LOCATION" \
      --enable-rbac-authorization true \
      --output none 2>&1; then
      log_warning "Key Vault creation failed (may already exist in soft-deleted state)"
      
      # Try to recover if soft-deleted
      if az keyvault recover --name "$KEY_VAULT_NAME" --resource-group "$RESOURCE_GROUP" --output none 2>&1; then
        log_success "Key Vault recovered from soft-deleted state: $KEY_VAULT_NAME"
      else
        log_error "Failed to create or recover Key Vault: $KEY_VAULT_NAME"
        return 1
      fi
    else
      log_success "Key Vault created: $KEY_VAULT_NAME"
    fi
  fi
  
  return 0
}

# Store MCP secrets in Key Vault
store_mcp_secrets() {
  log_info "=========================================="
  log_info "Storing MCP Secrets in Key Vault"
  log_info "=========================================="
  
  local secrets_stored=0
  
  # Store GitHub PAT if provided
  if [ -n "$GITHUB_PAT" ] && [[ " ${SELECTED_SERVERS[@]} " =~ " github " ]]; then
    log_info "Storing GitHub PAT in Key Vault"
    
    if az keyvault secret set \
      --vault-name "$KEY_VAULT_NAME" \
      --name "github-pat" \
      --value "$GITHUB_PAT" \
      --output none 2>&1; then
      log_success "GitHub PAT stored successfully"
      secrets_stored=$((secrets_stored + 1))
    else
      log_error "Failed to store GitHub PAT in Key Vault"
      FAILURE_REASONS["github"]="Failed to store GitHub PAT in Key Vault"
      return 1
    fi
  fi
  
  # Store Azure DevOps PAT if provided
  if [ -n "$AZURE_DEVOPS_PAT" ] && [[ " ${SELECTED_SERVERS[@]} " =~ " azure-devops " ]]; then
    log_info "Storing Azure DevOps PAT in Key Vault"
    
    if az keyvault secret set \
      --vault-name "$KEY_VAULT_NAME" \
      --name "azure-devops-pat" \
      --value "$AZURE_DEVOPS_PAT" \
      --output none 2>&1; then
      log_success "Azure DevOps PAT stored successfully"
      secrets_stored=$((secrets_stored + 1))
    else
      log_error "Failed to store Azure DevOps PAT in Key Vault"
      FAILURE_REASONS["azure-devops"]="Failed to store Azure DevOps PAT in Key Vault"
      return 1
    fi
  fi
  
  if [ $secrets_stored -gt 0 ]; then
    log_success "Stored $secrets_stored secret(s) in Key Vault"
  else
    log_info "No secrets to store (or servers requiring secrets not selected)"
  fi
  
  return 0
}

# Grant Key Vault access to MCP server managed identity
grant_keyvault_access() {
  local server_name=$1
  # DYNAMIC NAMING: Use deployment mode to determine naming convention
  local container_app_name=$(get_container_app_name "$server_name")
  
  # Check if this server needs Key Vault access
  if [ -z "${MCP_SERVER_SECRETS[$server_name]}" ]; then
    log_info "Server $server_name does not require Key Vault access"
    return 0
  fi
  
  log_info "Granting Key Vault access to: $container_app_name"
  
  # Get managed identity principal ID
  local identity_id=$(az containerapp show \
    --name "$container_app_name" \
    --resource-group "$RESOURCE_GROUP" \
    --query "identity.principalId" \
    --output tsv 2>&1)
  
  if [ -z "$identity_id" ] || [ "$identity_id" == "null" ]; then
    log_error "Failed to retrieve managed identity for $container_app_name"
    return 1
  fi
  
  log_info "Managed identity ID: $identity_id"
  
  # Get Key Vault resource ID
  local kv_id=$(az keyvault show \
    --name "$KEY_VAULT_NAME" \
    --resource-group "$RESOURCE_GROUP" \
    --query "id" \
    --output tsv 2>&1)
  
  # Grant "Key Vault Secrets User" role
  log_info "Assigning 'Key Vault Secrets User' role"
  
  if az role assignment create \
    --assignee "$identity_id" \
    --role "Key Vault Secrets User" \
    --scope "$kv_id" \
    --output none 2>&1; then
    log_success "Key Vault access granted to $container_app_name"
    return 0
  else
    # Check if assignment already exists
    if az role assignment list \
      --assignee "$identity_id" \
      --scope "$kv_id" \
      --query "[?roleDefinitionName=='Key Vault Secrets User']" \
      --output tsv 2>&1 | grep -q "Key Vault Secrets User"; then
      log_info "Role assignment already exists for $container_app_name"
      return 0
    else
      log_error "Failed to grant Key Vault access to $container_app_name"
      return 1
    fi
  fi
}

# Validate inputs
validate_inputs() {
  if [ -z "$MCP_SERVERS_INPUT" ]; then
    log_error "MCP servers input is required (comma-separated list)"
    exit 1
  fi
  
  if [ -z "$PROJECT_NAME" ]; then
    log_error "Project name is required"
    exit 1
  fi
  
  if [ -z "$RESOURCE_GROUP" ]; then
    log_error "Resource group name is required"
    exit 1
  fi
  
  if [ -z "$CONTAINER_APPS_ENV_ID" ]; then
    log_error "Container Apps Environment ID is required"
    exit 1
  fi
  
  if [ -z "$ACR_LOGIN_SERVER" ]; then
    log_error "ACR login server is required"
    exit 1
  fi
  
  log_success "Input validation passed"
}

# Parse comma-separated MCP servers
parse_mcp_servers() {
  IFS=',' read -ra SELECTED_SERVERS <<< "$MCP_SERVERS_INPUT"
  
  log_info "Selected MCP servers: ${SELECTED_SERVERS[*]}"
  
  # Validate each server is supported
  for server in "${SELECTED_SERVERS[@]}"; do
    server=$(echo "$server" | xargs) # Trim whitespace
    if [ -z "${MCP_SERVER_CONFIG[$server]}" ]; then
      log_error "Unsupported MCP server: $server"
      log_info "Supported servers: ${!MCP_SERVER_CONFIG[@]}"
      exit 1
    fi
  done
  
  log_success "All selected servers are supported"
}

# Check if Docker image exists in ACR or pull from official registry
ensure_docker_image() {
  local server_name=$1
  local config=$2
  local deployment_type=$(echo "$config" | cut -d':' -f1)
  
  case "$deployment_type" in
    "official-docker")
      # Official Docker image - pull from registry
      local official_image=$(echo "$config" | cut -d':' -f2-) # Handle multi-colon image names
      log_info "Using official Docker image: $official_image"
      
      # Pull official image
      log_info "Pulling official Docker image: $official_image:latest"
      if ! docker pull "$official_image:latest"; then
        log_error "Failed to pull official Docker image: $official_image:latest"
        return 1
      fi
      
      # Tag for ACR
      local acr_image_name="mcp-$server_name"
      log_info "Tagging for ACR: $ACR_LOGIN_SERVER/$acr_image_name:latest"
      docker tag "$official_image:latest" "$ACR_LOGIN_SERVER/$acr_image_name:latest"
      
      # Push to ACR
      log_info "Pushing to ACR: $acr_image_name:latest"
      if ! docker push "$ACR_LOGIN_SERVER/$acr_image_name:latest"; then
        log_error "Failed to push Docker image to ACR: $acr_image_name:latest"
        return 1
      fi
      
      log_success "Official Docker image deployed to ACR: $acr_image_name:latest"
      echo "$acr_image_name" # Return image name for container app creation
      return 0
      ;;
    
    "build")
      # Build from local Dockerfile
      local image_path=$(echo "$config" | cut -d':' -f2)
      local image_name=$(echo "$config" | cut -d':' -f3)
      
      log_info "Building Docker image from: $image_path"
      
      # Check if image exists in ACR (idempotent check)
      if az acr repository show --name "$(echo "$ACR_LOGIN_SERVER" | cut -d'.' -f1)" --image "$image_name:latest" &>/dev/null; then
        log_success "Docker image already exists in ACR: $image_name:latest"
        echo "$image_name" # Return image name
        return 0
      fi
      
      # Check if Dockerfile exists
      if [ ! -f "$image_path/Dockerfile" ]; then
        log_error "Dockerfile not found at: $image_path/Dockerfile"
        return 1
      fi
      
      # Build Docker image
      log_info "Building Docker image: $image_path"
      if ! docker build -t "$ACR_LOGIN_SERVER/$image_name:latest" -f "$image_path/Dockerfile" "$image_path"; then
        log_error "Failed to build Docker image from: $image_path"
        return 1
      fi
      
      # Push to ACR
      log_info "Pushing Docker image to ACR: $image_name:latest"
      if ! docker push "$ACR_LOGIN_SERVER/$image_name:latest"; then
        log_error "Failed to push Docker image to ACR: $image_name:latest"
        return 1
      fi
      
      log_success "Docker image built and pushed: $image_name:latest"
      echo "$image_name" # Return image name
      return 0
      ;;
    
    *)
      log_error "Unknown deployment type: $deployment_type"
      return 1
      ;;
  esac
}

# Rollback failed MCP server deployment
rollback_mcp_server() {
  local server_name=$1
  # DYNAMIC NAMING: Use deployment mode to determine naming convention
  local container_app_name=$(get_container_app_name "$server_name")
  
  log_warning "Rolling back failed deployment: $container_app_name"
  
  # Check if Container App exists
  if az containerapp show --name "$container_app_name" --resource-group "$RESOURCE_GROUP" &>/dev/null; then
    log_info "Removing partially deployed Container App: $container_app_name"
    
    if az containerapp delete \
      --name "$container_app_name" \
      --resource-group "$RESOURCE_GROUP" \
      --yes \
      --output none 2>/dev/null; then
      log_success "Rollback completed: $container_app_name removed"
      return 0
    else
      log_error "Rollback failed: Could not remove $container_app_name"
      log_remediation "Manually delete Container App: az containerapp delete --name $container_app_name --resource-group $RESOURCE_GROUP --yes"
      return 1
    fi
  else
    log_info "No Container App to rollback: $container_app_name"
    return 0
  fi
}

# Deploy MCP server to Azure Container Apps with retry logic
deploy_mcp_server_with_retry() {
  local server_name=$1
  local attempt=1
  local retry_delay=$INITIAL_RETRY_DELAY
  
  while [ $attempt -le $MAX_DEPLOYMENT_RETRIES ]; do
    log_info "Deployment attempt $attempt/$MAX_DEPLOYMENT_RETRIES for: $server_name"
    
    if deploy_mcp_server "$server_name"; then
      log_success "Deployment succeeded on attempt $attempt: $server_name"
      return 0
    fi
    
    if [ $attempt -lt $MAX_DEPLOYMENT_RETRIES ]; then
      log_retry "Deployment failed, retrying in ${retry_delay}s (attempt $attempt/$MAX_DEPLOYMENT_RETRIES)"
      sleep $retry_delay
      retry_delay=$((retry_delay * 3))  # Exponential backoff: 5s, 15s, 45s
      attempt=$((attempt + 1))
    else
      log_error "Deployment failed after $MAX_DEPLOYMENT_RETRIES attempts: $server_name"
      
      # Attempt rollback
      log_info "Initiating rollback for: $server_name"
      rollback_mcp_server "$server_name"
      
      return 1
    fi
  done
  
  return 1
}

# Deploy MCP server to Azure Container Apps (single attempt)
deploy_mcp_server() {
  local server_name=$1
  local config=${MCP_SERVER_CONFIG[$server_name]}
  # DYNAMIC NAMING: Use deployment mode to determine naming convention
  local container_app_name=$(get_container_app_name "$server_name")
  
  local deployment_mode_display=$([ "$MCP_DEPLOYMENT_MODE" == "dedicated" ] && echo "DEDICATED (per-project)" || echo "SHARED (cost-optimized)")
  
  log_info "=========================================="
  log_info "Deploying MCP Server: $server_name ($deployment_mode_display)"
  log_info "=========================================="
  log_info "Container App Name: $container_app_name"
  log_info "Deployment Mode: $MCP_DEPLOYMENT_MODE"
  log_info "Resource Allocation: CPU=$MCP_CPU_CORES, Memory=$MCP_MEMORY_GB"
  log_info "Scaling: Min=$MCP_MIN_REPLICAS, Max=$MCP_MAX_REPLICAS replicas"
  log_info "Performance: $MCP_CONCURRENT_REQUESTS concurrent requests per replica"
  log_info "Resource Allocation: CPU=$MCP_CPU_CORES, Memory=$MCP_MEMORY_GB"
  log_info "Scaling: Min=$MCP_MIN_REPLICAS, Max=$MCP_MAX_REPLICAS replicas (aggregate demand)"
  log_info "Performance: $MCP_CONCURRENT_REQUESTS concurrent requests per replica"
  
  # Ensure Docker image exists and get image name
  local image_name
  if ! image_name=$(ensure_docker_image "$server_name" "$config"); then
    log_error "Failed to ensure Docker image for $server_name"
    FAILURE_REASONS["$server_name"]="Docker image build/pull failed"
    log_remediation "Check Docker image availability: docker pull <image-name> OR verify Dockerfile exists"
    log_remediation "Verify ACR authentication: az acr login --name <acr-name>"
    return 1
  fi
  
  log_info "Using image: $ACR_LOGIN_SERVER/$image_name:latest"
  
  # Check if Container App already exists (idempotent deployment)
  if az containerapp show --name "$container_app_name" --resource-group "$RESOURCE_GROUP" &>/dev/null; then
    if [ "$MCP_DEPLOYMENT_MODE" == "shared" ]; then
      log_success "Shared MCP server already exists (deployed by another project): $container_app_name"
      log_info "Reusing existing MCP server to reduce costs and avoid duplication"
    else
      log_success "Dedicated MCP server already exists: $container_app_name"
      log_info "Updating existing dedicated MCP server for this project"
    fi
    
    # Update existing Container App (including scaling configuration)
    if ! az containerapp update \
      --name "$container_app_name" \
      --resource-group "$RESOURCE_GROUP" \
      --image "$ACR_LOGIN_SERVER/$image_name:latest" \
      --cpu $MCP_CPU_CORES \
      --memory $MCP_MEMORY_GB \
      --min-replicas $MCP_MIN_REPLICAS \
      --max-replicas $MCP_MAX_REPLICAS \
      --scale-rule-name http-scale \
      --scale-rule-type http \
      --scale-rule-http-concurrency $MCP_CONCURRENT_REQUESTS \
      --set-env-vars \
        "MCP_SERVER_NAME=$server_name" \
        "MCP_HOST=0.0.0.0" \
        "MCP_PORT=8080" \
        "ENVIRONMENT=$ENVIRONMENT" \
      --output none 2>&1; then
      log_error "Failed to update Container App: $container_app_name"
      FAILURE_REASONS["$server_name"]="Container App update failed"
      log_remediation "Check Container Apps Environment status: az containerapp env show --name <env-name> --resource-group $RESOURCE_GROUP"
      log_remediation "Verify image exists in ACR: az acr repository show --name <acr-name> --image $image_name:latest"
      return 1
    fi
    
    log_success "Container App updated: $container_app_name"
  else
    log_info "Creating new Container App: $container_app_name"
    
    # Create Container App with base configuration
    local create_cmd="az containerapp create \
      --name '$container_app_name' \
      --resource-group '$RESOURCE_GROUP' \
      --environment '$CONTAINER_APPS_ENV_ID' \
      --image '$ACR_LOGIN_SERVER/$image_name:latest' \
      --registry-server '$ACR_LOGIN_SERVER' \
      --registry-identity system \
      --cpu $MCP_CPU_CORES \
      --memory $MCP_MEMORY_GB \
      --min-replicas $MCP_MIN_REPLICAS \
      --max-replicas $MCP_MAX_REPLICAS \
      --target-port 8080 \
      --ingress internal \
      --scale-rule-name http-scale \
      --scale-rule-type http \
      --scale-rule-http-concurrency $MCP_CONCURRENT_REQUESTS \
      --env-vars \
        'MCP_SERVER_NAME=$server_name' \
        'MCP_HOST=0.0.0.0' \
        'MCP_PORT=8080' \
        'ENVIRONMENT=$ENVIRONMENT' \
      --system-assigned"
    
    # Add Key Vault configuration if available and server requires secrets
    if [ -n "$KEY_VAULT_NAME" ] && [ -n "${MCP_SERVER_SECRETS[$server_name]}" ]; then
      local secret_name="${MCP_SERVER_SECRETS[$server_name]}"
      create_cmd="$create_cmd \
        --env-vars \
          'KEY_VAULT_NAME=$KEY_VAULT_NAME' \
          'SECRET_NAME=$secret_name'"
      log_info "Configured Key Vault integration for secret: $secret_name"
    fi
    
    # Add Application Insights if provided
    if [ -n "$APP_INSIGHTS_CONN_STRING" ]; then
      create_cmd="$create_cmd --secrets 'app-insights-connection-string=$APP_INSIGHTS_CONN_STRING' \
        --env-vars 'APPLICATIONINSIGHTS_CONNECTION_STRING=secretref:app-insights-connection-string'"
    fi
    
    if ! eval "$create_cmd --output none" 2>&1; then
      log_error "Failed to create Container App: $container_app_name"
      FAILURE_REASONS["$server_name"]="Container App creation failed"
      log_remediation "Check Container Apps quota: az containerapp env show --name <env-name> --resource-group $RESOURCE_GROUP"
      log_remediation "Verify subscription limits: az vm list-usage --location $LOCATION"
      log_remediation "Check resource group exists: az group show --name $RESOURCE_GROUP"
      return 1
    fi
    
    log_success "Container App created: $container_app_name"
    
    # Grant Key Vault access if server requires secrets
    if [ -n "$KEY_VAULT_NAME" ] && [ -n "${MCP_SERVER_SECRETS[$server_name]}" ]; then
      log_info "Granting Key Vault access to managed identity"
      
      # Wait a few seconds for managed identity to be fully provisioned
      sleep 5
      
      if ! grant_keyvault_access "$server_name"; then
        log_warning "Failed to grant Key Vault access (will retry in health check phase)"
      fi
    fi
  fi
  
  # Get Container App FQDN
  local fqdn=$(az containerapp show \
    --name "$container_app_name" \
    --resource-group "$RESOURCE_GROUP" \
    --query "properties.configuration.ingress.fqdn" \
    --output tsv 2>&1)
  
  if [ -z "$fqdn" ] || [ "$fqdn" == "null" ]; then
    log_error "Failed to retrieve FQDN for Container App: $container_app_name"
    FAILURE_REASONS["$server_name"]="FQDN retrieval failed - Container App may not be provisioned correctly"
    log_remediation "Check Container App ingress configuration: az containerapp show --name $container_app_name --resource-group $RESOURCE_GROUP"
    log_remediation "Verify Container Apps Environment DNS: az containerapp env show --name <env-name> --resource-group $RESOURCE_GROUP"
    return 1
  fi
  
  local mcp_url="https://$fqdn"
  log_success "MCP Server URL: $mcp_url"
  
  # Store URL in tracking array
  SERVER_URLS["$server_name"]="$mcp_url"
  
  # Output for GitHub Actions
  echo "mcp_${server_name//-/_}_url=$mcp_url" >> "$GITHUB_OUTPUT" 2>/dev/null || true
    
  # Health check with retry
  log_info "Performing health check: $mcp_url/health"
  local max_health_retries=10
  local health_retry_count=0
  local health_retry_delay=5
  
  while [ $health_retry_count -lt $max_health_retries ]; do
    # Check if health endpoint responds with HTTP 200
    local http_code=$(curl -s -o /dev/null -w "%{http_code}" "$mcp_url/health" 2>/dev/null || echo "000")
    
    if [ "$http_code" == "200" ]; then
      log_success "Health check passed: $mcp_url/health (HTTP $http_code)"
      DEPLOYED_SERVERS+=("$server_name")
      return 0
    fi
    
    health_retry_count=$((health_retry_count + 1))
    if [ $health_retry_count -lt $max_health_retries ]; then
      log_retry "Health check failed (HTTP $http_code), retrying in ${health_retry_delay}s (attempt $health_retry_count/$max_health_retries)"
      sleep $health_retry_delay
      health_retry_delay=$((health_retry_delay * 2)) # Exponential backoff
    fi
  done
  
  log_error "Health check failed after $max_health_retries attempts: $mcp_url/health (HTTP $http_code)"
  FAILURE_REASONS["$server_name"]="Health check failed - Container App not responding (HTTP $http_code)"
  log_remediation "Check Container App logs: az containerapp logs show --name $container_app_name --resource-group $RESOURCE_GROUP --tail 50"
  log_remediation "Verify application is listening on port 8080: az containerapp exec --name $container_app_name --resource-group $RESOURCE_GROUP --command 'netstat -tlnp'"
  log_remediation "Check Container App revisions: az containerapp revision list --name $container_app_name --resource-group $RESOURCE_GROUP"
  return 1
}

# Generate MCP configuration files
generate_mcp_config() {
  log_info "========================================="
  log_info "Generating MCP Configuration Files"
  log_info "========================================="
  
  local config_dir="$PROJECT_NAME/config"
  mkdir -p "$config_dir"
  
  # Collect MCP server URLs from deployed Container Apps
  export AZURE_PRICING_MCP_URL=""
  export GITHUB_MCP_URL=""
  export AZURE_DEVOPS_MCP_URL=""
  export MICROSOFT_LEARN_DOCS_MCP_URL=""
  
  for server in "${SELECTED_SERVERS[@]}"; do
    server=$(echo "$server" | xargs)
    # SHARED NAMING: Use same convention to find shared MCP servers
    local container_app_name="mcp-$server-shared-$ENVIRONMENT"
    
    # Get FQDN from SHARED MCP server
    local fqdn=$(az containerapp show \
      --name "$container_app_name" \
      --resource-group "$RESOURCE_GROUP" \
      --query "properties.configuration.ingress.fqdn" \
      --output tsv 2>/dev/null || echo "")
    
    if [ -n "$fqdn" ]; then
      local server_url="https://$fqdn"
      
      # Map to environment variables for template substitution
      case "$server" in
        "azure-pricing")
          export AZURE_PRICING_MCP_URL="$server_url"
          ;;
        "github")
          export GITHUB_MCP_URL="$server_url"
          ;;
        "azure-devops")
          export AZURE_DEVOPS_MCP_URL="$server_url"
          ;;
        "microsoft-learn-docs")
          export MICROSOFT_LEARN_DOCS_MCP_URL="$server_url"
          ;;
      esac
      
      log_info "Collected URL for $server: $server_url"
    else
      log_warn "Could not retrieve FQDN for $server"
    fi
  done
  
  # Set Azure service integration variables (if available)
  export AI_FOUNDRY_PROJECT_NAME="${AI_FOUNDRY_PROJECT_NAME:-$PROJECT_NAME}"
  export AI_FOUNDRY_RESOURCE_GROUP="${AI_FOUNDRY_RESOURCE_GROUP:-$RESOURCE_GROUP}"
  
  # Call template-based configuration generator
  local generator_script="$SCRIPT_DIR/generate-mcp-config.sh"
  
  if [ -f "$generator_script" ]; then
    log_info "Using template-based configuration generator"
    
    "$generator_script" \
      --project-name "$PROJECT_NAME" \
      --environment "$ENVIRONMENT" \
      --azure-region "$LOCATION" \
      --output-dir "$config_dir"
    
    local mcp_config_file="$config_dir/mcp_config.json"
    local env_mcp_file="$config_dir/.env.mcp"
    
    # Output files for GitHub Actions artifacts
    echo "mcp_config_file=$mcp_config_file" >> "$GITHUB_OUTPUT" 2>/dev/null || true
    echo "env_mcp_file=$env_mcp_file" >> "$GITHUB_OUTPUT" 2>/dev/null || true
  else
    log_error "MCP configuration generator not found: $generator_script"
    log_error "Falling back to basic generation"
    
    # Fallback to basic generation (keep existing logic for compatibility)
    local mcp_config_file="$config_dir/mcp_config.json"
    echo "{" > "$mcp_config_file"
    echo '  "mcp_servers": {' >> "$mcp_config_file"
    
    local first=true
    for server in "${SELECTED_SERVERS[@]}"; do
      server=$(echo "$server" | xargs)
      # DYNAMIC NAMING: Use deployment mode helper
      local container_app_name=$(get_container_app_name "$server")
      
      local fqdn=$(az containerapp show \
        --name "$container_app_name" \
        --resource-group "$RESOURCE_GROUP" \
        --query "properties.configuration.ingress.fqdn" \
        --output tsv 2>/dev/null || echo "")
      
      if [ -n "$fqdn" ]; then
        if [ "$first" = false ]; then
          echo "," >> "$mcp_config_file"
        fi
        first=false
        
        echo "    \"$server\": {" >> "$mcp_config_file"
        echo "      \"url\": \"https://$fqdn\"," >> "$mcp_config_file"
        echo "      \"health_endpoint\": \"https://$fqdn/health\"," >> "$mcp_config_file"
        echo "      \"enabled\": true" >> "$mcp_config_file"
        echo -n "    }" >> "$mcp_config_file"
      fi
    done
    
    echo "" >> "$mcp_config_file"
    echo "  }" >> "$mcp_config_file"
    echo "}" >> "$mcp_config_file"
    
    log_success "Generated basic mcp_config.json: $mcp_config_file"
    
    # Generate .env.mcp
    local env_mcp_file="$config_dir/.env.mcp"
    echo "# MCP Server Configuration - Auto-generated" > "$env_mcp_file"
    echo "# Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")" >> "$env_mcp_file"
    echo "" >> "$env_mcp_file"
    
    for server in "${SELECTED_SERVERS[@]}"; do
      server=$(echo "$server" | xargs)
      local env_var_name=$(echo "$server" | tr '[:lower:]-' '[:upper:]_')
      # DYNAMIC NAMING: Use deployment mode helper
      local container_app_name=$(get_container_app_name "$server")
      
      local fqdn=$(az containerapp show \
        --name "$container_app_name" \
        --resource-group "$RESOURCE_GROUP" \
        --query "properties.configuration.ingress.fqdn" \
        --output tsv 2>/dev/null || echo "")
      
      if [ -n "$fqdn" ]; then
        echo "${env_var_name}_MCP_URL=https://$fqdn" >> "$env_mcp_file"
      fi
    done
    
    log_success "Generated basic .env.mcp: $env_mcp_file"
    
    # Output files for GitHub Actions artifacts
    echo "mcp_config_file=$mcp_config_file" >> "$GITHUB_OUTPUT" 2>/dev/null || true
    echo "env_mcp_file=$env_mcp_file" >> "$GITHUB_OUTPUT" 2>/dev/null || true
  fi
}

# Generate deployment summary
generate_deployment_summary() {
  log_info "========================================="
  log_info "MCP Server Deployment Summary"
  log_info "========================================="
  
  local summary_file="$PROJECT_NAME/config/mcp_deployment_summary.md"
  mkdir -p "$(dirname "$summary_file")"
  
  echo "# MCP Server Deployment Summary" > "$summary_file"
  echo "" >> "$summary_file"
  echo "**Generated:** $(date -u +"%Y-%m-%dT%H:%M:%SZ")" >> "$summary_file"
  echo "**Project:** $PROJECT_NAME" >> "$summary_file"
  echo "**Environment:** $ENVIRONMENT" >> "$summary_file"
  echo "**Resource Group:** $RESOURCE_GROUP" >> "$summary_file"
  echo "**Location:** $LOCATION" >> "$summary_file"
  echo "" >> "$summary_file"
  echo "## Deployed MCP Servers" >> "$summary_file"
  echo "" >> "$summary_file"
  echo "| Server Name | Container App | URL | Health Status |" >> "$summary_file"
  echo "|-------------|---------------|-----|---------------|" >> "$summary_file"
  
  local success_count=0
  local failure_count=0
  
  for server in "${SELECTED_SERVERS[@]}"; do
    server=$(echo "$server" | xargs)
    # DYNAMIC NAMING: Use deployment mode helper
    local container_app_name=$(get_container_app_name "$server")
    
    local fqdn=$(az containerapp show \
      --name "$container_app_name" \
      --resource-group "$RESOURCE_GROUP" \
      --query "properties.configuration.ingress.fqdn" \
      --output tsv 2>/dev/null || echo "")
    
    if [ -n "$fqdn" ]; then
      local mcp_url="https://$fqdn"
      local health_status="❓ Unknown"
      
      if curl -sSf "$mcp_url/health" &>/dev/null; then
        health_status="✅ Healthy"
        success_count=$((success_count + 1))
      else
        health_status="❌ Unhealthy"
        failure_count=$((failure_count + 1))
      fi
      
      echo "| $server | $container_app_name | [$mcp_url]($mcp_url) | $health_status |" >> "$summary_file"
    else
      echo "| $server | $container_app_name | ❌ Failed | ❌ Not Deployed |" >> "$summary_file"
      failure_count=$((failure_count + 1))
    fi
  done
  
  echo "" >> "$summary_file"
  echo "## Summary Statistics" >> "$summary_file"
  echo "" >> "$summary_file"
  echo "- **Total Servers:** ${#SELECTED_SERVERS[@]}" >> "$summary_file"
  echo "- **Successfully Deployed:** $success_count" >> "$summary_file"
  echo "- **Failed Deployments:** $failure_count" >> "$summary_file"
  echo "- **Success Rate:** $(( success_count * 100 / ${#SELECTED_SERVERS[@]} ))%" >> "$summary_file"
  echo "" >> "$summary_file"
  
  if [ $failure_count -eq 0 ]; then
    echo "✅ **All MCP servers deployed successfully!**" >> "$summary_file"
  else
    echo "⚠️ **Some MCP servers failed to deploy. Please check the details below.**" >> "$summary_file"
    echo "" >> "$summary_file"
    echo "## Failure Analysis" >> "$summary_file"
    echo "" >> "$summary_file"
    
    for failed_server in "${FAILED_SERVERS[@]}"; do
      local reason="${FAILURE_REASONS[$failed_server]:-Unknown error}"
      echo "### ❌ $failed_server" >> "$summary_file"
      echo "" >> "$summary_file"
      echo "**Reason:** $reason" >> "$summary_file"
      echo "" >> "$summary_file"
      echo "**Remediation Steps:**" >> "$summary_file"
      echo "" >> "$summary_file"
      
      case "$reason" in
        *"Docker image"*)
          echo "1. Verify Docker image exists: \`docker pull <image-name>\`" >> "$summary_file"
          echo "2. Check ACR authentication: \`az acr login --name <acr-name>\`" >> "$summary_file"
          echo "3. Rebuild image if using custom Dockerfile: \`docker build -t <image-name> .\`" >> "$summary_file"
          ;;
        *"Container App update"*|*"Container App creation"*)
          echo "1. Check Container Apps Environment: \`az containerapp env show --name <env-name> --resource-group $RESOURCE_GROUP\`" >> "$summary_file"
          echo "2. Verify subscription quota: \`az vm list-usage --location $LOCATION\`" >> "$summary_file"
          echo "3. Check resource group exists: \`az group show --name $RESOURCE_GROUP\`" >> "$summary_file"
          ;;
        *"FQDN"*)
          echo "1. Verify ingress configuration: \`az containerapp show --name mcp-$failed_server-shared-$ENVIRONMENT --resource-group $RESOURCE_GROUP\`" >> "$summary_file"
          echo "2. Check DNS settings: \`az containerapp env show --name <env-name> --resource-group $RESOURCE_GROUP\`" >> "$summary_file"
          ;;
        *"Health check"*)
          echo "1. View Container App logs: \`az containerapp logs show --name mcp-$failed_server-shared-$ENVIRONMENT --resource-group $RESOURCE_GROUP --tail 50\`" >> "$summary_file"
          echo "2. Check application port: Verify app listens on port 8080" >> "$summary_file"
          echo "3. Review revisions: \`az containerapp revision list --name mcp-$failed_server-shared-$ENVIRONMENT --resource-group $RESOURCE_GROUP\`" >> "$summary_file"
          ;;
        *)
          echo "1. Check deployment logs for detailed error messages" >> "$summary_file"
          echo "2. Verify all required parameters are correct" >> "$summary_file"
          echo "3. Contact support if issue persists" >> "$summary_file"
          ;;
      esac
      
      echo "" >> "$summary_file"
    done
  fi
  
  log_success "Generated deployment summary: $summary_file"
  echo "mcp_deployment_summary=$summary_file" >> "$GITHUB_OUTPUT" 2>/dev/null || true
  
  # Print summary to console
  cat "$summary_file"
}

# ========================================
# Main Execution
# ========================================

main() {
  log_info "========================================="
  log_info "MCP Server Deployment Orchestrator"
  log_info "========================================="
  
  # Validate inputs
  validate_inputs
  
  # Parse and validate MCP servers
  parse_mcp_servers
  
  # Setup Key Vault for MCP secrets (if needed)
  local needs_key_vault=false
  for server in "${SELECTED_SERVERS[@]}"; do
    server=$(echo "$server" | xargs)
    if [ -n "${MCP_SERVER_SECRETS[$server]}" ]; then
      needs_key_vault=true
      break
    fi
  done
  
  if [ "$needs_key_vault" = true ]; then
    log_info "Key Vault integration required for selected servers"
    
    if ! setup_key_vault; then
      log_error "Key Vault setup failed"
      exit 1
    fi
    
    if ! store_mcp_secrets; then
      log_warning "Some secrets failed to store in Key Vault"
      log_warning "Affected MCP servers may not function correctly"
    fi
  else
    log_info "No Key Vault integration needed for selected servers"
  fi
  
  # Deploy each MCP server with retry logic
  log_info "Starting deployment of ${#SELECTED_SERVERS[@]} MCP servers..."
  log_info "Retry configuration: $MAX_DEPLOYMENT_RETRIES attempts with exponential backoff ($INITIAL_RETRY_DELAY, $((INITIAL_RETRY_DELAY * 3)), $((INITIAL_RETRY_DELAY * 9)) seconds)"
  echo ""
  
  for server in "${SELECTED_SERVERS[@]}"; do
    server=$(echo "$server" | xargs)
    
    if ! deploy_mcp_server_with_retry "$server"; then
      log_error "All deployment attempts failed for MCP server: $server"
      FAILED_SERVERS+=("$server")
      # Continue with other servers (graceful degradation)
      log_info "Continuing with remaining servers..."
      echo ""
    else
      log_success "Successfully deployed MCP server: $server"
      echo ""
    fi
  done
  
  # Generate configuration files
  generate_mcp_config
  
  # Generate deployment summary
  generate_deployment_summary
  
  # Print final statistics
  echo ""
  log_info "=========================================="
  log_info "Deployment Complete"
  log_info "=========================================="
  log_info "Total Servers: ${#SELECTED_SERVERS[@]}"
  log_info "Successfully Deployed: ${#DEPLOYED_SERVERS[@]}"
  log_info "Failed: ${#FAILED_SERVERS[@]}"
  
  if [ ${#FAILED_SERVERS[@]} -eq 0 ]; then
    log_success "=========================================="
    log_success "✅ All MCP servers deployed successfully!"
    log_success "=========================================="
    exit 0
  else
    log_warning "=========================================="
    log_warning "⚠️ Partial deployment: ${#FAILED_SERVERS[@]} server(s) failed"
    log_warning "Failed servers: ${FAILED_SERVERS[*]}"
    log_warning "Check deployment summary for remediation steps"
    log_warning "=========================================="
    
    # Exit with warning code (not critical failure)
    # This allows workflows to continue but signals partial success
    exit 2
  fi
}

# Execute main function
main "$@"
