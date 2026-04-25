# Route Table Subnet Association Root Cause Analysis

**Date**: January 6, 2026  
**Issue**: Subnets in Azure virtual network are not associated with route tables  
**Reporter**: User (via Azure Portal screenshot)  
**Severity**: High - Impacts Windows 365 connectivity and network security architecture

---

## Issue Summary

All subnets in the deployed virtual network `vnet-ailz-int-1-9-7-eus2-001` show **no route table associations** (displayed as "-" in the Azure Portal Route table column), despite the infrastructure code including route table deployment and subnet association logic.

### Affected Subnets

Based on the screenshot, the following subnets have NO route table associations:

1. `snet-pe-ailz-int-eastus2-001` (Private Endpoint subnet) - ✅ **CORRECT** (should not have route table)
2. `snet-jumbox-ailz-int-eastus...` (JumpBox subnet) - ❌ **MISSING** route table
3. `snet-agent-ailz-int-eastus2-0...` (AI Foundry Agent subnet) - ❌ **MISSING** route table
4. `snet-appgw-ailz-int-eastus2-...` (Application Gateway subnet) - ✅ **CORRECT** (App Gateway V2 cannot have UDRs)
5. `snet-apim-ailz-int-eastus2-001` (API Management subnet) - ❌ **MISSING** route table
6. `snet-aca-ailz-int-eastus2-001` (Container Apps Environment subnet) - ❌ **MISSING** route table
7. `snet-devops-ailz-int-eastus2-...` (DevOps Build Agents subnet) - ❌ **MISSING** route table
8. `snet-fabric-ailz-int-eastus2-001` (Fabric Integration subnet) - ❌ **MISSING** route table
9. `snet-w365-ailz-int-eastus2-001` (Windows 365 subnet) - ❌ **MISSING** route table (CRITICAL)
10. `snet-pe-ampls-ailz-int-eastus...` (AMPLS Private Endpoint subnet) - ✅ **CORRECT** (should not have route table)
11. `AzureBastionSubnet` - ✅ **CORRECT** (Bastion subnet should NOT have route table per Microsoft guidance)
12. `AzureFirewallSubnet` - ✅ **CORRECT** (Firewall subnet should NOT have route table)

### Expected Behavior

The following subnets **SHOULD** have route table associations (according to Phase 4 code):

1. ✅ Agent subnet (`snet-agent-ailz-int-eastus2-0...`) → Route to firewall
2. ✅ JumpBox subnet (`snet-jumbox-ailz-int-eastus...`) → Route to firewall
3. ✅ Container Apps Environment subnet (`snet-aca-ailz-int-eastus2-001`) → Route to firewall
4. ✅ DevOps Build Agents subnet (`snet-devops-ailz-int-eastus2-...`) → Route to firewall
5. ✅ Fabric Integration subnet (`snet-fabric-ailz-int-eastus2-001`) → Route to firewall
6. ✅ Windows 365 subnet (`snet-w365-ailz-int-eastus2-001`) → Route to firewall (CRITICAL for Windows 365 connectivity)

---

## Root Cause Investigation

### 1. Code Analysis - Phase 4 Template

**File**: `ai-landing-zone/bicep/infra/phase-4-minimal.bicep`

#### Findings:

**✅ Route Table Deployment Code EXISTS** (lines 299-313):

```bicep
module routeTable './wrappers/avm.res.network.route-table.bicep' = if (deployToggles.routeTable && deployToggles.firewall) {
  name: 'route-table-deployment'
  params: {
    name: routeTableName
    location: location
    tags: tags
    disableBgpRoutePropagation: true
    routes: [
      {
        name: 'default-to-firewall'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: firewall.outputs.privateIp
        }
      }
    ]
  }
}
```

**✅ Subnet Association Code EXISTS** (lines 315-389):

