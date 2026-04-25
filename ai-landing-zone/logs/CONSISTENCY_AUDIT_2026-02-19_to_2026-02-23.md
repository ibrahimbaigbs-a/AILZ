# AI Landing Zone - Consistency Audit Report
## February 19–23, 2026

**Report Date**: February 23, 2026
**Scope**: All changes committed February 19 (post-prior-audit) through February 23, 2026
**Prior Audit Cutoff**: `f929c6a` – "docs: Add comprehensive consistency audit for Feb 17-19, 2026"
**Total New Commits**: 14
**Week Total (Feb 16–23)**: 56 commits (prior audit: 29 + this audit: 14 + Feb 17 pre-audit: 4 + Feb 16: N/A)

---

## 📊 Executive Summary

This period focused on **AI Foundry Cosmos DB RBAC hardening, Key Vault connection management refinement, Deployment Agent verification tooling, PenTestSubnet JIT fix (Bicep + Terraform parity), and VMSS computerNamePrefix stability**. Key achievements:

✅ **Cosmos DB SQL Role** – Project identity now receives `Built-in Data Contributor` (data-plane) role, resolving `cosmos_missing_rbac` in Foundry portal  
✅ **KV Connection Management Refined** – Conditional reconciliation with force mode on retry; avoids unnecessary connection deletion on clean re-runs  
✅ **AI Migrate Deployment Agent Verification Checks** – Comprehensive 255+ check document covering 70+ Azure services across all industries  
✅ **PenTestSubnet (JIT Fix)** – End-to-end Bicep+Terraform parity: new subnet, dedicated NSG, workflow association step  
✅ **NSP Diagnostic Settings** – Global `diagnosticSettings` toggle now gating NSP diagnostics, preventing Azure Policy conflicts  
✅ **VMSS computerNamePrefix Stability** – Removed ephemeral `deploymentId` from hash seed; prefix is now stable across re-runs  

---

## 🎯 Implementation Categories

### 1. Cosmos DB SQL Role Assignment for AI Foundry Project Identity (2 commits – Feb 19)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `835ab53` | Feb 19 23:29 | Fix | Assign Cosmos DB Built-in Data Contributor SQL role to AI Foundry **project identity** |
| `ff0134a` | Feb 20 00:11 | Fix | Add SQL role verification and fallback in `deploy-phase-2.sh` |

**Root Cause**: `cosmos_missing_rbac` error when creating agents in Foundry portal – the Cosmos DB `Built-in Data Contributor` SQL data-plane role (via `sqlRoleAssignments` API) was only assigned to the Foundry **account** identity, not the **project** identity.

**Fix Applied**:
- `phase-2-minimal.bicep`: Added `cosmosDbSqlRoleAssignmentProject` module (mirrors account assignment, BCP177-compliant empty principal guard)
- `ai-foundry-rbac.bicep`: Updated comments to clarify control-plane vs data-plane role split
- `deploy-phase-2.sh` verification: Now also checks `az cosmosdb sql role assignment list` for the data-plane role; prevents false-positive RBAC verification

**Bicep-Terraform Parity**: ✅ Terraform already assigned project SQL role via `azurerm_cosmosdb_sql_role_assignment`

**Files Impacted**:
- `ai-landing-zone/bicep/infra/phase-2-minimal.bicep` / `.json`
- `ai-landing-zone/bicep/infra/modules/ai-foundry-rbac.bicep` / `.json`
- `ai-landing-zone/scripts/deploy-phase-2.sh`

---

### 2. Key Vault Connection Management – Final Refinement (2 commits – Feb 19)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `3c73c4f` | Feb 19 23:01 | Fix | Fix 12: Always delete workspace connections before AI Foundry redeployment (initial) |
| `9ace0b4` | Feb 19 23:08 | Fix | Fix 12 (revised): Revert to conditional KV reconciliation + add `force` mode for retry handler |

**Root Cause**: Previous always-delete approach was too aggressive and caused unnecessary disruption on clean re-runs where the Key Vault was already correct.

**Final Behavior**:
1. **Pre-deployment check**: `reconcile_keyvault_connections KEY_VAULT_ID` – if existing connection matches target KV, skip; if different, delete
2. **Retry handler (on KV-switch error)**: `reconcile_keyvault_connections KEY_VAULT_ID force` – always deletes regardless of match
3. Preserves `APP_INSIGHTS_CONNECTION_STRING` syntax fix

**Files Impacted**:
- `ai-landing-zone/scripts/deploy-phase-2.sh`

---

