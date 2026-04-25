#!/bin/bash

# Bicep Deployment Script for Developer Starter Kit Sample Agent Infrastructure
# This script automates the deployment of Azure resources for sample agents

set -e  # Exit on error

# ====================
# Color codes for output
# ====================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ====================
# Helper functions
# ====================

print_header() {
    echo -e "${BLUE}================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# ====================
# Validate prerequisites
# ====================

print_header "Validating Prerequisites"

# Check if Azure CLI is installed
if ! command -v az &> /dev/null; then
    print_error "Azure CLI is not installed. Please install it from https://docs.microsoft.com/en-us/cli/azure/install-azure-cli"
    exit 1
fi
print_success "Azure CLI is installed"

# Check if logged in to Azure
if ! az account show &> /dev/null; then
    print_error "Not logged in to Azure. Please run 'az login' first"
    exit 1
fi
print_success "Logged in to Azure"

# Check if Bicep CLI is available
if ! az bicep version &> /dev/null; then
    print_warning "Bicep CLI not found. Installing..."
    az bicep install
fi
print_success "Bicep CLI is available ($(az bicep version))"

# ====================
# Parse arguments
# ====================

ENVIRONMENT=""
PARAMETER_FILE=""
RESOURCE_GROUP=""
LOCATION=""
PROJECT_NAME=""
SECURITY_GROUP_ID=""

print_header "Parsing Arguments"

while [[ $# -gt 0 ]]; do
    case $1 in
        -e|--environment)
            ENVIRONMENT="$2"
            shift 2
            ;;
        -p|--parameter-file)
            PARAMETER_FILE="$2"
            shift 2
            ;;
        -g|--resource-group)
            RESOURCE_GROUP="$2"
            shift 2
            ;;
        -l|--location)
            LOCATION="$2"
            shift 2
            ;;
        -n|--project-name)
            PROJECT_NAME="$2"
            shift 2
            ;;
        -s|--security-group-id)
            SECURITY_GROUP_ID="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  -e, --environment ENV        Environment (dev, test, prod)"
            echo "  -p, --parameter-file FILE    Path to parameter file (overrides --environment)"
            echo "  -g, --resource-group RG      Resource group name"
            echo "  -l, --location LOCATION      Azure region (default: eastus)"
            echo "  -n, --project-name NAME      Project name (3-24 chars)"
            echo "  -s, --security-group-id ID   Security group object ID (GUID)"
            echo "  -h, --help                   Show this help message"
            echo ""
            echo "Examples:"
            echo "  $0 --environment dev --project-name my-agent --security-group-id 12345678-1234-1234-1234-123456789012"
            echo "  $0 --parameter-file parameters/parameters.dev.json --resource-group rg-my-agent-dev"
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# ====================
# Determine parameter file
# ====================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "$PARAMETER_FILE" ]]; then
    if [[ -z "$ENVIRONMENT" ]]; then
        print_error "Either --environment or --parameter-file must be specified"
        exit 1
    fi
    
    PARAMETER_FILE="$SCRIPT_DIR/parameters/parameters.$ENVIRONMENT.json"
    
    if [[ ! -f "$PARAMETER_FILE" ]]; then
        print_error "Parameter file not found: $PARAMETER_FILE"
        exit 1
    fi
fi

print_success "Using parameter file: $PARAMETER_FILE"

# ====================
# Extract values from parameter file
# ====================

if [[ -z "$PROJECT_NAME" ]]; then
    PROJECT_NAME=$(jq -r '.parameters.projectName.value' "$PARAMETER_FILE")
fi

if [[ -z "$LOCATION" ]]; then
    LOCATION=$(jq -r '.parameters.location.value' "$PARAMETER_FILE")
fi

if [[ -z "$SECURITY_GROUP_ID" ]]; then
    SECURITY_GROUP_ID=$(jq -r '.parameters.securityGroupObjectId.value' "$PARAMETER_FILE")
fi

if [[ -z "$RESOURCE_GROUP" ]]; then
    ENV_FROM_FILE=$(jq -r '.parameters.environment.value' "$PARAMETER_FILE")
    RESOURCE_GROUP="rg-$PROJECT_NAME-$ENV_FROM_FILE"
fi

# ====================
# Validate required parameters
# ====================

print_header "Validating Parameters"

if [[ -z "$PROJECT_NAME" ]]; then
    print_error "Project name is required"
    exit 1
fi

if [[ ! "$PROJECT_NAME" =~ ^[a-z0-9-]{3,24}$ ]]; then
    print_error "Project name must be 3-24 characters, lowercase alphanumeric and hyphens only"
    exit 1
