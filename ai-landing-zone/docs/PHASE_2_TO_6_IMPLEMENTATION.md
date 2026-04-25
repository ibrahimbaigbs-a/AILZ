# Phase 2-6 Implementation Guide

**Version**: 1.0  
**Last Updated**: November 28, 2025  
**Status**: Complete - All templates validated

---

## Overview

This document describes the implementation of **Phase 2-6 minimal Bicep templates** for the AI Landing Zone solution. These templates were created to overcome the **174 MB Azure ARM template size limit** by breaking the full deployment into smaller, sequential phases.

## Phase Architecture

### Deployment Sequence

```
Phase 1 (Foundation) → Phase 2 (Data) → Phase 3 (Management) → Phase 4 (Security) → Phase 5 (Gateway) → Phase 6 (Advanced)
```

**All phases reference the same parameter file**: `dev-full-phased.bicepparam`

---

## Workflow Validation & Quality Gates

### Single Integrated Workflow

**Workflow File**: `.github/workflows/deploy-ailz-bicep-phased.yml`

All 6 deployment phases are integrated into a **single GitHub Actions workflow** with conditional execution based on user-selected phase toggles (`deploy-phase-1`, `deploy-phase-2`, etc.). This approach ensures:

- ✅ **Consistent validation patterns** across all phases
- ✅ **Simplified workflow management** (one file instead of six)
- ✅ **Automatic phase dependency resolution** (Phase 2 requires Phase 1, etc.)
- ✅ **Shared security scanning** (scans all templates once)
- ✅ **Dynamic multi-phase cost estimation** (comprehensive coverage of ALL selected phases)

### Validation Matrix

| Validation Type                           | Phase 1 | Phase 2      | Phase 3      | Phase 4      | Phase 5      | Phase 6      |
| ----------------------------------------- | ------- | ------------ | ------------ | ------------ | ------------ | ------------ |
| **Security Scanning** (Checkov + Secrets) | ✅      | ⚠️ Inherited | ⚠️ Inherited | ⚠️ Inherited | ⚠️ Inherited | ⚠️ Inherited |
| **Cost Estimation** (Dynamic Multi-Phase) | ✅      | ✅           | ✅           | ✅           | ✅           | ✅           |
| **Bicep Template Validation**             | ✅      | ✅           | ✅           | ✅           | ✅           | ✅           |
| **Resource Availability Checks**          | ✅      | ✅           | ✅           | ✅           | ✅           | ✅           |
| **Cognitive Services Purge**              | ✅      | ❌           | ❌           | ❌           | ❌           | ❌           |

**Legend**:

- ✅ **Validation Active**: Automated checks run before deployment
- ⚠️ **Inherited**: Validation runs once for entire workflow (shared job)
- ❌ **Not Applicable**: Validation not needed for this phase

**Note**: Cost estimation now dynamically estimates ALL selected phases, not just Phase 1. The job parses workflow inputs to determine which phases are selected and estimates the total monthly cost across all enabled services.

### Phase-Specific Validations

#### Phase 1: Foundation Infrastructure

**Workflow Lines**: 82-483

**Security Scanning** (Lines 82-202):

- Checkov analysis for Bicep security misconfigurations
- Secret detection (passwords, API keys, tokens, secrets)
- Security summary with total findings count
- Artifact upload with 30-day retention
- **Non-blocking**: Continues even if findings detected

**Dynamic Multi-Phase Cost Estimation** (Lines 204-408):

- Parse workflow inputs to detect selected phases (`deploy-phase-1` through `deploy-phase-6`)
- Extract deployment toggles from `dev-full-phased.bicepparam` for EACH selected phase
- Query Azure Pricing API for ALL services across ALL selected phases
- Calculate comprehensive min/max monthly cost range with per-service breakdown
- Display total monthly cost and services count
- **Coverage**:
  - Phase 1: AI Search, Storage, Key Vault, Log Analytics
  - Phase 2: Cosmos DB, Container Apps, Container Registry, App Insights, App Config
  - Phase 3: Virtual Machines, Bastion
  - Phase 4: Azure Firewall
  - Phase 5: Application Gateway
  - Phase 6: API Management, Logic Apps, Bot Service, Fabric Capacity
- **Non-blocking**: Continues even if estimation fails

**Pre-Deployment Validations** (Lines 410-483):

