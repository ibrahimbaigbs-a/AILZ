#!/bin/bash

# Terraform Deployment Script for Developer Starter Kit Sample Agent Infrastructure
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

# Check if Terraform is installed
if ! command -v terraform &> /dev/null; then
    print_error "Terraform is not installed. Please install it from https://www.terraform.io/downloads"
    exit 1
fi
print_success "Terraform is installed ($(terraform version | head -n 1))"

# ====================
# Parse arguments
# ====================

ENVIRONMENT=""
VAR_FILE=""
RESOURCE_GROUP=""
LOCATION=""
PROJECT_NAME=""
SECURITY_GROUP_ID=""
AUTO_APPROVE=false
DESTROY=false

print_header "Parsing Arguments"

while [[ $# -gt 0 ]]; do
    case $1 in
        -e|--environment)
            ENVIRONMENT="$2"
            shift 2
            ;;
        -v|--var-file)
            VAR_FILE="$2"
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
        --auto-approve)
            AUTO_APPROVE=true
            shift
            ;;
        --destroy)
            DESTROY=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  -e, --environment ENV        Environment (dev, test, prod)"
            echo "  -v, --var-file FILE          Path to tfvars file (overrides --environment)"
            echo "  -g, --resource-group RG      Resource group name"
            echo "  -l, --location LOCATION      Azure region (default: eastus)"
            echo "  -n, --project-name NAME      Project name (3-24 chars)"
            echo "  -s, --security-group-id ID   Security group object ID (GUID)"
            echo "  --auto-approve               Skip interactive approval"
            echo "  --destroy                    Destroy infrastructure instead of create"
            echo "  -h, --help                   Show this help message"
            echo ""
            echo "Examples:"
            echo "  $0 --environment dev --project-name my-agent --security-group-id 12345678-1234-1234-1234-123456789012"
            echo "  $0 --var-file environments/dev.tfvars --resource-group rg-my-agent-dev"
            echo "  $0 --environment prod --destroy"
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
# Determine tfvars file
# ====================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ -z "$VAR_FILE" ]]; then
    if [[ -z "$ENVIRONMENT" ]]; then
        print_error "Either --environment or --var-file must be specified"
        exit 1
    fi
    
    VAR_FILE="$SCRIPT_DIR/environments/$ENVIRONMENT.tfvars"
    
    if [[ ! -f "$VAR_FILE" ]]; then
        print_error "Tfvars file not found: $VAR_FILE"
        exit 1
    fi
fi

print_success "Using tfvars file: $VAR_FILE"

# ====================
# Extract values from tfvars file
# ====================

if [[ -z "$PROJECT_NAME" ]]; then
    PROJECT_NAME=$(grep '^project_name' "$VAR_FILE" | sed 's/.*=\s*"\(.*\)"/\1/')
fi

if [[ -z "$LOCATION" ]]; then
    LOCATION=$(grep '^location' "$VAR_FILE" | sed 's/.*=\s*"\(.*\)"/\1/')
fi

if [[ -z "$RESOURCE_GROUP" ]]; then
    RESOURCE_GROUP=$(grep '^resource_group_name' "$VAR_FILE" | sed 's/.*=\s*"\(.*\)"/\1/')
fi

if [[ -z "$SECURITY_GROUP_ID" ]]; then
    SECURITY_GROUP_ID=$(grep '^security_group_object_id' "$VAR_FILE" | sed 's/.*=\s*"\(.*\)"/\1/')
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

if [[ -z "$RESOURCE_GROUP" ]]; then
    print_error "Resource group name is required"
    exit 1
fi

if [[ -z "$SECURITY_GROUP_ID" ]] || [[ "$SECURITY_GROUP_ID" == "YOUR_SECURITY_GROUP_OBJECT_ID" ]]; then
    print_error "Security group object ID is required. Update the tfvars file or use --security-group-id"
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
# Create resource group (if not destroying)
# ====================

if [[ "$DESTROY" == false ]]; then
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
fi

# ====================
# Initialize Terraform
# ====================

print_header "Initializing Terraform"

cd "$SCRIPT_DIR"

terraform init -upgrade
print_success "Terraform initialized"

# ====================
# Validate Terraform configuration
# ====================

print_header "Validating Terraform Configuration"

terraform validate
print_success "Terraform configuration is valid"

# ====================
# Plan or Destroy
# ====================

if [[ "$DESTROY" == true ]]; then
    print_header "Planning Infrastructure Destruction"
    
    terraform plan -destroy -var-file="$VAR_FILE" -out=tfplan
    
    if [[ "$AUTO_APPROVE" == true ]]; then
        print_warning "Auto-approve enabled. Destroying infrastructure..."
        terraform apply tfplan
    else
        echo ""
        read -p "Do you want to destroy the infrastructure? (yes/no): " CONFIRM
        if [[ "$CONFIRM" == "yes" ]]; then
            terraform apply tfplan
        else
            print_info "Destroy cancelled"
            exit 0
        fi
    fi
    
    print_success "Infrastructure destroyed successfully"
    exit 0
fi

# ====================
# Plan Infrastructure
# ====================

print_header "Planning Infrastructure Deployment"

terraform plan -var-file="$VAR_FILE" -out=tfplan
print_success "Plan created successfully"

# ====================
# Apply Infrastructure
# ====================

print_header "Deploying Infrastructure"

if [[ "$AUTO_APPROVE" == true ]]; then
    print_warning "Auto-approve enabled. Applying infrastructure changes..."
    terraform apply tfplan
else
    echo ""
    read -p "Do you want to apply this plan? (yes/no): " CONFIRM
    if [[ "$CONFIRM" == "yes" ]]; then
        terraform apply tfplan
    else
        print_info "Deployment cancelled"
        exit 0
    fi
fi

# ====================
# Display outputs
# ====================

print_header "Deployment Outputs"

STORAGE_ACCOUNT=$(terraform output -raw storage_account_name 2>/dev/null || echo "N/A")
COSMOS_ACCOUNT=$(terraform output -raw cosmos_db_account_name 2>/dev/null || echo "N/A")
COSMOS_DATABASE=$(terraform output -raw cosmos_db_database_name 2>/dev/null || echo "N/A")
COSMOS_CONTAINER=$(terraform output -raw cosmos_db_container_name 2>/dev/null || echo "N/A")
BLOB_ENDPOINT=$(terraform output -raw storage_blob_endpoint 2>/dev/null || echo "N/A")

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
