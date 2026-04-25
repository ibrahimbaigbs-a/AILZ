# AI Landing Zone - Consistency Audit Report
## February 24, 2026

**Report Date**: February 24, 2026
**Scope**: All changes committed February 24, 2026
**Prior Audit Cutoff**: `1be0883` – "docs: Update Container Apps performance profiles with pricing details" (start of session)
**Total New Commits**: 3
**Commits**: `1be0883`, `c3e7cd0`, `f22b3d6`

---

## 📊 Executive Summary

This session focused on **SKU-aware cost estimation across all performanceConfiguration dimensions**, making the monthly cost estimate in both GitHub Actions workflows dynamically reflect the actual values configured in `dev-full-phased.bicepparam` and `dev-full.tfvars` rather than hard-coded or environment-based amounts.

✅ **Container Apps workload profile comments** – All 8 dedicated profiles documented (D4–D32, E4–E32) with correct vCPU/RAM specs and approximate monthly prices  
✅ **`estimate_container_apps_cost()`** – Now accepts `workload_profile_type` param; uses exact dedicated monthly prices (D4=$225, D8=$450, …, E32=$2264); Consumption falls through to existing API-based calculation  
✅ **`estimate_storage_cost()`** – Now accepts `sku_name` param; per-SKU rate table (LRS=0.018, ZRS=0.023, GRS=0.035, RAGRS=0.040, GZRS=0.045, Premium_LRS=0.170, Premium_ZRS=0.200 per GB/month)  
✅ **`estimate_ai_search_cost()`** – Now accepts `sku`, `replica_count`, `partition_count`; SU-based pricing (price_per_su × replicas × partitions); fixes major undercount (3×standard was $250, should be $750)  
✅ **Bicep workflow toggle-parsing** – Extracts all 5 performance vars from bicepparam and writes to toggles env file  
✅ **Terraform workflow toggle-parsing** – Full parity with Bicep: Python hcl2 block now extracts and prints 5 performance vars; PERF_KEYS bash array writes them to the toggles env file  
✅ **`dev-full.tfvars` stale comment** – D4 RAM corrected from "8 GiB" to "16 GiB" (both block comment and inline comment)

---

## 🎯 Implementation Categories

### 1. Container Apps Workload Profile Documentation (1 commit – Feb 24)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `1be0883` | Feb 24 16:34 | Docs | Update Container Apps performance profiles with pricing details and "approximate" note |

**Trigger**: User observed that `performanceConfiguration.containerApps` comments in `dev-full-phased.bicepparam` were incomplete — only 2 of 8 workload profiles were listed, D4 RAM was listed as "8 GiB" (should be 16 GiB), and no prices were shown.

**Changes Applied** (`dev-full-phased.bicepparam`):

| Profile | vCPU | RAM | Price/month |
|---------|------|-----|------------|
| Dedicated-D4 | 4 | 16 GiB | $224.808 |
| Dedicated-D8 | 8 | 32 GiB | $449.616 |
| Dedicated-D16 | 16 | 64 GiB | $899.232 |
| Dedicated-D32 | 32 | 128 GiB | $1798.463 |
| Dedicated-E4 | 4 | 32 GiB | $282.951 |
| Dedicated-E8 | 8 | 64 GiB | $565.902 |
| Dedicated-E16 | 16 | 128 GiB | $1131.804 |
| Dedicated-E32 | 32 | 256 GiB | $2263.607 |

Header updated to include `(prices are approximate and may vary by region)`.

**Files Impacted**:
- `ai-landing-zone/bicep/infra/dev-full-phased.bicepparam`

---

### 2. SKU-Aware Cost Estimation Script + Bicep Workflow (1 commit – Feb 24)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `f22b3d6` | Feb 24 17:20 | Fix | SKU-aware pricing for Storage, AI Search, and Container Apps; Bicep workflow toggle extraction |

#### 2a. `estimate-azure-cost.sh` — Three Functions Updated

**`estimate_container_apps_cost(region, environment, workload_profile_type)`**:
- New 3rd parameter: `workload_profile_type`
- Dedicated monthly cost table (sourced from Azure Portal, May 2025 prices):
  `D4=225, D8=450, D16=899, D32=1799, E4=283, E8=566, E16=1132, E32=2264`
- Consumption profile falls through to existing Azure Pricing API dynamic calculation
- Service label now includes profile: `"Container Apps Environment (D4)"`

**`estimate_storage_cost(region, environment, sku_name)`**:
- New 3rd parameter: `sku_name`
- Per-SKU rate table ($/GB/month):
  `LRS=0.018, ZRS=0.023, GRS=0.035, RAGRS=0.040, GZRS=0.045, Premium_LRS=0.170, Premium_ZRS=0.200`