- **Bicep Template Syntax**: `az bicep build --file phase-1-minimal-v2.bicep`
- **Resource Availability Checks** (Fail-fast on unavailability):
  - Azure AI Search (`Microsoft.Search/searchServices`)
  - Storage Accounts (`Microsoft.Storage/storageAccounts`)
  - Key Vault (`Microsoft.KeyVault/vaults`)
  - Log Analytics (`Microsoft.OperationalInsights/workspaces`)
- **Cognitive Services Purge**: Prevents soft-deleted account name conflicts (continue-on-error)

#### Phase 2: Data & Container Services

**Workflow Lines**: 723-1021

**Pre-Deployment Validations**:

- **Bicep Template Syntax**: `az bicep build --file phase-2-minimal.bicep`
- **Resource Availability Checks** (Fail-fast):
  - Cosmos DB (`Microsoft.DocumentDB/databaseAccounts`)
  - Container Apps (`Microsoft.App/managedEnvironments`)
  - Container Registry (`Microsoft.ContainerRegistry/registries`)
  - Application Insights (`Microsoft.Insights/components`)

#### Phase 3: Management & Bastion Services

**Workflow Lines**: 1050-1187

**Pre-Deployment Validations**:

- **Bicep Template Syntax**: `az bicep build --file phase-3-minimal.bicep`
- **Resource Availability Checks** (Fail-fast):
  - Virtual Machine Scale Sets (`Microsoft.Compute/virtualMachineScaleSets`)
  - Azure Bastion (`Microsoft.Network/bastionHosts`)

#### Phase 4: Security (Firewall)

**Workflow Lines**: 1238-1346

**Pre-Deployment Validations**:

- **Bicep Template Syntax**: `az bicep build --file phase-4-minimal.bicep`
- **Resource Availability Checks** (Fail-fast):
  - Azure Firewall (`Microsoft.Network/azureFirewalls`)

#### Phase 5: Application Gateway

**Workflow Lines**: 1406-1514

**Pre-Deployment Validations**:

- **Bicep Template Syntax**: `az bicep build --file phase-5-minimal.bicep`
- **Resource Availability Checks** (Fail-fast):
  - Application Gateway (`Microsoft.Network/applicationGateways`)

#### Phase 6: Optional Services

**Workflow Lines**: 1578-1686

**Pre-Deployment Validations**:

- **Bicep Template Syntax**: `az bicep build --file phase-6-minimal.bicep`
- **Resource Availability Checks** (Fail-fast):
  - API Management (`Microsoft.ApiManagement/service`)
  - Logic Apps (`Microsoft.Web/serverfarms`)

### Workflow Execution Order

```mermaid
graph TD
    A[Security Scanning] --> B[Dynamic Cost Estimation - ALL Phases]
    B --> C[Validate Phase Selection]
    C --> D[Deploy Phase 1]
    D --> E{Phase 2 Selected?}
    E -->|Yes| F[Deploy Phase 2]
    E -->|No| G[Deploy Phase 3?]
    F --> G
    G -->|Yes| H[Deploy Phase 3]
    G -->|No| I[Deploy Phase 4?]
    H --> I
    I -->|Yes| J[Deploy Phase 4]
    I -->|No| K[Deploy Phase 5?]
    J --> K
    K -->|Yes| L[Deploy Phase 5]
    K -->|No| M[Deploy Phase 6?]
    L --> M
    M -->|Yes| N[Deploy Phase 6]
    M -->|No| O[Deployment Summary]
    N --> O
```

### Validation Best Practices

**Why Security Scanning is Phase 1 Only**:

- Checkov scans all Bicep templates in `ai-landing-zone/bicep/infra/` directory
- Single scan covers Phase 1-6 templates (no need to repeat for each phase)
- Reduces workflow execution time by ~2-3 minutes per phase
- Security findings are available as artifacts for the entire workflow

**Cost Estimation - Dynamic Multi-Phase Support**:

- **Job**: `estimate-deployment-cost` (runs for ALL workflows, regardless of phase selection)
- **Parses**: Workflow inputs (`deploy-phase-1` through `deploy-phase-6`) to detect selected phases
- **Extracts**: Deployment toggles from `dev-full-phased.bicepparam` for each selected phase
- **Estimates**: Comprehensive cost covering ALL resources across ALL selected phases
- **Displays**: Per-service breakdown with total monthly cost range (min-max)
- **Outputs**: `monthly_cost_min`, `monthly_cost_max`, `services_count`, `cost_breakdown`
- **Example Output**:

  ```
  💵 TOTAL MONTHLY COST ESTIMATE (All Phases)
  Min: $3,200   Max: $5,800   Services: 18

  📊 Cost Breakdown by Service:
  AI Search: $500-800/month
  Storage Account: $200-400/month
  Cosmos DB: $1000-1500/month
  Container Apps: $300-600/month
  Virtual Machines: $600-900/month
  Azure Firewall: $600-900/month
  Application Gateway: $400-700/month
  API Management: $600-1000/month
  ```

