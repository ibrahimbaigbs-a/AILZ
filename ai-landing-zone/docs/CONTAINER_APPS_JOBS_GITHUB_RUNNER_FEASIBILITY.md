# Azure Container Apps Jobs for GitHub Runners - Feasibility Analysis

**Version:** 1.0  
**Last Updated:** January 28, 2026  
**Estimated Review Time:** 15-20 minutes  
**Difficulty:** ⭐⭐ Intermediate  

---

## 📚 Executive Summary

This document evaluates the feasibility of replacing VMSS-based GitHub self-hosted runners with **Azure Container Apps Jobs** as a serverless alternative, based on the [Microsoft official tutorial](https://learn.microsoft.com/en-us/azure/container-apps/tutorial-ci-cd-runners-jobs?tabs=bash&pivots=container-apps-jobs-self-hosted-ci-cd-github-actions). This approach addresses VM quota constraints and provides true serverless, pay-per-execution billing.

**Recommendation:** ✅ **APPLICABLE AND RECOMMENDED** for most AI Landing Zone CI/CD scenarios, with specific caveats documented below.

---

## 📚 Glossary of Terms

| Term | Definition |
|------|------------|
| **Container Apps Jobs** | Azure Container Apps feature for running containerized tasks that execute for a finite duration and exit |
| **KEDA** | Kubernetes Event-driven Autoscaling - powers the event-driven scaling in Container Apps |
| **Event-driven Job** | Job triggered by external events (e.g., GitHub workflow queue) rather than schedule or manual execution |
| **VMSS** | Virtual Machine Scale Set - traditional VM-based auto-scaling solution |
| **Ephemeral Runner** | Self-hosted runner that runs a single job and is automatically deregistered after completion |
| **HSPE** | High Scale Private Endpoints - Azure feature allowing more private endpoints per subnet |
| **PAT** | Personal Access Token - GitHub authentication credential for runner registration |

---

## 🎯 Problem Statement

### Current VMSS Challenges

| Challenge | Impact | Severity |
|-----------|--------|----------|
| **VM Quota Limits** | Deployment failures when quota exceeded | 🔴 High |
| **Idle Cost** | VMs running 24/7 even when no jobs queued | 🟡 Medium |
| **Scaling Latency** | 3-5 minutes to provision new VM instances | 🟡 Medium |
| **Maintenance Overhead** | OS patching, runner updates, disk management | 🟡 Medium |
| **Resource Waste** | Fixed capacity regardless of workload | 🟡 Medium |

### Container Apps Jobs Solution

| Benefit | Description | Impact |
|---------|-------------|--------|
| **No VM Quota Required** | Uses containerized compute, not VMs | ✅ Eliminates quota issues |
| **Pay-per-Execution** | Only pay when jobs are running | ✅ 60-80% cost reduction |
| **30-Second Scaling** | Event-driven scaling via KEDA | ✅ Faster job start |
| **Zero Maintenance** | Microsoft manages infrastructure | ✅ Reduced operational burden |
| **Scale to Zero** | No cost when no jobs queued | ✅ Ideal for variable workloads |

---

## ✅ Applicability Assessment

### Use Case Fit Analysis

| AI Landing Zone Workflow | Container Apps Jobs Compatible? | Notes |
|--------------------------|--------------------------------|-------|
| Bicep/Terraform deployments | ✅ Yes | Azure CLI works perfectly in containers |
| Azure resource provisioning | ✅ Yes | Uses Azure CLI/SDK |
| Python script execution | ✅ Yes | Python runtime easily containerized |
| .NET builds (.NET 6+) | ✅ Yes | Modern .NET works on Linux containers |
| Node.js/npm tasks | ✅ Yes | Node.js easily containerized |
| Security scanning (Checkov) | ✅ Yes | Python-based, containerized |
| Cost estimation scripts | ✅ Yes | Bash/Python scripts work fine |
| Private endpoint access | ✅ Yes | VNet integration supported |
| Docker builds (docker build) | ❌ No | **BLOCKER** - DinD not supported |
| Container Registry pushes (docker push) | ❌ No | **BLOCKER** - Docker CLI unavailable |

### Critical Blocker: Docker Support

> ⚠️ **CRITICAL LIMITATION**: Container Apps Jobs do NOT support running Docker commands inside containers. Any workflow steps that use `docker build`, `docker push`, `docker run`, or Docker Compose will FAIL.

**From Microsoft Documentation:**
> "Container apps and jobs don't support running Docker in containers. Any steps in your workflows that use Docker commands fail when run on a self-hosted runner or agent in a Container Apps job."

#### Impact Analysis for AI Landing Zone

| Workflow | Uses Docker? | Impact |
|----------|--------------|--------|
| `deploy-ailz-bicep-phased.yml` | ❌ No | ✅ Fully compatible |
| `deploy-ailz-terraform-phased.yml` | ❌ No | ✅ Fully compatible |
| `deploy-power-platform-*.yml` | ❌ No | ✅ Fully compatible |
| Developer Starter Kit workflows | ⚠️ Partial | Review for docker commands |
| MCP Server container builds | ✅ Yes (ACR Tasks) | Use `az acr build` instead of `docker build` |

**Mitigation for Docker Needs:**
- Use **Azure Container Registry Tasks** (`az acr build`) for container image builds
- Use **GitHub-hosted runners** for Docker-specific steps (hybrid approach)
- Use **Buildah** or **Kaniko** for rootless container builds (experimental)

---

## 🏗️ Architecture Integration

### Current AI Landing Zone Infrastructure

Your AI Landing Zone already has the required infrastructure for Container Apps Jobs:

| Component | Phase | Status | Notes |
|-----------|-------|--------|-------|
| Container Apps Environment | Phase 2 | ✅ Deployed | `cae-*` resource in phase-2-minimal.bicep |
| Container Registry (ACR) | Phase 2 | ✅ Deployed | For runner image storage |
| VNet Integration | Phase 1-2 | ✅ Deployed | ACA subnet with private endpoints |
| Private DNS Zones | Phase 1 | ✅ Deployed | `privatelink.azurecontainerapps.io` |
| Log Analytics | Phase 1 | ✅ Deployed | For job execution logs |
| Managed Identity | Phase 2 | ✅ Deployed | For ACR image pull |

### Proposed Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        GitHub Actions Workflow                               │
│  ┌─────────────────┐                                                         │
│  │ Workflow Trigger│ ──► GitHub API (workflow queue)                        │
│  └────────┬────────┘                                                         │
└───────────┼─────────────────────────────────────────────────────────────────┘
            │
            ▼ KEDA polls every 30s
┌─────────────────────────────────────────────────────────────────────────────┐
│                    Azure Container Apps Environment                          │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │                   Container Apps Job (Event-Driven)                    │   │
│  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐       │   │
│  │  │ Job Execution 1 │  │ Job Execution 2 │  │ Job Execution N │       │   │
│  │  │  (GitHub Runner)│  │  (GitHub Runner)│  │  (GitHub Runner)│       │   │
│  │  └─────────────────┘  └─────────────────┘  └─────────────────┘       │   │
│  │                                                                        │   │
│  │  Scale Rule: github-runner                                            │   │
│  │  - Polling: 30s                                                        │   │
│  │  - Min: 0, Max: 10                                                     │   │
│  │  - Target: 1 job per queued workflow                                   │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                               │
│  Private Endpoint ◄─── VNet Integration ───► AI Landing Zone Resources       │
│  (snet-pe-*)                                  (Storage, Key Vault, AI Search) │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## 📋 Implementation Requirements

### 1. Container Image Creation

**Runner Dockerfile** (based on Microsoft tutorial):

```dockerfile
FROM mcr.microsoft.com/dotnet/runtime-deps:8.0 AS base

# Install required dependencies
RUN apt-get update && apt-get install -y \
    curl \
    jq \
    git \
    unzip \
    libicu-dev \
    && rm -rf /var/lib/apt/lists/*

# Install Azure CLI (for AI Landing Zone deployments)
RUN curl -sL https://aka.ms/InstallAzureCLIDeb | bash

# Install Terraform (for Terraform deployments)
RUN curl -fsSL https://releases.hashicorp.com/terraform/1.9.0/terraform_1.9.0_linux_amd64.zip -o terraform.zip \
    && unzip terraform.zip \
    && mv terraform /usr/local/bin/ \
    && rm terraform.zip

# Install Bicep CLI
RUN az bicep install

# Install Python 3 + pip (for Checkov, scripts)
RUN apt-get update && apt-get install -y python3 python3-pip \
    && pip3 install checkov azure-identity

# Create runner directory
RUN mkdir -p /home/runner
WORKDIR /home/runner

# Download and install GitHub Actions runner
ARG RUNNER_VERSION=2.321.0
RUN curl -fsSL https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz -o runner.tar.gz \
    && tar xzf runner.tar.gz \
    && rm runner.tar.gz \
    && ./bin/installdependencies.sh

# Copy entrypoint script
COPY entrypoint.sh /home/runner/entrypoint.sh
RUN chmod +x /home/runner/entrypoint.sh

ENTRYPOINT ["/home/runner/entrypoint.sh"]
```

**Entrypoint Script** (`entrypoint.sh`):

```bash
#!/bin/bash
set -euo pipefail

# Get registration token from GitHub API
REGISTRATION_TOKEN=$(curl -s -X POST \
  -H "Authorization: token ${GITHUB_PAT}" \
  -H "Accept: application/vnd.github.v3+json" \
  "${REGISTRATION_TOKEN_API_URL}" | jq -r '.token')

# Register runner (ephemeral mode)
./config.sh \
  --url "${GH_URL}" \
  --token "${REGISTRATION_TOKEN}" \
  --name "aca-runner-$(hostname)" \
  --labels "azure,linux,container-apps,ai-landing-zone" \
  --unattended \
  --ephemeral

# Run the runner (single job, then exit)
./run.sh
```

### 2. Bicep Module for Container Apps Job

**New Module: `modules/container-apps-github-runner-job.bicep`**

```bicep
@description('Name of the Container Apps Job for GitHub Runner.')
param jobName string

@description('Resource ID of the Container Apps Environment.')
param containerAppsEnvironmentId string

@description('Container registry login server (e.g., myacr.azurecr.io).')
param containerRegistryLoginServer string

@description('Container image name and tag (e.g., github-runner:1.0).')
param containerImage string

@description('GitHub repository owner (organization or username).')
param githubOwner string

@description('GitHub repository name.')
param githubRepo string

@secure()
@description('GitHub Personal Access Token with repo scope.')
param githubPat string

@description('Maximum concurrent job executions.')
param maxExecutions int = 10

@description('Minimum job executions (set to 0 for scale-to-zero).')
param minExecutions int = 0

@description('Polling interval in seconds for checking GitHub queue.')
param pollingInterval int = 30

@description('Maximum job execution time in seconds (30 minutes default).')
param replicaTimeout int = 1800

@description('CPU allocation per job execution.')
param cpu string = '2.0'

@description('Memory allocation per job execution.')
param memory string = '4Gi'

@description('User-assigned managed identity resource ID for ACR pull.')
param userAssignedIdentityId string

@description('Tags to apply to the job.')
param tags object = {}

resource containerAppsJob 'Microsoft.App/jobs@2024-03-01' = {
  name: jobName
  location: resourceGroup().location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${userAssignedIdentityId}': {}
    }
  }
  properties: {
    environmentId: containerAppsEnvironmentId
    configuration: {
      triggerType: 'Event'
      replicaTimeout: replicaTimeout
      replicaRetryLimit: 0
      eventTriggerConfig: {
        replicaCompletionCount: 1
        parallelism: 1
        scale: {
          minExecutions: minExecutions
          maxExecutions: maxExecutions
          pollingInterval: pollingInterval
          rules: [
            {
              name: 'github-runner'
              type: 'github-runner'
              metadata: {
                githubAPIURL: 'https://api.github.com'
                owner: githubOwner
                runnerScope: 'repo'
                repos: githubRepo
                targetWorkflowQueueLength: '1'
              }
              auth: [
                {
                  secretRef: 'github-pat'
                  triggerParameter: 'personalAccessToken'
                }
              ]
            }
          ]
        }
      }
      secrets: [
        {
          name: 'github-pat'
          value: githubPat
        }
      ]
      registries: [
        {
          server: containerRegistryLoginServer
          identity: userAssignedIdentityId
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'github-runner'
          image: '${containerRegistryLoginServer}/${containerImage}'
          resources: {
            cpu: json(cpu)
            memory: memory
          }
          env: [
            {
              name: 'GITHUB_PAT'
              secretRef: 'github-pat'
            }
            {
              name: 'GH_URL'
              value: 'https://github.com/${githubOwner}/${githubRepo}'
            }
            {
              name: 'REGISTRATION_TOKEN_API_URL'
              value: 'https://api.github.com/repos/${githubOwner}/${githubRepo}/actions/runners/registration-token'
            }
          ]
        }
      ]
    }
  }
}

output jobId string = containerAppsJob.id
output jobName string = containerAppsJob.name
```

### 3. GitHub Actions Workflow Updates

**New Input Parameters:**

```yaml
# Container Apps Job Runner Configuration
aca-runner-enabled:
  description: '🚀 Enable Container Apps Jobs for GitHub Runners (serverless alternative to VMSS)'
  type: boolean
  required: false
  default: false
aca-runner-max-executions:
  description: '📊 Maximum concurrent runner executions (1-50)'
  type: number
  required: false
  default: 10
aca-runner-cpu:
  description: '⚡ CPU allocation per runner (0.25-4.0)'
  type: string
  required: false
  default: '2.0'
aca-runner-memory:
  description: '💾 Memory allocation per runner (0.5Gi-16Gi)'
  type: string
  required: false
  default: '4Gi'
```

---

## 💰 Cost Comparison

### VMSS (Current Approach)

| Component | Configuration | Monthly Cost (Est.) |
|-----------|---------------|---------------------|
| 2x Standard_D4s_v3 (idle) | 24/7 running | ~$280/month |
| Premium SSD (128 GB x 2) | Storage | ~$40/month |
| Network egress | ~100 GB/month | ~$10/month |
| **Total (24/7 running)** | | **~$330/month** |

### Container Apps Jobs (Proposed)

| Component | Configuration | Monthly Cost (Est.) |
|-----------|---------------|---------------------|
| Job executions | 2 CPU, 4 GB, 1000 jobs x 10 min avg | ~$35/month |
| ACR storage | Runner image (~2 GB) | ~$5/month |
| Network egress | ~100 GB/month | ~$10/month |
| **Total (1000 jobs/month)** | | **~$50/month** |

**Estimated Savings: ~85% ($280/month)**

> Note: Actual savings depend on job frequency and duration. Scale-to-zero provides maximum savings for variable workloads.

---

## 🚧 Blockers and Mitigations

### Blocker 1: No Docker-in-Docker Support

| Severity | Impact | Mitigation |
|----------|--------|------------|
| 🔴 High | Cannot run `docker build` in workflows | Use `az acr build` for container images |

**Workaround Implementation:**

```yaml
# Instead of:
- name: Build Docker image
  run: docker build -t myimage:latest .

# Use:
- name: Build container image with ACR Tasks
  run: |
    az acr build \
      --registry ${{ env.ACR_NAME }} \
      --image myimage:latest \
      --file Dockerfile .
```

### Blocker 2: PAT Expiration

| Severity | Impact | Mitigation |
|----------|--------|------------|
| 🟡 Medium | Runners fail after PAT expires | Implement PAT rotation automation |

**Mitigation:** Store PAT in Azure Key Vault with automated rotation:

```yaml
- name: Refresh GitHub PAT from Key Vault
  run: |
    GITHUB_PAT=$(az keyvault secret show \
      --vault-name ${{ secrets.KEY_VAULT_NAME }} \
      --name github-runner-pat \
      --query value -o tsv)
    az containerapp job secret set \
      --name ${{ env.RUNNER_JOB_NAME }} \
      --resource-group ${{ env.RESOURCE_GROUP }} \
      --secrets github-pat="${GITHUB_PAT}"
```

### Blocker 3: Private Repository Access

| Severity | Impact | Mitigation |
|----------|--------|------------|
| 🟢 Low | Fine-grained PAT scope required | Configure appropriate repository access |

**PAT Required Scopes:**
- `actions:read` - Read workflow runs
- `administration:read-write` - Register/deregister runners
- `metadata:read` - Repository metadata

---

## 🔐 Security Considerations

### Comparison: VMSS vs Container Apps Jobs

| Security Aspect | VMSS | Container Apps Jobs |
|-----------------|------|---------------------|
| Network Isolation | VNet + NSG + Private Endpoints | VNet Integration + Private Endpoints |
| Identity | System-Assigned MI | User-Assigned MI (recommended) |
| Secret Management | Key Vault + VM Extension | Container Apps Secrets (encrypted) |
| OS Patching | Manual/Automatic (VMSS policy) | Microsoft-managed container runtime |
| Attack Surface | Full VM OS | Minimal container runtime |
| Privilege Escalation | Possible (root access) | Limited (container sandbox) |

### Security Best Practices for Container Apps Jobs

1. **Use Fine-Grained PAT** - Limit to specific repositories, minimal scopes
2. **Enable VNet Integration** - Deploy in AI Landing Zone VNet for private access
3. **Use Managed Identity** - For ACR pull and Azure resource access
4. **Enable Defender for Containers** - Already deployed in Phase 1
5. **Store PAT in Key Vault** - With rotation policy

---

## 📋 Implementation Checklist

### Phase 1: Preparation (1 day)

- [ ] Review all current workflows for Docker command usage
- [ ] Create GitHub Fine-Grained PAT with required scopes
- [ ] Store PAT in Azure Key Vault
- [ ] Create User-Assigned Managed Identity for ACR pull
- [ ] Assign `acrPull` role to managed identity

### Phase 2: Container Image Build (1 day)

- [ ] Create Dockerfile for GitHub runner
- [ ] Create entrypoint.sh script
- [ ] Build and push image to ACR using `az acr build`
- [ ] Test image locally (optional)

### Phase 3: Infrastructure Deployment (1 day)

- [ ] Create `container-apps-github-runner-job.bicep` module
- [ ] Add parameters to Phase 2 or create new Phase for runner job
- [ ] Deploy Container Apps Job to existing environment
- [ ] Verify job creation in Azure Portal

### Phase 4: Workflow Integration (1 day)

- [ ] Update workflow to use `runs-on: self-hosted` with new labels
- [ ] Add Container Apps-specific labels (e.g., `container-apps`, `ai-landing-zone`)
- [ ] Test with simple workflow
- [ ] Monitor job executions in Azure Portal

### Phase 5: Validation and Migration (2 days)

- [ ] Run full deployment workflow on Container Apps runner
- [ ] Compare execution time with VMSS
- [ ] Verify private endpoint access works
- [ ] Document any issues or optimizations
- [ ] Decide on VMSS deprecation timeline

---

## 🔄 Migration Strategy

### Option A: Parallel Running (Recommended)

Run both VMSS and Container Apps Jobs simultaneously:

```yaml
runs-on: [self-hosted, linux, azure]  # Matches both VMSS and ACA

# Or use specific labels:
runs-on: [self-hosted, container-apps]  # ACA only
runs-on: [self-hosted, vmss]            # VMSS only
```

**Benefits:**
- Gradual migration with rollback capability
- Test Container Apps Jobs with low-risk workflows first
- Zero downtime during transition

### Option B: Direct Replacement

Replace VMSS entirely with Container Apps Jobs:

1. Deploy Container Apps Job
2. Update all workflows to use new runner labels
3. Disable/delete VMSS resources
4. Monitor for issues

**Benefits:**
- Immediate cost savings
- Simpler architecture

**Risks:**
- No fallback if issues discovered

### Recommended Approach

1. **Week 1-2:** Deploy Container Apps Job alongside VMSS
2. **Week 3-4:** Migrate non-critical workflows to Container Apps
3. **Week 5-6:** Migrate critical workflows, keep VMSS as fallback
4. **Week 7+:** Deprecate VMSS if Container Apps proves reliable

---

## 📊 Decision Matrix

| Criteria | Weight | VMSS Score | ACA Jobs Score | Notes |
|----------|--------|------------|----------------|-------|
| No Quota Issues | 25% | 2/5 | 5/5 | ACA uses container quotas, not VM quotas |
| Cost Efficiency | 25% | 2/5 | 5/5 | ~85% cost reduction with scale-to-zero |
| Scaling Speed | 15% | 3/5 | 4/5 | 30s vs 3-5 min cold start |
| Docker Support | 15% | 5/5 | 1/5 | **Critical gap for ACA** |
| Maintenance | 10% | 2/5 | 5/5 | Serverless = zero maintenance |
| Security | 10% | 4/5 | 4/5 | Both support VNet integration |
| **Weighted Total** | 100% | **2.65** | **4.05** | **ACA recommended if no Docker needed** |

---

## ✅ Recommendation

### Primary Recommendation: **Implement Container Apps Jobs**

Based on the analysis, Container Apps Jobs is **highly applicable** for the AI Landing Zone use case:

1. ✅ **No Docker commands** in current AILZ deployment workflows
2. ✅ **Infrastructure already exists** (Container Apps Environment in Phase 2)
3. ✅ **~85% cost reduction** potential
4. ✅ **Eliminates VM quota constraints** entirely
5. ✅ **VNet integration** maintains private endpoint access

### Implementation Priority

1. **High Priority:** Add Container Apps Job module to Phase 2
2. **Medium Priority:** Create runner container image with AILZ tools
3. **Low Priority:** Deprecate VMSS runner (after 4-6 weeks validation)

### When to Keep VMSS

Consider keeping VMSS if:
- Workflows require Docker-in-Docker (container builds)
- Jobs need persistent state between executions
- Execution time exceeds 30 minutes regularly
- Specialized hardware requirements (GPU, large memory)

---

## 📚 References

### Microsoft Documentation
- [Deploy self-hosted CI/CD runners with Container Apps Jobs](https://learn.microsoft.com/en-us/azure/container-apps/tutorial-ci-cd-runners-jobs?tabs=bash&pivots=container-apps-jobs-self-hosted-ci-cd-github-actions)
- [Container Apps Jobs Overview](https://learn.microsoft.com/en-us/azure/container-apps/jobs)
- [Container Apps Jobs Restrictions](https://learn.microsoft.com/en-us/azure/container-apps/jobs#jobs-restrictions)
- [VNet Integration for Container Apps](https://learn.microsoft.com/en-us/azure/container-apps/vnet-custom)

### GitHub Documentation
- [About self-hosted runners](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners)
- [Self-hosted runner security](https://docs.github.com/en/actions/security-guides/security-hardening-for-github-actions#hardening-for-self-hosted-runners)

### KEDA Scalers
- [GitHub Runner Scaler](https://keda.sh/docs/latest/scalers/github-runner/)

---

## 📝 Next Steps

1. **Review this analysis** with stakeholders
2. **Approve implementation** (estimated 4-5 days)
3. **Create GitHub PAT** and store in Key Vault
4. **Build runner container image** with AILZ tools
5. **Deploy Container Apps Job** to Phase 2 environment
6. **Test with non-critical workflows** first
7. **Migrate production workflows** after validation

---

## ✅ Implementation Status

> **Status: IMPLEMENTED** (January 2026)

### Bicep Implementation ✅

| Component | Status | Location |
|-----------|--------|----------|
| **Dockerfile** | ✅ Complete | `ai-landing-zone/bicep/scripts/github-runner/Dockerfile` |
| **Entrypoint Script** | ✅ Complete | `ai-landing-zone/bicep/scripts/github-runner/entrypoint.sh` |
| **Build Helper Script** | ✅ Complete | `ai-landing-zone/bicep/scripts/github-runner/build-runner-image.sh` |
| **Bicep Module** | ✅ Complete | `ai-landing-zone/bicep/infra/modules/container-apps-github-runner-job.bicep` |
| **Workflow Input** | ✅ Complete | `aca-github-runner` input in `deploy-ailz-bicep-phased.yml` |
| **Workflow Step** | ✅ Complete | "Deploy Container Apps GitHub Runner Job" step in Phase 2 |

### Terraform Implementation ✅

| Component | Status | Location |
|-----------|--------|----------|
| **Terraform Module** | ✅ Complete | `ai-landing-zone/terraform/modules/container_apps_github_runner/` |
| **Variables** | ✅ Complete | `ai-landing-zone/terraform/modules/container_apps_github_runner/variables.tf` |
| **Outputs** | ✅ Complete | `ai-landing-zone/terraform/modules/container_apps_github_runner/outputs.tf` |
| **README** | ✅ Complete | `ai-landing-zone/terraform/modules/container_apps_github_runner/README.md` |
| **Workflow Integration** | ⏳ Pending | Uses same Dockerfile as Bicep |

### Usage Instructions

#### Prerequisites
1. Create a GitHub PAT with these scopes:
   - `Actions`: Read and Write
   - `Administration`: Read and Write (for self-hosted runners)
2. Store the PAT as a repository secret named `RUNNER_GITHUB_PAT`

#### Deploying the Runner (Bicep)

1. Run the phased deployment workflow with the `aca-github-runner` input:
   ```yaml
   aca-github-runner: "your-org/your-repo"
   ```

2. The workflow will:
   - Build the runner image to ACR using ACR Tasks
   - Deploy a Container Apps Job with KEDA github-runner scaler
   - Register the runner with your repository

#### Using the Runner in Workflows

Target the runner in your workflow:
```yaml
jobs:
  deploy:
    runs-on: [self-hosted, aca-runner, linux, azure]
    steps:
      - uses: actions/checkout@v4
      # Your deployment steps...
```

---

*Document prepared by: GitHub Copilot (Claude Opus 4.5)*  
*For the AI Landing Zone team*
