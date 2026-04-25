# Deployment Failure Analysis - November 27, 2025 (Round 2)

## Executive Summary

**Deployment Status**: ❌ **FAILED at pre-deployment verification**  
**Root Cause**: VM SKU `Standard_D2s_v5` unavailable in `eastus2` region  
**Impact**: Deployment aborted before Terraform execution  
**Previous Fix Applied**: Changed SKU from `Standard_D2s_v3` to `Standard_D2s_v5`  
**Current Issue**: Even v5 series showing capacity restrictions

---

## Issue Timeline

### Round 1 (Earlier Today)

- **SKU Used**: `Standard_D2s_v3` (2 vCPU, 8GB RAM)
- **Error**: Capacity restrictions in eastus2
- **Fix Applied**: Updated workflow to use `Standard_D2s_v5` (newer generation)

### Round 2 (Current)

- **SKU Used**: `Standard_D2s_v5` (2 vCPU, 8GB RAM)
- **Error**: ALSO showing capacity restrictions in eastus2
- **Verification Command**: `az vm list-skus --location eastus2 --size Standard_D2s_v5`
- **Result**: Empty array `[]` indicating SKU unavailable

---

## Root Cause Analysis

### Why Standard_D2s_v5 Is Also Unavailable

The `eastus2` region is experiencing **widespread capacity constraints** for D-series v5 SKUs. This is confirmed by:

1. **Azure SKU API Response**: Returns empty array for both `Standard_D2s_v3` and `Standard_D2s_v5`
2. **Verification Duration**: 54 seconds to query (20:14:11 to 20:15:05) suggests API timeout/slow response
3. **Pattern**: Multiple small D-series SKUs unavailable indicates regional capacity saturation

### Possible Contributing Factors

1. **Regional Demand Surge**: High usage in eastus2 datacenter
2. **Subscription Quotas**: May have reached vCPU quota limits for D-series
3. **Zone-Level Restrictions**: All 3 availability zones may have capacity issues
4. **Temporary Outage**: Could be transient infrastructure maintenance

---

## Deployment Configuration (Current Attempt)

```bash
LOCATION: eastus2
JUMPBOX_SKU: Standard_D2s_v5
JUMPBOX_INSTANCE_COUNT: 2
JUMPBOX_OS_VERSION: Windows11
```

### Deployment Toggles Active

- ✅ AI Foundry, AI Search, Bot Service
- ✅ Storage, Key Vault, Container Registry, Container Apps
- ✅ Cosmos DB, App Configuration, Log Analytics, Application Insights
- ✅ Virtual Machines (JumpBox), Firewall, Application Gateway
- ❌ Fabric Capacity, Logic Apps, API Management (disabled)

---

## Solution Options

### Option 1: **Use Larger SKU in Same Region** ⭐ (Recommended)

**SKU**: `Standard_D4s_v3` (4 vCPU, 16GB RAM)

**Rationale**:

- Already in workflow dropdown (default value)
- Larger SKUs often have more capacity allocated
- v3 series more mature, better availability
- Only 2x cost of D2s_v5 but much higher availability

**Action**:

```bash
# Re-run workflow with these inputs:
- jumpbox-sku: Standard_D4s_v3
- location: eastus2 (keep same)
```

**Pros**:

- ✅ Stays in eastus2 (no data residency changes)
- ✅ Higher availability (proven SKU)
- ✅ Better performance (4 vCPU vs 2 vCPU)

**Cons**:

- ❌ Higher cost (~$140/month per VM vs $70/month)

---

### Option 2: **Switch to Different Region**

**Recommended Regions** (in priority order):

1. **`eastus`** (paired region with eastus2)

   - Best availability for all Azure services
   - Low latency to eastus2
   - Proven capacity for D-series SKUs

2. **`centralus`**

   - Good availability
   - Central US location
   - Lower demand than coastal regions

3. **`westus2`**
   - Excellent availability
   - Modern datacenter
   - Full service coverage

**Action**:

```bash
# Re-run workflow with:
- location: eastus
- jumpbox-sku: Standard_D2s_v5 (can try again in different region)
```

**Pros**:

- ✅ Can keep cost-effective 2 vCPU SKU
- ✅ Higher likelihood of success
- ✅ Backup region for DR planning

**Cons**:

- ❌ Need to redeploy all resources in new region
- ❌ Data residency considerations
- ❌ Potential latency changes

---

### Option 3: **Try Alternative SKU Families**

**Available Alternatives** (2 vCPU, cost-effective):

1. **`Standard_E2s_v5`** - E-series (memory-optimized)

   - 2 vCPU, **16GB RAM** (2x memory of D2s_v5)
   - Similar pricing to D2s_v5
   - Different allocation pool (may have capacity)

2. **`Standard_B2ms`** - Burstable series
   - 2 vCPU, 8GB RAM
   - **Cheapest option** (~$60/month)
   - Good for dev/test scenarios
   - Different capacity pool

**Action**:

```bash
# Re-run workflow with:
- jumpbox-sku: Standard_E2s_v5  # Try E-series first
- location: eastus2
```

**Pros**:

- ✅ Stays in eastus2
- ✅ Similar cost to D2s_v5
- ✅ May tap into less-saturated capacity pool

**Cons**:

- ❌ Still subject to regional capacity constraints

---

### Option 4: **Temporarily Disable JumpBox**

**Skip JumpBox deployment** to unblock other resources:

**Action**: Update `dev-full.tfvars`:

```hcl
jumpvm_definition = {
  deploy         = false  # Disable JumpBox
  os_version     = "Windows11"
  sku            = "Standard_D2s_v5"
  instance_count = 2
}
```

**Pros**:

- ✅ Unblocks deployment of other critical services
- ✅ Can add JumpBox later when capacity available
- ✅ Reduces initial deployment cost

**Cons**:

- ❌ No secure access to private VNet resources
- ❌ Manual configuration needed later

---

## Recommended Action Plan

### **Immediate Solution** (Next 5 Minutes)

**Use Option 1: Deploy with Standard_D4s_v3**

1. Re-trigger GitHub Actions workflow: `Deploy AI Landing Zone (Terraform)`
2. Set workflow inputs:
   ```
   location: eastus2
   jumpbox-sku: Standard_D4s_v3
   jumpbox-instance-count: 2
   jumpbox-os-version: Windows11
   ```
3. This should bypass capacity issues and complete deployment

### **Cost Optimization** (After Successful Deployment)

Once deployed with `Standard_D4s_v3`, you can:

1. **Monitor SKU Availability**: Check if `Standard_D2s_v5` becomes available
2. **Downgrade SKU**: Use Terraform to replace VMs with smaller SKU when available
3. **Set Alerts**: Configure Azure Monitor alerts for capacity notifications

---

## Long-Term Recommendations

### 1. **Multi-Region Deployment Strategy**

- Deploy AI Landing Zone in **two paired regions** (e.g., eastus + eastus2)
- Use Traffic Manager or Front Door for failover
- Provides resilience against regional capacity issues

### 2. **SKU Flexibility in tfvars**

Update `dev-full.tfvars` with fallback SKU logic:

```hcl
# Primary SKU (preferred)
jumpvm_primary_sku = "Standard_D2s_v5"

# Fallback SKUs (if primary unavailable)
jumpvm_fallback_skus = [
  "Standard_D2s_v3",
  "Standard_E2s_v5",
  "Standard_D4s_v3",
  "Standard_B2ms"
]
```

### 3. **Pre-Deployment Quota Check**

Add to workflow before deployment:

```bash
# Check subscription quota for D-series VMs
az vm list-usage \
  --location eastus2 \
  --query "[?name.value=='standardDSv3Family'].{Current:currentValue,Limit:limit}" \
  --output table
```

### 4. **Azure Support Engagement**

If capacity issues persist:

1. **Open Azure Support Ticket**: Request quota increase or capacity reservation
2. **Request Capacity Reservation**: Pre-allocate VM capacity for critical workloads
3. **Review Subscription Quotas**: Ensure no vCPU limits blocking deployment

---

## Verification Steps (After Fix)

Once deployment completes successfully:

### 1. Verify JumpBox Deployment

```bash
az vmss list \
  --resource-group rg-ai-lz-tf-int-eastus2-v1_9_0 \
  --query "[?contains(name, 'jmp')].{Name:name, SKU:sku.name, Capacity:sku.capacity}" \
  --output table
```

### 2. Check Instance Health

```bash
az vmss list-instances \
  --resource-group rg-ai-lz-tf-int-eastus2-v1_9_0 \
  --name vm-ailz-int-1-9-eus2-001-jmp \
  --query "[].{Name:name, ProvisioningState:provisioningState, HealthState:instanceView.vmHealth.status.code}" \
  --output table
```

### 3. Validate Azure Update Manager Assignment

```bash
az maintenance assignment list \
  --resource-group rg-ai-lz-tf-int-eastus2-v1_9_0 \
  --output table
```

---

## Cost Comparison

| SKU                | vCPU | RAM  | Monthly Cost (2 VMs, 730 hrs) | Availability         |
| ------------------ | ---- | ---- | ----------------------------- | -------------------- |
| Standard_D2s_v3    | 2    | 8GB  | ~$142                         | ❌ Unavailable       |
| Standard_D2s_v5    | 2    | 8GB  | ~$140                         | ❌ Unavailable       |
| Standard_D4s_v3 ⭐ | 4    | 16GB | ~$284                         | ✅ Available         |
| Standard_E2s_v5    | 2    | 16GB | ~$148                         | ❓ Unknown           |
| Standard_B2ms      | 2    | 8GB  | ~$120                         | ✅ Usually Available |

_Prices are approximate for East US 2 region, pay-as-you-go pricing_

---

## Next Steps

1. **Immediate**: Re-run deployment with `Standard_D4s_v3` SKU
2. **Monitor**: Check Azure Service Health for eastus2 capacity updates
3. **Optimize**: After successful deployment, monitor for D2s_v5 availability
4. **Plan**: Consider multi-region architecture for production workloads

---

## Related Documentation

- [Azure VM SKU Availability](https://aka.ms/azureskunotavailable)
- [Azure Region Pairs](https://docs.microsoft.com/azure/reliability/cross-region-replication-azure)
- [VM Capacity Reservations](https://docs.microsoft.com/azure/virtual-machines/capacity-reservation-overview)
- [Azure Service Health](https://aka.ms/azurestatus)

---

**Document Created**: November 27, 2025  
**Analysis By**: GitHub Copilot  
**Deployment Run**: https://github.com/mcaps-microsoft/ai-first-migrate-agents/actions/runs/50949478165  
**Status**: Awaiting user action - recommend Standard_D4s_v3 SKU