**Key Benefits of Dynamic Cost Estimation**:

- ✅ Comprehensive financial planning before deployment
- ✅ No cost surprises when deploying multiple phases
- ✅ Per-service breakdown enables cost optimization decisions
- ✅ Supports ANY phase combination (Phase 1 only, Phase 1-3, all 6 phases)
- ✅ Accounts for expensive services in later phases (Cosmos DB, VMs, Firewall, App Gateway, APIM)
- ✅ Prevents underestimation (Phase 1 alone is ~$500-800, full deployment is ~$3000-5000)

**Why Resource Availability is Required for All Phases**:

- Regional resource availability varies significantly (e.g., Container Apps not in all regions)
- Prevents deployment failures 30+ minutes into workflow execution
- Fail-fast approach saves compute time and provides immediate feedback
- Azure provider API calls are fast (~2-5 seconds per resource type)

**Why Bicep Validation is Required for All Phases**:

- Syntax errors caught before Azure deployment API calls
- Prevents wasted deployment time (5-15 minutes per phase)
- Validates template compilation with current Bicep version
- Ensures parameter compatibility between template and `dev-full-phased.bicepparam`

---

## Phase Breakdown

### Phase 1: Foundation Infrastructure (COMPLETED)

**Template**: `phase-1-minimal-v2.bicep` (871 KB compiled)  
**Status**: ✅ Deployed and validated

**Resources**:

- Virtual Network (12 subnets)
- Log Analytics Workspace
- Azure Key Vault
- Storage Account (Data Lake Gen2)
- Azure AI Search
- Private DNS Zones (5 zones)

**Outputs** (Required by later phases):

- `virtualNetworkResourceId`
- `logAnalyticsWorkspaceResourceId`
- `keyVaultResourceId`
- `storageAccountResourceId`
- `aiSearchResourceId`
- All subnet resource IDs (12 total)

---

### Phase 2: Data & Container Services

**Template**: `phase-2-minimal.bicep` (258 lines)  
**Status**: ✅ Compiled successfully  
**Dependencies**: Phase 1 `logAnalyticsWorkspaceResourceId`

**Resources Deployed**:

1. **Azure Cosmos DB Account** (NoSQL API)

   - Consistency: Session
   - Geo-redundancy: Multi-region writes disabled
   - Free tier: Enabled (if available)

2. **Azure Container Apps Environment**

   - Infrastructure subnet ID from Phase 1
   - Zone redundancy: Enabled (zones 1,2,3)
   - Internal load balancer: Enabled

3. **Azure Container Registry**

   - SKU: Premium
   - Admin user: Disabled
   - Public network access: Disabled
   - Zone redundancy: Enabled

4. **Application Insights (Frontend)**

   - Application type: Web
   - Workspace-based (Phase 1 Log Analytics)

5. **Network Security Groups (3)**:

   - Private Endpoints NSG (`peNsg`)
   - Agent Subnet NSG (`agentNsg`)
   - Container Apps NSG (`acaNsg`)

6. **Azure App Configuration** (Optional)
   - SKU: Standard
   - Public network access: Disabled
   - Soft delete: Enabled

**Deployment Toggle**: `deployToggles.cosmosDb`, `deployToggles.containerEnv`, etc.

**Expected Warnings**:

- `no-unused-params` for `softDeleteSuffixVersion` (expected - used by other phases)
- `BCP318` for conditional outputs (expected behavior)

---

### Phase 3: Management & Bastion Services

**Template**: `phase-3-minimal.bicep` (295 lines)  
**Status**: ✅ Compiled successfully  
**Dependencies**: Phase 1 `virtualNetworkResourceId`, subnet IDs

**Resources Deployed**:

1. **JumpBox Virtual Machine (Windows)**

   - OS: Windows Server 2022 Datacenter Azure Edition
   - Size: Standard_D4s_v3
   - Availability Zone: None (zone: 0)
   - Disk: 128 GB Premium SSD
   - Extensions: AADLoginForWindows
   - Managed Identity: System Assigned

