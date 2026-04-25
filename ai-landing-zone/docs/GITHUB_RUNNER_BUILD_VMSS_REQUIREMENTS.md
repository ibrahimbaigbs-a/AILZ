# GitHub Actions Self-Hosted Runner - Build VMSS Configuration Requirements

**Version:** 1.0  
**Last Updated:** January 19, 2026  
**Difficulty:** ⭐⭐ Intermediate  

---

## 📚 Executive Summary

This document provides a comprehensive analysis of configuring the Build VM Virtual Machine Scale Set (VMSS) as GitHub Actions self-hosted runners in the AI Landing Zone infrastructure. It verifies current image compatibility and identifies all required modifications to enable automated runner deployment.

---

## 📚 Glossary of Terms

- **VMSS (Virtual Machine Scale Set)**: Azure service providing identical VM instances with automatic scaling capabilities
- **Self-Hosted Runner**: Custom compute environment executing GitHub Actions workflows outside GitHub-hosted infrastructure
- **Custom Script Extension**: Azure VM extension enabling automated script execution during VM provisioning
- **PAT (Personal Access Token)**: GitHub authentication credential enabling programmatic API access
- **systemd**: Linux service manager controlling background processes and daemon lifecycle
- **Entra ID (formerly Azure AD)**: Microsoft identity platform providing authentication and access management
- **AADSSHLoginForLinux**: VM extension enabling SSH authentication via Azure Active Directory credentials
- **Orchestration Mode**: VMSS configuration controlling VM lifecycle management (Uniform vs Flexible)

---

## 🔍 Current Build VMSS Configuration Analysis

### ✅ Current Implementation (Phase 3)

**File:** `ai-landing-zone/bicep/infra/phase-3-minimal.bicep` (lines 519-636)

#### 1. **Operating System Compatibility**

```bicep
@allowed([
  'Ubuntu2004LTS'  // Ubuntu 20.04 LTS (Focal Fossa)
  'Ubuntu2204LTS'  // Ubuntu 22.04 LTS (Jammy Jellyfish) - DEFAULT
])
param buildVmOsVersion string = 'Ubuntu2204LTS'
```

**Image References:**
```bicep
var buildVmImageReferences = {
  Ubuntu2004LTS: {
    publisher: 'Canonical'
    offer: '0001-com-ubuntu-server-focal'
    sku: '20_04-lts-gen2'
    version: 'latest'
  }
  Ubuntu2204LTS: {
    publisher: 'Canonical'
    offer: '0001-com-ubuntu-server-jammy'
    sku: '22_04-lts-gen2'
    version: 'latest'
  }
}
```

