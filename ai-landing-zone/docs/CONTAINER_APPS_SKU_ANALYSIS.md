# Container Apps Environment SKU Analysis

**Version**: 1.0  
**Last Updated**: December 15, 2025  
**Analysis Type**: Performance & Cost Optimization Assessment

---

## Executive Summary

**Current Configuration:**
- **Bicep**: Dedicated (D4) workload profile
- **Terraform**: Consumption plan (pay-per-use)
- **Issue**: Inconsistent SKU configuration between implementations
- **Recommendation**: Standardize on Consumption + Dedicated hybrid approach

**Key Findings:**
- ✅ Bicep uses D4 dedicated profile (4 vCPU, 16GB RAM) - BETTER for production
- ⚠️ Terraform uses Consumption plan - NOT suitable for expected MCP server load
- 🔴 **Parity Gap**: Bicep and Terraform have different infrastructure capabilities
- 💡 **Impact**: Shared MCP servers across 20+ projects require dedicated compute resources

---

## 📚 Glossary of Terms

- **Container Apps Environment**: Azure service for hosting containerized applications without managing infrastructure
- **Workload Profile**: Compute SKU that determines CPU, memory, and pricing model for Container Apps
- **Consumption Plan**: Pay-per-execution serverless model with shared infrastructure and cold starts
- **Dedicated Plan (D-series)**: Reserved compute with guaranteed resources, no cold starts, predictable performance
- **D4 Profile**: Dedicated workload with 4 vCPU and 16GB RAM per node
- **Cold Start**: Delay when scaling from zero instances (1-10 seconds) in Consumption plan
- **MCP Server**: Model Context Protocol server providing tools and capabilities to AI agents

---

## Current SKU Configuration

### Bicep Implementation

**Full Deployment** (`main.bicep` lines 3490-3496): ✅ **D4 (Correct)**

```bicep
workloadProfiles: [
  {
    workloadProfileType: 'D4'
    name: 'default'
    minimumCount: 1
    maximumCount: 3
  }
]
```

**Phased Deployment** (`phase-2-minimal.bicep` lines 665-677): ❌ **Consumption (Incorrect)**

```bicep
module containerEnv 'br/public:avm/res/app/managed-environment:0.8.1' = if (deployTogglesEffective.containerEnv) {
  name: 'container-env-deployment'
  params: {
    name: containerEnvName
    location: location
    tags: tags
    managedIdentities: { systemAssigned: true }
    logAnalyticsWorkspaceResourceId: logAnalyticsWorkspaceResourceId
    zoneRedundant: false
    // ❌ MISSING: workloadProfiles parameter - defaults to Consumption (empty array [])
  }
}
```

**Specifications (D4 - Full Deployment Only):**
- **SKU**: D4 (Dedicated)
- **vCPU**: 4 cores per node
- **Memory**: 16GB per node
- **Min Nodes**: 1 (always-on)
- **Max Nodes**: 3 (auto-scaling capacity)
- **Total Capacity**: Up to 12 vCPU / 48GB RAM

**Cost Estimate**:
- **Base Cost**: ~$200-250/month for 1 node (always-on)
- **Scaling Cost**: Additional $200-250/month per node during peak load
- **Max Monthly Cost**: $600-750 (3 nodes at peak)

**CRITICAL ISSUE**: Phased Bicep deployments (used by workflows) default to Consumption plan - only full main.bicep has D4 configuration!

### Terraform Implementation

**Location**: `ai-landing-zone/terraform/dev-full.tfvars` (lines 257-262)

```terraform
workload_profiles = [
  {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
]
```

**Specifications:**
- **SKU**: Consumption (Serverless)
- **vCPU**: Shared/burstable (no guaranteed capacity)
- **Memory**: Shared/burstable (no guaranteed capacity)
- **Scaling**: 0 to 300 replicas (auto-scale from zero)
- **Cold Start**: 1-10 seconds when scaling from zero