2. **Build Virtual Machine (Linux)** (Optional)

   - OS: Ubuntu Server 22.04 LTS Gen2
   - Size: Standard_D4s_v3
   - Availability Zone: None (zone: 0)
   - Disk: 128 GB Premium SSD
   - Authentication: SSH key (password disabled)
   - Managed Identity: System Assigned

3. **Azure Bastion Host**

   - SKU: Standard
   - Scale units: 2
   - Native client support: Enabled
   - Tunneling: Enabled
   - Shareable link: Disabled

4. **Bastion Public IP Address**

   - SKU: Standard
   - Allocation: Static
   - Availability Zones: [1,2,3]

5. **Network Security Groups (3)**:
   - Bastion NSG (`bastionNsg`)
   - Jumpbox NSG (`jumpboxNsg`)
   - DevOps Build Agents NSG (`devopsBuildAgentsNsg`)

**Key Implementation Details**:

- **VM Availability Zones**: Both VMs use `zone: 0` (no zone pinning) for flexibility
- **AAD Login Extension**: Enables Entra ID authentication for Bastion connectivity
- **CAF Naming**: All resources use `helpers/caf-naming/main.bicep` module

**Deployment Toggles**:

- `deployToggles.jumpVm`
- `deployToggles.buildVm`
- `deployToggles.bastionHost`
- `deployToggles.bastionNsg`

---

### Phase 4: Network Security (Firewall)

**Template**: `phase-4-minimal.bicep` (166 lines)  
**Status**: ✅ Compiled successfully  
**Dependencies**: Phase 1 `virtualNetworkResourceId`, `firewallSubnetResourceId`

**Resources Deployed**:

1. **Azure Firewall**

   - SKU: Standard
   - Tier: Standard
   - Availability Zones: [1,2,3] (zone-redundant)
   - Firewall Policy: Linked to policy below

2. **Azure Firewall Policy**

   - Threat Intelligence Mode: Alert and Deny
   - DNS Settings: Custom DNS disabled
   - Intrusion Detection: Enabled

3. **Firewall Public IP Address**
   - SKU: Standard
   - Allocation: Static
   - Availability Zones: [1,2,3]

**Key Implementation Details**:

- **Zone Redundancy**: Firewall and Public IP span all 3 availability zones for high availability
- **Integer Zones**: Must use `zones: [1,2,3]` (int array), NOT `zones: ['1','2','3']` (string array)

**Deployment Toggles**:

- `deployToggles.firewall`
- `deployToggles.firewallPolicy`

---

### Phase 5: Application Gateway & WAF

**Template**: `phase-5-minimal.bicep` (175 lines)  
**Status**: ✅ Compiled successfully (simplified)  
**Dependencies**: Phase 1 `virtualNetworkResourceId`, `appGatewaySubnetResourceId`

**Resources Deployed**:

1. **Web Application Firewall (WAF) Policy**

   - Policy Mode: Prevention
   - Managed Rules: OWASP 3.2
   - Custom Rules: None (extend as needed)

2. **Application Gateway NSG**

   - Custom rules for Application Gateway management traffic

3. **Application Gateway Public IP Address**
   - SKU: Standard
   - Allocation: Static
   - Availability Zones: [1,2,3]

**IMPORTANT: Application Gateway Excluded**

The **Application Gateway resource is NOT included** in this minimal template because:

- No standard AVM module exists for Application Gateway
- Application Gateway requires complex custom configuration:
  - Backend pools with backend addresses
  - Backend HTTP settings (ports, protocols, cookies)
  - Frontend IP configurations (public/private)
  - HTTP listeners with hostnames and SSL certificates
  - Request routing rules
  - URL path maps and rewrites
  - Health probes and probe settings

**Recommendation**: Deploy Application Gateway separately with custom Bicep or ARM template tailored to your application architecture.

**Deployment Toggles**:

- `deployToggles.wafPolicy`
- `deployToggles.applicationGatewayNsg`

**Note**: Application Gateway deployment toggle exists in `dev-full-phased.bicepparam` but is **not implemented** in this minimal template.

---

### Phase 6: Advanced Services

**Template**: `phase-6-minimal.bicep` (170 lines)  
**Status**: ✅ Compiled successfully  
**Dependencies**: Optional Phase 1 resources

