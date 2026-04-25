# Deployment Failure Root Cause Analysis - November 27, 2025

## Executive Summary

**Deployment Status**: ❌ **FAILED**  
**Root Cause**: JumpVM SKU `Standard_D2s_v3` unavailable due to Azure capacity restrictions in `eastus2`  
**Impact**: Terraform deployment aborted after 4 retry attempts (total runtime: ~35 minutes)  
**Resolution**: Change JumpVM SKU to an available size or deploy to different region

---

## Critical Errors Detected

### 1. **PRIMARY FAILURE: VM SKU Capacity Restriction** 🔴

**Error Message**:

```
Status: "SkuNotAvailable"
Message: "The requested VM size for resource 'Following SKUs have failed for Capacity Restrictions: Standard_D2s_v3'
is currently not available in location 'eastus2'. Please try another size or deploy to a different location or different zone."
```

**Details**:

- **Resource**: JumpVM Virtual Machine Scale Set (`vm-ailz-int-1-9-eus2-001-jmp`)
- **Requested SKU**: `Standard_D2s_v3`
- **Region**: `eastus2`
- **Zones Requested**: `[1, 2, 3]` (zone-balanced deployment)
- **Error Code**: `SkuNotAvailable`
- **Azure Activity ID**: `94d95e5b-2cdf-4cb8-8fee-d0ec256e37bd`

**Timeline**:

- Initial deployment attempt: 17:13:39 UTC
- First failure: 17:21:30 UTC (~8 minutes)
- Retry attempts: 4 total
- Final failure: After 35 minutes of deployment attempts

**Why This Happened**:
Azure has **dynamic capacity management** that adjusts VM SKU availability based on:

1. Regional demand
2. Zone-specific capacity
3. Subscription quotas
4. Temporary capacity constraints

The `Standard_D2s_v3` SKU hit capacity restrictions in **all three availability zones** in `eastus2`.

---

### 2. **SECONDARY ERROR (Resolved by Workflow): Firewall Public IP Deletion** ✅

**Error Message**:

```
Error: deleting Public IP Address: PublicIPAddressCannotBeDeleted:
Public IP address .../publicIPAddresses/afw-network-ailz-int-1-9-eus2-001-pip can not be deleted
since it is still allocated to resource .../azureFirewalls/afw-network-ailz-int-1-9-eus2-001
```

**Resolution**: ✅ **Automatically handled by deployment workflow**

- Workflow detected `PublicIPAddressCannotBeDeleted` error
- Executed targeted `terraform destroy -target=module.firewall[0]`
- Successfully destroyed firewall at 17:11:28 UTC
- Released Public IP for replacement

**Result**: This error was successfully remediated by the automated error handling logic in the workflow.

---

### 3. **TERTIARY ERROR (Resolved by Workflow): VMSS Already Exists** ✅

**Error Message**:

```
Error: A resource with the ID ".../virtualMachineScaleSets/vm-ailz-int-1-9-eus2-001-jmp" already exists -
to be managed via Terraform this resource needs to be imported into the State.
```

**Resolution**: ✅ **Automatically handled by deployment workflow**

- Workflow detected orphaned VMSS resource
- Executed `terraform import 'module.jumpvm_vmss[0]...' <resource-id>`
- Successfully imported VMSS at 17:11:46 UTC
- Brought existing resource into Terraform state management

**Result**: This error was successfully remediated by the automated import logic in the workflow.

---

## Deployment Flow Analysis

### Attempt 1: Initial Deployment (17:13:39 - 17:21:30)

1. ✅ Firewall destroyed due to Public IP conflict
2. ✅ VMSS imported successfully
3. ✅ Fresh plan generated
4. ❌ VMSS creation failed: `SkuNotAvailable` error
5. **Duration**: ~8 minutes

### Attempt 2: First Retry (17:23:01 - ~17:29:00)

1. ✅ Plan regenerated after 90s wait
2. ❌ VMSS creation failed again: Same `SkuNotAvailable` error
3. **Duration**: ~6 minutes

### Attempt 3: Second Retry (17:29:07 - ~17:34:00)

1. ✅ Plan regenerated after backoff period
2. ❌ VMSS creation failed again: Same `SkuNotAvailable` error
3. **Duration**: ~5 minutes

### Attempt 4: Final Retry (17:34:13 - 17:35:13)

1. ✅ Plan regenerated
2. ❌ VMSS creation failed: Same `SkuNotAvailable` error
3. **Deployment aborted** - Max retries exceeded

---

## Why Automated Fixes Worked for Some Errors But Not Others

### ✅ Successfully Auto-Fixed Errors

1. **Firewall Public IP Deletion**

   - **Issue**: Resource dependency ordering problem
   - **Fix**: Destroy firewall first to release Public IP
   - **Why it worked**: Workflow can control Terraform resource lifecycle

2. **VMSS Import**
   - **Issue**: Resource exists in Azure but not in Terraform state
   - **Fix**: Import resource into state
   - **Why it worked**: Terraform can adopt existing infrastructure

### ❌ Unresolvable Error (Requires User Action)

3. **VM SKU Capacity Restriction**
   - **Issue**: Azure infrastructure capacity limitation
   - **Why workflow can't fix**: This is a **platform-level constraint**, not a Terraform state issue
   - **Resolution required**: User must choose different SKU or region

