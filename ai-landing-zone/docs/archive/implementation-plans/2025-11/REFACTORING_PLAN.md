# AI Landing Zone Template Refactoring Plan
## Multi-Resource Group Architecture

**Document Version:** 1.0  
**Date:** November 5, 2025  
**Status:** Draft for Review  
**Owner:** AI Landing Zone Team

---

## Executive Summary

### Problem Statement
The current AI Landing Zone template deploys 50+ Azure Verified Modules (AVMs) into a single resource group, resulting in:
- **Template size**: Exceeds Azure Resource Manager API limits (~4-6MB)
- **Deployment failures**: HTTP 413 errors in GitHub Actions workflows
- **Operational complexity**: Single blast radius for all infrastructure changes
- **Management overhead**: Difficulty isolating failures and tracking deployment history

### Proposed Solution
Refactor the monolithic template into **4-5 logically-separated resource groups** following Azure Landing Zone best practices:
1. **Networking Foundation** (NSGs, VNets, DNS, Public IPs, Peering)
2. **Platform Services** (Monitoring, Container Platform, Key Vault, Storage)
3. **AI/ML Services** (AI Foundry, Cognitive Services, Search, Cosmos DB)
4. **Gateway & Security** (Application Gateway, API Management, Firewall)
5. **Compute & Power Platform** (VMs, Bot Service, Power Platform, Fabric)

### Expected Benefits
- ✅ **Deployment reliability**: Each template stays under API size limits
- ✅ **Faster deployments**: Parallel resource group deployments reduce total time
- ✅ **Better isolation**: Failures in one RG don't impact others
- ✅ **Granular RBAC**: Separate permissions for networking vs. application teams
- ✅ **Simplified troubleshooting**: Smaller deployment scopes easier to debug
- ✅ **GitHub Actions compatibility**: All deployments work within API constraints

---

## Current Architecture Analysis

### Template Statistics
- **Total lines of code**: 4,513 (main.bicep)
- **AVM wrappers**: 28 modules
- **Resource categories**: 21 major sections
- **Dependencies**: ~150 inter-module references
- **Current RG pattern**: Single resource group (`rg-AI-Landing-Zone-v1`)

### Resource Distribution (by count)
```
Network Security Groups:    8 modules (Agent, PE, AppGw, APIM, ACA, Jumpbox, DevOps, Bastion)
Virtual Networks:           2 modules (Primary, Secondary with 7+ subnets each)
Private DNS Zones:         14 modules (One per service: APIM, Cognitive, OpenAI, Search, etc.)
Private Endpoints:          8 modules (App Config, APIM, ACA, ACR, Blob, Cosmos, Search, Key Vault)
Public IPs:                 2 modules (Application Gateway, Azure Firewall)
VNet Peering:               3 modules (Hub config, Spoke with peering, Reverse peering)
Observability:              2 modules (Log Analytics, Application Insights)
Container Platform:         2 modules (Container Apps Environment, Container Registry)
Storage:                    1 module  (Storage Account)
AI/Data Services:           7 modules (App Config, Cosmos DB, Key Vault, AI Search, APIM, Fabric, Bot)
AI Foundry:                 1 module  (Foundry Hub)
Gateways/Security:          4 modules (WAF Policy, App Gateway, Firewall Policy, Firewall)
Compute:                    2 modules (Build VM, Jump VM)
Power Platform:             1 module  (Enterprise Policy)
Logic Apps:                 1 module  (Standard Plan)
```

### Dependency Graph (Critical Paths)
```
NSGs → VNets → Private DNS Zones → Platform Services → Private Endpoints
                                  ↓
                           Log Analytics → All Services (diagnostics)
                                  ↓
VNets → Subnets → Service Integration (APIM, ACA, Power Platform)
                                  ↓
                           VNet Peering → Hub Integration
                                  ↓
Key Vault → AI Services (encryption keys, secrets)
                                  ↓
Container Registry → Container Apps → AI Workloads
```

---

## Proposed Architecture

### Resource Group Structure

#### **1. Networking Foundation RG** (`rg-ailz-networking-{env}`)
**Purpose**: Foundation layer providing network isolation and connectivity

**Resources** (17 modules):
- Network Security Groups (8): Agent, PE, AppGw, APIM, ACA, Jumpbox, DevOps, Bastion
- Virtual Networks (2): Primary VNet, Secondary VNet (with all subnets)
- Private DNS Zones (14): APIM, Cognitive Services, OpenAI, AI Services, Search, Cosmos SQL, Blob, Key Vault, App Config, Container Apps, ACR, Application Insights
- Public IP Addresses (2): Application Gateway PIP, Azure Firewall PIP
- VNet Peering (3): Hub peering config, Spoke with peering, Reverse peering

**Dependencies**: None (foundation layer)

**Deployment order**: 1st (blocking all others)

**CAF naming examples**:
- `nsg-agent-ailz-dev-eus-001`
- `vnet-primary-ailz-dev-eus-001`
- `pdns-privatelink-blob-core-windows-net`
- `pip-appgw-ailz-dev-eus-001`

**Size estimate**: ~800 lines Bicep, ~15 Terraform files

---

#### **2. Platform Services RG** (`rg-ailz-platform-{env}`)
**Purpose**: Shared platform infrastructure for monitoring, storage, and container orchestration

**Resources** (6 modules):
- Log Analytics Workspace (1): Central monitoring sink
- Application Insights (1): Application telemetry
- Container Apps Environment (1): Managed container orchestration
- Container Registry (1): Private container images
- Storage Account (1): Data lake, blob storage
- Key Vault (1): Secrets, keys, certificates management

**Dependencies**:
- Requires: Networking RG (VNet, Subnets, Private DNS Zones)
- Consumed by: All application and AI services

**Deployment order**: 2nd

**CAF naming examples**:
- `log-ailz-dev-eus-001`
- `appi-ailz-dev-eus-001`
- `cae-ailz-dev-eus-001`
- `cr-ailz-dev-eus-001`
- `st-ailz-dev-eus-001`
- `kv-ailz-dev-eus-001`

