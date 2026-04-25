#!/bin/bash

################################################################################
# MCP Configuration Generator
# 
# Generates MCP configuration files from templates with variable substitution.
# This script is called by deploy-mcp-servers.sh during project deployment.
#
# Usage:
#   ./generate-mcp-config.sh \
#     --project-name "my-agent" \
#     --environment "dev" \
#     --azure-region "eastus" \
#     --output-dir "./config"
#
# Required Variables:
#   PROJECT_NAME              - Name of the agent project
#   ENVIRONMENT               - Environment (dev, test, prod)
#   AZURE_REGION              - Azure region
#   AZURE_SUBSCRIPTION_ID     - Azure subscription ID
#   AZURE_PRICING_MCP_URL     - Azure Pricing MCP server URL (VNet-only: .internal. domain)
#   GITHUB_MCP_URL            - GitHub MCP server URL (VNet-only: .internal. domain)
#   AZURE_DEVOPS_MCP_URL      - Azure DevOps MCP server URL (VNet-only: .internal. domain)
#   MICROSOFT_LEARN_DOCS_MCP_URL - MS Learn Docs MCP server URL (VNet-only: .internal. domain)
#   AI_FOUNDRY_PROJECT_NAME   - Azure AI Foundry project name
#   AI_FOUNDRY_RESOURCE_GROUP - Azure AI Foundry resource group
#   (Additional Azure service endpoints as needed)
#
# Phase 2 VNet-Only Mode (December 2025):
#   MCP servers now deploy with internal-only ingress (no public internet access).
#   URLs use .internal. subdomain (e.g., mcp-github.internal.xxx.azurecontainerapps.io)
#   Testing connectivity requires VPN/Bastion access to AI Landing Zone VNet.
################################################################################

set -euo pipefail

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$SCRIPT_DIR/../templates"

# Default values
PROJECT_NAME="${PROJECT_NAME:-}"
ENVIRONMENT="${ENVIRONMENT:-dev}"
AZURE_REGION="${AZURE_REGION:-eastus}"
OUTPUT_DIR="${OUTPUT_DIR:-./config}"
DEBUG_MODE="${DEBUG_MODE:-false}"

# Template file paths
MCP_CONFIG_TEMPLATE="$TEMPLATE_DIR/mcp_config.template.json"
ENV_MCP_TEMPLATE="$TEMPLATE_DIR/.env.mcp.template"
MCP_HELPER_TEMPLATE="$TEMPLATE_DIR/mcp_helper.py"

# Output file paths
MCP_CONFIG_OUTPUT="$OUTPUT_DIR/mcp_config.json"
ENV_MCP_OUTPUT="$OUTPUT_DIR/.env.mcp"
MCP_HELPER_OUTPUT="$OUTPUT_DIR/mcp_helper.py"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

# Show usage
usage() {
    cat << EOF
MCP Configuration Generator

Generates MCP configuration files from templates with variable substitution.

Usage:
  $0 [OPTIONS]

Options:
  --project-name NAME         Agent project name (required)
  --environment ENV           Environment: dev, test, prod (default: dev)
  --azure-region REGION       Azure region (default: eastus)
  --output-dir DIR            Output directory (default: ./config)
  --debug                     Enable debug mode
  -h, --help                  Show this help message

Environment Variables:
  All Azure service endpoints and MCP server URLs can be set via environment
  variables. See .env.mcp.template for complete list.

Examples:
  # Generate configuration for development environment
  $0 --project-name my-agent --environment dev --azure-region eastus

  # Generate configuration with custom output directory
  $0 --project-name my-agent --output-dir /path/to/config

EOF
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --project-name)
                PROJECT_NAME="$2"
                shift 2
                ;;
            --environment)
                ENVIRONMENT="$2"
                shift 2
                ;;
            --azure-region)
                AZURE_REGION="$2"
                shift 2
                ;;
            --output-dir)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            --debug)
                DEBUG_MODE="true"
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
}