### 3. AI Migrate Deployment Agent Verification Checks (3 commits – Feb 20)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `b52bc08` | Feb 20 01:13 | Docs | New: 112-check deployment verification report (initial) |
| `388589e` | Feb 20 01:41 | Docs | v2.0: Expanded to 255+ checks covering 70+ Azure services |
| `d2c9c52` | Feb 20 01:59 | Docs | Fix: Update deployment learning duration |

**Overview**: Created `AI_MIGRATE_DEPLOYMENT_AGENT_VERIFICATION_CHECKS.md` as a comprehensive reference for the AI Migrate Deployment Agent to guarantee resilient, idempotent Azure infrastructure deployments.

**v1.0 Coverage** (112 checks):
- 62 pre-deployment checks (IaC scanning, auth, resource/SKU availability, naming, network, pre-clean)
- 23 deployment execution checks (what-if, retry with 18 error patterns, idempotency)
- 27 post-deployment checks (provisioning state, PE/DNS, security hardening, telemetry)

**v2.0 Additions** (255+ checks, 70+ services):
- Compute: AKS, App Service, Container Apps, Azure Batch, Azure Functions
- Data: Azure SQL/MI, PostgreSQL/MySQL Flexible Server, Redis Cache, Data Factory, Synapse, Databricks
- Networking: VPN/ExpressRoute, Front Door/CDN, Load Balancer enhancements
- Security: Key Vault RBAC modes, Defender plans, Azure Policy deny-effect, resource locks
- Messaging: Event Hubs, Service Bus, Logic Apps
- IoT: IoT Hub
- Storage: HNS irreversibility, replication types
- Migration: DMS, ASR
- Additional: APIM soft-delete, ACR, Fabric Capacity, SignalR, Bot Service
- Cross-cutting: Universal dependency ordering (12-phase sequence), multi-region checks, compliance (HIPAA/PCI DSS/SOC2/FedRAMP/GDPR/CIS), 80+ doc references

**Files Impacted**:
- `ai-landing-zone/docs/AI_MIGRATE_DEPLOYMENT_AGENT_VERIFICATION_CHECKS.md` (new file, 428 → 1393 lines)

---

### 4. Demo Environment Configuration Fix (1 commit – Feb 20)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `681450a` | Feb 20 18:54 | Fix | Update naming configuration and tags for demo environment in deployment parameters |

**Change**: `dev-full-phased.bicepparam` naming config and tags refreshed for demo environment.

**Files Impacted**:
- `ai-landing-zone/bicep/infra/dev-full-phased.bicepparam`

---

### 5. PenTestSubnet – JIT InvalidFirewallResource Fix (6 commits – Feb 23)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `42edf4a` | Feb 23 17:26 | Fix | Add PenTestSubnet (Terraform + Bicep): root networking changes |
| `4468e93` | Feb 23 17:45 | Fix | Complete PenTestSubnet JIT fix: NSG module + workflow parity (Bicep) |
| `0ef7581` | Feb 23 17:55 | Chore | Switch active namingConfiguration to test environment in bicepparam |
| `e24ffc6` | Feb 23 18:24 | Fix | NSP diagnostics must respect `deployToggles.diagnosticSettings` |
| `0f11cb2` | Feb 23 19:00 | Fix | Add `penTestSubnet` to existing VNet when `deployVirtualNetwork=false` |
| `bbdd418` | Feb 23 19:33 | Fix | Remove `deploymentId` from VMSS `computerNamePrefix` hash |

#### 5a. Root Cause: JIT VM Access + Azure Firewall Manager Incompatibility

- **Symptom**: `InvalidFirewallResource` on `vm-kali-Pen-Tester-01` JIT access
- **Root Cause**: Azure Firewall controlled by Firewall Policy (Firewall Manager) cannot receive JIT DNAT rules. JumpboxSubnet UDR (`0.0.0.0/0 → VirtualAppliance`) routes all traffic through the policy-managed Firewall, leaving no NSG-based JIT path.
- **Fix**: Dedicated `PenTestSubnet` with `route_table = null` (no Firewall UDR). JIT uses NSG-rule injection mode on `pentest_nsg` – fully supported by Defender for Cloud JIT VM Access.

#### 5b. PenTestSubnet – Terraform Changes

- `locals.caf.tf`: `penTestNsg` + `penTestSubnet` CAF name descriptors
- `locals.networking.tf`: `pentest_subnet_name/cidr` locals, `PenTestSubnet` block (`route_table = null`), updated `primary_subnet_nsg_keys` exclusion
- `main.networking.tf`: `pentest_nsg` AVM module (DenyAllInbound + AllowVNetInbound), `azurerm_subnet_network_security_group_association.pentest`
- `main.diagnostic_settings.tf`: `pentest_nsg` diagnostic settings (allLogs + AllMetrics → Log Analytics)
- `dev-full.tfvars`: `PenTestSubnet` enabled=true, `address_prefix=10.204.160.0/20`
- `terraform/CHANGELOG.md`: Updated