**Cost Estimate**:
- **Per vCPU-second**: $0.000024
- **Per GB-second**: $0.000002
- **Request Cost**: $0.40 per million requests
- **Estimated Monthly**: $50-150 (assuming 20% utilization)

---

## Expected Load Analysis

### MCP Server Resource Requirements

**Configuration from deploy-mcp-servers.sh:**
```bash
MCP_CPU_CORES=1.0          # 1 vCPU per MCP server
MCP_MEMORY_GB=2.0Gi        # 2GB per MCP server
MCP_MIN_REPLICAS=2         # 2 replicas per MCP (HA)
MCP_MAX_REPLICAS=10        # Up to 10 replicas per MCP
```

**Shared Deployment Scenario (Default):**
- **Projects**: 20 projects sharing MCP servers
- **MCP Servers**: 5 types (azure-pricing, github, azure-devops, microsoft-learn-docs, azure)
- **Base Resources**: 5 MCP × 2 replicas × 1 vCPU = **10 vCPU minimum**
- **Peak Resources**: 5 MCP × 10 replicas × 1 vCPU = **50 vCPU maximum**
- **Memory**: 10-100GB depending on replica count

**Dedicated Deployment Scenario (20+ Projects):**
- **Projects**: 25 projects with dedicated MCP servers
- **MCP Servers**: 5 types × 25 projects = 125 total MCP instances
- **Base Resources**: 125 MCP × 2 replicas × 1 vCPU = **250 vCPU minimum**
- **Peak Resources**: 125 MCP × 10 replicas × 1 vCPU = **1,250 vCPU maximum**
- **Memory**: 500-2,500GB depending on replica count

---

## SKU Suitability Assessment

### ❌ Current Terraform Configuration (Consumption) - INADEQUATE

**Why Consumption Plan Fails for MCP Servers:**

1. **Cold Start Latency (1-10 seconds)**
   - MCP servers must respond immediately to agent tool calls
   - 10-second delay breaks agent conversation flow
   - Users perceive agent as "slow" or "broken"

2. **Shared Resource Contention**
   - No guaranteed CPU/memory allocation
   - 20+ projects competing for shared infrastructure
   - Unpredictable performance during peak load

3. **Limited Scaling Capacity**
   - Consumption plan throttles rapid scaling
   - MCP servers need instant burst capacity (2 → 10 replicas)
   - Throttling causes agent tool call failures

4. **High Request Volume**
   - 20 projects × 100 agent conversations/day = 2,000 conversations/day
   - 2,000 conversations × 50 MCP calls/conversation = 100,000 MCP requests/day
   - Consumption plan request costs add up quickly at $0.40/million

**Verdict**: Consumption plan is NOT suitable for production MCP server workloads.

---

### ✅ Current Bicep Configuration (D4) - SUITABLE BUT NEEDS SCALING

**Why D4 Profile Works for MCP Servers:**

1. **No Cold Starts**
   - Minimum 1 node always running
   - Instant MCP server response times
   - Smooth agent conversation experience

2. **Guaranteed Resources**
   - 4 vCPU / 16GB RAM per node guaranteed
   - Predictable performance under load
   - No resource contention with other tenants

3. **Fast Auto-Scaling**
   - Scales from 1 to 3 nodes within 30-60 seconds
   - Total capacity: 12 vCPU / 48GB RAM
   - Sufficient for 10-20 shared MCP servers

4. **Predictable Costs**
   - Fixed base cost regardless of request volume
   - Scaling costs proportional to actual load
   - No surprise request charges

**Current Capacity Analysis:**

| Metric                | Available (3 nodes) | Required (Shared) | Required (Dedicated 25 projects) |
| --------------------- | ------------------- | ----------------- | -------------------------------- |
| **vCPU**              | 12                  | 10-50             | 250-1,250                        |
| **Memory**            | 48GB                | 20-100GB          | 500-2,500GB                      |
| **MCP Instances**     | ~12 (1 vCPU each)   | 10-50             | 250-1,250                        |
| **Suitability**       | ✅ Shared           | ✅ Shared         | ❌ Dedicated                     |
| **Scaling Headroom**  | 20% buffer          | 0% buffer         | -95% deficit                     |