**Resources Deployed**:

1. **API Management**

   - SKU: Developer
   - Public network access: Enabled (configure private endpoint post-deployment)
   - Virtual network type: None (configure VNET integration post-deployment)
   - Managed Identity: System Assigned

2. **API Management NSG**

   - Custom rules for APIM management and gateway traffic

3. **Logic App Standard Service Plan**
   - SKU: Workflow Standard (WS1)
   - Capacity: 1 instance
   - Zone redundancy: Not enabled (upgrade to higher SKU if needed)

**IMPORTANT: Excluded Resources**

The following resources are **NOT included** in this minimal template:

1. **Azure Bot Service**: No standard AVM module exists. Requires manual deployment with:

   - Microsoft Entra App ID registration
   - Microsoft App ID and password
   - Bot Service endpoint configuration
   - Channel integrations (Teams, Slack, etc.)

2. **Microsoft Fabric Capacity**: No standard AVM module exists. Deploy separately via:
   - Azure Portal Fabric Capacity creation
   - PowerShell `New-AzFabricCapacity` cmdlet
   - Custom ARM/Bicep template

**Deployment Toggles**:

- `deployToggles.apiManagement`
- `deployToggles.apiManagementNsg`
- `deployToggles.logicAppStandardPlan`

**Expected Warnings**:

- `no-unused-vars` for `botServiceName`, `fabricCapacityName` (expected - these resources excluded)

---

## Deployment Instructions

### Prerequisites

1. ✅ Phase 1 successfully deployed
2. ✅ `dev-full-phased.bicepparam` configured with:
   - Deployment toggles for each phase
   - Resource naming conventions
   - Network configuration (subnets, address spaces)
3. ✅ Azure CLI authenticated (`az login`)
4. ✅ Target resource group created

### Deployment Order

**CRITICAL**: Deploy phases in sequential order to satisfy dependencies.

#### Deploy Phase 2

```powershell
az deployment group create `
  --resource-group <rg-name> `
  --template-file ai-landing-zone/bicep/infra/phase-2-minimal.bicep `
  --parameters ai-landing-zone/bicep/infra/dev-full-phased.bicepparam `
  --parameters logAnalyticsWorkspaceResourceId='<phase-1-output>'
```

#### Deploy Phase 3

```powershell
az deployment group create `
  --resource-group <rg-name> `
  --template-file ai-landing-zone/bicep/infra/phase-3-minimal.bicep `
  --parameters ai-landing-zone/bicep/infra/dev-full-phased.bicepparam `
  --parameters virtualNetworkResourceId='<phase-1-output>' `
  --parameters bastionSubnetResourceId='<phase-1-output>' `
  --parameters jumpboxSubnetResourceId='<phase-1-output>'
```

#### Deploy Phase 4

```powershell
az deployment group create `
  --resource-group <rg-name> `
  --template-file ai-landing-zone/bicep/infra/phase-4-minimal.bicep `
  --parameters ai-landing-zone/bicep/infra/dev-full-phased.bicepparam `
  --parameters virtualNetworkResourceId='<phase-1-output>' `
  --parameters firewallSubnetResourceId='<phase-1-output>'
```

#### Deploy Phase 5

```powershell
az deployment group create `
  --resource-group <rg-name> `
  --template-file ai-landing-zone/bicep/infra/phase-5-minimal.bicep `
  --parameters ai-landing-zone/bicep/infra/dev-full-phased.bicepparam `
  --parameters virtualNetworkResourceId='<phase-1-output>' `
  --parameters appGatewaySubnetResourceId='<phase-1-output>'
```

**Note**: Application Gateway NOT deployed - requires custom configuration.

#### Deploy Phase 6

```powershell
az deployment group create `
  --resource-group <rg-name> `
  --template-file ai-landing-zone/bicep/infra/phase-6-minimal.bicep `
  --parameters ai-landing-zone/bicep/infra/dev-full-phased.bicepparam
