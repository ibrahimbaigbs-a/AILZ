#!/bin/bash
# =============================================================================
# GitHub Actions Runner Entrypoint Script
# AI Landing Zone - Container Apps Jobs
#
# This script handles:
# 1. GitHub App token generation (fresh installation token at runtime)
# 2. Registration token acquisition from GitHub API
# 3. Runner registration in ephemeral mode (single job, then exit)
# 4. Runner execution and cleanup
#
# Authentication Architecture:
# ─────────────────────────────────────────────────────────────────
# This container uses GitHub App authentication for runner registration.
# The KEDA scaler uses a separate long-lived PAT for queue polling.
#
# Why GitHub App? It provides persistent admin-equivalent access without
# requiring the deploying user to have permanent admin on target repos.
# Users only need to install the app on their repos (one-time setup).
#
# Environment Variables (set by Container Apps Job):
#
#   Required - GitHub App Credentials:
#   ─────────────────────────────────────────────────────────────────
#   GITHUB_APP_ID          - GitHub App ID (numeric)
#   GITHUB_APP_PRIVATE_KEY - GitHub App private key (PEM format)
#   GITHUB_OWNER           - Organization or user that installed the app
#   GITHUB_REPO            - Repository name
#   GH_URL                 - Repository URL (e.g., https://github.com/org/repo)
#   REGISTRATION_TOKEN_API_URL - GitHub API URL for registration token
#
#   Optional:
#   ─────────────────────────────────────────────────────────────────
#   RUNNER_NAME_PREFIX     - Prefix for runner name (default: aca-runner)
#   RUNNER_LABELS          - Comma-separated runner labels
#   RUNNER_GROUP           - Runner group name (default: Default)
# =============================================================================

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# =============================================================================
# GitHub App JWT Generation
# =============================================================================
generate_github_app_token() {
    log_info "Generating GitHub App installation token..."
    
    local app_id="${GITHUB_APP_ID}"
    local private_key="${GITHUB_APP_PRIVATE_KEY}"
    local owner="${GITHUB_OWNER}"
    local repo="${GITHUB_REPO}"
    
    # Generate JWT
    local now=$(date +%s)
    local iat=$((now - 60))
    local exp=$((now + 600))
    
    # Base64url encode function
    base64url() {
        openssl base64 -A | tr '+/' '-_' | tr -d '='
    }
    
    local header=$(echo -n '{"alg":"RS256","typ":"JWT"}' | base64url)
    local payload=$(echo -n "{\"iat\":${iat},\"exp\":${exp},\"iss\":\"${app_id}\"}" | base64url)
    local signature=$(echo -n "${header}.${payload}" | openssl dgst -sha256 -sign <(echo "${private_key}") | base64url)
    local jwt="${header}.${payload}.${signature}"
    
    log_info "Finding app installation for ${owner}..."
    
    # Get installation ID
    local installations=$(curl -s \
        -H "Authorization: Bearer ${jwt}" \
        -H "Accept: application/vnd.github+json" \
        -H "X-GitHub-Api-Version: 2022-11-28" \
        "https://api.github.com/app/installations")
    
    local installation_id=$(echo "$installations" | jq -r ".[] | select(.account.login == \"${owner}\") | .id" 2>/dev/null | head -1)
    
    if [[ -z "$installation_id" ]] || [[ "$installation_id" == "null" ]]; then
        log_error "GitHub App is not installed on ${owner}"
        log_error "Available installations:"
        echo "$installations" | jq -r '.[].account.login' 2>/dev/null || echo "(none)"
        return 1
    fi
    
    log_info "Installation ID: ${installation_id}"
    
    # Get installation access token
    local token_response=$(curl -s -w "\n%{http_code}" -X POST \
        -H "Authorization: Bearer ${jwt}" \
        -H "Accept: application/vnd.github+json" \
        -H "X-GitHub-Api-Version: 2022-11-28" \
        "https://api.github.com/app/installations/${installation_id}/access_tokens" \
        -d "{\"repositories\":[\"${repo}\"]}")
    
    local token_code=$(echo "$token_response" | tail -n1)
    local token_body=$(echo "$token_response" | sed '$d')
    
    if [[ "$token_code" != "201" ]]; then
        log_error "Failed to generate installation token (HTTP ${token_code})"
        log_error "Response: ${token_body}"
        return 1
    fi
    
    GITHUB_TOKEN=$(echo "$token_body" | jq -r '.token')
    local expires_at=$(echo "$token_body" | jq -r '.expires_at')
    
    log_success "Installation token generated (expires: ${expires_at})"
    return 0
}

