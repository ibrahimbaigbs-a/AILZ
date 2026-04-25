#!/bin/bash
# =============================================================================
# Build and Push GitHub Runner Image to Azure Container Registry
# AI Landing Zone - Container Apps Jobs
#
# Usage:
#   ./build-runner-image.sh <acr-name> [runner-version] [image-tag]
#
# Examples:
#   ./build-runner-image.sh myacr                    # Uses defaults
#   ./build-runner-image.sh myacr 2.321.0 1.0       # Custom version and tag
#
# Prerequisites:
#   - Azure CLI installed and logged in
#   - Access to target ACR
# =============================================================================

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# =============================================================================
# Configuration
# =============================================================================
ACR_NAME="${1:-}"
RUNNER_VERSION="${2:-2.321.0}"
IMAGE_TAG="${3:-1.0}"
IMAGE_NAME="github-actions-runner"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# Validate inputs
# =============================================================================
if [[ -z "$ACR_NAME" ]]; then
    log_error "ACR name is required"
    echo ""
    echo "Usage: $0 <acr-name> [runner-version] [image-tag]"
    echo ""
    echo "Examples:"
    echo "  $0 myacr                    # Uses defaults"
    echo "  $0 myacr 2.321.0 1.0       # Custom version and tag"
    exit 1
fi

# =============================================================================
# Main execution
# =============================================================================
log_info "=========================================="
log_info "Building GitHub Actions Runner Image"
log_info "=========================================="
log_info "ACR Name:       ${ACR_NAME}"
log_info "Runner Version: ${RUNNER_VERSION}"
log_info "Image Tag:      ${IMAGE_TAG}"
log_info "Full Image:     ${ACR_NAME}.azurecr.io/${IMAGE_NAME}:${IMAGE_TAG}"
log_info "=========================================="

# Verify ACR exists and we have access
log_info "Verifying ACR access..."
if ! az acr show --name "${ACR_NAME}" --query "name" -o tsv &>/dev/null; then
    log_error "Cannot access ACR '${ACR_NAME}'. Ensure you're logged in and have access."
    exit 1
fi
log_success "ACR access verified"

# Build using ACR Tasks (no local Docker required)
log_info "Building image using ACR Tasks..."
log_info "This may take 3-5 minutes..."

az acr build \
    --registry "${ACR_NAME}" \
    --image "${IMAGE_NAME}:${IMAGE_TAG}" \
    --image "${IMAGE_NAME}:latest" \
    --file "${SCRIPT_DIR}/Dockerfile" \
    --build-arg "RUNNER_VERSION=${RUNNER_VERSION}" \
    "${SCRIPT_DIR}"

log_success "=========================================="
log_success "Image built and pushed successfully!"
log_success "=========================================="
log_success "Image: ${ACR_NAME}.azurecr.io/${IMAGE_NAME}:${IMAGE_TAG}"
log_success "Image: ${ACR_NAME}.azurecr.io/${IMAGE_NAME}:latest"
log_success ""
log_success "Next steps:"
log_success "  1. Deploy Container Apps Job using the Bicep module"
log_success "  2. Configure GitHub workflow with 'runs-on: [self-hosted, container-apps]'"
log_success "=========================================="