```

**Note**: Bot Service and Fabric Capacity NOT deployed - no AVM modules available.

---

## Post-Deployment Configuration

### Application Gateway (Manual Deployment Required)

If you need Application Gateway, deploy it separately with:

- Custom Bicep template with backend pools and routing rules
- Azure Portal wizard for simplified configuration
- Terraform module (if using Terraform)

**Example Backend Pool Configuration**:

```bicep
backendAddressPools: [
  {
    name: 'appServiceBackendPool'
    backendAddresses: [
      { fqdn: 'myapp.azurewebsites.net' }
    ]
  }
]
```

### Azure Bot Service (Manual Deployment Required)

1. **Register App in Microsoft Entra ID**:

   - Azure Portal → Microsoft Entra ID → App Registrations → New Registration
   - Note the **Application (client) ID**
   - Create client secret under Certificates & Secrets

2. **Deploy Bot Service**:

   ```powershell
   az bot create `
     --resource-group <rg-name> `
     --name <bot-name> `
     --kind webapp `
     --app-type MultiTenant `
     --appid <app-id> `
     --password <client-secret> `
     --endpoint "https://<your-bot-endpoint>/api/messages"
   ```

3. **Configure Channels** (Teams, Slack, etc.):
   - Azure Portal → Bot Service → Channels
   - Enable Microsoft Teams channel
   - Configure OAuth settings

### Microsoft Fabric Capacity (Manual Deployment Required)

1. **Azure Portal Deployment**:

   - Navigate to Create Resource → Search "Fabric Capacity"
   - Select SKU (F2, F4, F8, etc.)
   - Choose region and resource group