**Verdict**: D4 profile is suitable for **shared MCP deployment** (1-20 projects) but needs scaling for dedicated deployment or higher project counts.

---

## Recommended SKU Configuration

### Option 1: Hybrid Consumption + Dedicated (Recommended)

**Use Case**: Support both development/testing and production workloads

**Configuration**:
```bicep
workloadProfiles: [
  {
    workloadProfileType: 'Consumption'
    name: 'consumption'
  },
  {
    workloadProfileType: 'D4'
    name: 'default'
    minimumCount: 1
    maximumCount: 5
  }
]
```

**Benefits**:
- **Consumption**: Low-traffic apps, development, testing (cost-optimized)
- **D4**: Production MCP servers, critical workloads (performance-optimized)
- **Flexibility**: Apps choose profile via `workloadProfileName` property
- **Cost Optimization**: Only pay for dedicated resources when needed

**Implementation**:
```bash
# Deploy development MCP to Consumption
az containerapp create \
  --workload-profile-name consumption \
  --cpu 0.5 --memory 1.0Gi

# Deploy production MCP to Dedicated
az containerapp create \
  --workload-profile-name default \
  --cpu 1.0 --memory 2.0Gi
```

**Cost Estimate**:
- **Consumption (dev)**: $20-50/month
- **Dedicated (prod)**: $250-1,250/month (1-5 nodes)
- **Total**: $270-1,300/month

---

### Option 2: Scale D4 to D8 (Performance-Focused)

**Use Case**: Production workloads with 20+ projects or dedicated MCP deployment

**Configuration**:
```bicep
workloadProfiles: [
  {
    workloadProfileType: 'D8'
    name: 'default'
    minimumCount: 2
    maximumCount: 10
  }
]
```

**Specifications**:
- **SKU**: D8 (Dedicated)
- **vCPU**: 8 cores per node
- **Memory**: 32GB per node
- **Min Nodes**: 2 (high availability)
- **Max Nodes**: 10 (80 vCPU / 320GB RAM total)

**Capacity Analysis**:

| Metric                | Available (10 nodes) | Required (Dedicated 25 projects) |
| --------------------- | -------------------- | -------------------------------- |
| **vCPU**              | 80                   | 250-1,250                        |
| **Memory**            | 320GB                | 500-2,500GB                      |
| **MCP Instances**     | ~80 (1 vCPU each)    | 250-1,250                        |
| **Suitability**       | ✅ 10-30 projects    | ⚠️ Partial (25 projects)         |
| **Scaling Headroom**  | 60% deficit          | -84% deficit                     |

**Cost Estimate**:
- **Base Cost**: ~$400-500/month for 2 nodes (always-on)
- **Scaling Cost**: Additional $200-250/month per node during peak load
- **Max Monthly Cost**: $2,000-2,500 (10 nodes at peak)

**Verdict**: D8 provides more capacity but still insufficient for 25+ projects with dedicated MCP deployment.

---

### Option 3: Scale D4 to D16 (Maximum Capacity)

**Use Case**: Enterprise workloads with 50+ projects or dedicated MCP deployment

**Configuration**:
```bicep
workloadProfiles: [
  {
    workloadProfileType: 'D16'
    name: 'default'
    minimumCount: 3
    maximumCount: 20
  }
]
```

**Specifications**:
- **SKU**: D16 (Dedicated)
- **vCPU**: 16 cores per node
- **Memory**: 64GB per node
- **Min Nodes**: 3 (high availability + load distribution)
- **Max Nodes**: 20 (320 vCPU / 1,280GB RAM total)