**Size estimate**: ~600 lines Bicep, ~8 Terraform files

**Inter-RG connections**:
- Private Endpoints → Networking RG (subnets)
- Diagnostics → Log Analytics (within this RG)

---

#### **3. AI/ML Services RG** (`rg-ailz-aiservices-{env}`)
**Purpose**: Core AI/ML capabilities including AI Foundry, Cognitive Services, Search, and data stores

**Resources** (7 modules):
- App Configuration Store (1): Feature flags, configuration
- Cosmos DB Account (1): NoSQL database for AI data
- AI Search Service (1): Vector search, RAG patterns
- AI Foundry Hub (1): Model management, prompt flow
- Microsoft Fabric Capacity (1): Data processing
- Bot Service (1): Conversational AI channels
- Bing Grounding (1): Web grounding for AI

**Dependencies**:
- Requires: Networking RG (Private DNS, subnets)
- Requires: Platform RG (Key Vault, Log Analytics, Storage)
- Integration: Container Registry (for custom AI containers)

**Deployment order**: 3rd (can run parallel with Gateway RG)

**CAF naming examples**:
- `appcs-ailz-dev-eus-001`
- `cosmos-ailz-dev-eus-001`
- `srch-ailz-dev-eus-001`
- `aih-ailz-dev-eus-001`
- `fc-ailz-dev-eus-001`
- `bot-ailz-dev-eus-001`

**Size estimate**: ~1,200 lines Bicep, ~12 Terraform files

**Inter-RG connections**:
- Private Endpoints → Networking RG (PE subnet)
- Secrets → Platform RG (Key Vault)
- Monitoring → Platform RG (Log Analytics)
- Container images → Platform RG (Container Registry)

---

#### **4. Gateway & Security RG** (`rg-ailz-gateway-{env}`)
**Purpose**: Traffic ingress, API management, and network security enforcement

**Resources** (4 modules):
- Web Application Firewall Policy (1): L7 protection rules
- Application Gateway (1): Ingress controller, TLS termination
- Azure Firewall Policy (1): Network rules, threat intelligence
- Azure Firewall (1): Hub security appliance

**Dependencies**:
- Requires: Networking RG (VNet, subnets, Public IPs)
- Requires: Platform RG (Key Vault for certificates, Log Analytics)
- Protects: AI Services RG, Platform RG

**Deployment order**: 3rd (can run parallel with AI Services RG)

**CAF naming examples**:
- `wafpol-ailz-dev-eus-001`
- `agw-ailz-dev-eus-001`
- `afwpol-ailz-dev-eus-001`
- `afw-ailz-dev-eus-001`

**Size estimate**: ~500 lines Bicep, ~6 Terraform files

**Inter-RG connections**:
- Backend pools → AI Services RG (APIM, Container Apps)
- Certificates → Platform RG (Key Vault)
- Monitoring → Platform RG (Log Analytics)

---

#### **5. Compute & Integration RG** (`rg-ailz-compute-{env}`)
**Purpose**: Compute resources, Power Platform integration, and Logic Apps orchestration

**Resources** (5 modules):
- Build VM (Linux) (1): CI/CD agents
- Jump VM (Windows) (1): Bastion access
- API Management Service (1): API gateway, developer portal
- Power Platform Enterprise Policy (1): VNet injection for Copilot Studio
- Logic Apps Standard Plan (1): Workflow orchestration

**Dependencies**:
- Requires: Networking RG (VNet, subnets, NSGs)
- Requires: Platform RG (Log Analytics, Key Vault)
- Integration: AI Services RG (Cognitive Services, Bot Service)

**Deployment order**: 4th (final tier, depends on all others)

**CAF naming examples**:
- `vm-build-ailz-dev-eus-001`
- `vm-jump-ailz-dev-eus-001`
- `apim-ailz-dev-eus-001`
- `ppe-ailz-dev-eus-001`
- `laplan-ailz-dev-eus-001`

**Size estimate**: ~800 lines Bicep, ~10 Terraform files

**Inter-RG connections**:
- Network integration → Networking RG (subnets)
- API backends → AI Services RG (Cognitive Services, Search)
- Certificates/secrets → Platform RG (Key Vault)
- Monitoring → Platform RG (Log Analytics)

---

## Deployment Orchestration Strategy

### Sequential Deployment Flow
```
┌─────────────────────────────────────────────────────────────┐
│ 1. NETWORKING RG (Foundation)                               │
│    - All NSGs, VNets, DNS Zones, Public IPs                 │
│    - No dependencies, pure infrastructure                   │
│    - ETA: 10-15 minutes                                     │
└─────────────────┬───────────────────────────────────────────┘
                  │
                  ↓
┌─────────────────────────────────────────────────────────────┐
│ 2. PLATFORM RG (Shared Services)                            │
│    - Log Analytics, App Insights, Storage, Key Vault, etc.  │
│    - Depends: Networking RG (for private endpoints)         │
│    - ETA: 8-12 minutes                                      │
└─────────────────┬───────────────────────────────────────────┘
                  │
         ┌────────┴────────┐
         ↓                 ↓
┌──────────────────┐  ┌─────────────────────────┐
│ 3a. AI/ML RG     │  │ 3b. GATEWAY/SECURITY RG │
│ (Parallel)       │  │ (Parallel)              │
│ - AI Foundry     │  │ - App Gateway           │
│ - Cognitive Svcs │  │ - Azure Firewall        │
│ - Search, Cosmos │  │ - WAF Policies          │
│ ETA: 15-20 min   │  │ ETA: 12-18 min          │
└────────┬─────────┘  └──────────┬──────────────┘
         │                       │
         └───────────┬───────────┘
                     ↓
┌─────────────────────────────────────────────────────────────┐
│ 4. COMPUTE & INTEGRATION RG (Final)                         │
│    - VMs, APIM, Power Platform, Logic Apps                  │
│    - Depends: All other RGs                                 │
│    - ETA: 10-15 minutes                                     │
└─────────────────────────────────────────────────────────────┘

Total deployment time: ~45-70 minutes (vs. current timeout/failure)
```

### Orchestration Implementation Options