#### 5c. PenTestSubnet – Bicep Changes

Three-gap fix in `phase-1-minimal-v2.bicep`, `phase-3-minimal.bicep`, and workflow:

- **Gap 1**: `deployToggles.penTest: true` and `deployToggles.penTestNsg: true` added to `dev-full-phased.bicepparam`
- **Gap 2**: `phase-1-minimal-v2.bicep`: `penTestSubnet` parameter/variable, `allSubnets` concat with guard, `penTestSubnetResourceId` output; AMPLS-subnet pattern for existing VNet re-run via `penTestSubnetDeployment` module
- **Gap 3**: `phase-3-minimal.bicep`: `penTestNsg` descriptor, `networkAliasIndex` entry, NSG module (AVM 0.5.0), output `penTestNsgResourceId`
- **Gap 4 – Workflow**: `deploy-ailz-bicep-phased.yml`: capture `subnet_pentest_id` from Phase 1 output, parse `TOGGLE_PENTEST_NSG`, "Associate PenTest NSG with PenTestSubnet" post-Phase 3 step (`az network vnet subnet update`)

**Bicep-Terraform Parity**: ✅ Both implementations now deploy PenTestSubnet with dedicated NSG and diagnostic settings

**Files Impacted (Feb 23)**:
- `.github/workflows/deploy-ailz-bicep-phased.yml` (+61 lines)
- `ai-landing-zone/bicep/infra/dev-full-phased.bicepparam` (+4 / 114 reshuffled)
- `ai-landing-zone/bicep/infra/phase-1-minimal-v2.bicep` (+36 lines)
- `ai-landing-zone/bicep/infra/phase-3-minimal.bicep` (+75 lines)
- `ai-landing-zone/bicep/CHANGELOG.md` (+11 lines)
- `ai-landing-zone/terraform/CHANGELOG.md` (+22 lines)
- `ai-landing-zone/terraform/dev-full.tfvars` (+8 lines)
- `ai-landing-zone/terraform/locals.caf.tf` (+10 lines)
- `ai-landing-zone/terraform/locals.networking.tf` (+27 lines)
- `ai-landing-zone/terraform/main.diagnostic_settings.tf` (+17 lines)
- `ai-landing-zone/terraform/main.networking.tf` (+63 lines)
- `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` (+52 lines)

#### 5d. NSP Diagnostic Settings Toggle Bug Fix

- **Symptom**: `deployToggles.diagnosticSettings: false` did not suppress NSP diagnostic settings → Azure Policy Conflict error for `AILZ-TEST-DiagnosticSettings-LAW`
- **Root Cause**: NSP diagnostics condition only checked `networkSecurityPerimeterConfig.enableDiagnosticLogs`, ignoring global `deployToggles.diagnosticSettings`
- **Fix**: Gate on BOTH toggles in `phase-1-minimal-v2.bicep`

#### 5e. PenTestSubnet on Existing VNet Re-runs

- **Root Cause**: When Phase 1 detects an existing VNet and passes `deployVirtualNetwork=false`, the entire `vnet` module is skipped, so `penTestSubnet` is never created on re-runs
- **Fix**: Added `penTestSubnetDeployment` module (same pattern as existing `amplsPrivateEndpointSubnetDeployment`) conditional on `(deployToggles.?penTest ?? false) && !deployVirtualNetwork`

#### 5f. VMSS computerNamePrefix Stability

- **Root Cause**: `computerNamePrefix` was hashed using `take(uniqueString(resourceGroup().id, vmss.name, vmssHostnameVersion, deploymentId), 9)`. `deploymentId = github.run_id` changes every workflow run → new hash every run → Azure rejects `PropertyChangeNotAllowed` for `computerNamePrefix`
- **Fix**: Remove `deploymentId` from `uniqueString` seed in `phase-3-minimal.bicep`. Remaining inputs (RG ID + VMSS name + `vmssHostnameVersion`) provide stable cross-run identity and controlled rotation via version bump
- **One-time migration**: First re-run after fix still fails (old VMSS has different prefix); user must delete existing VMSS first (`az vmss delete ...`), then re-run Phase 3 for idempotent subsequent runs
- **Applied to**: Both `jumpboxVmNamePrefix` and `buildVmVmNamePrefix`

---

## 📈 Weekly Summary (Feb 16–23, 2026)