**Capacity Analysis**:

| Metric                | Available (20 nodes) | Required (Dedicated 50 projects) |
| --------------------- | -------------------- | -------------------------------- |
| **vCPU**              | 320                  | 500-2,500                        |
| **Memory**            | 1,280GB              | 1,000-5,000GB                    |
| **MCP Instances**     | ~320 (1 vCPU each)   | 500-2,500                        |
| **Suitability**       | ✅ 30-50 projects    | ⚠️ Partial (50 projects)         |
| **Scaling Headroom**  | 36% deficit          | -87% deficit                     |

**Cost Estimate**:
- **Base Cost**: ~$900-1,200/month for 3 nodes (always-on)
- **Scaling Cost**: Additional $300-400/month per node during peak load
- **Max Monthly Cost**: $6,000-8,000 (20 nodes at peak)

**Verdict**: D16 provides enterprise-grade capacity but still requires careful resource management for 50+ projects.

---

## Deployment Architecture Recommendations

### Recommended Strategy: Hybrid Consumption + D4/D8/D16

**Phase 1: Development & Testing (Consumption)**
- Use Consumption profile for non-production workloads
- Cost: $20-50/month
- Acceptable cold starts for dev/test scenarios

**Phase 2: Production MCP Servers (Dedicated D4/D8)**
- Deploy MCP servers to dedicated profiles
- Shared deployment: D4 (1-20 projects)
- Dedicated deployment: D8 or D16 (20+ projects)
- Cost: $250-2,000/month depending on scale

**Phase 3: Enterprise Scaling (Multi-Environment Strategy)**
- **Option A**: Multiple Container Apps Environments (geographic distribution)
  - Deploy separate environments per region (East US, West Europe, Asia)
  - 20 projects per region × 3 regions = 60 projects total
  - Each environment: D8 profile (sufficient for regional load)
  - Cost: $600-1,500/month per region

- **Option B**: Hybrid Shared + Dedicated (cost-optimized)
  - Shared MCP for 1-15 projects: D4 profile ($250-600/month)
  - Dedicated MCP for 16-30 projects: D8 profile ($400-1,200/month)
  - Dedicated MCP for 31+ projects: D16 profile ($900-3,000/month)

---

## Implementation Plan

### Step 1: Fix Bicep Phased Deployment (CRITICAL - HIGH PRIORITY)

**Current State**: phase-2-minimal.bicep uses Consumption plan (AVM default)
**Target State**: phase-2-minimal.bicep matches main.bicep D4 configuration

**Action**:
```bicep
# File: ai-landing-zone/bicep/infra/phase-2-minimal.bicep (lines 665-677)

# BEFORE (Consumption - INADEQUATE):
module containerEnv 'br/public:avm/res/app/managed-environment:0.8.1' = if (deployTogglesEffective.containerEnv) {
  name: 'container-env-deployment'
  params: {
    name: containerEnvName
    location: location
    tags: tags
    managedIdentities: { systemAssigned: true }
    logAnalyticsWorkspaceResourceId: logAnalyticsWorkspaceResourceId
    zoneRedundant: false
  }
}

# AFTER (D4 Dedicated - SUITABLE):
module containerEnv 'br/public:avm/res/app/managed-environment:0.8.1' = if (deployTogglesEffective.containerEnv) {
  name: 'container-env-deployment'
  params: {
    name: containerEnvName
    location: location
    tags: tags
    managedIdentities: { systemAssigned: true }
    logAnalyticsWorkspaceResourceId: logAnalyticsWorkspaceResourceId
    zoneRedundant: false
    workloadProfiles: [
      {
        name: 'default'
        workloadProfileType: 'D4'
        minimumCount: 1
        maximumCount: 3
      }
    ]
  }
}
```