#### **Option A: Bash/PowerShell Script Orchestration** (Recommended for MVP)
**Pros**: Simple, works locally and in pipelines, easy to debug
**Cons**: No state tracking, manual retry logic

```bash
#!/bin/bash
# deploy-ailz-multi-rg.sh

# 1. Deploy Networking Foundation
az deployment group create \
  --resource-group rg-ailz-networking-dev \
  --template-file bicep/networking/main.bicep \
  --parameters @params/networking-dev.bicepparam

# 2. Deploy Platform Services
az deployment group create \
  --resource-group rg-ailz-platform-dev \
  --template-file bicep/platform/main.bicep \
  --parameters @params/platform-dev.bicepparam \
  --parameters vnetResourceId=$(az network vnet show ...)

# 3. Parallel AI & Gateway deployments
az deployment group create \
  --resource-group rg-ailz-aiservices-dev \
  --template-file bicep/ai-services/main.bicep \
  --parameters @params/ai-services-dev.bicepparam \
  --no-wait  # Non-blocking

az deployment group create \
  --resource-group rg-ailz-gateway-dev \
  --template-file bicep/gateway/main.bicep \
  --parameters @params/gateway-dev.bicepparam \
  --no-wait  # Non-blocking

# Wait for parallel deployments
az deployment group wait --created --resource-group rg-ailz-aiservices-dev
az deployment group wait --created --resource-group rg-ailz-gateway-dev

# 4. Deploy Compute & Integration
az deployment group create \
  --resource-group rg-ailz-compute-dev \
  --template-file bicep/compute/main.bicep \
  --parameters @params/compute-dev.bicepparam
```

#### **Option B: Bicep Modules with Subscription Scope**
**Pros**: Single entry point, Bicep-native dependencies, type safety
**Cons**: Still large orchestrator template, complexity in cross-RG references

```bicep
targetScope = 'subscription'

// 1. Networking RG and deployment
resource networkingRG 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: 'rg-ailz-networking-${env}'
  location: location
}

module networking 'modules/networking/main.bicep' = {
  scope: networkingRG
  name: 'networking-deployment'
  params: { /* ... */ }
}

// 2. Platform RG (depends on networking)
resource platformRG 'Microsoft.Resources/resourceGroups@2021-04-01' = {
  name: 'rg-ailz-platform-${env}'
  location: location
}

module platform 'modules/platform/main.bicep' = {
  scope: platformRG
  name: 'platform-deployment'
  params: {
    vnetResourceId: networking.outputs.vnetId
    // ...
  }
  dependsOn: [networking]
}
// ... etc
```

#### **Option C: GitHub Actions Workflow with Jobs** (Recommended for Production)
**Pros**: Built-in parallelization, artifact passing, approval gates, audit trail
**Cons**: More complex YAML, requires workflow expertise

```yaml
name: Deploy AI Landing Zone (Multi-RG)

on:
  workflow_dispatch:
    inputs:
      environment:
        type: choice
        options: [dev, test, prod]

jobs:
  deploy-networking:
    runs-on: ubuntu-latest
    environment: ${{ inputs.environment }}
    outputs:
      vnet-id: ${{ steps.deploy.outputs.vnetId }}
      pe-subnet-id: ${{ steps.deploy.outputs.peSubnetId }}
    steps:
      - uses: azure/login@v2
      - name: Deploy Networking RG
        id: deploy
        run: |
          az deployment group create \
            --resource-group rg-ailz-networking-${{ inputs.environment }} \
            --template-file bicep/networking/main.bicep
          echo "vnetId=$(az network vnet show ...)" >> $GITHUB_OUTPUT

  deploy-platform:
    needs: [deploy-networking]
    runs-on: ubuntu-latest
    environment: ${{ inputs.environment }}
    outputs:
      log-analytics-id: ${{ steps.deploy.outputs.logAnalyticsId }}
      key-vault-id: ${{ steps.deploy.outputs.keyVaultId }}
    steps:
      - name: Deploy Platform RG
        id: deploy
        run: |
          az deployment group create \
            --parameters vnetId=${{ needs.deploy-networking.outputs.vnet-id }}

  deploy-ai-services:
    needs: [deploy-platform]
    runs-on: ubuntu-latest
    environment: ${{ inputs.environment }}
    steps:
      - name: Deploy AI Services RG

  deploy-gateway:
    needs: [deploy-platform]
    runs-on: ubuntu-latest
    environment: ${{ inputs.environment }}
    steps:
      - name: Deploy Gateway RG

  deploy-compute:
    needs: [deploy-ai-services, deploy-gateway]
    runs-on: ubuntu-latest
    environment: ${{ inputs.environment }}
    steps:
      - name: Deploy Compute RG
```

#### **Option D: Terraform Workspaces** (Already partially implemented)
**Pros**: Terraform already modular, state management built-in, variable inheritance
**Cons**: Cross-workspace references complex, state file per RG

```hcl
# terraform/environments/dev/networking/main.tf
terraform {
  backend "azurerm" {
    resource_group_name  = "rg-terraform-state"
    storage_account_name = "sttfstateailz"
    container_name       = "tfstate"
    key                  = "ailz-networking-dev.tfstate"
  }
}

module "networking" {
  source = "../../../modules/networking"
  # ...
}

output "vnet_id" {
  value = module.networking.vnet_id
}
```

---

## Implementation Phases

### **Phase 1: Analysis & Design** (2-3 hours)
**Deliverables**:
- [ ] Finalize resource group boundaries (review this document)
- [ ] Map all 150+ dependencies between modules (automated extraction)
- [ ] Design parameter passing strategy (outputs → inputs)
- [ ] Define naming convention for multi-RG resources
- [ ] Create dependency graph visualization (Mermaid diagram) ✅ COMPLETE
- [ ] Document breaking changes and migration path

**Execution**: AI-assisted code analysis, automated dependency extraction from main.bicep

**Human involvement**: Review and approve RG boundaries (30 minutes), validate dependency graph (15 minutes)

**Risk**: Incorrect grouping leads to circular dependencies

---