2. **PowerShell Deployment**:
   ```powershell
   New-AzFabricCapacity `
     -ResourceGroupName <rg-name> `
     -Name <capacity-name> `
     -Location <region> `
     -SkuName F2 `
     -SkuTier Fabric
   ```

---

## Validation & Troubleshooting

### Compilation Validation

All templates validated with `az bicep build`:

```powershell
az bicep build --file phase-2-minimal.bicep
az bicep build --file phase-3-minimal.bicep
az bicep build --file phase-4-minimal.bicep
az bicep build --file phase-5-minimal.bicep
az bicep build --file phase-6-minimal.bicep
```

**Result**: ✅ All templates compile successfully (warnings only, no errors)

### Common Warnings (Expected)

- `no-unused-params` for `softDeleteSuffixVersion` - Used by Key Vault soft delete in Phase 1
- `BCP318` for conditional module outputs - Expected when using `if` conditions
- `no-unused-vars` for `botServiceName`, `fabricCapacityName` - Excluded resources

### Common Errors

#### VM Zone Error (RESOLVED)

**Error**: `BCP035: The specified "object" declaration is missing the following required properties: "zone"`

**Solution**: Add `zone: 0` parameter to VM modules (not `availabilityZone: -1`).

#### Firewall Zone Type Error (RESOLVED)

**Error**: Firewall zones must be int array, not string array

**Solution**: Use `zones: [1,2,3]` instead of `zones: ['1','2','3']`

#### Missing Phase 1 Outputs

**Error**: Parameter `virtualNetworkResourceId` not provided

**Solution**: Ensure Phase 1 is deployed first and capture its outputs:

```powershell
$phase1Outputs = (az deployment group show --resource-group <rg> --name <deployment> --query properties.outputs -o json | ConvertFrom-Json)
```

---

## Template Statistics

| Phase   | Template Size | Resources | Dependencies | Status      |
| ------- | ------------- | --------- | ------------ | ----------- |
| Phase 1 | 871 KB        | 10        | None         | ✅ Deployed |
| Phase 2 | 258 lines     | 6         | Phase 1      | ✅ Compiled |
| Phase 3 | 295 lines     | 7         | Phase 1      | ✅ Compiled |
| Phase 4 | 166 lines     | 3         | Phase 1      | ✅ Compiled |
| Phase 5 | 175 lines     | 3         | Phase 1      | ✅ Compiled |
| Phase 6 | 170 lines     | 3         | Optional     | ✅ Compiled |

**Total Lines of Code (Phase 2-6)**: 1,064 lines  
**Compilation Success Rate**: 100% (5/5 templates)

---

## Next Steps

### 1. Update Parameter File (dev-full-phased.bicepparam)

Add deployment toggles for Phase 2-6 resources:

```bicep
deployToggles: {
  // Phase 2
  cosmosDb: true
  containerEnv: true
  containerRegistry: true
  appInsights: true

  // Phase 3
  jumpVm: true
  buildVm: false  // Optional
  bastionHost: true

  // Phase 4
  firewall: true
  firewallPolicy: true

  // Phase 5
  wafPolicy: true

  // Phase 6
  apiManagement: true
  logicAppStandardPlan: true
}
```

### 2. Create GitHub Actions Workflows (Optional)

- `deploy-ailz-bicep-phase-2.yml`
- `deploy-ailz-bicep-phase-3.yml`
- `deploy-ailz-bicep-phase-4.yml`
- `deploy-ailz-bicep-phase-5.yml`
- `deploy-ailz-bicep-phase-6.yml`

Each workflow should:

- Depend on previous phase (e.g., Phase 2 depends on Phase 1)
- Capture outputs from previous phase
- Pass outputs as parameters to next phase
- Include validation and security scanning

### 3. Test Deployment in Dev Environment

1. Deploy Phase 1 → Capture outputs
2. Deploy Phase 2 → Verify Cosmos DB, Container Apps
3. Deploy Phase 3 → Verify VM access via Bastion
4. Deploy Phase 4 → Verify firewall rules
5. Deploy Phase 5 → Verify WAF policy
6. Deploy Phase 6 → Verify API Management, Logic Apps

### 4. Custom Resource Deployment

- Deploy Application Gateway with custom template
- Deploy Azure Bot Service manually (if needed)
- Deploy Microsoft Fabric Capacity manually (if needed)

---

## Technical Design Decisions

### Why Minimal Templates?

**Problem**: Full `main.bicep` template compiled to 174 MB (exceeds Azure's 4 MB limit)

**Solution**: Break deployment into 6 sequential phases, each under 1 MB

**Benefits**:

- ✅ Faster deployment iterations (deploy only changed phases)
- ✅ Easier troubleshooting (isolated failures)
- ✅ Flexible deployment order (skip optional resources)
- ✅ Reduced blast radius (failed phase doesn't block others)

### Why No Application Gateway?

**Reason**: Application Gateway requires complex, application-specific configuration that varies widely:

- Backend pools (App Service, VMs, IPs)
- SSL certificates (custom domains)
- URL path routing rules
- Health probes
- WAF custom rules

**Approach**: Deploy WAF Policy and NSG in Phase 5, deploy Application Gateway separately with custom template.

### Why No Bot Service?

**Reason**: Bot Service deployment requires:

- Pre-registered Microsoft Entra App ID
- Client secrets (not suitable for minimal template)
- Custom messaging endpoint configuration
- Channel-specific settings

**Approach**: Deploy manually after Entra ID app registration.

### Why No Fabric Capacity?

**Reason**: No standard AVM module exists for Microsoft Fabric Capacity (preview service).

**Approach**: Deploy manually via Azure Portal or PowerShell.

---

## References

### Related Documentation

- [Phase 1 Implementation](../ai-landing-zone/bicep/README.md)
- [CAF Naming Module](../ai-landing-zone/bicep/infra/helpers/caf-naming/README.md)
- [Azure Verified Modules (AVM) Documentation](https://aka.ms/avm)

### Azure Bicep Best Practices

- [Bicep Modules](https://learn.microsoft.com/azure/azure-resource-manager/bicep/modules)
- [Deployment Dependencies](https://learn.microsoft.com/azure/azure-resource-manager/bicep/resource-dependencies)
- [Conditional Deployments](https://learn.microsoft.com/azure/azure-resource-manager/bicep/conditional-resource-deployment)

### Azure Resources

- [Azure Cosmos DB](https://learn.microsoft.com/azure/cosmos-db/)
- [Azure Container Apps](https://learn.microsoft.com/azure/container-apps/)
- [Azure Bastion](https://learn.microsoft.com/azure/bastion/)
- [Azure Firewall](https://learn.microsoft.com/azure/firewall/)
- [Application Gateway & WAF](https://learn.microsoft.com/azure/application-gateway/)
- [Azure API Management](https://learn.microsoft.com/azure/api-management/)

---

## Changelog

### Version 1.0 (November 28, 2025)

- ✅ Initial implementation of Phase 2-6 minimal templates
- ✅ All templates validated and compiled successfully
- ✅ CAF naming conventions integrated
- ✅ VM zone parameter fixed (zone: 0)
- ✅ Firewall zone type corrected (int array)
- ✅ Application Gateway excluded (custom config required)
- ✅ Bot Service excluded (requires Entra ID pre-registration)
- ✅ Fabric Capacity excluded (no AVM module)
- ✅ Comprehensive documentation created

---

**Document Owner**: AI Landing Zone Team  
**Last Reviewed**: November 28, 2025  
**Next Review**: December 15, 2025