**Commit Message**:
```
fix: Add D4 workload profile to phase-2-minimal.bicep Container Apps Environment

Fixed phased deployment to use D4 dedicated profile instead of defaulting to Consumption.
This ensures phased deployments (used by GitHub Actions workflows) match the full deployment configuration.

AVM module default (empty workloadProfiles []) results in Consumption plan which is unsuitable for production MCP servers.

D4 profile provides:
- No cold starts (always-on minimum 1 node)
- Guaranteed resources (4 vCPU / 16GB RAM per node)
- Fast auto-scaling (1-3 nodes, 12 vCPU / 48GB RAM total)

Impact: GitHub Actions workflow deployments now get production-ready Container Apps Environment.
Parity: Now matches main.bicep full deployment configuration.
```

---

### Step 2: Fix Terraform Configuration (CRITICAL)

**Current State**: Terraform uses Consumption plan (inadequate)
**Target State**: Terraform matches Bicep D4 configuration

**Action**:
```terraform
# File: ai-landing-zone/terraform/dev-full.tfvars (lines 257-262)

# BEFORE (Consumption - INADEQUATE):
workload_profiles = [
  {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }
]

# AFTER (D4 Dedicated - SUITABLE):
workload_profiles = [
  {
    name                  = "default"
    workload_profile_type = "D4"
    minimum_count         = 1
    maximum_count         = 3
  }
]
```

**Commit Message**:
```
fix: Upgrade Container Apps Environment from Consumption to D4 dedicated profile (Terraform parity)

Changed Terraform workload profile from Consumption to D4 to match Bicep implementation.
Consumption plan unsuitable for production MCP servers due to:
- Cold starts (1-10s latency breaking agent conversation flow)
- Shared resource contention (unpredictable performance)
- Limited scaling capacity (throttling during peak load)

D4 profile provides:
- No cold starts (always-on minimum 1 node)
- Guaranteed resources (4 vCPU / 16GB RAM per node)
- Fast auto-scaling (1-3 nodes, 12 vCPU / 48GB RAM total)

Capacity: Suitable for shared MCP deployment (1-20 projects).
Cost Impact: $200-600/month (vs $50-150/month Consumption).
Parity: Now matches Bicep implementation.
```

---

### Step 2: Add Hybrid Profile Support (Bicep & Terraform)

**Goal**: Support both Consumption (dev/test) and Dedicated (production)

**Bicep Changes**:
```bicep
// File: ai-landing-zone/bicep/infra/main.bicep (lines 3490-3496)

workloadProfiles: [
  {
    workloadProfileType: 'Consumption'
    name: 'consumption'
  },
  {
    workloadProfileType: 'D4'
    name: 'default'
    minimumCount: 1
    maximumCount: 5  // Increased from 3 for more headroom
  }
]
```

**Terraform Changes**:
```terraform
# File: ai-landing-zone/terraform/dev-full.tfvars

workload_profiles = [
  {
    name                  = "consumption"
    workload_profile_type = "Consumption"
  },
  {
    name                  = "default"
    workload_profile_type = "D4"
    minimum_count         = 1
    maximum_count         = 5
  }
]
```

---

### Step 3: Update MCP Deployment Script

**Goal**: Allow MCP servers to choose workload profile based on environment

**Changes to deploy-mcp-servers.sh**:
```bash
# Add configuration variable
MCP_WORKLOAD_PROFILE="${MCP_WORKLOAD_PROFILE:-default}"  # Options: "consumption" or "default"

# Update az containerapp create command (around line 527)
az containerapp create \
  --name "$container_app_name" \
  --resource-group "$RESOURCE_GROUP" \
  --environment "$CONTAINER_ENV_NAME" \
  --workload-profile-name "$MCP_WORKLOAD_PROFILE" \  # ADD THIS LINE
  --image "$ACR_LOGIN_SERVER/$image_name:latest" \
  --cpu $MCP_CPU_CORES \
  --memory $MCP_MEMORY_GB \
  --min-replicas $MCP_MIN_REPLICAS \
  ...
```