### **Phase 2: Bicep Module Refactoring** (Week 3-5)
**Tasks**:
1. **Create module structure**:
   ```
   bicep/modules/
   ├── networking/
   │   ├── main.bicep
   │   ├── nsgs.bicep
   │   ├── vnets.bicep
   │   ├── dns-zones.bicep
   │   └── peering.bicep
   ├── platform/
   │   ├── main.bicep
   │   ├── monitoring.bicep
   │   ├── container-platform.bicep
   │   └── storage.bicep
   ├── ai-services/
   ├── gateway/
   └── compute/
   ```

2. **Extract modules from main.bicep**:
   - Copy relevant sections maintaining CAF naming integration
   - Convert internal references to parameters
   - Add module-level outputs for cross-RG consumption
   - Maintain strong typing with UDTs

3. **Create parameter files per RG**:
   ```
   params/
   ├── networking-dev.bicepparam
   ├── platform-dev.bicepparam
   ├── ai-services-dev.bicepparam
   ├── gateway-dev.bicepparam
   └── compute-dev.bicepparam
   ```

4. **Update CAF naming helper**:
   - Support resource group prefix in naming
   - Maintain backward compatibility for single-RG deployments

**Testing**: Deploy each RG independently in isolated subscription

**Risk mitigation**: Keep main.bicep as "legacy" deployment option

---

### **Phase 3: Terraform Refactoring** (Week 6-8)
**Tasks**:
1. **Reorganize Terraform modules**:
   ```
   terraform/
   ├── modules/
   │   ├── networking/
   │   ├── platform/
   │   ├── ai-services/
   │   ├── gateway/
   │   └── compute/
   └── environments/
       ├── dev/
       │   ├── networking/
       │   ├── platform/
       │   ├── ai-services/
       │   ├── gateway/
       │   └── compute/
       ├── test/
       └── prod/
   ```

2. **Split main.*.tf files into modules**:
   - main.networking.tf → modules/networking/
   - main.monitoring.tf + main.telemetry.tf → modules/platform/
   - main.genai_services.tf + main.foundry.tf → modules/ai-services/
   - main.apim.tf → modules/gateway/ (with firewall resources)
   - main.compute.tf + main.power_platform.tf → modules/compute/

3. **Implement data sources for cross-RG references**:
   ```hcl
   data "azurerm_virtual_network" "primary" {
     name                = "vnet-primary-ailz-dev-eus-001"
     resource_group_name = "rg-ailz-networking-dev"
   }
   ```

4. **Create workspace-specific variables**:
   - `terraform/environments/dev/networking/terraform.tfvars`
   - Output values stored in state for downstream consumption

**Testing**: Validate with `terraform plan` in each workspace

**Risk mitigation**: Maintain monolithic option via root module

---

### **Phase 4: Orchestration Implementation** (Week 9-10)
**Tasks**:
1. **Create deployment scripts**:
   - `scripts/deploy-ailz-multi-rg.sh` (Bash for Linux/macOS/GitHub Actions)
   - `scripts/deploy-ailz-multi-rg.ps1` (PowerShell for Windows/Azure DevOps)

2. **Implement GitHub Actions workflow**:
   - `workflows/deploy-ailz-multi-rg-bicep.yml`
   - `workflows/deploy-ailz-multi-rg-terraform.yml`
   - Job dependencies with `needs:` keyword
   - Output passing via `$GITHUB_OUTPUT`
   - Approval gates for production environment

3. **Parameter validation**:
   - Pre-deployment checks for required outputs from previous RGs
   - Fail-fast on missing dependencies

4. **Rollback strategy**:
   - Document rollback order (reverse of deployment)
   - Script to delete RGs in correct sequence

**Testing**: End-to-end deployment in dev environment

**Risk mitigation**: Dry-run mode that validates without deploying

---

### **Phase 5: Documentation & Migration** (Week 11-12)
**Tasks**:
1. **Update documentation**:
   - `docs/how_to_use.md` - Multi-RG deployment instructions
   - `docs/architecture.md` - New RG boundaries and dependencies
   - `docs/migration-guide.md` - How to migrate from single-RG
   - `README.md` - Updated quick start

2. **Create migration path**:
   - Option 1: Fresh deployment (recommended)
   - Option 2: Move resources between RGs (complex, use `az resource move`)
   - Option 3: Hybrid approach (keep existing, add new resources to new RGs)

3. **Training materials**:
   - Video walkthrough of multi-RG deployment
   - Troubleshooting guide for common issues
   - FAQ document

4. **Deprecation plan for single-RG**:
   - Mark main.bicep as legacy (keep for backward compatibility)
   - Add warning in README about size limits
   - Sunset date: 6 months after multi-RG GA

**Testing**: Pilot with 2-3 internal teams

**Risk mitigation**: Gradual rollout, maintain both options for 6 months

---

### **Phase 6: Validation & Optimization** (Week 13-14)
**Tasks**:
1. **Performance testing**:
   - Measure deployment times for each RG
   - Compare total time vs. single-RG (target: <50% reduction)
   - Validate parallel deployment efficiency

2. **Cost analysis**:
   - Compare resource costs (should be identical)
   - Analyze operational overhead (separate RGs, more deployments)

3. **Security review**:
   - Validate RBAC assignments per RG
   - Test principle of least privilege
   - Verify private endpoint connectivity across RGs

4. **Disaster recovery testing**:
   - Test RG deletion and recreation
   - Validate dependency handling in failure scenarios
   - Document recovery procedures

**Testing**: Load testing with concurrent deployments

**Risk mitigation**: Establish success criteria before GA release

---

## Parameter Passing Strategy

### Output/Input Chain Pattern

#### **Networking RG Outputs** (passed to all downstream RGs)
```bicep
// bicep/modules/networking/main.bicep
output vnetId string = vNetworkWrapper.outputs.resourceId
output secondaryVnetId string = secondaryVNetworkWrapper.outputs.resourceId
output peSubnetId string = vNetworkWrapper.outputs.subnetResourceIds[peSubnetIndex]
output agentSubnetId string = vNetworkWrapper.outputs.subnetResourceIds[agentSubnetIndex]
output privateDnsZones object = {
  blob: privateDnsZoneBlob.outputs.resourceId
  keyVault: privateDnsZoneKeyVault.outputs.resourceId
  openai: privateDnsZoneOpenAi.outputs.resourceId
  // ... all 14 zones
}
output publicIps object = {
  applicationGateway: appGatewayPipWrapper.outputs.resourceId
  firewall: firewallPipWrapper.outputs.resourceId
}
```