# =============================================================================
# Validate required environment variables
# =============================================================================
validate_environment() {
    log_info "Validating environment variables..."
    
    # Validate GitHub App credentials are present
    if [[ -z "${GITHUB_APP_ID:-}" ]]; then
        log_error "GITHUB_APP_ID environment variable is required"
        exit 1
    fi
    
    if [[ -z "${GITHUB_APP_PRIVATE_KEY:-}" ]]; then
        log_error "GITHUB_APP_PRIVATE_KEY environment variable is required"
        exit 1
    fi
    
    if [[ -z "${GITHUB_OWNER:-}" ]]; then
        log_error "GITHUB_OWNER environment variable is required"
        exit 1
    fi
    
    if [[ -z "${GITHUB_REPO:-}" ]]; then
        log_error "GITHUB_REPO environment variable is required"
        exit 1
    fi
    
    if [[ -z "${GH_URL:-}" ]]; then
        log_error "GH_URL environment variable is required"
        exit 1
    fi
    
    if [[ -z "${REGISTRATION_TOKEN_API_URL:-}" ]]; then
        log_error "REGISTRATION_TOKEN_API_URL environment variable is required"
        exit 1
    fi
    
    log_success "Environment variables validated"
    
    # Generate GitHub App installation token
    log_info "Using GitHub App authentication..."
    log_info "App ID: ${GITHUB_APP_ID}"
    log_info "Target: ${GITHUB_OWNER}/${GITHUB_REPO}"
    
    if ! generate_github_app_token; then
        log_error "Failed to generate GitHub App installation token"
        log_error ""
        log_error "Possible causes:"
        log_error "  1. GitHub App is not installed on ${GITHUB_OWNER}"
        log_error "  2. App doesn't have access to ${GITHUB_REPO}"
        log_error "  3. App lacks 'Administration: Read and write' permission"
        log_error ""
        log_error "To fix:"
        log_error "  1. Share app install link with POD team:"
        log_error "     https://github.com/apps/YOUR-APP-NAME/installations/new"
        log_error "  2. They should select ${GITHUB_OWNER} and grant access to ${GITHUB_REPO}"
        exit 1
    fi
    
    log_success "GitHub App authentication successful"
}

# =============================================================================
# Get registration token from GitHub API
# =============================================================================
get_registration_token() {
    log_info "Requesting registration token from GitHub API..."
    log_info "API URL: ${REGISTRATION_TOKEN_API_URL}"
    
    local max_retries=3
    local retry_delay=5
    local attempt=1
    
    while [[ $attempt -le $max_retries ]]; do
        log_info "Attempt ${attempt}/${max_retries}..."
        
        # Use 'Bearer' prefix for GitHub API (required for both App tokens and PATs)
        RESPONSE=$(curl -s -w "\n%{http_code}" -X POST \
            -H "Authorization: Bearer ${GITHUB_TOKEN}" \
            -H "Accept: application/vnd.github+json" \
            -H "X-GitHub-Api-Version: 2022-11-28" \
            "${REGISTRATION_TOKEN_API_URL}" 2>&1) || true
        
        HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
        BODY=$(echo "$RESPONSE" | sed '$d')
        
        if [[ "$HTTP_CODE" == "201" ]]; then
            REGISTRATION_TOKEN=$(echo "$BODY" | jq -r '.token')
            
            if [[ -n "$REGISTRATION_TOKEN" && "$REGISTRATION_TOKEN" != "null" ]]; then
                log_success "Registration token acquired successfully"
                return 0
            fi
        fi
        
        log_warning "Failed to get registration token (HTTP ${HTTP_CODE})"
        
        # Provide helpful diagnostics for common error codes
        case "$HTTP_CODE" in
            401)
                log_error "Authentication failed - Token may be invalid or expired"
                log_error "For GitHub App: Check app installation and permissions"
                log_error "For PAT: Check token is valid and not expired"
                ;;
            403)
                log_error "Access forbidden - Token lacks required permissions"
                log_error "For GitHub App: Ensure 'Administration: Read and write' permission"
                log_error "For PAT: Need 'repo' scope + admin access to repository"
                log_error "For org-level runners: Need 'admin:org' scope"
                ;;
            404)
                log_error "Repository not found or PAT lacks access"
                log_error "Check that the repository exists and PAT has visibility to it"
                log_error "For private repos, ensure PAT is authorized for SSO if applicable"
                ;;
            422)
                log_error "Unprocessable entity - Check API URL format"
                ;;
        esac
        
        if [[ $attempt -lt $max_retries ]]; then
            log_info "Retrying in ${retry_delay} seconds..."
            sleep $retry_delay
            retry_delay=$((retry_delay * 2))
        fi
        
        attempt=$((attempt + 1))
    done
    
    log_error "Failed to acquire registration token after ${max_retries} attempts"
    log_error "HTTP Code: ${HTTP_CODE}"
    log_error "Response: ${BODY}"
    log_error ""
    log_error "Troubleshooting steps:"
    log_error "1. Verify GITHUB_PAT has not expired"
    log_error "2. For repo runners: PAT needs 'repo' scope + admin access to the repository"
    log_error "3. For org runners: PAT needs 'admin:org' scope"
    log_error "4. For SSO-enabled orgs: Authorize PAT for SAML SSO in GitHub settings"
    log_error "5. Verify the repository exists: ${GH_URL}"
    exit 1
}