**Usage**:
```bash
# Deploy to Consumption (dev/test)
export MCP_WORKLOAD_PROFILE="consumption"
./deploy-mcp-servers.sh

# Deploy to Dedicated (production)
export MCP_WORKLOAD_PROFILE="default"
./deploy-mcp-servers.sh
```

---

### Step 4: Document Scaling Guidance

**Update MCP_PERFORMANCE_OPTIMIZATION.md**:

Add section:
```markdown
## Container Apps Environment SKU Selection

### When to Use Each Workload Profile

**Consumption Plan:**
- ✅ Development and testing environments
- ✅ Low-traffic applications (<100 requests/day)
- ✅ Cost optimization priority (can tolerate cold starts)
- ❌ Production MCP servers (cold starts break agent flow)
- **Cost**: $20-50/month

**D4 Dedicated:**
- ✅ Production MCP servers (shared deployment, 1-20 projects)
- ✅ Low-latency requirements (no cold starts)
- ✅ Predictable performance needs
- ❌ Dedicated MCP deployment >20 projects (insufficient capacity)
- **Cost**: $250-600/month

**D8 Dedicated:**
- ✅ Production MCP servers (20-30 projects)
- ✅ Dedicated MCP deployment (moderate scale)
- ✅ High availability requirements (2+ always-on nodes)
- ⚠️ Expensive for small deployments
- **Cost**: $400-2,000/month

**D16 Dedicated:**
- ✅ Enterprise deployments (30-50 projects)
- ✅ Mission-critical workloads
- ✅ Maximum performance requirements
- ⚠️ Significant cost implications
- **Cost**: $900-8,000/month
```

---

## Monitoring & Validation

### Key Metrics to Track

**Resource Utilization:**
```kql
// Application Insights Query
ContainerAppSystemLogs_CL
| where ContainerAppName_s contains "mcp-"
| extend CPUUsagePercent = todouble(CPUUsage_s) * 100
| extend MemoryUsagePercent = todouble(MemoryUsage_s) * 100
| summarize 
    AvgCPU = avg(CPUUsagePercent),
    MaxCPU = max(CPUUsagePercent),
    AvgMemory = avg(MemoryUsagePercent),
    MaxMemory = max(MemoryUsagePercent)
    by bin(TimeGenerated, 1h), ContainerAppName_s
| order by TimeGenerated desc
```

**Scaling Events:**
```kql
ContainerAppSystemLogs_CL
| where Log_s contains "replica" or Log_s contains "scale"
| project TimeGenerated, ContainerAppName_s, Log_s
| order by TimeGenerated desc
```

**Cold Start Detection (Consumption profile only):**
```kql
requests
| where cloud_RoleName contains "mcp-"
| where duration > 1000  // >1 second response time
| summarize ColdStartCount = count() by bin(timestamp, 1h), cloud_RoleName
| order by timestamp desc
```

### Success Criteria

**After Migration from Consumption → D4:**
- [ ] No cold starts observed (all requests <500ms response time)
- [ ] CPU utilization 40-70% average (20-30% headroom)
- [ ] Memory utilization 50-80% average (20-50% headroom)
- [ ] Auto-scaling triggered during peak load (1 → 2-3 nodes)
- [ ] Zero MCP tool call failures due to resource contention

**Long-Term Monitoring:**
- [ ] Track project count growth (alert at 15 projects → plan D8 upgrade)
- [ ] Monitor peak concurrent MCP replica count (alert at 80% of max replicas)
- [ ] Review monthly cost trends (compare Consumption vs Dedicated TCO)

---

## Cost Impact Summary