#### **Platform RG Inputs** (from Networking RG)
```bicep
// bicep/modules/platform/main.bicep
param vnetId string
param peSubnetId string
param privateDnsZones object

// Use in private endpoints
module keyVaultPe 'private-endpoint.bicep' = {
  params: {
    privateLinkServiceId: keyVault.outputs.resourceId
    subnetResourceId: peSubnetId  // from Networking RG
    privateDnsZoneResourceIds: [privateDnsZones.keyVault]
  }
}
```

#### **Platform RG Outputs** (passed to AI Services & Gateway RGs)
```bicep
// bicep/modules/platform/main.bicep
output logAnalyticsWorkspaceId string = logAnalytics.outputs.resourceId
output keyVaultId string = keyVault.outputs.resourceId
output storageAccountId string = storageAccount.outputs.resourceId
output containerRegistryId string = containerRegistry.outputs.resourceId
output containerEnvId string = containerEnv.outputs.resourceId
```

#### **AI Services RG Inputs** (from Networking + Platform RGs)
```bicep
// bicep/modules/ai-services/main.bicep
param vnetId string
param peSubnetId string
param privateDnsZones object
param logAnalyticsWorkspaceId string
param keyVaultId string

// Use for diagnostics and private endpoints
module cosmosDb 'cosmos-db.bicep' = {
  params: {
    diagnosticSettings: [{
      workspaceResourceId: logAnalyticsWorkspaceId  // from Platform RG
    }]
  }
}
```

### Cross-RG Reference Patterns

#### **Pattern 1: Script-based (Bash/PowerShell)**
```bash
# Deploy Networking
NETWORKING_OUTPUTS=$(az deployment group create \
  --resource-group rg-ailz-networking-dev \
  --template-file bicep/networking/main.bicep \
  --query 'properties.outputs' -o json)

# Extract specific outputs
VNET_ID=$(echo $NETWORKING_OUTPUTS | jq -r '.vnetId.value')
PE_SUBNET_ID=$(echo $NETWORKING_OUTPUTS | jq -r '.peSubnetId.value')

# Pass to Platform deployment
az deployment group create \
  --resource-group rg-ailz-platform-dev \
  --template-file bicep/platform/main.bicep \
  --parameters vnetId="$VNET_ID" peSubnetId="$PE_SUBNET_ID"
```

#### **Pattern 2: Subscription-scoped Bicep Orchestrator**
```bicep
targetScope = 'subscription'

module networking 'modules/networking/main.bicep' = {
  scope: networkingRG
  name: 'networking'
}

module platform 'modules/platform/main.bicep' = {
  scope: platformRG
  name: 'platform'
  params: {
    vnetId: networking.outputs.vnetId  // Direct reference
    peSubnetId: networking.outputs.peSubnetId
  }
}
```

#### **Pattern 3: Terraform Data Sources**
```hcl
# terraform/environments/dev/platform/main.tf

# Query networking outputs from remote state or data source
data "azurerm_virtual_network" "primary" {
  name                = "vnet-primary-ailz-dev-eus-001"
  resource_group_name = "rg-ailz-networking-dev"
}

data "azurerm_subnet" "pe" {
  name                 = "snet-pe-ailz-dev-eus-001"
  virtual_network_name = data.azurerm_virtual_network.primary.name
  resource_group_name  = "rg-ailz-networking-dev"
}

# Use in module
module "key_vault" {
  source = "../../../modules/platform/key-vault"
  
  subnet_id = data.azurerm_subnet.pe.id
  vnet_id   = data.azurerm_virtual_network.primary.id
}
```

#### **Pattern 4: GitHub Actions Outputs**
```yaml
jobs:
  deploy-networking:
    outputs:
      vnet-id: ${{ steps.deploy.outputs.vnetId }}
      pe-subnet-id: ${{ steps.deploy.outputs.peSubnetId }}
    steps:
      - id: deploy
        run: |
          OUTPUTS=$(az deployment group create ... --query 'properties.outputs')
          echo "vnetId=$(echo $OUTPUTS | jq -r '.vnetId.value')" >> $GITHUB_OUTPUT

  deploy-platform:
    needs: [deploy-networking]
    steps:
      - run: |
          az deployment group create \
            --parameters vnetId="${{ needs.deploy-networking.outputs.vnet-id }}"
```

---

## CAF Naming Strategy for Multi-RG

### Resource Group Naming
```
Pattern: rg-<workload>-<component>-<environment>-<region>-<instance>

Examples:
- rg-ailz-networking-dev-eus-001
- rg-ailz-platform-dev-eus-001
- rg-ailz-aiservices-dev-eus-001
- rg-ailz-gateway-dev-eus-001
- rg-ailz-compute-dev-eus-001
```

### Resource Naming (within RGs)
**No changes to existing CAF naming helper!** Resources continue using:
```
Pattern: <abbrev>-<component>-<workload>-<env>-<location>-<instance>

Examples (Networking RG):
- nsg-agent-ailz-dev-eus-001
- vnet-primary-ailz-dev-eus-001
- pdns-privatelink-blob-core-windows-net

Examples (Platform RG):
- log-ailz-dev-eus-001
- kv-ailz-dev-eus-001
- st-ailz-dev-eus-001

Examples (AI Services RG):
- cosmos-ailz-dev-eus-001
- srch-ailz-dev-eus-001
- apim-ailz-dev-eus-001
```

### Tag Strategy
Add `resourceGroup` tag to all resources for tracking:
```json
{
  "Environment": "dev",
  "Workload": "ailz",
  "ManagedBy": "Bicep",
  "ResourceGroup": "networking",  // NEW: Identifies logical grouping
  "DeploymentId": "20251105-001"
}
```