---

## Remediation Options

### Option 1: **Change JumpVM SKU** (Recommended) ⭐

Update the workflow input parameter to use an available SKU:

**Recommended Alternative SKUs** (similar specs to D2s_v3):

- `Standard_D2s_v5` (2 vCPU, 8GB RAM, Premium SSD)
- `Standard_D2as_v5` (2 vCPU, 8GB RAM, AMD processor)
- `Standard_E2s_v5` (2 vCPU, 16GB RAM, more memory)
- `Standard_B2ms` (2 vCPU, 8GB RAM, burstable)

**Steps**:

1. Trigger workflow deployment with new SKU:

   - Set `jumpbox-sku` input parameter to `Standard_D2s_v5`
   - Or update `dev-full.tfvars`: `sku = "Standard_D2s_v5"`

2. Workflow will validate SKU availability before deployment

### Option 2: **Deploy to Different Region**

Change `location` from `eastus2` to region with capacity:

**Alternative Regions**:

- `eastus` (East US - Primary paired region)
- `centralus` (Central US)
- `westus2` (West US 2)
- `southcentralus` (South Central US)

**Considerations**:

- May increase latency for certain users
- Check data residency/compliance requirements
- Verify all required services available in target region

### Option 3: **Disable JumpVM Temporarily**

Skip JumpVM deployment while testing other components:

**Set in `dev-full.tfvars`**:

```hcl
jumpvm_definition = {
  deploy         = false  # Disable deployment
  os_version     = "Windows11"
  sku            = "Standard_D2s_v3"
  instance_count = 2
}
```

**Impact**: Developers won't have JumpBox VMs until capacity available

---

## Prevention Strategies

### 1. **SKU Availability Pre-Check** (Already Implemented) ✅

The workflow includes validation logic (lines 1435-1470):

```bash
az vm list-skus \
  --location "${DEPLOY_LOCATION}" \
  --size "${EFFECTIVE_JUMPBOX_SKU}" \
  --query "[?name=='${EFFECTIVE_JUMPBOX_SKU}'].{...}" \
  --output json
```

**However**: This check runs AFTER Terraform init, not during input validation.

### 2. **Recommended Improvement**: Add SKU Check to Inputs

Add validation **before** Terraform initialization:

```yaml
# In workflow inputs section
jumpbox-sku:
  description: "JumpVM SKU"
  required: false
  default: "Standard_D2s_v5" # Change default to more available SKU
  type: choice
  options:
    - Standard_D2s_v5 # Recommended
    - Standard_D2as_v5
    - Standard_E2s_v5
    - Standard_B2ms
    - Standard_D2s_v3 # Legacy option (may have capacity issues)
```

### 3. **Document Regional SKU Availability**

Create documentation matrix showing tested SKU availability by region:

| SKU              | eastus2 | eastus | westus2 | Notes                   |
| ---------------- | ------- | ------ | ------- | ----------------------- |
| Standard_D2s_v3  | ⚠️      | ✅     | ✅      | Capacity issues in EUS2 |
| Standard_D2s_v5  | ✅      | ✅     | ✅      | Recommended replacement |
| Standard_D2as_v5 | ✅      | ✅     | ✅      | AMD alternative         |

---

## Immediate Action Required

**To resolve current deployment failure**:

1. **Re-trigger GitHub Actions workflow** with updated input:

   - Workflow: `Deploy AI Landing Zone (Terraform)`
   - Input parameter: `jumpbox-sku` = `Standard_D2s_v5`

2. **Or update tfvars file**:

   ```bash
   # Edit ai-landing-zone/terraform/dev-full.tfvars
   jumpvm_definition = {
     deploy         = true
     os_version     = "Windows11"
     sku            = "Standard_D2s_v5"  # Changed from Standard_D2s_v3
     instance_count = 2
   }
   ```

3. **Commit and push changes** to trigger automated deployment

---

## Lessons Learned

### What Worked Well ✅

1. **Automated error recovery** for Firewall Public IP deletion
2. **Automated import logic** for orphaned VMSS resource
3. **Retry mechanism** with exponential backoff
4. **Comprehensive logging** for root cause analysis

### Gaps Identified 🔧

1. **SKU validation** should occur earlier in workflow (at input time)
2. **Default SKU** (`Standard_D2s_v3`) has known capacity issues in eastus2
3. **Capacity restriction errors** need user-friendly remediation guidance in logs

### Proposed Improvements 📋

1. Change default JumpVM SKU to `Standard_D2s_v5` (more widely available)
2. Add SKU availability check to workflow input validation
3. Implement fallback SKU logic (try primary, then secondary SKUs automatically)
4. Create regional SKU availability documentation

---

## Related Documentation

- [Azure VM SKU Availability Guide](https://aka.ms/azureskunotavailable)
- [Terraform Import Documentation](https://www.terraform.io/docs/cli/import/index.html)
- [Azure Capacity Management](https://docs.microsoft.com/azure/virtual-machines/vm-sizing)

---

**Document Created**: November 27, 2025  
**Analyzed By**: GitHub Copilot  
**Deployment Run**: `https://github.com/mcaps-microsoft/ai-first-migrate-agents/actions/runs/19743380806`  
**Status**: Ready for remediation