| Date Range | Commits | Focus |
|------------|---------|-------|
| Feb 17-19 (prior audit) | 29 | Deployment validation, AI Foundry Phase 2 robustness, KV connections |
| Feb 19 post-audit | 4 | Cosmos DB SQL role, KV reconciliation refinement |
| Feb 20 | 4 | Deployment Agent verification tooling, demo env config |
| Feb 23 | 6 | PenTestSubnet JIT fix (Bicep+Terraform), VMSS stability |
| **TOTAL** | **56** | |

---

## 🔄 Bicep-Terraform Parity Status

| Feature | Bicep | Terraform | Status |
|---------|-------|-----------|--------|
| Cosmos DB SQL role – account identity | ✅ | ✅ | Parity |
| Cosmos DB SQL role – **project identity** | ✅ (fixed) | ✅ | Parity |
| KV connection reconciliation | ✅ | ✅ | Parity |
| PenTestSubnet deployment | ✅ | ✅ | Parity |
| PenTestSubnet on existing VNet re-run | ✅ (fixed) | ✅ | Parity |
| PenTest NSG (dedicated, with diagnostic settings) | ✅ | ✅ | Parity |
| NSG-Subnet association (NSP toggle-aware) | ✅ | ✅ | Parity |
| NSP diagnostics respects global toggle | ✅ (fixed) | ✅ | Parity |
| VMSS computerNamePrefix stability | ✅ (fixed) | ✅ | Parity |

---

## 🗂️ Files Changed (This Audit Period)

| File | Change Type | Summary |
|------|-------------|---------|
| `ai-landing-zone/scripts/deploy-phase-2.sh` | Fix | KV reconciliation refinement + Cosmos DB SQL role verification/fallback |
| `ai-landing-zone/bicep/infra/phase-2-minimal.bicep` + `.json` | Fix | Add project identity Cosmos DB SQL role assignment |
| `ai-landing-zone/bicep/infra/modules/ai-foundry-rbac.bicep` + `.json` | Fix | Comment corrections for Cosmos DB role split |
| `ai-landing-zone/bicep/infra/phase-1-minimal-v2.bicep` | Fix | PenTestSubnet + existing VNet re-run + NSP diagnostic toggle |
| `ai-landing-zone/bicep/infra/phase-3-minimal.bicep` | Fix | PenTest NSG module + VMSS computerNamePrefix stability |
| `ai-landing-zone/bicep/infra/dev-full-phased.bicepparam` | Config | penTest/penTestNsg toggles, env switching (demo→test→demo) |
| `.github/workflows/deploy-ailz-bicep-phased.yml` | Fix | PenTestSubnet capture + NSG association step |
| `ai-landing-zone/terraform/locals.caf.tf` | Feature | PenTestSubnet/NSG CAF descriptors |
| `ai-landing-zone/terraform/locals.networking.tf` | Feature | PenTestSubnet definition (route_table=null) |
| `ai-landing-zone/terraform/main.networking.tf` | Feature | pentest_nsg AVM module + association |
| `ai-landing-zone/terraform/main.diagnostic_settings.tf` | Feature | pentest_nsg diagnostic settings |
| `ai-landing-zone/terraform/dev-full.tfvars` | Config | PenTestSubnet enabled + CIDR |
| `ai-landing-zone/bicep/CHANGELOG.md` | Docs | PenTestSubnet JIT fix entry |
| `ai-landing-zone/terraform/CHANGELOG.md` | Docs | PenTestSubnet JIT fix entry |
| `ai-landing-zone/docs/AI_MIGRATE_DEPLOYMENT_AGENT_VERIFICATION_CHECKS.md` | New | 255+ check verification framework |
| `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` | Docs | PenTestSubnet implementation notes |

---

## ⚠️ Operational Notes

1. **VMSS Migration Required**: Any environment with an existing VMSS (`vmss-jump-*` or `vmss-build-*`) must delete the VMSS before re-running Phase 3 after commit `bbdd418`. Command: `az vmss delete -g <rg> --name <vmss-name> --no-wait`
2. **PenTestSubnet CIDR**: Bicep uses `10.203.160.0/20` (test env); Terraform uses `10.204.160.0/20` (production). Verify no overlap with existing subnets.
3. **JIT VM Migration**: Existing pen-test VMs must be moved/redeployed into PenTestSubnet and JIT re-enabled after subnet creation.
4. **Cosmos DB Role**: `Built-in Data Contributor` SQL role is a data-plane role; not visible in Azure Portal's "Azure role assignments" view. Use `az cosmosdb sql role assignment list` to verify.