---

## Risk Assessment & Mitigation

### High Risks

#### **Risk 1: Circular Dependencies**
**Probability**: Medium  
**Impact**: High (blocks deployment)  
**Mitigation**:
- Map all dependencies before refactoring (Phase 1)
- Use dependency graph visualization (Mermaid/Graphviz)
- Validate with `az deployment ... --what-if` at each phase
- Create "escape hatch" parameters for circular refs (e.g., allow disabling private endpoints initially)

#### **Risk 2: Cross-RG Private Endpoint Failures**
**Probability**: Medium  
**Impact**: High (broken connectivity)  
**Mitigation**:
- Deploy private endpoints in same RG as target service (not Networking RG)
- Private DNS zones stay in Networking RG for centralized management
- Test connectivity after each RG deployment with `Test-NetConnection`

#### **Risk 3: Incomplete Migration Path**
**Probability**: Low  
**Impact**: High (existing deployments broken)  
**Mitigation**:
- Maintain single-RG template as legacy option for 6 months
- Provide clear migration guide with 3 options (fresh/move/hybrid)
- Version parameter files (v1 = single-RG, v2 = multi-RG)

### Medium Risks

#### **Risk 4: Deployment Orchestration Complexity**
**Probability**: High  
**Impact**: Medium (longer deployment times, harder debugging)  
**Mitigation**:
- Start with simple Bash script (Option A)
- Add GitHub Actions orchestration for production (Option C)
- Comprehensive logging at each step
- Dry-run mode for validation without deployment

#### **Risk 5: RBAC Permission Gaps**
**Probability**: Medium  
**Impact**: Medium (deployment failures in CI/CD)  
**Mitigation**:
- Document required permissions per RG
- Service principal needs Contributor on all 5 RGs
- Test with least-privilege accounts before production rollout

### Low Risks

#### **Risk 6: Increased Operational Overhead**
**Probability**: High  
**Impact**: Low (more manual steps)  
**Mitigation**:
- Automation via GitHub Actions reduces manual effort
- Deployment scripts handle complexity
- Better isolation outweighs overhead

#### **Risk 7: Terraform State Management**
**Probability**: Medium  
**Impact**: Low (state drift)  
**Mitigation**:
- Use remote backend for all workspaces
- State locking prevents concurrent modifications
- Document state recovery procedures

---

## Testing Strategy

### Unit Testing (Per RG)
**Objective**: Validate each RG deploys independently

**Approach**:
1. Create isolated test subscription
2. Deploy Networking RG with minimal parameters
3. Deploy Platform RG with mock networking inputs
4. Validate outputs match expected schema
5. Test with Pester (PowerShell) or BATS (Bash)

**Success criteria**:
- Each RG deploys in <15 minutes
- All outputs conform to documented types
- No hard-coded resource IDs

### Integration Testing (Multi-RG)
**Objective**: Validate cross-RG dependencies

**Approach**:
1. Sequential deployment of all 5 RGs
2. Verify private endpoint connectivity between RGs:
   ```bash
   # From jumpbox VM
   nslookup mykvname.vault.azure.net  # Should resolve to private IP
   curl https://mykvname.vault.azure.net  # Should connect via PE
   ```
3. Test AI services can access Key Vault secrets
4. Validate monitoring data flows to Log Analytics

**Success criteria**:
- All 5 RGs deploy successfully
- Private endpoints resolve to private IPs
- Diagnostics logs appear in Log Analytics within 5 minutes

### End-to-End Testing (Production Simulation)
**Objective**: Validate complete deployment workflow

**Approach**:
1. GitHub Actions workflow deployment in test environment
2. Deploy sample AI application to Container Apps
3. Test ingress through Application Gateway
4. Validate Power Platform connectivity
5. Simulate failure scenarios (delete Platform RG, redeploy)

**Success criteria**:
- Full deployment completes in <60 minutes
- Sample application is accessible via HTTPS
- Failure recovery succeeds without manual intervention

### Performance Testing
**Objective**: Validate deployment times and parallel efficiency

**Approach**:
1. Measure baseline single-RG deployment time (current: fails with HTTP 413)
2. Measure multi-RG sequential deployment time
3. Measure multi-RG parallel deployment time (AI Services + Gateway)
4. Compare total elapsed time

**Success criteria**:
- Multi-RG sequential < 70 minutes
- Multi-RG parallel < 50 minutes
- GitHub Actions succeeds without API errors

---

## Rollback & Disaster Recovery

### Deployment Rollback Strategy

#### **Scenario 1: Single RG Deployment Fails**
**Example**: Platform RG deployment fails during Key Vault creation

**Steps**:
1. Identify failed RG: `rg-ailz-platform-dev`
2. Review deployment errors:
   ```bash
   az deployment group show \
     --resource-group rg-ailz-platform-dev \
     --name platform-deployment \
     --query 'properties.error'
   ```
3. Delete failed RG:
   ```bash
   az group delete --name rg-ailz-platform-dev --yes --no-wait
   ```
4. Fix parameter/template issue
5. Re-run deployment from Platform RG step

**Impact**: Downstream RGs not deployed yet, safe to retry

---

#### **Scenario 2: Downstream RG Fails (e.g., AI Services)**
**Example**: AI Services RG deployment fails due to capacity limits

**Steps**:
1. Upstream RGs (Networking, Platform) remain intact
2. Delete failed AI Services RG:
   ```bash
   az group delete --name rg-ailz-aiservices-dev --yes
   ```
3. Adjust parameters (e.g., change region, reduce SKU)
4. Re-run AI Services deployment only
5. Continue with Compute RG deployment

**Impact**: Minimal, only failed RG requires redeploy

---

#### **Scenario 3: Complete Environment Rollback**
**Example**: Need to revert entire multi-RG deployment