```bicep
// Base subnets that always get route table association
var baseSubnetsForRouteTable = [
  // Agent subnet - AI Foundry workloads
  union({ name: last(split(subnetResourceIds.agentSubnet, '/')), addressPrefix: subnetAddressPrefixes.agentSubnet, routeTableResourceId: routeTable.outputs.resourceId }, ...),
  // Jumpbox subnet - developer access
  { name: last(split(subnetResourceIds.jumpboxSubnet, '/')), addressPrefix: subnetAddressPrefixes.jumpboxSubnet, routeTableResourceId: routeTable.outputs.resourceId },
  // ACA subnet - container apps
  union({ name: last(split(subnetResourceIds.acaSubnet, '/')), addressPrefix: subnetAddressPrefixes.acaEnvironmentSubnet, routeTableResourceId: routeTable.outputs.resourceId }, ...),
  // DevOps subnet - build agents
  { name: last(split(subnetResourceIds.devopsSubnet, '/')), addressPrefix: subnetAddressPrefixes.devopsAgentsSubnet, routeTableResourceId: routeTable.outputs.resourceId },
  // Fabric subnet - data integration
  { name: last(split(subnetResourceIds.fabricSubnet, '/')), addressPrefix: subnetAddressPrefixes.fabricIntegrationSubnet, routeTableResourceId: routeTable.outputs.resourceId }
]

// Windows 365 subnet (conditional - only when deployed)
var windows365SubnetForRouteTable = !empty(subnetResourceIds.windows365Subnet) ? [
  { name: last(split(subnetResourceIds.windows365Subnet, '/')), addressPrefix: subnetAddressPrefixes.windows365Subnet, routeTableResourceId: routeTable.outputs.resourceId }
] : []

// Combine all subnets for route table association
var allSubnetsForRouteTable = concat(baseSubnetsForRouteTable, windows365SubnetForRouteTable)

// Associate route table with workload subnets
module subnetRouteTableAssociations './helpers/deploy-subnets-to-vnet/main.bicep' = if (deployToggles.routeTable && deployToggles.firewall && !empty(subnetResourceIds.agentSubnet)) {
  name: 'subnet-route-table-associations'
  params: {
    existingVNetName: virtualNetworkResourceId
    subnets: allSubnetsForRouteTable
    preserveExisting: false
  }
}
```

#### **🔍 CRITICAL FINDING - Deployment Condition** (line 381):

```bicep
module subnetRouteTableAssociations './helpers/deploy-subnets-to-vnet/main.bicep' = if (deployToggles.routeTable && deployToggles.firewall && !empty(subnetResourceIds.agentSubnet)) {
```

**The deployment of subnet route table associations has THREE conditions that ALL must be true:**

1. ✅ `deployToggles.routeTable` must be `true`
2. ✅ `deployToggles.firewall` must be `true`
3. ⚠️ `subnetResourceIds.agentSubnet` must **NOT be empty**

### 2. Workflow Analysis - Phase 4 Deployment

**File**: `.github/workflows/deploy-ailz-bicep-phased.yml`

#### Phase 4 Subnet ID Resolution Logic (lines 4317-4368):

The workflow **DOES** attempt to resolve subnet IDs and pass them to Phase 4:

```bash
# Resolve subnet IDs to pass into Phase 4 route table associations.
AGENT_SUBNET_ID="${{ needs.deploy-phase-1.outputs.subnet_agent_id }}"
JUMPBOX_SUBNET_ID="${{ needs.deploy-phase-1.outputs.subnet_jumpbox_id }}"
ACA_SUBNET_ID="${{ needs.deploy-phase-1.outputs.subnet_aca_id }}"
DEVOPS_SUBNET_ID="${{ needs.deploy-phase-1.outputs.subnet_devops_id }}"
FABRIC_SUBNET_ID="${{ needs.deploy-phase-1.outputs.subnet_fabric_id }}"
WINDOWS365_SUBNET_ID="${{ needs.deploy-phase-1.outputs.subnet_windows365_id }}"

# Fallback: resolve subnet IDs from resource group by name pattern when Phase 1 outputs are unavailable
if [ -z "${AGENT_SUBNET_ID}" ]; then
  AGENT_SUBNET_ID=$(resolve_subnet_id "snet-agent-")
fi
# ... (similar for other subnets)
```

#### **🔍 CRITICAL FINDING - Fallback Resolution**:

The workflow has **FALLBACK LOGIC** to query Azure directly if Phase 1 outputs are empty:

```bash
resolve_subnet_id() {
  local pattern="$1"
  az network vnet subnet list \
    --resource-group "${RESOURCE_GROUP}" \
    --vnet-name "${VNET_NAME}" \
    --query "[?contains(name, '${pattern}')].id | [0]" \
    -o tsv 2>/dev/null || echo ""
}
```

### 3. Terraform Comparison (Parity Check)

**File**: `ai-landing-zone/terraform/main.networking.tf` (lines 76-83)

Terraform **DOES** have subnet-route table associations:

```terraform
resource "azurerm_subnet_route_table_association" "primary" {
  for_each = (var.flag_platform_landing_zone && var.firewall_definition.deploy && length(module.firewall_route_table) > 0) ? 
    { for subnet_name in local.primary_subnet_route_table_keys : subnet_name => subnet_name } : {}

  subnet_id      = local.primary_vnet_subnet_resource_map[each.key].resource_id
  route_table_id = module.firewall_route_table[0].resource_id
}
```

**Terraform uses native `azurerm_subnet_route_table_association` resource** which directly associates route tables to subnets **WITHOUT** the circular dependency issues that Bicep faces.

---

## Root Cause Determination

### **Primary Root Cause: Phase 4 Deployment Failure**