# =============================================================================
# Configure the runner
# =============================================================================
configure_runner() {
    log_info "Configuring GitHub Actions runner..."
    
    # Generate unique runner name
    local hostname=$(hostname)
    local random_suffix=$(head /dev/urandom | tr -dc 'a-z0-9' | head -c 6)
    local runner_name="${RUNNER_NAME_PREFIX:-aca-runner}-${hostname}-${random_suffix}"
    
    # Default labels for AI Landing Zone
    local default_labels="self-hosted,linux,x64,azure,container-apps,ai-landing-zone"
    local labels="${RUNNER_LABELS:-$default_labels}"
    
    # Runner group (default to Default)
    local runner_group="${RUNNER_GROUP:-Default}"
    
    log_info "Runner Name: ${runner_name}"
    log_info "Labels: ${labels}"
    log_info "Group: ${runner_group}"
    log_info "URL: ${GH_URL}"
    
    # Configure the runner in ephemeral mode
    # --ephemeral: Runner will be automatically removed after completing one job
    # --unattended: No interactive prompts
    # --replace: Replace any existing runner with the same name
    ./config.sh \
        --url "${GH_URL}" \
        --token "${REGISTRATION_TOKEN}" \
        --name "${runner_name}" \
        --labels "${labels}" \
        --runnergroup "${runner_group}" \
        --work "_work" \
        --unattended \
        --ephemeral \
        --replace
    
    log_success "Runner configured successfully"
}

# =============================================================================
# Cleanup handler
# =============================================================================
cleanup() {
    log_info "Cleaning up runner..."
    
    # The runner should auto-deregister in ephemeral mode,
    # but we attempt manual removal as a safety measure
    if [[ -f ".runner" ]]; then
        log_info "Attempting to remove runner registration..."
        ./config.sh remove --token "${REGISTRATION_TOKEN}" 2>/dev/null || true
    fi
    
    log_success "Cleanup complete"
}

# =============================================================================
# Main execution
# =============================================================================
main() {
    log_info "=========================================="
    log_info "AI Landing Zone GitHub Actions Runner"
    log_info "Container Apps Jobs - Ephemeral Mode"
    log_info "=========================================="
    
    # Set up cleanup trap
    trap cleanup EXIT
    
    # Validate environment
    validate_environment
    
    # Get registration token
    get_registration_token
    
    # Configure runner
    configure_runner
    
    log_info "=========================================="
    log_info "Starting runner - waiting for job..."
    log_info "=========================================="
    
    # Run the runner
    # In ephemeral mode, this will:
    # 1. Wait for a job to be assigned
    # 2. Execute the job
    # 3. Exit automatically after job completion
    ./run.sh
    
    log_success "Runner completed successfully"
}

# Execute main function
main "$@"