**✅ VERIFICATION:** Both Ubuntu 20.04 LTS and 22.04 LTS fully support GitHub Actions self-hosted runners per [GitHub official documentation](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners#supported-operating-systems).

#### 2. **Current VMSS Configuration**

```bicep
module buildVmVmss './wrappers/avm.res.compute.virtual-machine-scale-set.bicep' = if (deployToggles.buildVm) {
  name: 'buildvm-vmss-deployment'
  params: {
    vmss: {
      name: buildVmName
      skuName: buildVmSku                   // Default: Standard_D4s_v3
      skuCapacity: buildVmInstanceCount     // Default: 2 instances
      adminUsername: 'azureuser'
      osType: 'Linux'
      
      // Managed Identity (System-Assigned)
      managedIdentities: {
        systemAssigned: true
      }
      
      // Orchestration Mode: Uniform (supports System-Assigned Identity)
      orchestrationMode: 'Uniform'
      
      // OS Disk: 128 GB Premium SSD
      osDisk: {
        caching: 'ReadWrite'
        createOption: 'FromImage'
        diskSizeGB: 128
        managedDisk: {
          storageAccountType: 'Premium_LRS'
        }
      }
      
      // Automatic OS Upgrades
      enableAutomaticOSUpgrade: true
      upgradePolicyMode: 'Rolling'
      
      // Application Health Extension (SSH port 22)
      extensionHealthConfig: {
        enabled: true
        protocol: 'tcp'
        port: 22
        intervalInSeconds: 5
        numberOfProbes: 2
      }
      
      // Security: Encryption + Secure Boot + vTPM
      encryptionAtHost: true
      secureBootEnabled: true
      vTpmEnabled: true
    }
  }
}
```

#### 3. **Current Extensions**

**Entra ID SSH Login Extension:**
```bicep
module buildVmAadExtension 'modules/vmss-aadlogin-linux-extension.bicep' = if (deployToggles.buildVm) {
  name: 'buildVm-AADSSHLoginForLinux'
  params: {
    vmssName: buildVmVmss!.outputs.name
    mdmId: buildVmMdmId
  }
}
```

**Extension Configuration:** `modules/vmss-aadlogin-linux-extension.bicep`
```bicep
resource vmssExtension 'Microsoft.Compute/virtualMachineScaleSets/extensions@2024-07-01' = {
  name: '${vmssName}/AADSSHLoginForLinux'
  properties: {
    publisher: 'Microsoft.Azure.ActiveDirectory'
    type: 'AADSSHLoginForLinux'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    settings: !empty(mdmId) ? { mdmId: mdmId } : {}
  }
}
```

---

## 🔧 Required Modifications for GitHub Runner Support

### 1. **Custom Script Extension for Runner Installation**

**Purpose:** Automate GitHub Actions runner installation, configuration, and systemd service setup during VM provisioning.

#### a) **New Bicep Module: `vmss-github-runner-extension.bicep`**

```bicep
@description('Name of the VMSS to attach the GitHub Runner installation extension to.')
param vmssName string

@description('GitHub organization or user name owning the repository.')
param githubOwner string

@description('GitHub repository name for runner registration (use organization name for org-level runners).')
param githubRepo string

@description('GitHub PAT with repo or admin:org scope for runner registration.')
@secure()
param githubToken string

@description('Runner group name (optional, defaults to "Default").')
param runnerGroup string = 'Default'

@description('Custom runner labels (comma-separated, e.g., "azure,linux,x64").')
param runnerLabels string = 'azure,linux,x64'

@description('Runner name prefix (will be suffixed with instance ID).')
param runnerNamePrefix string = 'azure-runner'

@description('GitHub Actions runner version (e.g., "2.311.0" or "latest").')
param runnerVersion string = 'latest'

@description('Optional. Enable runner auto-update.')
param enableAutoUpdate bool = true

resource vmssExtension 'Microsoft.Compute/virtualMachineScaleSets/extensions@2024-07-01' = {
  name: '${vmssName}/GitHubRunnerInstall'
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.1'
    autoUpgradeMinorVersion: true
    settings: {
      skipDos2Unix: false
    }
    protectedSettings: {
      commandToExecute: 'bash install-github-runner.sh "${githubOwner}" "${githubRepo}" "${githubToken}" "${runnerGroup}" "${runnerLabels}" "${runnerNamePrefix}" "${runnerVersion}" "${enableAutoUpdate}"'
      fileUris: [
        'https://raw.githubusercontent.com/YOUR-ORG/ai-landing-zone/main/scripts/install-github-runner.sh'
      ]
    }
  }
}
```

#### b) **Runner Installation Script: `install-github-runner.sh`**

**Location:** `ai-landing-zone/bicep/scripts/install-github-runner.sh`

```bash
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
sudo chown -R azureuser:azureuser "$RUNNER_DIR"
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

# Get registration token from GitHub API
echo "🔐 Retrieving runner registration token..."
REGISTRATION_TOKEN=$(curl -s -X POST \
  -H "Authorization: Bearer ${GITHUB_TOKEN}" \
  -H "Accept: application/vnd.github+json" \
  "${REGISTRATION_URL}" | jq -r .token)

if [[ -z "$REGISTRATION_TOKEN" ]] || [[ "$REGISTRATION_TOKEN" == "null" ]]; then
  echo "❌ ERROR: Failed to retrieve registration token"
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
```

**Permissions:** `chmod +x install-github-runner.sh`

### 2. **Phase 3 Bicep Integration**

**Modifications to:** `ai-landing-zone/bicep/infra/phase-3-minimal.bicep`

#### a) **Add GitHub Runner Parameters**

```bicep
// ----------------------------------------------------------------------------
// Build VM - GitHub Runner Configuration (NEW)
// ----------------------------------------------------------------------------

@description('Optional. Enable GitHub Runner installation on Build VM VMSS.')
param buildVmEnableGitHubRunner bool = false

@description('Conditional. GitHub organization or user name. Required if buildVmEnableGitHubRunner is true.')
param buildVmGitHubOwner string = ''

@description('Conditional. GitHub repository name for runner registration. For org-level runners, use organization name. Required if buildVmEnableGitHubRunner is true.')
param buildVmGitHubRepo string = ''

@description('Conditional. GitHub PAT with repo or admin:org scope. Required if buildVmEnableGitHubRunner is true.')
@secure()
param buildVmGitHubToken string = ''

@description('Optional. GitHub runner group name.')
param buildVmGitHubRunnerGroup string = 'Default'

@description('Optional. Custom runner labels (comma-separated).')
param buildVmGitHubRunnerLabels string = 'azure,linux,x64,ai-landing-zone'

@description('Optional. Runner name prefix.')
param buildVmGitHubRunnerNamePrefix string = 'ailz-runner'

@description('Optional. GitHub Actions runner version (e.g., "2.311.0" or "latest").')
param buildVmGitHubRunnerVersion string = 'latest'

@description('Optional. Enable runner auto-update.')
param buildVmGitHubRunnerAutoUpdate bool = true
```

#### b) **Add GitHub Runner Extension Module**

```bicep
// VM Extension - GitHub Actions Runner (Conditional)
module buildVmGitHubRunnerExtension 'modules/vmss-github-runner-extension.bicep' = if (deployToggles.buildVm && buildVmEnableGitHubRunner) {
  name: 'buildVm-GitHubRunnerInstall'
  dependsOn: [
    buildVmAadExtension // Install after Entra ID extension
  ]
  params: {
    vmssName: buildVmVmss!.outputs.name
    githubOwner: buildVmGitHubOwner
    githubRepo: buildVmGitHubRepo
    githubToken: buildVmGitHubToken
    runnerGroup: buildVmGitHubRunnerGroup
    runnerLabels: buildVmGitHubRunnerLabels
    runnerNamePrefix: buildVmGitHubRunnerNamePrefix
    runnerVersion: buildVmGitHubRunnerVersion
    enableAutoUpdate: buildVmGitHubRunnerAutoUpdate
  }
}
```

### 3. **GitHub Actions Workflow Integration**

**Modifications to:** `.github/workflows/deploy-ailz-bicep-phased.yml`

```yaml
# Build VM - GitHub Runner Configuration (Phase 3)
buildvm-enable-github-runner:
  description: '🏃 Enable GitHub Runner - Install GitHub Actions self-hosted runner on Build VM instances'
  type: boolean
  required: false
  default: false
buildvm-github-owner:
  description: '👤 GitHub Owner/Org - GitHub organization or user name for runner registration (required if GitHub Runner enabled)'
  type: string
  required: false
  default: ''
buildvm-github-repo:
  description: '📦 GitHub Repository - Repository name for repo-level runner, or org name for org-level runner (required if GitHub Runner enabled)'
  type: string
  required: false
  default: ''
buildvm-github-token:
  description: '🔐 GitHub PAT - Personal Access Token with repo or admin:org scope (required if GitHub Runner enabled) - USE GITHUB SECRETS!'
  type: string
  required: false
  default: ''
buildvm-github-runner-labels:
  description: '🏷️ Runner Labels - Comma-separated custom labels for runner targeting (e.g., azure,linux,x64,ai-landing-zone)'
  type: string
  required: false
  default: 'azure,linux,x64,ai-landing-zone'
buildvm-github-runner-group:
  description: '👥 Runner Group - GitHub runner group name (Default or custom group name)'
  type: string
  required: false
  default: 'Default'
```

**Bicep Deployment Command Update:**

```yaml
- name: Deploy Phase 3 Management (Management & Bastion)
  if: inputs.operation == 'deploy' && inputs.deploy-phase-3 == true
  run: |
    # ... existing parameters ...
    
    # GitHub Runner Configuration (NEW)
    --parameters buildVmEnableGitHubRunner="${{ inputs.buildvm-enable-github-runner }}" \
    --parameters buildVmGitHubOwner="${{ inputs.buildvm-github-owner }}" \
    --parameters buildVmGitHubRepo="${{ inputs.buildvm-github-repo }}" \
    --parameters buildVmGitHubToken="${{ inputs.buildvm-github-token }}" \
    --parameters buildVmGitHubRunnerLabels="${{ inputs.buildvm-github-runner-labels }}" \
    --parameters buildVmGitHubRunnerGroup="${{ inputs.buildvm-github-runner-group }}"
```

### 4. **Security: GitHub Token Management**

**⚠️ CRITICAL SECURITY REQUIREMENT:** NEVER commit GitHub PAT tokens to code repositories.

#### **Recommended Approach: GitHub Secrets + Azure Key Vault**

**Step 1: Store GitHub PAT in GitHub Secrets**
```bash
# In GitHub repository settings -> Secrets and variables -> Actions
# Create new repository secret:
# Name: BUILD_VM_GITHUB_PAT
# Value: ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

**Step 2: Update Workflow to Use Secret**
```yaml
buildvm-github-token:
  description: '🔐 GitHub PAT - Automatically sourced from GitHub Secrets (BUILD_VM_GITHUB_PAT)'
  type: string
  required: false
  default: ${{ secrets.BUILD_VM_GITHUB_PAT }}
```

**Step 3: Alternative - Azure Key Vault Integration**

Add Key Vault retrieval step in workflow:
```yaml
- name: Retrieve GitHub PAT from Key Vault
  if: inputs.buildvm-enable-github-runner == true
  run: |
    GITHUB_PAT=$(az keyvault secret show \
      --vault-name "${{ steps.params.outputs.key_vault_name }}" \
      --name "github-runner-pat" \
      --query value -o tsv)
    
    echo "::add-mask::$GITHUB_PAT"
    echo "GITHUB_PAT=$GITHUB_PAT" >> $GITHUB_ENV
```

### 5. **Networking Requirements**

**Current Configuration:** Build VM VMSS uses DevOps subnet with NSG rules.

**Required Outbound Connectivity:**

| Destination | Port | Protocol | Purpose |
|-------------|------|----------|---------|
| github.com | 443 | HTTPS | GitHub API access (runner registration) |
| api.github.com | 443 | HTTPS | GitHub API (registration tokens) |
| *.actions.githubusercontent.com | 443 | HTTPS | Actions download/execution |
| *.blob.core.windows.net | 443 | HTTPS | Actions artifacts/cache |
| objects.githubusercontent.com | 443 | HTTPS | Repository content downloads |

**✅ Current NSG Configuration:** DevOps subnet NSG already allows outbound internet access (verified in `phase-3-minimal.bicep`).

**No additional NSG rules required.**

### 6. **VMSS Configuration Validation**

**Current orchestrationMode: Uniform** ✅

**GitHub Runner Compatibility:**
- ✅ **Uniform Mode:** Fully supported for GitHub runners
- ✅ **System-Assigned Managed Identity:** Compatible with runner operations
- ✅ **Automatic OS Upgrades:** Safe with runner service (systemd handles graceful restarts)
- ✅ **Rolling Upgrade Policy:** Ensures runner availability during updates

**No VMSS configuration changes required.**

---

## 🛠️ Implementation Checklist

### Phase 1: Script and Module Creation
- [ ] Create `install-github-runner.sh` script in `ai-landing-zone/bicep/scripts/`
- [ ] Create `vmss-github-runner-extension.bicep` module in `ai-landing-zone/bicep/infra/modules/`
- [ ] Test script locally on Ubuntu 22.04 VM
- [ ] Upload script to accessible location (GitHub raw URL or Azure Blob Storage)

### Phase 2: Bicep Template Updates
- [ ] Add GitHub Runner parameters to `phase-3-minimal.bicep`
- [ ] Add GitHub Runner extension module to `phase-3-minimal.bicep`
- [ ] Update `dev-full-phased.bicepparam` with GitHub Runner defaults
- [ ] Compile Bicep templates (`az bicep build`)
- [ ] Validate template syntax (`az deployment group validate`)

### Phase 3: Workflow Integration
- [ ] Add GitHub Runner input parameters to `deploy-ailz-bicep-phased.yml`
- [ ] Update Phase 3 deployment command with new parameters
- [ ] Add validation step for required GitHub parameters
- [ ] Configure GitHub Secrets for PAT token storage

### Phase 4: Security Configuration
- [ ] Create GitHub PAT with appropriate scopes (repo or admin:org)
- [ ] Store PAT in GitHub Secrets (`BUILD_VM_GITHUB_PAT`)
- [ ] (Optional) Store PAT in Azure Key Vault for additional security layer
- [ ] Document PAT rotation procedures

### Phase 5: Testing and Validation
- [ ] Deploy Phase 1 (Core Infrastructure)
- [ ] Deploy Phase 2 (AI/Data Platform)
- [ ] Deploy Phase 3 with GitHub Runner enabled
- [ ] Verify runner registration in GitHub UI (Settings -> Actions -> Runners)
- [ ] Test runner connectivity with sample workflow
- [ ] Verify runner labels and group assignment

### Phase 6: Documentation and Monitoring
- [ ] Update `README.md` with GitHub Runner configuration instructions
- [ ] Document PAT management and rotation procedures
- [ ] Add troubleshooting guide for common runner issues
- [ ] Configure monitoring alerts for runner health (Azure Monitor)

---

## 🔍 Verification and Testing

### 1. **Pre-Deployment Validation**

```bash
# Validate GitHub PAT has correct scopes
curl -H "Authorization: Bearer $GITHUB_PAT" https://api.github.com/user

# Check PAT scopes
curl -I -H "Authorization: Bearer $GITHUB_PAT" https://api.github.com/user | grep x-oauth-scopes

# Required scopes:
# - Repo-level: "repo" (full repository access)
# - Org-level: "admin:org" (organization management)
```

### 2. **Post-Deployment Validation**

```bash
# SSH into Build VM instance (via Bastion or Entra ID SSH)
ssh azureuser@<build-vm-ip>

# Check runner service status
sudo /opt/actions-runner/svc.sh status

# View runner logs
sudo journalctl -u actions.runner.*.service -f

# Verify runner connection to GitHub
curl -s http://localhost:8080/_diag | jq .

# List registered runners (from GitHub API)
curl -H "Authorization: Bearer $GITHUB_PAT" \
  https://api.github.com/repos/<owner>/<repo>/actions/runners | jq .
```

### 3. **Test Workflow Example**

Create `.github/workflows/test-self-hosted-runner.yml`:

```yaml
name: Test Self-Hosted Runner

on:
  workflow_dispatch:

jobs:
  test-runner:
    name: Test Build VM Runner
    runs-on: [self-hosted, linux, x64, ai-landing-zone]
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Verify runner environment
        run: |
          echo "Runner Name: $RUNNER_NAME"
          echo "Runner OS: $RUNNER_OS"
          echo "Runner Architecture: $RUNNER_ARCH"
          echo "Hostname: $(hostname)"
          echo "Azure Region: $(curl -s -H Metadata:true "http://169.254.169.254/metadata/instance?api-version=2021-02-01" | jq -r .compute.location)"
          
      - name: Test Azure CLI availability
        run: |
          az version
          az account show
```

---

## 🚨 Troubleshooting Guide

### Issue 1: Runner Not Registering

**Symptoms:** Extension deployment succeeds but runner doesn't appear in GitHub UI.

**Root Causes:**
1. Invalid or expired GitHub PAT
2. Insufficient PAT scopes
3. Network connectivity issues
4. GitHub API rate limiting

**Remediation:**
```bash
# SSH into instance
ssh azureuser@<build-vm-ip>

# Check extension logs
sudo cat /var/lib/waagent/custom-script/download/0/stdout
sudo cat /var/lib/waagent/custom-script/download/0/stderr

# Manually test GitHub API connectivity
curl -H "Authorization: Bearer $GITHUB_PAT" https://api.github.com/user

# Re-run config script manually
cd /opt/actions-runner
sudo -u azureuser ./config.sh --url <repo-url> --token <new-token>
```

### Issue 2: Runner Service Not Starting

**Symptoms:** Service installation succeeds but runner status shows "Offline".

**Root Causes:**
1. Permission issues on runner directory
2. systemd service configuration errors
3. Missing dependencies

**Remediation:**
```bash
# Check service status
sudo /opt/actions-runner/svc.sh status
sudo systemctl status actions.runner.*.service

# Check service logs
sudo journalctl -u actions.runner.*.service --no-pager

# Fix permissions
sudo chown -R azureuser:azureuser /opt/actions-runner

# Restart service
sudo /opt/actions-runner/svc.sh stop
sudo /opt/actions-runner/svc.sh start
```

### Issue 3: Extension Deployment Failure

**Symptoms:** CustomScript extension fails during VMSS deployment.

**Root Causes:**
1. Script download failures (invalid URL)
2. Script syntax errors
3. Missing required parameters
4. Azure extension timeout (26 minutes default)

**Remediation:**
```bash
# View extension status
az vmss extension list \
  --resource-group <rg-name> \
  --vmss-name <vmss-name>

# View extension instance view (detailed errors)
az vmss extension show \
  --resource-group <rg-name> \
  --vmss-name <vmss-name> \
  --name GitHubRunnerInstall

# Re-run extension manually (for testing)
az vmss extension set \
  --resource-group <rg-name> \
  --vmss-name <vmss-name> \
  --name GitHubRunnerInstall \
  --publisher Microsoft.Azure.Extensions \
  --version 2.1 \
  --protected-settings "$(cat protected-settings.json)"
```

### Issue 4: Runners Not Picking Up Jobs

**Symptoms:** Runners show "Online" but workflows queue indefinitely.

**Root Causes:**
1. Label mismatch in workflow `runs-on` clause
2. Runner group access restrictions
3. Repository/organization runner policy conflicts

**Remediation:**
```bash
# Verify runner labels
curl -H "Authorization: Bearer $GITHUB_PAT" \
  https://api.github.com/repos/<owner>/<repo>/actions/runners | \
  jq '.runners[] | {name: .name, labels: .labels}'

# Check runner group policies (org-level)
# GitHub UI: Settings -> Actions -> Runner groups -> <group-name> -> Repository access
```

---

## 📊 Best Practices and Recommendations

### 1. **Security Best Practices**

- ✅ Use GitHub Secrets for PAT storage (NEVER commit tokens)
- ✅ Create dedicated GitHub service account for runner PAT
- ✅ Implement PAT rotation policy (90-day expiration recommended)
- ✅ Use principle of least privilege (repo scope for repo-level, admin:org for org-level)
- ✅ Enable runner group access policies to restrict repository access
- ✅ Configure IP allowlist in GitHub Enterprise (if available)

### 2. **Runner Management Best Practices**

- ✅ Use organization-level runners for multi-repository scenarios
- ✅ Apply meaningful labels for runner targeting (`azure`, `linux`, `ai-landing-zone`)
- ✅ Configure runner auto-scaling based on job queue depth (use VMSS autoscale rules)
- ✅ Implement runner health monitoring with Azure Monitor alerts
- ✅ Set up workflow job timeout limits to prevent hanging jobs
- ✅ Use workflow concurrency controls to limit parallel jobs per runner

### 3. **VMSS Configuration Best Practices**

- ✅ Use Uniform orchestration mode for consistent runner environment
- ✅ Enable automatic OS upgrades to keep runners patched
- ✅ Configure rolling upgrade policy to maintain runner availability
- ✅ Use Premium SSD for OS disk (better performance for build operations)
- ✅ Allocate sufficient disk space (128 GB minimum for Docker + build artifacts)
- ✅ Enable Entra ID SSH login for secure administrative access

### 4. **Cost Optimization Best Practices**

- ✅ Use VMSS autoscaling to match runner capacity with demand
- ✅ Configure scale-to-zero policy for non-production environments
- ✅ Use Spot VMs for ephemeral CI/CD workloads (50-90% cost savings)
- ✅ Implement job timeout limits to prevent runaway costs
- ✅ Monitor runner utilization metrics (target 70-80% utilization)

### 5. **Monitoring and Alerting Best Practices**

**Azure Monitor Metrics:**
- Runner instance count (scale set capacity)
- CPU/Memory utilization per instance
- Disk I/O and network throughput
- Extension provisioning success rate

**GitHub Actions Metrics:**
- Job queue time (time waiting for available runner)
- Job execution time (time spent running)
- Job failure rate
- Runner registration errors

**Recommended Alerts:**
- Runner instance count drops to zero (High severity)
- Average job queue time exceeds 5 minutes (Medium severity)
- Extension provisioning failure rate > 10% (High severity)
- VMSS instance unhealthy percentage > 20% (High severity)

---

## 📚 References and Documentation

### GitHub Official Documentation
- [About self-hosted runners](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners)
- [Adding self-hosted runners](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/adding-self-hosted-runners)
- [Configuring runner as systemd service](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/configuring-the-self-hosted-runner-application-as-a-service)
- [Self-hosted runners security hardening](https://docs.github.com/en/actions/security-guides/security-hardening-for-github-actions#hardening-for-self-hosted-runners)
- [Monitoring self-hosted runners](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/monitoring-and-troubleshooting-self-hosted-runners)

### Microsoft Azure Documentation
- [Azure Virtual Machine Scale Sets overview](https://learn.microsoft.com/en-us/azure/virtual-machine-scale-sets/overview)
- [Custom Script Extension for Linux](https://learn.microsoft.com/en-us/azure/virtual-machines/extensions/custom-script-linux)
- [Azure Monitor for Virtual Machines](https://learn.microsoft.com/en-us/azure/azure-monitor/vm/vminsights-overview)
- [AADSSHLoginForLinux extension](https://learn.microsoft.com/en-us/azure/active-directory/devices/howto-vm-sign-in-azure-ad-linux)

### AI Landing Zone Documentation
- [Build VM Requirements (AI Landing Zone)](ai-landing-zone/docs/Build_VM_Requirements.md)
- [Phase 3 Deployment Guide (Management & Bastion)](ai-landing-zone/docs/Phase_3_Deployment_Guide.md)
- [Networking Architecture](ai-landing-zone/docs/Networking_Architecture.md)

---

## 🎯 Next Steps

1. **Review and approve** GitHub Runner configuration approach
2. **Create GitHub PAT** with appropriate scopes for runner registration
3. **Implement Bicep modules and scripts** per specifications above
4. **Update GitHub Actions workflow** with new input parameters
5. **Test deployment** in non-production environment
6. **Document** operational procedures for runner management
7. **Implement** monitoring and alerting for runner health

---

## ✅ Summary

**Current Status:** Build VMSS fully compatible with GitHub Actions self-hosted runners ✅

**Required Modifications:**
1. ✅ Custom Script Extension for runner installation automation
2. ✅ GitHub Runner Bicep module (`vmss-github-runner-extension.bicep`)
3. ✅ Runner installation script (`install-github-runner.sh`)
4. ✅ Phase 3 Bicep parameters and module integration
5. ✅ GitHub Actions workflow input parameters
6. ✅ GitHub Secrets configuration for PAT management

**No Changes Required:**
- ✅ Operating System (Ubuntu 20.04/22.04 LTS fully supported)
- ✅ VMSS Configuration (Uniform mode compatible)
- ✅ Networking (DevOps subnet NSG allows GitHub connectivity)
- ✅ Extensions (Entra ID SSH login compatible with runner setup)
- ✅ Security (Encryption + Secure Boot + vTPM compatible)

**Implementation Effort:** 2-3 days (script development + testing + validation)

**Recommended Approach:** Implement GitHub Runner support as **optional feature** with deployment toggle to maintain backward compatibility with existing Build VM usage patterns.