| Configuration              | Monthly Cost Range | Suitable For                         | Current Status          |
| -------------------------- | ------------------ | ------------------------------------ | ----------------------- |
| **Consumption**            | $20-150            | Dev/test only (cold starts)          | ⚠️ Terraform (wrong)    |
| **D4 Dedicated**           | $200-600           | Prod shared MCP (1-20 projects)      | ✅ Bicep (correct)      |
| **Hybrid Consumption+D4**  | $220-650           | Dev/test + prod (optimal)            | 🔄 Recommended next     |
| **D8 Dedicated**           | $400-2,000         | Prod dedicated MCP (20-30 projects)  | 🔮 Future (scale path)  |
| **D16 Dedicated**          | $900-8,000         | Enterprise (30-50+ projects)         | 🔮 Future (scale path)  |
| **Multi-Environment (3×)** | $1,200-6,000       | Global deployment (60+ projects)     | 🔮 Future (global path) |

**TCO Recommendation**: Start with Hybrid Consumption+D4 ($220-650/month), monitor growth, scale to D8 when exceeding 20 projects.

---

## Action Items

### Immediate (Critical - Next Session)

1. **Fix Terraform Configuration**
   - [ ] Change dev-full.tfvars workload_profile from Consumption to D4
   - [ ] Update variables.compute.tf default from Consumption to D4
   - [ ] Test Terraform deployment with new configuration
   - [ ] Document parity fix in IMPLEMENTATION_NOTES.md

2. **Update Documentation**
   - [ ] Add Container Apps SKU guidance to MCP_PERFORMANCE_OPTIMIZATION.md
   - [ ] Document capacity limits per SKU tier
   - [ ] Add cost comparison tables

### Short-Term (This Week)

3. **Implement Hybrid Profile Support**
   - [ ] Add Consumption + D4 profiles to Bicep
   - [ ] Add Consumption + D4 profiles to Terraform
   - [ ] Update deploy-mcp-servers.sh with MCP_WORKLOAD_PROFILE variable
   - [ ] Test profile selection mechanism

4. **Add Monitoring**
   - [ ] Deploy Application Insights queries for resource utilization
   - [ ] Set up alerts for CPU/memory thresholds (>80%)
   - [ ] Create dashboard for Container Apps Environment health

### Long-Term (This Month)

5. **Scaling Strategy**
   - [ ] Define project count thresholds for D4 → D8 → D16 upgrades
   - [ ] Document multi-environment deployment pattern
   - [ ] Create capacity planning calculator

6. **Cost Optimization**
   - [ ] Implement automatic node scale-down during off-hours (if applicable)
   - [ ] Review MCP server resource allocation (tune CPU/memory per server)
   - [ ] Analyze actual usage vs reserved capacity

---

## Conclusion

**Current State**:
- ✅ Bicep (full deployment via main.bicep): Uses D4 dedicated profile (SUITABLE for production)
- ❌ Bicep (phased deployment via phase-2-minimal.bicep): Uses Consumption plan (INADEQUATE for production)
- ❌ Terraform: Uses Consumption plan (INADEQUATE for production)

**Critical Issues**:
1. **Bicep Phased Deployment Gap**: Most workflow deployments use phase-2-minimal.bicep which defaults to Consumption
2. **Terraform Parity Gap**: Explicit Consumption configuration in tfvars creates deployment inconsistency
3. **Production Risk**: Users deploying via GitHub Actions workflows get Consumption plan (inadequate for MCP servers)

**Recommended Actions**:
1. **IMMEDIATE (CRITICAL)**: Fix phase-2-minimal.bicep to include D4 workload profile (matches main.bicep)
2. **IMMEDIATE**: Fix Terraform tfvars to use D4 profile (matches Bicep)
3. **Short-term**: Add hybrid Consumption+D4 support (dev/test + production)
4. **Long-term**: Plan D8/D16 upgrade path for 20+ projects

**Impact**:
- **Performance**: Eliminates cold starts, guarantees resources, enables fast scaling
- **Cost**: $200-600/month base (vs $50-150 Consumption) but required for production
- **Scalability**: D4 supports 1-20 projects, clear upgrade path to D8/D16

**Next Step**: User approval to proceed with Terraform configuration fix.