# Validate required parameters
validate_parameters() {
    local errors=0
    
    if [[ -z "$PROJECT_NAME" ]]; then
        log_error "PROJECT_NAME is required (--project-name)"
        errors=$((errors + 1))
    fi
    
    if [[ ! -f "$MCP_CONFIG_TEMPLATE" ]]; then
        log_error "MCP config template not found: $MCP_CONFIG_TEMPLATE"
        errors=$((errors + 1))
    fi
    
    if [[ ! -f "$ENV_MCP_TEMPLATE" ]]; then
        log_error "Environment template not found: $ENV_MCP_TEMPLATE"
        errors=$((errors + 1))
    fi
    
    if [[ $errors -gt 0 ]]; then
        log_error "Validation failed with $errors error(s)"
        exit 1
    fi
}

# Get current timestamp in ISO 8601 format
get_timestamp() {
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

# Substitute variables in template content
substitute_variables() {
    local content="$1"
    local timestamp=$(get_timestamp)
    
    # Project metadata
    content="${content//\{\{TIMESTAMP\}\}/$timestamp}"
    content="${content//\{\{PROJECT_NAME\}\}/$PROJECT_NAME}"
    content="${content//\{\{ENVIRONMENT\}\}/$ENVIRONMENT}"
    content="${content//\{\{AZURE_REGION\}\}/$AZURE_REGION}"
    content="${content//\{\{DEBUG_MODE\}\}/$DEBUG_MODE}"
    
    # Azure subscription
    content="${content//\{\{AZURE_SUBSCRIPTION_ID\}\}/${AZURE_SUBSCRIPTION_ID:-}}"
    
    # MCP Server URLs
    content="${content//\{\{AZURE_PRICING_MCP_URL\}\}/${AZURE_PRICING_MCP_URL:-}}"
    content="${content//\{\{GITHUB_MCP_URL\}\}/${GITHUB_MCP_URL:-}}"
    content="${content//\{\{AZURE_DEVOPS_MCP_URL\}\}/${AZURE_DEVOPS_MCP_URL:-}}"
    content="${content//\{\{MICROSOFT_LEARN_DOCS_MCP_URL\}\}/${MICROSOFT_LEARN_DOCS_MCP_URL:-}}"
    
    # Azure AI Foundry
    content="${content//\{\{AI_FOUNDRY_PROJECT_NAME\}\}/${AI_FOUNDRY_PROJECT_NAME:-}}"
    content="${content//\{\{AI_FOUNDRY_RESOURCE_GROUP\}\}/${AI_FOUNDRY_RESOURCE_GROUP:-}}"
    content="${content//\{\{AI_FOUNDRY_ENDPOINT\}\}/${AI_FOUNDRY_ENDPOINT:-}}"
    
    # Azure AI Search
    content="${content//\{\{AI_SEARCH_ENDPOINT\}\}/${AI_SEARCH_ENDPOINT:-}}"
    content="${content//\{\{AI_SEARCH_INDEX_NAME\}\}/${AI_SEARCH_INDEX_NAME:-}}"
    
    # Cosmos DB
    content="${content//\{\{COSMOS_DB_ENDPOINT\}\}/${COSMOS_DB_ENDPOINT:-}}"
    content="${content//\{\{COSMOS_DB_DATABASE_NAME\}\}/${COSMOS_DB_DATABASE_NAME:-}}"
    content="${content//\{\{COSMOS_DB_CONTAINER_NAME\}\}/${COSMOS_DB_CONTAINER_NAME:-}}"
    
    # Azure Storage
    content="${content//\{\{STORAGE_ACCOUNT_NAME\}\}/${STORAGE_ACCOUNT_NAME:-}}"
    content="${content//\{\{STORAGE_CONTAINER_NAME\}\}/${STORAGE_CONTAINER_NAME:-}}"
    
    # Application Insights
    content="${content//\{\{APPLICATIONINSIGHTS_CONNECTION_STRING\}\}/${APPLICATIONINSIGHTS_CONNECTION_STRING:-}}"
    
    # Azure Key Vault (NEW - for secure secret storage)
    content="${content//\{\{KEY_VAULT_NAME\}\}/${KEY_VAULT_NAME:-}}"
    content="${content//\{\{KEY_VAULT_URI\}\}/${KEY_VAULT_URI:-}}"
    
    echo "$content"
}

# Process template file
process_template() {
    local template_file=$1
    local output_file=$2
    
    log_info "Processing template: $(basename "$template_file")"
    
    # Read template content
    local content=$(cat "$template_file")
    
    # Substitute variables
    content=$(substitute_variables "$content")
    
    # Write output file
    echo "$content" > "$output_file"
    
    log_success "Generated: $output_file"
}

# Copy helper files
copy_helpers() {
    if [[ -f "$MCP_HELPER_TEMPLATE" ]]; then
        cp "$MCP_HELPER_TEMPLATE" "$MCP_HELPER_OUTPUT"
        log_success "Copied MCP helper: $MCP_HELPER_OUTPUT"
    else
        log_warn "MCP helper template not found: $MCP_HELPER_TEMPLATE"
    fi
}

# Validate generated JSON configuration
validate_json_config() {
    local json_file=$1
    
    if command -v jq &> /dev/null; then
        if jq empty "$json_file" 2>/dev/null; then
            log_success "JSON validation passed: $(basename "$json_file")"
        else
            log_error "JSON validation failed: $(basename "$json_file")"
            return 1
        fi
    else
        log_warn "jq not installed, skipping JSON validation"
    fi
}

# Generate summary report
generate_summary() {
    cat << EOF

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
MCP Configuration Generation Summary
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Project Details:
  Name:        $PROJECT_NAME
  Environment: $ENVIRONMENT
  Region:      $AZURE_REGION
  Timestamp:   $(get_timestamp)

Generated Files:
  - $MCP_CONFIG_OUTPUT
  - $ENV_MCP_OUTPUT
  - $MCP_HELPER_OUTPUT

MCP Server Configuration:
  - Azure Pricing MCP:       ${AZURE_PRICING_MCP_URL:-[Not configured]}
  - GitHub MCP:              ${GITHUB_MCP_URL:-[Not configured]}
  - Azure DevOps MCP:        ${AZURE_DEVOPS_MCP_URL:-[Not configured]}
  - MS Learn Docs MCP:       ${MICROSOFT_LEARN_DOCS_MCP_URL:-[Not configured]}

Azure Integration:
  - AI Foundry Project:      ${AI_FOUNDRY_PROJECT_NAME:-[Not configured]}
  - AI Search Endpoint:      ${AI_SEARCH_ENDPOINT:-[Not configured]}
  - Cosmos DB Endpoint:      ${COSMOS_DB_ENDPOINT:-[Not configured]}
  - Storage Account:         ${STORAGE_ACCOUNT_NAME:-[Not configured]}
  - Application Insights:    ${APPLICATIONINSIGHTS_CONNECTION_STRING:-[Not configured]}

Next Steps:
  1. Review generated configuration files in: $OUTPUT_DIR
  2. Update .env.mcp with authentication tokens (GitHub PAT, Azure DevOps PAT)
  3. Store secrets in Azure Key Vault for production environments
  4. Import mcp_helper.py in your agent code
  5. Test MCP server connectivity (VNet-only mode):
     - Option A: Use Azure Bastion to connect to JumpBox VM
     - Option B: Connect via VPN to AI Landing Zone VNet
     - Option C: Run MCP servers locally in Docker for development
     Command: python mcp_helper.py

Documentation:
  - MCP Configuration Guide: ai-landing-zone/docs/MCP_CONFIGURATION.md
  - Private Networking Guide: ai-landing-zone/developer-starter-kit/docs/networking/PRIVATE_NETWORKING.md
  - VNet-Only Mode: See "MCP Server VNet-Only Mode (Phase 2)" section
  - Template Reference: ai-landing-zone/developer-starter-kit/templates/

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

EOF
}

# Main execution
main() {
    log_info "MCP Configuration Generator"
    log_info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    
    # Parse arguments
    parse_args "$@"
    
    # Validate parameters
    validate_parameters
    
    # Create output directory
    mkdir -p "$OUTPUT_DIR"
    log_info "Output directory: $OUTPUT_DIR"
    
    # Process templates
    process_template "$MCP_CONFIG_TEMPLATE" "$MCP_CONFIG_OUTPUT"
    process_template "$ENV_MCP_TEMPLATE" "$ENV_MCP_OUTPUT"
    
    # Copy helper files
    copy_helpers
    
    # Validate generated configuration
    validate_json_config "$MCP_CONFIG_OUTPUT"
    
    # Generate summary
    generate_summary
    
    log_success "MCP configuration generation completed successfully!"
}

# Run main function
main "$@"