fi

if [[ -z "$LOCATION" ]]; then
    print_error "Location is required"
    exit 1
fi

if [[ -z "$SECURITY_GROUP_ID" ]] || [[ "$SECURITY_GROUP_ID" == "YOUR_SECURITY_GROUP_OBJECT_ID" ]]; then
    print_error "Security group object ID is required. Update the parameter file or use --security-group-id"
    exit 1
fi

if [[ ! "$SECURITY_GROUP_ID" =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]]; then
    print_error "Security group object ID must be a valid GUID"
    exit 1
fi

print_success "Project Name: $PROJECT_NAME"
print_success "Resource Group: $RESOURCE_GROUP"
print_success "Location: $LOCATION"
print_success "Security Group ID: ${SECURITY_GROUP_ID:0:8}...${SECURITY_GROUP_ID: -8}"

# ====================
# Create resource group
# ====================

print_header "Creating Resource Group"

if az group show --name "$RESOURCE_GROUP" &> /dev/null; then
    print_warning "Resource group already exists: $RESOURCE_GROUP"
else
    print_info "Creating resource group: $RESOURCE_GROUP"
    az group create \
        --name "$RESOURCE_GROUP" \
        --location "$LOCATION" \
        --output none
    print_success "Resource group created"
fi

# ====================
# Deploy Bicep template
# ====================

print_header "Deploying Bicep Template"

DEPLOYMENT_NAME="agent-infra-$(date +%Y%m%d-%H%M%S)"

print_info "Deployment name: $DEPLOYMENT_NAME"
print_info "Starting deployment... (this may take several minutes)"

DEPLOYMENT_OUTPUT=$(az deployment group create \
    --name "$DEPLOYMENT_NAME" \
    --resource-group "$RESOURCE_GROUP" \
    --template-file "$SCRIPT_DIR/main.bicep" \
    --parameters "@$PARAMETER_FILE" \
    --parameters securityGroupObjectId="$SECURITY_GROUP_ID" \
    --output json)

if [[ $? -eq 0 ]]; then
    print_success "Deployment completed successfully"
else
    print_error "Deployment failed"
    exit 1
fi

# ====================
# Display deployment outputs
# ====================

print_header "Deployment Outputs"

STORAGE_ACCOUNT=$(echo "$DEPLOYMENT_OUTPUT" | jq -r '.properties.outputs.storageAccountName.value')
COSMOS_ACCOUNT=$(echo "$DEPLOYMENT_OUTPUT" | jq -r '.properties.outputs.cosmosDbAccountName.value')
COSMOS_DATABASE=$(echo "$DEPLOYMENT_OUTPUT" | jq -r '.properties.outputs.cosmosDbDatabaseName.value')
COSMOS_CONTAINER=$(echo "$DEPLOYMENT_OUTPUT" | jq -r '.properties.outputs.cosmosDbContainerName.value')
BLOB_ENDPOINT=$(echo "$DEPLOYMENT_OUTPUT" | jq -r '.properties.outputs.storageBlobEndpoint.value')

echo ""
echo "Resource Group:       $RESOURCE_GROUP"
echo "Storage Account:      $STORAGE_ACCOUNT"
echo "Blob Endpoint:        $BLOB_ENDPOINT"
echo "Cosmos DB Account:    $COSMOS_ACCOUNT"
echo "Cosmos DB Database:   $COSMOS_DATABASE"
echo "Cosmos DB Container:  $COSMOS_CONTAINER"
echo ""

# ====================
# Next steps
# ====================

print_header "Next Steps"

echo ""
echo "1. Configure your agent's environment variables:"
echo "   AZURE_STORAGE_ACCOUNT_NAME=$STORAGE_ACCOUNT"
echo "   AZURE_STORAGE_BLOB_ENDPOINT=$BLOB_ENDPOINT"
echo "   AZURE_COSMOS_DB_ENDPOINT=https://$COSMOS_ACCOUNT.documents.azure.com:443/"
echo "   AZURE_COSMOS_DB_DATABASE=$COSMOS_DATABASE"
echo "   AZURE_COSMOS_DB_CONTAINER=$COSMOS_CONTAINER"
echo ""
echo "2. Authenticate using Azure CLI or managed identity (no API keys needed)"
echo ""
echo "3. Deploy your agent using the GitHub Actions workflow"
echo ""
echo "4. Test locally using the sample agent README instructions"
echo ""

print_success "Deployment complete! 🎉"