**Deletion order** (reverse of deployment):
```bash
# Step 1: Delete Compute & Integration RG (no dependencies)
az group delete --name rg-ailz-compute-dev --yes --no-wait

# Step 2: Delete AI Services + Gateway RGs (parallel)
az group delete --name rg-ailz-aiservices-dev --yes --no-wait
az group delete --name rg-ailz-gateway-dev --yes --no-wait

# Step 3: Wait for AI/Gateway deletion, then delete Platform RG
az group wait --deleted --name rg-ailz-aiservices-dev
az group wait --deleted --name rg-ailz-gateway-dev
az group delete --name rg-ailz-platform-dev --yes --no-wait

# Step 4: Finally delete Networking RG (foundation)
az group wait --deleted --name rg-ailz-platform-dev
az group delete --name rg-ailz-networking-dev --yes
```

**ETA**: 30-45 minutes for complete cleanup

---

### Disaster Recovery Procedures

#### **Scenario: Regional Outage**
**Affected**: Primary region (eastus) unavailable

**Recovery**:
1. Parameter files already support `secondaryVNetLocation`
2. Redeploy all RGs to secondary region (westus)
3. Update DNS records to point to secondary Application Gateway
4. Restore data from geo-redundant storage/Cosmos DB

**RTO**: 60-90 minutes  
**RPO**: Depends on backup frequency (recommend hourly snapshots)

---

## Success Metrics

### Deployment Metrics
- [ ] **Template size**: Each RG < 2MB (under API limit)
- [ ] **Deployment success rate**: >95% in GitHub Actions
- [ ] **Total deployment time**: <60 minutes for all RGs
- [ ] **Parallel deployment efficiency**: >30% time savings vs. sequential

### Operational Metrics
- [ ] **MTTR (Mean Time To Repair)**: <30 minutes for single RG redeployment
- [ ] **Deployment frequency**: Increase from quarterly to weekly (more confidence)
- [ ] **Failed deployment recovery**: <15 minutes (delete RG + retry)

### Developer Experience Metrics
- [ ] **Onboarding time**: New developers can deploy in <2 hours (with docs)
- [ ] **Troubleshooting time**: 50% reduction due to smaller deployment scopes
- [ ] **Parameter complexity**: No increase (abstracted by orchestration)

---

## Open Questions for Review

1. **Resource Group Boundaries**: Do the proposed 5 RG groupings make sense for your operational model? Should Power Platform be separate from Compute?

2. **Orchestration Preference**: Which deployment orchestration option do you prefer?
   - Option A: Bash/PowerShell scripts (simple, immediate)
   - Option B: Subscription-scoped Bicep (single template, Bicep-native)
   - Option C: GitHub Actions workflow (production-grade, audit trail)
   - Option D: Terraform workspaces (already partially there)

3. **Private Endpoint Placement**: Should private endpoints live in:
   - Networking RG (centralized, but cross-RG references)
   - Target service RG (e.g., Key Vault PE in Platform RG) - **Recommended**

4. **Migration Path**: For existing deployments, which strategy?
   - Fresh deployment in new RGs (cleanest, requires downtime)
   - Resource move between RGs (complex, use `az resource move`)
   - Hybrid (keep old, new resources in new RGs, eventual deprecation)

5. **Backward Compatibility**: Keep single-RG template for how long?
   - 3 months
   - 6 months (recommended)
   - 12 months

6. **RBAC Model**: Should different teams manage different RGs?
   - Networking team: Networking RG only
   - Platform team: Platform RG only
   - AI team: AI Services + Compute RGs
   - Security team: Gateway RG only

7. **Cost Tracking**: Additional tags needed for showback/chargeback across RGs?

8. **Naming Conflicts**: Any concerns about existing resources conflicting with new multi-RG names?

---

## Next Steps

### Immediate Actions (This Week)
1. **Review meeting**: Schedule 90-minute architecture review with stakeholders
2. **Finalize boundaries**: Agree on 5 RG structure (or adjust based on feedback)
3. **Dependency mapping**: Complete detailed dependency graph (Mermaid diagram)
4. **Risk assessment**: Review risks and add any missing concerns

### Short Term (Next 2 Weeks)
1. **Proof of Concept**: Implement Networking + Platform RG in isolated subscription
2. **Parameter design**: Finalize output/input contracts between RGs
3. **Orchestration prototype**: Build simple Bash script to deploy 2 RGs
4. **Documentation draft**: Start migration guide and architecture docs

### Medium Term (Next 6 Weeks)
1. **Complete refactoring**: All 5 RGs implemented for Bicep and Terraform
2. **GitHub Actions workflow**: Production-grade orchestration with approvals
3. **Testing**: Complete unit, integration, and E2E tests
4. **Pilot deployment**: Test with 2-3 internal teams

### Long Term (Next 12 Weeks)
1. **Production rollout**: Multi-RG as default for new deployments
2. **Migration support**: Help existing teams migrate from single-RG
3. **Documentation**: Complete all guides, videos, FAQs
4. **Deprecation**: Sunset single-RG template after 6 months

---

## Appendix

### A. Effort Estimation (AI-Assisted Execution)

#### **Timeline Overview: 3-4 Weeks Wall-Clock Time**

**Key Assumptions**:
- **AI Agent**: Primary code generator (10-50x faster than human coding)
- **Human Role**: Code review, approval gates, deployment validation, stakeholder decisions
- **Conversation Sessions**: 8-12 hours practical limit per day
- **Review Cycles**: 1-2 days between major phases for human validation
- **Testing Cycles**: Actual Azure deployments require real-time waiting (unchanged)
- **Approval Gates**: 1 week for stakeholder reviews at critical milestones

#### **Phase Breakdown**