- Service label now includes SKU: `"Azure Storage Account (Standard_ZRS)"`

**`estimate_ai_search_cost(region, environment, sku, replica_count, partition_count)`**:
- New parameters: `sku`, `replica_count`, `partition_count`
- **SU-based pricing**: `price_per_su × replica_count × partition_count`
  - `basic=75, standard=250, standard2=1000, standard3=2000, L1=2500, L2=5000` (per SU/month)
- **Impact**: Default config (`standard` + 3 replicas + 1 partition = 3 SU × $250) now correctly estimates **$750/month** vs old hard-coded **$250/month**
- Service label now includes config: `"Azure AI Search (standard, 3r×1p)"`

**Ailz-mode call sites updated**:
```bash
estimate_storage_cost "$region" "$environment" "${STORAGE_SKU_NAME:-Standard_LRS}"
estimate_ai_search_cost "$region" "$environment" "${AI_SEARCH_SKU:-standard}" "${AI_SEARCH_REPLICA_COUNT:-1}" "${AI_SEARCH_PARTITION_COUNT:-1}"
estimate_container_apps_cost "$region" "$environment" "${CONTAINER_APPS_WORKLOAD_PROFILE_TYPE:-Consumption}"
```

#### 2b. Bicep Workflow Toggle-Parsing Step

Added to `Parse Deployment Toggles for All Selected Phases` step in `deploy-ailz-bicep-phased.yml`:
```bash
WORKLOAD_PROFILE_TYPE=$(grep -oP "workloadProfileType:\s*'\K[^']+" "${PARAMETER_FILE}" | head -1)
STORAGE_SKU_NAME=$(grep -oP "skuName:\s*'\K[^']+" "${PARAMETER_FILE}" | head -1)
AI_SEARCH_SKU=$(grep -oP "(?<=sku:\s')[^']+" "${PARAMETER_FILE}" | head -1)
AI_SEARCH_REPLICA_COUNT=$(grep -oP "replicaCount:\s*\K[0-9]+" "${PARAMETER_FILE}" | head -1)
AI_SEARCH_PARTITION_COUNT=$(grep -oP "partitionCount:\s*\K[0-9]+" "${PARAMETER_FILE}" | head -1)
echo "CONTAINER_APPS_WORKLOAD_PROFILE_TYPE=${WORKLOAD_PROFILE_TYPE}" >> "$TOGGLES_FILE"
echo "STORAGE_SKU_NAME=${STORAGE_SKU_NAME}" >> "$TOGGLES_FILE"
echo "AI_SEARCH_SKU=${AI_SEARCH_SKU}" >> "$TOGGLES_FILE"
echo "AI_SEARCH_REPLICA_COUNT=${AI_SEARCH_REPLICA_COUNT}" >> "$TOGGLES_FILE"
echo "AI_SEARCH_PARTITION_COUNT=${AI_SEARCH_PARTITION_COUNT}" >> "$TOGGLES_FILE"
```

**Files Impacted**:
- `ai-landing-zone/developer-starter-kit/scripts/estimate-azure-cost.sh`
- `.github/workflows/deploy-ailz-bicep-phased.yml`

---

### 3. Terraform Workflow Performance Config Parity + tfvars Comment Fix (1 commit – Feb 24)

| Commit | Date | Category | Description |
|--------|------|----------|-------------|
| `c3e7cd0` | Feb 24 17:15 | Fix | Add SKU-aware cost estimation parity with Bicep workflow; fix D4 RAM comment |

#### 3a. Terraform Workflow Python hcl2 Block Extension

Appended to the Python block in the `Parse deployment toggles for cost estimation` step in `deploy-ailz-terraform.yml`:

```python
# Container Apps: first workload profile type
profiles = (data.get('container_app_environment_definition') or {}).get('workload_profiles') or []
workload_profile_type = profiles[0].get('workload_profile_type', 'Consumption') if profiles else 'Consumption'
toggles['CONTAINER_APPS_WORKLOAD_PROFILE_TYPE'] = workload_profile_type

# Storage: combine account_tier + account_replication_type (e.g. Standard_ZRS)
storage_def = data.get('genai_storage_account_definition') or {}
account_tier = storage_def.get('account_tier', 'Standard')
account_replication = storage_def.get('account_replication_type', 'LRS')
toggles['STORAGE_SKU_NAME'] = f"{account_tier}_{account_replication}"

# AI Search: sku tier + replicas + partitions
search_def = data.get('ks_ai_search_definition') or {}
toggles['AI_SEARCH_SKU'] = search_def.get('sku', 'standard')
toggles['AI_SEARCH_REPLICA_COUNT'] = str(search_def.get('replica_count', 1))
toggles['AI_SEARCH_PARTITION_COUNT'] = str(search_def.get('partition_count', 1))
```