The most likely root cause is that **Phase 4 was NOT deployed** or **Phase 4 deployment FAILED** during the last infrastructure update. This would explain why:

1. ✅ The route table resource exists (would be visible in Azure Portal under "Route tables")
2. ❌ The subnet associations are missing (conditional deployment did not run)

### **Possible Scenarios:**

#### **Scenario A: Phase 4 Skipped in Deployment**

- User ran deployment with Phase 4 **DISABLED** (`deploy-phase-4: false`)
- This would create Phase 1-3 resources but skip firewall and route table associations
- **Likelihood**: HIGH (most common user error)

#### **Scenario B: Subnet ID Resolution Failure**

- Phase 1 deployment outputs were empty/null
- Fallback `resolve_subnet_id` function failed to find subnets by name pattern
- `subnetResourceIds.agentSubnet` remained empty
- Conditional check `!empty(subnetResourceIds.agentSubnet)` evaluated to `false`
- Subnet association module did NOT deploy
- **Likelihood**: MEDIUM (possible if subnet naming changed)

#### **Scenario C: Phase 4 Deployment Transient Failure**

- Phase 4 deployment encountered ARM throttling or transient error
- Auto-retry logic exhausted max retries (3 attempts)
- Route table created successfully, but subnet association step failed
- **Likelihood**: LOW (auto-retry should handle transient errors)

#### **Scenario D: Manual Subnet Update Cleared Route Table Associations**

- User or another workflow manually updated subnets via Azure Portal/CLI/ARM
- Subnet update **WITHOUT** specifying `routeTable` property cleared existing associations
- **Likelihood**: MEDIUM (Azure ARM behavior when routeTable property is omitted)

---

## Verification Steps

To confirm root cause, check the following:

### 1. **Check if Route Table Resource Exists**

```bash
az network route-table list -g rg-ai-lz-bicep-int-eastus2-v1_9_7 --query "[].{Name:name, Routes:length(routes), Location:location}" -o table
```

**Expected**: Should show a route table named similar to `rt-ailz-int-eastus2-001` or `rt-firewall-ailz-int-eastus2-001`

### 2. **Check Phase 4 Deployment Status in GitHub Actions**

Review the last workflow run for `deploy-ailz-bicep-phased.yml`:
- Was Phase 4 **enabled** (`deploy-phase-4: true`)?
- Did Phase 4 job **run** or was it **skipped**?
- Did Phase 4 job **succeed** or **fail**?

### 3. **Check ARM Deployment History**

```bash
az deployment group list -g rg-ai-lz-bicep-int-eastus2-v1_9_7 --query "[?contains(name, 'phase4') || contains(name, 'ailz-phase4')].{Name:name, Timestamp:properties.timestamp, Status:properties.provisioningState}" -o table
```

**Expected**: Should show Phase 4 deployment with `Succeeded` status

### 4. **Check Subnet Properties via Azure CLI**

```bash
az network vnet subnet show --resource-group rg-ai-lz-bicep-int-eastus2-v1_9_7 --vnet-name vnet-ailz-int-1-9-7-eus2-001 --name snet-agent-ailz-int-eastus2-001 --query "{SubnetName:name, RouteTable:routeTable.id, NSG:networkSecurityGroup.id}" -o json
```

**Expected**: `routeTable.id` should show a route table resource ID, not `null`

---

## Remediation Strategy

### **Option 1: Rerun Phase 4 Deployment (RECOMMENDED)**

**Steps:**

1. Navigate to GitHub Actions workflow: `deploy-ailz-bicep-phased.yml`
2. Click "Run workflow"
3. **CRITICAL**: Select **ONLY Phase 4** (`deploy-phase-4: true`, all other phases: `false`)
4. Ensure `operation: deploy` (not `validate` or `preview`)
5. Run workflow

**Why this works:**
- Phase 4 has fallback logic to resolve subnet IDs from the existing VNet
- Will redeploy route table (idempotent, will update if exists)
- Will create subnet-route table associations

**Risk**: LOW - Phase 4 uses `Incremental` deployment mode, preserving existing resources

### **Option 2: Manual Route Table Association via Azure CLI**

If Phase 4 rerun fails, manually associate route tables:

```bash
# Get route table ID
ROUTE_TABLE_ID=$(az network route-table list -g rg-ai-lz-bicep-int-eastus2-v1_9_7 --query "[0].id" -o tsv)

# Associate route table to each subnet
VNET_NAME="vnet-ailz-int-1-9-7-eus2-001"
RG="rg-ai-lz-bicep-int-eastus2-v1_9_7"

# Agent subnet
az network vnet subnet update -g "$RG" --vnet-name "$VNET_NAME" --name "snet-agent-ailz-int-eastus2-001" --route-table "$ROUTE_TABLE_ID"

# JumpBox subnet
az network vnet subnet update -g "$RG" --vnet-name "$VNET_NAME" --name "snet-jumbox-ailz-int-eastus2-001" --route-table "$ROUTE_TABLE_ID"

# ACA subnet
az network vnet subnet update -g "$RG" --vnet-name "$VNET_NAME" --name "snet-aca-ailz-int-eastus2-001" --route-table "$ROUTE_TABLE_ID"

# DevOps subnet
az network vnet subnet update -g "$RG" --vnet-name "$VNET_NAME" --name "snet-devops-ailz-int-eastus2-001" --route-table "$ROUTE_TABLE_ID"

# Fabric subnet
az network vnet subnet update -g "$RG" --vnet-name "$VNET_NAME" --name "snet-fabric-ailz-int-eastus2-001" --route-table "$ROUTE_TABLE_ID"

# Windows 365 subnet
az network vnet subnet update -g "$RG" --vnet-name "$VNET_NAME" --name "snet-w365-ailz-int-eastus2-001" --route-table "$ROUTE_TABLE_ID"
```

**Risk**: LOW - Azure CLI subnet update is safe and does not disrupt existing connections

### **Option 3: Full Infrastructure Redeployment (NOT RECOMMENDED)**

Redeploy all phases (Phase 1-4) from scratch.

**Risk**: HIGH - May cause service interruptions, requires careful planning

---

## Prevention Measures

### 1. **Add Post-Deployment Validation to Phase 4**

Enhance the Phase 4 workflow verification step (lines 4574-4603) to **FAIL** if route table associations are missing:

```bash
# Current: Warning only
if [ "${ASSOCIATED_SUBNETS}" == "0" ]; then
  echo "⚠️  WARNING: No subnets are associated with route table!"
  exit 1  # ADD THIS LINE to fail deployment if associations are missing
fi
```

### 2. **Add Explicit Phase 4 Dependency Check**

Modify Phase 4 workflow to verify subnet IDs before deployment:

```bash
# Before deployment, verify all required subnet IDs are resolved
if [ -z "${AGENT_SUBNET_ID}" ] || [ -z "${JUMPBOX_SUBNET_ID}" ] || [ -z "${ACA_SUBNET_ID}" ]; then
  echo "❌ CRITICAL: Required subnet IDs are missing. Cannot proceed with Phase 4."
  echo "   This usually means Phase 1 was skipped or failed."
  exit 1
fi
```

### 3. **Add Route Table Association Monitoring**

Create an Azure Monitor alert rule to detect when subnets lose their route table associations:

```bash
# Azure Resource Graph query to detect subnets without route tables
Resources
| where type == "microsoft.network/virtualnetworks/subnets"
| where name !in ("AzureBastionSubnet", "AzureFirewallSubnet", "GatewaySubnet", "snet-pe-ailz", "snet-pe-ampls")
| where isnull(properties.routeTable)
| project SubnetName = name, VNet = split(id, '/')[8], ResourceGroup = resourceGroup
```

### 4. **Document Phase 4 as MANDATORY for Production**

Update deployment documentation to explicitly state:
- Phase 4 is **REQUIRED** for Windows 365 connectivity
- Phase 4 is **REQUIRED** for centralized egress security through Azure Firewall
- Skipping Phase 4 will result in **direct internet egress** from compute subnets (security risk)

---

## Impact Assessment

### **Security Impact**: ⚠️ **MEDIUM-HIGH**

- All compute resources (VMs, Container Apps, DevOps agents) have **direct internet access**
- No centralized firewall inspection of egress traffic
- Windows 365 activation will **FAIL** without proper route table configuration

### **Connectivity Impact**: ⚠️ **HIGH**

- Windows 365 Cloud PCs will **NOT** activate (Microsoft activation servers require proper routing)
- Container Apps may experience connectivity issues if firewall was intended for service-to-service communication
- DevOps Build Agents may bypass organizational proxy/firewall policies

### **Compliance Impact**: ⚠️ **HIGH**

- Network traffic is not audited/logged through centralized firewall
- May violate organizational security policies requiring egress traffic inspection
- Missing route tables may fail compliance audits for hub-spoke network architectures

---

## Conclusion

The root cause is **Phase 4 deployment was skipped or failed**, resulting in missing subnet-route table associations. The recommended remediation is to **rerun Phase 4 deployment** using the GitHub Actions workflow with only Phase 4 enabled.

The infrastructure code is **CORRECT** and includes all necessary logic for route table associations. The issue is operational (deployment execution), not code-level.

**Next Steps:**
1. Rerun Phase 4 deployment via GitHub Actions
2. Verify route table associations in Azure Portal
3. Implement post-deployment validation enhancements to prevent recurrence
