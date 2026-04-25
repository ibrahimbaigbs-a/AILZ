#!/bin/bash
set -euo pipefail

# ============================================================================
# GitHub Actions Self-Hosted Runner Installation Script (Azure VMSS)
# ============================================================================
# Description: Automated setup for GitHub Actions runners on Ubuntu 20.04/22.04
# Usage: install-github-runner.sh <owner> <repo> <token> <group> <labels> <namePrefix> <version> <autoUpdate>
# Execution: Runs via CustomScript extension during VMSS instance provisioning
# ============================================================================

# Input Parameters
GITHUB_OWNER="${1:-}"
GITHUB_REPO="${2:-}"
GITHUB_TOKEN="${3:-}"
RUNNER_GROUP="${4:-Default}"
RUNNER_LABELS="${5:-azure,linux,x64}"
RUNNER_NAME_PREFIX="${6:-azure-runner}"
RUNNER_VERSION="${7:-latest}"
ENABLE_AUTO_UPDATE="${8:-true}"

# Validation
if [[ -z "$GITHUB_OWNER" ]] || [[ -z "$GITHUB_REPO" ]] || [[ -z "$GITHUB_TOKEN" ]]; then
  echo "❌ ERROR: Missing required parameters (owner, repo, token)"
  exit 1
fi

# Determine runner type (org-level vs repo-level)
if [[ "$GITHUB_REPO" == "$GITHUB_OWNER" ]]; then
  RUNNER_TYPE="organization"
  RUNNER_URL="https://github.com/${GITHUB_OWNER}"
  REGISTRATION_URL="https://api.github.com/orgs/${GITHUB_OWNER}/actions/runners/registration-token"
else
  RUNNER_TYPE="repository"
  RUNNER_URL="https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}"
  REGISTRATION_URL="https://api.github.com/repos/${GITHUB_OWNER}/${GITHUB_REPO}/actions/runners/registration-token"
fi

# Generate unique runner name (hostname + random suffix)
HOSTNAME=$(hostname)
RANDOM_SUFFIX=$(openssl rand -hex 4)
RUNNER_NAME="${RUNNER_NAME_PREFIX}-${HOSTNAME}-${RANDOM_SUFFIX}"

echo "🚀 GitHub Actions Runner Installation"
echo "======================================"
echo "Runner Type:  ${RUNNER_TYPE}"
echo "Runner URL:   ${RUNNER_URL}"
echo "Runner Name:  ${RUNNER_NAME}"
echo "Runner Group: ${RUNNER_GROUP}"
echo "Runner Labels: ${RUNNER_LABELS}"
echo "======================================"

# Install dependencies
echo "📦 Installing dependencies..."
sudo apt-get update
sudo apt-get install -y curl jq libicu70 || sudo apt-get install -y curl jq libicu66

# Create runner directory
RUNNER_DIR="/opt/actions-runner"
sudo mkdir -p "$RUNNER_DIR"
cd "$RUNNER_DIR"

# Download GitHub Actions runner
echo "⬇️  Downloading GitHub Actions runner (version: ${RUNNER_VERSION})..."
if [[ "$RUNNER_VERSION" == "latest" ]]; then
  RUNNER_VERSION=$(curl -s https://api.github.com/repos/actions/runner/releases/latest | jq -r .tag_name | sed 's/v//')
fi

RUNNER_PACKAGE="actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz"
RUNNER_DOWNLOAD_URL="https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/${RUNNER_PACKAGE}"

curl -o "${RUNNER_PACKAGE}" -L "${RUNNER_DOWNLOAD_URL}"
tar xzf "${RUNNER_PACKAGE}"
rm "${RUNNER_PACKAGE}"

# Fix ownership of all extracted files (runner runs as azureuser, not root)
echo "🔧 Setting correct file ownership for azureuser..."
sudo chown -R azureuser:azureuser "$RUNNER_DIR"

# Get registration token from GitHub API
echo "🔐 Retrieving runner registration token..."
REGISTRATION_TOKEN=$(curl -s -X POST \
  -H "Authorization: Bearer ${GITHUB_TOKEN}" \
  -H "Accept: application/vnd.github+json" \
  "${REGISTRATION_URL}" | jq -r .token)

if [[ -z "$REGISTRATION_TOKEN" ]] || [[ "$REGISTRATION_TOKEN" == "null" ]]; then
  echo "❌ ERROR: Failed to retrieve registration token"
  echo "Response from GitHub API:"
  curl -s -X POST \
    -H "Authorization: Bearer ${GITHUB_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    "${REGISTRATION_URL}"
  exit 1
fi

# Configure runner (non-interactive)
echo "⚙️  Configuring runner..."
sudo -u azureuser ./config.sh \
  --unattended \
  --url "${RUNNER_URL}" \
  --token "${REGISTRATION_TOKEN}" \
  --name "${RUNNER_NAME}" \
  --runnergroup "${RUNNER_GROUP}" \
  --labels "${RUNNER_LABELS}" \
  --work "_work" \
  --replace

# Install runner as systemd service
echo "🔧 Installing runner service..."
sudo ./svc.sh install azureuser
sudo ./svc.sh start

# Configure automatic updates (if enabled)
if [[ "$ENABLE_AUTO_UPDATE" == "true" ]]; then
  echo "🔄 Enabling runner auto-update..."
  # Auto-update is handled by GitHub Actions runner application
  # No additional configuration needed
fi

# Verify service status
sleep 5
SERVICE_STATUS=$(sudo ./svc.sh status)
echo "✅ Runner service status: ${SERVICE_STATUS}"

# Configure runner to prevent service restarts during workflows (Debian-based systems)
if command -v needrestart &> /dev/null; then
  echo "🛡️  Configuring needrestart to ignore runner service..."
  echo "\$nrconf{override_rc}{qr(^actions\.runner\..+\.service$)} = 0;" | \
    sudo tee /etc/needrestart/conf.d/actions_runner_services.conf
fi

echo "✅ GitHub Actions runner installation complete!"
echo "Runner Name: ${RUNNER_NAME}"
echo "Runner Status: Connected to GitHub"