Python `print` loop updated to handle both `bool` and `str` values (previously only `bool`).

Added `PERF_KEYS` bash array after the existing `TOGGLE_KEYS` export loop:
```bash
PERF_KEYS=(CONTAINER_APPS_WORKLOAD_PROFILE_TYPE STORAGE_SKU_NAME AI_SEARCH_SKU AI_SEARCH_REPLICA_COUNT AI_SEARCH_PARTITION_COUNT)
for key in "${PERF_KEYS[@]}"; do
  value="${TOGGLE_VALUES[${key}]:-}"
  [ -n "${value}" ] && echo "${key}=${value}" >> "$TOGGLES_FILE"
done
echo "🔧 Performance config: ContainerApps=... Storage=... AISearch=..."
```

**Terraform tfvars field mapping** (different names from bicepparam):
| Bicep `performanceConfiguration` | Terraform `dev-full.tfvars` |
|---|---|
| `containerApps.workloadProfileType` | `container_app_environment_definition.workload_profiles[0].workload_profile_type` |
| `storageAccount.skuName` | `genai_storage_account_definition.account_tier` + `account_replication_type` (combined) |
| `aiSearch.sku` | `ks_ai_search_definition.sku` |
| `aiSearch.replicaCount` | `ks_ai_search_definition.replica_count` |
| `aiSearch.partitionCount` | `ks_ai_search_definition.partition_count` |

#### 3b. `dev-full.tfvars` Stale Comment Fix

| Location | Before | After |
|---|---|---|
| Block comment (line 325) | `4 vCPU, 8 GiB RAM per replica` | `4 vCPU, 16 GiB RAM per replica` |
| Inline comment (line 336) | `Dedicated compute (4 vCPU, 8 GiB RAM)` | `Dedicated compute (4 vCPU, 16 GiB RAM)` |

**Files Impacted**:
- `.github/workflows/deploy-ailz-terraform.yml`
- `ai-landing-zone/terraform/dev-full.tfvars`

---

## 🔄 Bicep-Terraform Parity Status

| Feature | Bicep | Terraform | Status |
|---------|-------|-----------|--------|
| Container Apps workload profile type in cost estimate | ✅ | ✅ | ✅ Parity |
| Storage SKU in cost estimate | ✅ | ✅ | ✅ Parity |
| AI Search SU-based pricing (sku × replicas × partitions) | ✅ | ✅ | ✅ Parity |
| Cost estimation script: profile-aware Container Apps | ✅ | ✅ | ✅ Shared (same script) |
| Cost estimation script: SKU-aware Storage | ✅ | ✅ | ✅ Shared (same script) |
| Cost estimation script: SU-based AI Search | ✅ | ✅ | ✅ Shared (same script) |
| Workload profile comment accuracy (D4 = 16 GiB) | ✅ | ✅ | ✅ Parity |

---

## 🗂️ Files Changed (This Audit Period)

| File | Change Type | Summary |
|------|-------------|---------|
| `ai-landing-zone/bicep/infra/dev-full-phased.bicepparam` | Docs | All 8 workload profile comments with correct specs, prices, "approximate" note |
| `ai-landing-zone/developer-starter-kit/scripts/estimate-azure-cost.sh` | Fix | SKU-aware `estimate_storage_cost()`; SU-based `estimate_ai_search_cost()`; profile-aware `estimate_container_apps_cost()` |
| `.github/workflows/deploy-ailz-bicep-phased.yml` | Fix | Extract 5 performance vars from bicepparam in toggle-parsing step |
| `.github/workflows/deploy-ailz-terraform.yml` | Fix | Extract 5 performance vars from tfvars via Python hcl2; PERF_KEYS export |
| `ai-landing-zone/terraform/dev-full.tfvars` | Fix | D4 RAM comment: 8 GiB → 16 GiB (block + inline) |

---

## ⚠️ Operational Notes

1. **Cost Estimate Impact**: With the default `dev-full.tfvars` / `dev-full-phased.bicepparam` configuration, the corrected estimates are:
   - Container Apps: Consumption → D4 = **~$225/month** (dedicated, not metered)
   - Storage: defaults → Standard_ZRS = **$0.023/GB/month** (vs $0.018/GB for LRS)
   - AI Search: `standard` + 3 replicas + 1 partition = 3 SU × $250 = **$750/month** (vs old $250)
2. **No infrastructure changes**: All changes are documentation, cost-estimation tooling, and workflow logic only. No Bicep templates, Terraform resources, or ARM deployments were modified.
3. **Defaults are safe**: All new env var refs use `${VAR:-default}` syntax, so deployments without performance config in toggles file fall back to sensible defaults (Consumption, Standard_LRS, standard/1r/1p).