| Phase | AI Time | Human Time | Wait Time | Total Duration |
|-------|---------|------------|-----------|----------------|
| **1. Analysis & Design** | 2-3 hours | 45 min review | - | **0.5 days** |
| **2. Networking RG** | 3-4 hours | 35 min review + 10 min deploy | - | **0.5 days** |
| **3. Platform RG** | 3-4 hours | 30 min review + 12 min deploy | - | **0.5 days** |
| **4. AI Services RG** | 4-5 hours | 40 min review + 18 min deploy | - | **0.75 days** |
| **5. Gateway RG** | 3-4 hours | 30 min review + 15 min deploy | - | **0.5 days** |
| **6. Compute RG** | 3-4 hours | 35 min review + 12 min deploy | - | **0.5 days** |
| **Review Cycle 1** | - | 2 hours | 1-2 days | **1.5 days** |
| **7. Orchestration** | 4-6 hours | 1 hour review | - | **0.75 days** |
| **8. Documentation** | 3-4 hours | 30 min review | - | **0.5 days** |
| **Review Cycle 2** | - | 2 hours | 1-2 days | **1.5 days** |
| **9. Testing (E2E)** | 2-3 hours | 4-6 hours validation | - | **1 day** |
| **10. Migration Guides** | 2-3 hours | 1 hour review | - | **0.5 days** |
| **Stakeholder Approval** | - | 1 hour presentation | 3-5 days | **1 week** |
| **11. Pilot Deployment** | 1 hour | 4-6 hours monitoring | - | **1 day** |
| **12. Production Deploy** | 1 hour | 2-4 hours validation | - | **0.5 days** |

**Totals**:
- **AI Conversation Time**: 30-45 hours (code generation, analysis, documentation)
- **Human Active Time**: 20-30 hours (reviews, approvals, validation, monitoring)
- **Azure Deployment Time**: 2-3 hours (actual deployment execution across phases)
- **Wait/Review Cycles**: 5-9 days (between major phases, stakeholder approvals)
- **Wall-Clock Duration**: **3-4 weeks** (vs. 14 weeks traditional development)

#### **Comparison: AI vs. Traditional Development**

| Activity | Traditional (Human) | AI-Assisted | Speedup |
|----------|---------------------|-------------|---------|
| **Code Analysis** | 40 hours (1 week) | 2-3 hours | **13-20x** |
| **Code Generation** | 145 hours (3.6 weeks) | 18-25 hours | **6-8x** |
| **Orchestration Scripts** | 60 hours (1.5 weeks) | 4-6 hours | **10-15x** |
| **Documentation Writing** | 40 hours (1 week) | 3-4 hours | **10-13x** |
| **Test Code Generation** | 30 hours | 2-3 hours | **10-15x** |
| **Test Execution & Validation** | 30 hours | 30 hours | **1x** (unchanged) |
| **Migration Planning** | 40 hours (1 week) | 2-3 hours | **13-20x** |
| **Human Review/Approval** | Embedded in dev time | 20-30 hours | Explicit |
| **Total Active Time** | **385 hours** | **50-75 hours** | **5-8x** |
| **Total Calendar Time** | **14 weeks** | **3-4 weeks** | **3.5-4.7x** |

#### **Key Efficiency Gains**:
1. **Code Generation**: 6-20x faster (AI writes Bicep/scripts in hours vs. days)
2. **Documentation**: 10-13x faster (AI generates comprehensive docs during implementation)
3. **Dependency Analysis**: 13-20x faster (automated parsing vs. manual review)
4. **Test Generation**: 10-15x faster (AI creates test scaffolding automatically)
5. **Parallel Thinking**: AI can consider multiple approaches simultaneously
6. **No Context Switching**: Continuous focus vs. human multitasking overhead

#### **Unchanged Activities** (Still require human time):
- Code reviews: Critical for production quality (20-30 hours)
- Deployment validation: Must verify actual Azure resources work (4-6 hours)
- Stakeholder approvals: Business decision gates (3-5 days wait time)
- Functional testing: Validate AI services actually work (2-4 hours)
- Security review: Human judgment required for risk assessment (1-2 hours)

#### **Risk Mitigation for AI-Assisted Execution**:
- **Human Oversight**: All AI-generated code reviewed before deployment
- **Incremental Validation**: Each RG tested independently before proceeding
- **Rollback Capability**: Each phase can be reverted without impacting others
- **Pilot Deployment**: Test in non-prod before production rollout
- **Approval Gates**: Stakeholders review at 3 major milestones (after Phase 6, after Phase 8, before Production)

#### **Traditional Estimate (For Comparison Only)**

| Phase | Tasks | Estimated Hours |
|-------|-------|-----------------|
| Analysis & Design | Dependency mapping, architecture review | 40h |
| Bicep Refactoring | Module extraction, parameter design, CAF updates | 120h |
| Terraform Refactoring | Module reorganization, workspace setup | 100h |
| Orchestration | Scripts, GitHub Actions workflows, validation | 60h |
| Documentation | How-to guides, migration guide, troubleshooting | 40h |
| Testing | Unit, integration, E2E, performance testing | 60h |
| **Total (Human)** | | **420 hours (~10-11 weeks for 1 FTE)** |
| **Total (AI-Assisted)** | | **50-75 hours (~3-4 weeks wall-clock)** |

---

### B. Resource Count by Category

| Category | Modules | Est. Lines Bicep | Est. TF Files |
|----------|---------|------------------|---------------|
| Networking | 17 | 800 | 15 |
| Platform | 6 | 600 | 8 |
| AI Services | 7 | 1,200 | 12 |
| Gateway | 4 | 500 | 6 |
| Compute | 5 | 800 | 10 |
| **Total** | **39** | **3,900** | **51** |

*(Current main.bicep is 4,513 lines; refactored total is 3,900 due to reduced duplication)*

---

### C. Cost Comparison

**Single-RG vs. Multi-RG**: No infrastructure cost difference (same resources)

**Operational costs**:
- Multi-RG pros: Faster deployments (less compute time in CI/CD)
- Multi-RG cons: More deployment steps (marginal increase in runner minutes)

**Net impact**: ~5% increase in GitHub Actions minutes, offset by reduced failure rates

---

### D. Glossary

- **AVM**: Azure Verified Module (Microsoft-maintained Bicep/Terraform modules)
- **CAF**: Cloud Adoption Framework (Microsoft's Azure best practices)
- **NSG**: Network Security Group
- **PE**: Private Endpoint
- **PDNS**: Private DNS Zone
- **RG**: Resource Group
- **UDT**: User-Defined Type (Bicep strong typing)
- **RBAC**: Role-Based Access Control

---

**Document End**

*For questions or feedback, contact the AI Landing Zone team.*
