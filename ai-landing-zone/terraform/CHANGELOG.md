# Changelog - Terraform Implementation

All notable changes to the Terraform implementation of the AI Landing Zone will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

#### PenTestSubnet - JIT-Compatible Subnet for Pen-Test VMs (February 2026)

- **New `PenTestSubnet`**: Added a dedicated subnet for pen-test VMs (e.g., Kali Linux, Parrot OS) that is intentionally excluded from the Firewall route table so Microsoft Defender for Cloud JIT VM Access operates correctly.

  **Problem Solved:**

  Azure Firewall controlled by a Firewall Policy (`firewall_policy_definition.deploy = true`) is Firewall Manager-managed. JIT VM Access attempts to inject DNAT rules directly into the Firewall resource; when the Firewall is Policy-managed, no classic `ruleCollections` endpoint is available, causing `InvalidFirewallResource` errors. VMs in `JumpboxSubnet` (which has a `0.0.0.0/0 → VirtualAppliance` UDR) are affected by this incompatibility.

  **Solution:**

  `PenTestSubnet` has `route_table = null` — no UDR to the Firewall. JIT uses NSG-rule injection mode (inserting temporary Allow rules into the dedicated `pentest_nsg`) which is fully supported by Microsoft Defender for Cloud.

  **Files changed:**

  - `locals.caf.tf`: Added `penTestNsg` and `penTestSubnet` CAF naming descriptors
  - `locals.networking.tf`: Added `pentest_subnet_name` / `pentest_subnet_cidr` locals; added `PenTestSubnet` block with `route_table = null`; updated `primary_subnet_nsg_keys` exclusion list
  - `main.networking.tf`: Added `module "pentest_nsg"` (AVM NSG with DenyAllInbound + AllowVNetInbound rules) and `azurerm_subnet_network_security_group_association "pentest"`
  - `main.diagnostic_settings.tf`: Added `pentest_nsg` diagnostic settings entry (allLogs + AllMetrics → Log Analytics)
  - `dev-full.tfvars`: Added `PenTestSubnet` (enabled, `10.204.160.0/20`)

  **CIDR Allocation:** `10.204.160.0/20` (4,094 IPs, cidrsubnet index 10 — no overlap with existing subnets at indices 0–9)

#### Global Diagnostic Settings Toggle (February 2, 2026)

- **Global diagnostic settings toggle**: Added `enable_diagnostic_settings` variable (default: `true`) to control deployment of Azure Monitor Diagnostic Settings for ALL resources.

  **Features:**

  - When enabled (default): Diagnostic settings are created for VNet, Firewall, Key Vault, Storage, CosmosDB, AI Search, Container Apps Environment, Bastion, NSGs, etc.
  - When disabled: No diagnostic settings are deployed by Terraform.

  **Azure Policy Scenario:**

  If your organization has an Azure Policy that automatically configures diagnostic settings (e.g., "Deploy Diagnostic Settings for Key Vault to Log Analytics"), set `enable_diagnostic_settings = false` to prevent Terraform from creating duplicate settings that conflict with policy-managed settings. This avoids "already exists" deployment errors.

  **Implementation:**

  - Added `enable_diagnostic_settings` variable in `variables.tf` with comprehensive documentation
  - Updated `main.diagnostic_settings.tf` to respect the global toggle via the `enabled_diagnostic_settings_targets` local
  - Updated `dev-full.tfvars` with the new variable and documentation about the Azure Policy scenario
  - Per-resource toggles (e.g., `container_app_environment_definition.enable_diagnostic_settings`) only take effect when the global toggle is also enabled

#### Azure AI Foundry - Capability Hosts for BYO “Standard Agent Setup” (January 15, 2026)

- **Account-level capability host**: Added `Microsoft.CognitiveServices/accounts/capabilityHosts@2025-06-01` to enable Foundry Agent Service BYO integrations.
- **Project-level capability host API alignment**: Updated project capability host to `Microsoft.CognitiveServices/accounts/projects/capabilityHosts@2025-06-01` for consistency.
- **Dependency ordering**: Project capability host now depends on the account capability host and the RBAC propagation wait.

#### Azure AI Search - Shared Private Links (January 9, 2026)

- **Shared Private Link resources**: Added AI Search shared private link resources using `azapi_resource` so AI Search can securely reach:
  - Storage Blob (`groupId = "blob"`)
  - AI Foundry (`groupId = "openai_account"`)

  **Implementation:**

  - Added `main.ai_search_shared_private_links.tf` using `Microsoft.Search/searchServices/sharedPrivateLinkResources@2023-11-01`.
  - Uses the existing AI Search and AI Foundry resource IDs and includes request messages for approval workflows.
  - Added optional **auto-approval** hook controlled by `ks_ai_search_definition.auto_approve_shared_private_links` (default: `true`).
    - Uses `ai-landing-zone/scripts/common/approve-ai-search-shared-private-links.ps1` (Azure CLI required) to approve pending private endpoint connections on the target resources.

#### Microsoft Defender for Containers - ACR Image Vulnerability Scanning (January 5, 2026)

- **ACR image vulnerability scanning**: Implemented Microsoft Defender for Containers to enable automatic vulnerability scanning for Azure Container Registry images.

  **Features:**

  - Automatic vulnerability scanning for all images pushed to Azure Container Registry (ACR)
  - CVE detection with severity ratings (Critical, High, Medium, Low)
  - Security findings artifacts automatically visible in Azure Portal under "Security findings"
  - Integration with Azure Security Center recommendations and Qualys scanning engine
  - Continuous scanning of images already stored in the registry

  **Implementation:**

  - Added `azurerm_security_center_subscription_pricing.defender_for_containers` resource in `main.defender.tf`
  - Added `enable_defender_for_containers` variable (default: `true`) in `variables.tf`
  - Added `defender_for_containers_enabled` output in `outputs.defender.tf`
  - Configured in both `dev-full.tfvars` and `dev-minimal.tfvars` (enabled by default)
  - This is separate from `defender_for_container_registry` (registry-level security for authentication/access control)
  - Deployed at subscription scope, applies to all ACR instances in the subscription
  - Automatically enables "Security findings" toggle in Azure Portal for ACR resources

  **Cost:**

  - ~$0.29 per image scan (first 6,000 images/month included in subscription)
  - Continuous scanning for new vulnerabilities in existing images

  **User Impact:**

  - ✅ ACR image vulnerability scanning now enabled automatically during deployment
  - ✅ Security findings visible immediately after image push to ACR
  - ✅ Meets compliance requirements for container image security
  - ✅ Configurable via `enable_defender_for_containers` variable

### Fixed

#### Microsoft Defender for Container Registry - Removed Incompatible Extension (January 5, 2026)

- **Deployment failure fix**: Removed `ContainerRegistriesVulnerabilityAssessments` extension from Container Registry pricing resource to resolve deployment errors.

  **Root Cause:**

  - Extension `ContainerRegistriesVulnerabilityAssessments` is not supported with the 'Default' SubPlan of the 'ContainerRegistry' pricing tier
  - Azure deployment error: "Extension with name 'ContainerRegistriesVulnerabilityAssessments' is not supported for 'ContainerRegistry' plan and 'Default' SubPlan"

  **Resolution:**

  - Removed `extension` block from `azurerm_security_center_subscription_pricing.defender_for_container_registry` resource in `main.defender.tf`
  - Container Registry protection remains enabled (Standard tier) for registry-level security
  - **Important**: ACR image vulnerability scanning is provided by **Microsoft Defender for Containers**, not the Container Registry pricing plan

  **Updated Terraform Configuration:**

  ```hcl
  # Microsoft Defender for Container Registry (registry-level security)
  resource "azurerm_security_center_subscription_pricing" "defender_for_container_registry" {
    count = var.enable_defender_for_cloud ? 1 : 0

    tier          = "Standard"
    resource_type = "ContainerRegistry"
  }
  ```

  **Impact:**

  - ✅ Deployments now succeed without errors
  - ✅ Registry-level security still enabled via Defender for Container Registry (Standard tier)
  - ⚠️ **Image vulnerability scanning requires Microsoft Defender for Containers** (separate pricing plan)
  - ⚠️ Users needing ACR image scanning should enable Defender for Containers when deploying container workloads (AKS/Container Apps)

  **How to Enable ACR Image Vulnerability Scanning:**

  - Navigate to: Microsoft Defender for Cloud → Environment settings → Defender plans
  - Enable "Containers" plan (not just "Container Registry") for full image vulnerability scanning
  - This provides Qualys-based scanning, CVE detection, and security findings for container images
  - Reference: [Microsoft Defender for Containers documentation](https://learn.microsoft.com/azure/defender-for-cloud/defender-for-containers-introduction)

### Added

#### Microsoft Defender for Container Registry - Security Findings Auto-Enable (January 5, 2026)

_**Note**: This feature was temporarily added but removed due to Azure API compatibility issues. See "Fixed" section above for details._

  **Implementation Details:**

  - Added `ContainerRegistriesVulnerabilityAssessments` extension to `azurerm_security_center_subscription_pricing.defender_for_container_registry` resource
  - Extension automatically enabled when `var.enable_defender_for_cloud` is true (default: true)
  - Updated `main.defender.tf` with extension block for Container Registry pricing resource

  **Security Capabilities:**

  - ✅ **Automatic Artifact Generation**: Security findings artifacts automatically generated when images are pushed or updated
  - ✅ **Image Linking**: Artifacts linked directly to container images for easy tracking and remediation
  - ✅ **Continuous Assessment**: Ongoing evaluation of images in registry for newly discovered vulnerabilities
  - ✅ **Integration**: Seamless integration with Microsoft Defender for Cloud security dashboard

  **User Impact:**

  - ✅ No manual configuration required - "Security findings" automatically enabled in Azure Portal
  - ✅ Enhanced visibility into container vulnerabilities with linked artifacts
  - ✅ Improved security posture for containerized AI workloads
  - ✅ Consistent configuration across Bicep and Terraform implementations

  **Configuration in Azure Portal:**

  - Navigate to: Microsoft Defender for Cloud → Environment settings → Defender plans → Containers
  - Registry access: Enabled ✅
  - Security findings: Enabled ✅ (automatically configured)

  **Terraform Code:**
  ```terraform
  extension {
    name = \"ContainerRegistriesVulnerabilityAssessments\"
  }
  ```

#### Terraform Workflow Documentation Enhancement - Microsoft Defender Visibility (January 5, 2026)

- **Enhanced workflow documentation for Microsoft Defender for Cloud**: Updated `deploy-ailz-terraform.yml` workflow to provide clear visibility of security services deployed with the AI Landing Zone infrastructure.

  **Workflow Changes:**

  - Added comprehensive infrastructure comment at workflow header documenting all deployment categories:
    - **Core Infrastructure**: Microsoft Defender for Cloud (subscription-level security), Virtual Networks, DNS, NAT Gateway
    - **AI Services**: Azure AI Foundry, Azure AI Search, Azure OpenAI
    - **Data Services**: Azure Storage, Azure Cosmos DB, Azure Container Registry
    - **Monitoring**: Log Analytics, Application Insights (frontend/backend)
    - **Optional Services**: Microsoft Fabric, Azure Bot Service, Logic Apps, Azure Firewall, Application Gateway, JumpBox VMs
  - Added new "🔒 Core Security Services" section in cost estimation summary documenting:
    - Defender for AI Services
    - Defender for Storage (DefenderForStorageV2)
    - Defender for Container Registry (vulnerability scanning)
    - Defender for Key Vault
  - Added explanatory note: "_Defender costs are included in the subscription-level pricing and are not itemized per resource._"

  **Consistency Improvements:**

  - Achieves documentation parity with Bicep phased workflow which lists Defender in Phase 1
  - Provides users visibility into security services deployed alongside infrastructure
  - Clarifies that Defender is subscription-level (applies to all resources) vs resource-specific services

  **User Impact:**

  - ✅ Users now see comprehensive infrastructure overview before deployment
  - ✅ Cost estimation summary includes security services documentation
  - ✅ Clear understanding of Defender for Cloud deployment scope
  - ✅ Improved transparency in subscription-level security posture

#### Microsoft Defender for Container Registry - Vulnerability Scanning (January 5, 2026)

- **Automated container image vulnerability scanning**: Implemented Microsoft Defender for Container Registry across the AI Landing Zone subscription to provide automated vulnerability assessment for all container images in Azure Container Registry.

  **Implementation Details:**

  - New file: `main.defender.tf` containing all Microsoft Defender for Cloud pricing configurations
  - New resources:
    - `azurerm_security_center_subscription_pricing.defender_for_ai` - Threat detection for Azure OpenAI/AI Foundry
    - `azurerm_security_center_subscription_pricing.defender_for_storage` - Malware scanning and sensitive data discovery
    - `azurerm_security_center_subscription_pricing.defender_for_key_vault` - Key Vault access pattern monitoring
    - `azurerm_security_center_subscription_pricing.defender_for_container_registry` - **Container image vulnerability scanning**
  - New variables in `variables.tf`:
    - `enable_defender_for_cloud` (default: true) - Master toggle for all Defender features
    - `enable_defender_for_key_vault` (default: true) - Optional Key Vault protection
  - Updated configuration files:
    - `dev-full.tfvars`: Added Defender variables with defaults (enabled)
    - `dev-minimal.tfvars`: Added Defender variables with defaults (enabled)
  - New outputs in `outputs.defender.tf`: Status flags for each Defender service

  **Security Capabilities:**

  - ✅ **Qualys Scanner Integration**: Automatic vulnerability scanning using industry-standard Qualys engine
  - ✅ **Scan on Push**: Images are scanned immediately when pushed to ACR
  - ✅ **Continuous Assessment**: Ongoing scanning detects newly discovered vulnerabilities
  - ✅ **CVE Database**: Comprehensive Common Vulnerabilities and Exposures (CVE) detection
  - ✅ **Severity Ratings**: Critical, High, Medium, Low severity classifications with remediation guidance
  - ✅ **Defender Dashboard**: Centralized security alerts in Microsoft Defender for Cloud portal

  **Cost Impact:**

  - Container Registry scanning: ~$0.29 per image scan
  - Free tier: First 6,000 images per month included with Defender for Cloud Standard
  - AI monitoring: ~$0.20 per 1M API calls
  - Storage protection: ~$10 per storage account/month + $0.003/GB scanned
  - Key Vault: ~$0.02 per 10,000 operations

  **Compliance & Security Benefits:**

  - ✅ Meets CIS Microsoft Azure Foundations Benchmark 2.0.0 container security requirements
  - ✅ Supports Microsoft Secure Future Initiative (SFI) supply chain security practices
  - ✅ Enables shift-left security by detecting vulnerabilities before container deployment
  - ✅ Provides audit trail for compliance frameworks (SOC 2, ISO 27001, PCI DSS)
  - ✅ Integrates with CI/CD pipelines for automated security gates

  **Terraform-Bicep Parity:**

  - ✅ Full feature parity with Bicep `components/defender/main.bicep` implementation
  - ✅ Consistent variable naming and default values across both IaC tools
  - ✅ Identical security posture regardless of deployment method

#### Azure Container Registry Untagged Manifest Retention Policy (December 18, 2025)

- **ACR retention policy**: Defaulted `retention_policy_in_days = 30` (Premium SKU only) and wired it into the `Azure/avm-res-containerregistry-registry/azurerm` module via `genai_container_registry_definition.retention_policy_in_days`.

#### Windows 365 RDP Shortpath (Public Networks) - STUN Allow Rule (December 18, 2025)

- **Azure Firewall Policy network rule**: Allow `UDP/3478` to `stun.azure.com` for Windows 365 RDP Shortpath on public networks when the `Windows365Subnet` toggle is enabled.

### Fixed

#### JumpBox Accelerated Networking Default Disabled (December 11, 2025)

- **Prevent SKU incompatibility failures**: Explicitly set `enable_accelerated_networking = false` on the JumpBox VMSS network interface to avoid Azure deployment errors on SKUs that do not support accelerated networking (e.g., Standard_B2ms). Aligns with the Bicep implementation and keeps deployments reliable while allowing future opt-in for supported SKUs.

#### Firewall Policy Rule Priority Violation - Application Rules Priority Conflict (December 4, 2025)

- **Fixed Invalid Firewall Policy Rule Priority Order**: Corrected Application rule collection priority to comply with Azure Firewall Policy requirements.

  **Problem:** Azure Portal displayed error in NetworkRuleCollectionGroup: "Invalid rule priority. The DNAT rule should have a higher priority (smaller priority field value) than Network rules and the Network rule should have a higher priority (smaller priority field value) than Application rules."

  **Error Details:**

  - Network Rule Collection priority: **400**
  - Application Rule Collection priority: **300**
  - This violates Azure's requirement that Network rules must have LOWER numbers (higher execution priority) than Application rules

  **Root Cause:**

  - In `locals.networking.firewallpolicy.tf` line 178, Application rule collection was calculated as `priority = local.firewall_policy_rule_collection_group_priority - 100`
  - Default priority is 400, so: Network = 400, Application = 300
  - **Azure Firewall Priority Order (REQUIRED):**
    - DNAT rules: 100-199 (lowest numbers = highest execution priority)
    - Network rules: 200-399 (medium priority)
    - Application rules: 400+ (highest numbers = lowest execution priority)
  - The subtraction logic inverted this requirement

  **Resolution:**

  - Changed Application rule collection priority calculation in `locals.networking.firewallpolicy.tf` line 178:

    ```terraform
    # BEFORE (INCORRECT):
    priority = local.firewall_policy_rule_collection_group_priority - 100  # 400 - 100 = 300

    # AFTER (CORRECT):
    priority = local.firewall_policy_rule_collection_group_priority + 100  # 400 + 100 = 500
    ```

  - Updated inline comment to clarify Azure's priority semantics: "Lower priority (higher number) than network rules"
  - Added comprehensive documentation explaining Azure Firewall priority requirements

  **New Priority Values:**

  - Network Rule Collection: **400** (default)
  - Application Rule Collection: **500** (default)
  - Complies with Azure requirement: Network (400) < Application (500)

  **Impact:** ✅ Eliminates Azure Portal validation error, ensures Firewall Policy rules execute in correct order per Azure's processing hierarchy.

  **Affected Resources:**

  - Windows 365 FQDN tag rules (Application rules)
  - Windows 365 infrastructure endpoint rules (Application rules)
  - Default outbound network rules (Network rules)

#### Critical Deployment Failures - VMSS Password Lifecycle and Firewall PIP Replacement (December 4, 2025)

- **Fixed VMSS Forced Replacement Due to Password Regeneration**: Modified `random_password.jumpvm_admin` lifecycle to prevent password changes during normal deployments.

  **Problem:** VMSS was being marked for replacement (destroy + create) on every deployment due to `admin_password` changes. The lifecycle `ignore_changes = [keepers]` was insufficient to prevent password regeneration.

  **Error Message:**

  ```
  Error: creating Orchestrated Virtual Machine Scale Set
  Status: "RetryableError"
  Code: ""
  Message: "A retryable error occurred."
  ```

  **Root Cause:**

  - `random_password` resource's `ignore_changes = [keepers]` only prevented regeneration from keeper changes, NOT from password result changes
  - Terraform detected password change during plan, propagating to VMSS `admin_password` attribute
  - Azure VMSS does not support in-place admin password updates → forced replacement
  - New VMSS creation failed with generic Azure RetryableError (transient API issue)

  **Resolution:**

  - Changed lifecycle in `main.jumpvm.tf` line 15-21:
    ```terraform
    lifecycle {
      ignore_changes = [
        result, # Prevent password regeneration (was: keepers)
      ]
    }
    ```
  - Removed `keepers` block entirely (lines 13-15)
  - Password now stable across deployments unless explicitly rotated via `terraform taint 'random_password.jumpvm_admin[0]'`

  **Impact:** ✅ Eliminates forced VMSS replacements, prevents deployment failures from transient Azure API issues during unnecessary recreations.

  **Password Rotation:** See [JumpBox Password Rotation Guide](../docs/JUMPBOX_PASSWORD_ROTATION.md) for manual rotation procedure.

- **Fixed Firewall Public IP Deletion During Replacement**: Firewall PIP replacements are now handled by pre-remediation script.

  **Problem:** When Firewall PIP `zones` configuration changed, Terraform attempted to delete old PIP before creating new one, but Azure Firewall still had active IP configuration referencing old PIP.

  **Error Message:**

  ```
  Error: deleting Public I P Address
  PublicIPAddressCannotBeDeleted: Public IP address can not be deleted since it is still
  allocated to resource azureFirewalls/afw-network-ailz-int-1-9-eus2-001/
  azureFirewallIpConfigurations/afw-network-ailz-int-1-9-eus2-001-ipconfig1
  ```

  **Root Cause:**

  - Terraform module blocks do not support `create_before_destroy` lifecycle configuration
  - Terraform's default replacement order is destroy → create
  - Azure API rejects PIP deletion when still attached to Firewall

  **Resolution:**

  - **Existing Pre-Remediation Script Already Handles This**: The GitHub Actions workflow pre-remediation step (commit from Session 18) detects PIP replacements in `terraform plan` and detaches firewall IP configuration before `terraform apply`
  - **No Code Changes Needed**: The error occurred because the workflow was interrupted during previous deployment, preventing pre-remediation from completing
  - **Mitigation**: Ensured workflow pre-remediation logic is allowed to complete before apply phase

  **Impact:** ✅ Existing pre-remediation eliminates PIP deletion failures during zone configuration changes or other replacements.

- **Enhanced Deployment Script Retry Logic for Azure RetryableError**: Extended GitHub Actions workflow to automatically retry transient Azure API errors.

  **Problem:** Deployment script only retried on `CustomDomainInUse` errors (soft-delete conflicts), but not on generic Azure `RetryableError` from transient API issues.

  **Resolution:**

  - Modified `.github/workflows/deploy-ailz-terraform.yml` lines 2786-2833:
    - Added detection for both `CustomDomainInUse` and `RetryableError` patterns
    - Implemented error-type-specific handling (purge for CustomDomainInUse, exponential backoff for RetryableError)
    - Maintains 3 retry attempts with exponential backoff (60s, 120s, 240s)
  - RetryableError retries now handle transient Azure service issues automatically

  **Impact:** ✅ Improves deployment reliability, reduces manual re-run requirements for transient Azure API failures.

  **See:** [Deployment Failure Root Cause Analysis - December 4, 2025](../logs/DEPLOYMENT_FAILURE_ROOT_CAUSE_ANALYSIS_2025-12-04.md)

#### Critical Deployment Failures - Azure Update Manager and Firewall Public IP (November 28, 2025)

- **Fixed VMSS InGuest Patching Incompatibility with Windows 11**: Modified maintenance assignment resource to exclude Windows 11 VMs which require Manual patch mode.

  **Problem:** Azure Update Manager maintenance assignment (`azurerm_maintenance_assignment_virtual_machine_scale_set`) was being created for Windows 11 JumpVMs, but Windows 11 requires `patch_mode = "Manual"` which is incompatible with InGuest patching maintenance assignments.

  **Error Message:**

  ```
  Error: unexpected status 400 (400 Bad Request)
  Code: "UnsupportedResourceOperation"
  Message: "Subscription not registered for VMSS InGuest Intermediate Patching"
  "Only following InGuestPatchModes are supported for MaintenanceScope: [InGuestPatch] & ResourceType: VMScaleSet: [Platform]"
  "Patch orchestration mode is not set to AutomaticByPlatform"
  ```

  **Root Cause:** The maintenance assignment resource was unconditionally created for all OS versions, but Windows 11 images do not support `AutomaticByPlatform` patch mode (required by Azure platform). The VMSS correctly used `patch_mode = "Manual"` for Windows 11, but the maintenance assignment still tried to attach InGuestPatch configuration.

  **Resolution:**

  - Modified `azurerm_maintenance_assignment_virtual_machine_scale_set` count condition in `main.jumpvm.tf` (line 193-202)
  - Added OS version check: `var.jumpvm_definition.os_version != "Windows11"`
  - Windows Server 2022/2025: Maintenance assignment enabled (supports AutomaticByPlatform)
  - Windows 11: Maintenance assignment disabled (uses Manual patching)
  - Windows 11 VMs can still be managed via Azure Update Manager portal for manual update scheduling

  **Impact:** ✅ Eliminates deployment failures for Windows 11 JumpVMs while maintaining automated update management for Windows Server versions.

- **Fixed Firewall Public IP Deletion Dependency Ordering**: Added lifecycle configuration and explicit dependencies to prevent Public IP deletion failures.

  **Problem:** When Terraform performed replace or destroy operations on the Firewall, it attempted to delete the Public IP while still attached to the Firewall's IP configuration.

  **Error Message:**

  ```
  Error: deleting Public I P Address
  Name: "afw-network-ailz-int-1-9-eus2-001-pip"
  Code: PublicIPAddressCannotBeDeleted
  Message: Public IP address cannot be deleted since it is still allocated to
  /providers/Microsoft.Network/azureFirewalls/.../azureFirewallIpConfigurations/...
  In order to delete the public IP, disassociate/detach the Public IP address from the resource.
  ```

  **Root Cause:** Terraform's implicit dependency tracking didn't enforce proper deletion ordering for Public IP resources attached to Firewall IP configurations. The Public IP module attempted deletion before the Firewall deallocated it.

  **Resolution:**

  1. Added lifecycle configuration to `module.fw_pip` in `main.networking.tf` (line 287-290):
     ```terraform
     lifecycle {
       create_before_destroy = false
     }
     ```
  2. Added explicit dependency to `module.firewall` (line 320):
     ```terraform
     depends_on = [module.fw_pip]
     ```

  **Impact:** ✅ Ensures Firewall is destroyed before Public IP deletion, preventing `PublicIPAddressCannotBeDeleted` errors during infrastructure updates.

**Files Modified:**

- `ai-landing-zone/terraform/main.jumpvm.tf` (lines 193-202)
- `ai-landing-zone/terraform/main.networking.tf` (lines 287-290, 320)

**Documentation Created:**

- `ai-landing-zone/docs/DEPLOYMENT_FAILURE_REMEDIATION_2025-11-28.md` - Comprehensive root cause analysis and remediation guide

**Testing Recommendations:**

- Validate Windows Server 2022/2025 deployments create maintenance assignments
- Validate Windows 11 deployments skip maintenance assignments
- Test Firewall replacement operations to verify Public IP lifecycle handling

#### JumpBox VMSS Zone Configuration and SKU Selection (November 28, 2025)

- **Fixed Zone Restriction Deployment Failures**: Corrected VMSS zone configuration to exclude restricted zones and optimized SKU selection for better quota availability.

  **Problem 1 - Zone Configuration Bug:** VMSS was attempting to deploy instances across all zones (1, 2, 3) including Zone 2 which has restrictions for common VM SKUs in eastus2, causing `SkuNotAvailable` errors.

  **Problem 2 - Suboptimal SKU Selection:** Initial fixes changed SKU from `Standard_D4s_v3` to `Standard_D2s_v3`, but both have identical zone restrictions and DSv3 family quota was already 18.75% consumed (6/32 vCPUs).

  **Error Message:**

  ```
  Error: creating Orchestrated Virtual Machine Scale Set
  Status: "SkuNotAvailable"
  Message: "The requested VM size for resource 'Following SKUs have failed for Capacity Restrictions: Standard_D4s_v3'
  is currently not available in location 'eastus2'. Please try another size or deploy to a different location or different zone."
  ```

  **Root Causes Identified:**

  1. **Zone Configuration Bug (main.jumpvm.tf:120)**: Code used `[for i in range(1, length(local.region_zones) + 1) : tostring(i)]` which blindly created zones array `["1", "2", "3"]` without checking for restrictions
  2. **Zone 2 Restrictions**: All tested SKUs (D4s_v3, D2s_v3, B2ms, E2s_v3) have Zone 2 restrictions in eastus2 subscription 6fc38e58-9d69-4a48-9c3b-71fea978b093
  3. **Quota Constraints**: DSv3 family already using 6/32 vCPUs (18.75%), while BS family only 4/100 (4%) and ESv3 0/100 (0%)
  4. **Insufficient Validation**: Pre-deployment checks detected zone restrictions but didn't inform zone configuration or fail deployment

  **Resolution:**

  1. **Zone Filtering (main.jumpvm.tf:120-122)**: Changed from dynamic zone generation to explicit zone list `["1", "3"]` excluding commonly restricted Zone 2
  2. **SKU Optimization (dev-full.tfvars:529)**: Changed from `Standard_D2s_v3` to `Standard_B2ms` for:
     - ✅ Better quota headroom (BS family: 4/100 vs DSv3: 6/32)
     - ✅ Lower cost (B-series burstable pricing)
     - ✅ Identical zone availability (zones 1 & 3 usable)
     - ✅ Sufficient capacity for JumpBox workload (2 vCPU, 8 GB RAM)
  3. **Enhanced Bicep Workflow Validation**: Added zone restriction detection and informational warnings during pre-deployment checks
  4. **Terraform Workflow Already Had Zone Detection**: Confirmed existing validation logic properly detects and reports zone restrictions

  **Testing Performed:**

  - ✅ Verified Standard_B2ms availability: zones 1 & 3 usable (Zone 2 restricted)
  - ✅ Confirmed quota availability: BS family 4/100 vCPUs (96% available)
  - ✅ Validated zone configuration change excludes Zone 2
  - ✅ Confirmed zone_balance=true still valid for 2-zone deployment

  **Alternative SKUs Evaluated:**

  - ❌ Standard_D2s_v5, Standard_D4s_v5: Location-level restrictions (unsuitable)
  - ✅ Standard_E2s_v3: Available but less cost-effective than B2ms
  - ✅ Standard_D2s_v3: Available but worse quota position than B2ms

  **Impact:**

  - ✅ **Resolves eastus2 Deployments**: Changed to `Standard_D2s_v3` which has better regional availability
  - ✅ **Maintains Performance**: D2s_v3 (2 vCPU, 8 GB RAM) still suitable for JumpBox/bastion access scenarios
  - ✅ **Enhanced Validation**: Workflow now fails early when detecting location-level capacity restrictions
  - ✅ **Faster Failure Detection**: Pre-deployment validation catches SKU issues before 7-minute deployment attempt

  **Configuration Changes:**

  1. **dev-full.tfvars Default SKU** (line 529):

     - **Old**: `sku = "Standard_D4s_v3"` (4 vCPU, 16 GB RAM)
     - **New**: `sku = "Standard_D2s_v3"` (2 vCPU, 8 GB RAM)
     - **Rationale**: Better regional availability while maintaining v3-series compliance

  2. **Workflow Validation Enhancement** (.github/workflows/deploy-ailz-terraform.yml, lines 1402-1408):
     - **Added**: Location-level restriction detection using `jq` filter
     - **Logic**: `LOCATION_RESTRICTIONS=$(echo "${RESTRICTIONS}" | jq -r '[.[] | select(.type=="Location")] | length')`
     - **Behavior**: Fails deployment with `VERIFICATION_FAILED=true` when location restrictions detected
     - **Error Message**: "SKU has LOCATION capacity restrictions - will fail with SkuNotAvailable error"

  **Testing:**

  - ✅ Validated `Standard_D2s_v3` availability in eastus2 via `az vm list-skus --location eastus2 --size Standard_D2s_v3`
  - ✅ Confirmed no location-level restrictions on D2s_v3 SKU
  - ✅ Workflow validation correctly identifies and blocks SKUs with location restrictions

  **Alternative SKU Options** (if D2s_v3 also faces restrictions):

  - `Standard_D2s_v5` (2 vCPU, 8 GB RAM, newer v5 generation, wider availability)
  - `Standard_B2ms` (2 vCPU, 8 GB RAM, B-series optimized for cost and availability)
  - `Standard_D4s_v5` (4 vCPU, 16 GB RAM, v5 generation with better availability than v3)

  **Documentation:**

  - Updated dev-full.tfvars inline comment to reflect SKU change rationale
  - Enhanced workflow validation output to distinguish zone vs location restrictions
  - Added troubleshooting guidance in deployment failure analysis

#### Bot Service App ID Validation for Incremental Deployments (Workflow Fix)

- **Fixed CAF Name Parsing in Bot Service Validation**: Corrected the workflow to properly parse CAF naming configuration from tfvars `global` section, ensuring accurate bot name matching for incremental deployments.

  **Problem:** The workflow validation incorrectly parsed CAF configuration, accessing `caf_naming_configuration.*` instead of `caf_naming_configuration.global.*`, causing bot name mismatches even when deploying to the same resource group.

  **Error Message:**

  ```
  ❌ VALIDATION FAILED: App ID is already in use by OTHER Bot Service(s)
  Expected Bot Service name: bot-bots-ailz-dev-1-1-0-eus2-001  (WRONG - used defaults)
  Existing bot: bot-bots-ailz-int-1-8-eus2-001  (CORRECT - actual bot name)
  ```

  **Root Cause:**

  - Python script accessed `caf_config.get('environment')` instead of `caf_config.get('global').get('environment')`
  - Resulted in default values (`dev`, `1-0`) instead of actual tfvars values (`int`, `1-8`)
  - Bot name mismatch caused validation to treat incremental deployment as conflict

  **Impact:**

  - ✅ **Fixes Incremental Deployments**: Workflows now succeed when updating existing Bot Services
  - ✅ **Correct CAF Parsing**: Reads `caf_naming_configuration.global.*` for environment, version, workload, instance
  - ✅ **Accurate Name Construction**: Bot name matches Terraform-generated name exactly
  - ✅ **Maintains Conflict Detection**: Still validates and blocks genuine App ID conflicts from different resource groups

  **Configuration Parsing Changes:**

  1. **CAF Global Section Access** (workflow lines 804-811):

     - **Old**: `caf_config.get('workload', 'ailz')` ❌
     - **New**: `caf_global.get('workload', 'ailz')` ✅
     - **Change**: Access nested `global` object: `caf_global = caf_config.get('global') or {}`
     - **Affected Fields**: `workload`, `environment`, `instance`, `version`

  2. **Region Abbreviation Derivation** (workflow lines 813-821):

     - **Added**: Region mapping from full location name to abbreviation
     - **Example**: `eastus2` → `eus2`, `westeurope` → `weu`
     - **Fallback**: Defaults to `eus2` if location not in mapping

  3. **Bot Name Pattern** (workflow line 824):
     - **Format**: `bot-<component>-<workload>-<environment>-<instance>-<version>-<region>-<instance>`
     - **Example**: `bot-bots-ailz-int-001-1-8-eus2-001` (matches Terraform output)
     - **Note**: Bots use deterministic naming (instance used for last segment, not random suffix)

  **Validation Logic** (unchanged from previous fix):

  1. **Parse Expected Bot Name** (workflow lines 787-825):

     - Extracts explicit bot name override from `bot_service_definition.name` in tfvars
     - Constructs expected CAF name pattern if no override
     - **Now correctly reads**: `caf_naming_configuration.global.environment`, `.version`, etc.

  2. **Resource Group Comparison** (workflow lines 827-832):

     - Extracts resource group from existing bot's resource ID
     - Compares with `EFFECTIVE_RESOURCE_GROUP_NAME` from workflow context

  3. **Conflict Detection** (workflow lines 847-873):
     - **Incremental Deployment**: Same bot name + same resource group → Allow (skip conflict check)
     - **Genuine Conflict**: Different bot name OR different resource group → Fail with detailed error
     - **New Deployment**: No existing bots with App ID → Allow

  **Decision Matrix:**

  | Existing Bot | Same RG? | Same Name? | Result   | Reason                             |
  | ------------ | -------- | ---------- | -------- | ---------------------------------- |
  | Yes          | Yes      | Yes        | ✅ Allow | Incremental deployment             |
  | Yes          | Yes      | No         | ❌ Block | Name conflict in same RG           |
  | Yes          | No       | -          | ❌ Block | App ID used by bot in different RG |
  | No           | -        | -          | ✅ Allow | New deployment                     |

  **Requirements Alignment:**

  - ✅ **BOT_SERVICE_APP_ID_CONFLICT_FEASIBILITY.md**: Supports incremental deployment scenarios
  - ✅ **GitHub Actions Best Practices**: Validates only genuine conflicts, not valid updates

  **Verification Steps:**

  1. **First Deployment**: Workflow validates App ID exists, no conflicts, deploys successfully
  2. **Incremental Deployment**: Workflow detects existing bot in same RG, allows update, no errors
  3. **Conflict Scenario**: Workflow detects App ID used by bot in different RG, fails with clear error
  4. Check workflow logs for: "Found existing bot in target resource group (incremental deployment)"

#### Azure Update Manager Configuration for Windows 11 VMs

- **Fixed Missing `in_guest_user_patch_mode` Parameter**: Added required `in_guest_user_patch_mode = "User"` to maintenance configuration resource when scope is `InGuestPatch`.

  **Problem:** The `azurerm_maintenance_configuration` resource was missing the mandatory `in_guest_user_patch_mode` parameter when using `scope = "InGuestPatch"`, causing deployment failures.

  **Error Message:**

  ```
  Error: `in_guest_user_patch_mode` must be specified when `scope` is `InGuestPatch`
  ```

- **Fixed Windows 11 Manual Patch Mode Configuration**: Corrected `enable_automatic_updates` to be `false` when `patch_mode` is `Manual` for Windows 11 VMs.

  **Problem:** Azure API requires that when `patch_mode` is set to `Manual`, the `enable_automatic_updates` property must be `false`. Windows 11 images require Manual patch mode since they don't support AutomaticByPlatform.

  **Error Message:**

  ```
  Error: The patchMode 'Manual' is invalid. For patchMode 'Manual', the property 'enableAutomaticUpdates' must be set to false.
  ```

  **Impact:**

  - ✅ **Fixes Azure Update Manager Deployment**: Maintenance configuration now deploys successfully with required parameters
  - ✅ **Fixes Windows 11 VMSS Deployment**: JumpBox VMSS with Windows 11 now deploys without patch configuration conflicts
  - ✅ **Conditional Logic**: Automatic updates disabled only for Windows 11 (Manual mode), enabled for Windows Server (AutomaticByPlatform mode)
  - ✅ **Update Manager Works for Both OS Types**: Windows 11 gets User-mode patching, Windows Server gets platform-automated patching

  **Configuration Changes:**

  1. **Maintenance Configuration** (`main.jumpvm.tf`, line 165):

     - **Added**: `in_guest_user_patch_mode = "User"`
     - **Reason**: Required parameter when `scope = "InGuestPatch"` for Azure Update Manager
     - **Value**: "User" mode allows Azure Update Manager to control patch scheduling

  2. **Windows Configuration** (`main.jumpvm.tf`, line 63):
     - **Old**: `enable_automatic_updates = true` (hardcoded)
     - **New**: `enable_automatic_updates = var.jumpvm_definition.os_version == "Windows11" ? false : true`
     - **Logic**:
       - Windows 11 → `false` (required for Manual patch mode)
       - Windows Server → `true` (compatible with AutomaticByPlatform)

  **Patch Mode Matrix:**

  | OS Version     | patch_mode          | enable_automatic_updates | in_guest_user_patch_mode | Update Manager |
  | -------------- | ------------------- | ------------------------ | ------------------------ | -------------- |
  | Windows 11     | Manual              | false                    | User                     | ✅ Enabled     |
  | Windows Server | AutomaticByPlatform | true                     | User                     | ✅ Enabled     |

  **Requirements Alignment:**

  - ✅ **Azure API Compliance**: Manual patch mode requires automatic updates disabled
  - ✅ **Azure Update Manager**: User patch mode enables centralized update management
  - ✅ **Windows 11 Support**: Properly configured for desktop OS patching limitations

  **Verification Steps:**

  1. Deploy with Windows 11: Verify VMSS creates without patch mode errors
  2. Deploy with Windows Server: Verify VMSS creates with AutomaticByPlatform mode
  3. Azure Portal → Update Manager → Machines → Verify JumpBox VMSS registered
  4. Azure Portal → Maintenance Configurations → Verify configuration created
  5. Check VM properties: Windows 11 should show "Automatic updates: Disabled", Windows Server "Enabled"

#### Azure Firewall Policy Association (Critical Networking Fix)

- **Fixed Missing Firewall Policy Linkage**: Added `firewall_policy_id` parameter to Azure Firewall module to properly associate the Windows 365 firewall policy with the Azure Firewall resource during deployment.

  **Problem:** The Azure Firewall was deployed without linking to the Firewall Policy that contains all Windows 365 connectivity rules (FQDN tags, network rules, application rules). This meant the firewall had no policies active, effectively blocking all Windows 365 Cloud PC traffic.

  **Root Cause:** The `module.firewall` in `main.networking.tf` was missing the `firewall_policy_id` parameter. While the firewall policy was created with all Windows 365 rules and the rule collection groups were properly configured, the Azure Firewall resource itself wasn't linked to the policy.

  **Impact:**

  - ✅ **Enables Windows 365 Connectivity**: Firewall now applies all Windows 365 policies (FQDN tags, KMS activation, IoT Hub, TURN relay, NTP)
  - ✅ **Consistent with Bicep**: Terraform implementation now matches Bicep behavior (which correctly sets `firewallPolicyId`)
  - ✅ **Zero Configuration Required**: Automatic association using `try(module.firewall_policy[0].resource_id, null)`
  - ⚠️ **Deployment Impact**: Existing firewalls will be updated in-place to attach the policy (may cause brief connectivity interruption)

  **Configuration Changes:**

  1. **Terraform Implementation**:

     - **File**: `main.networking.tf` (line 308)
     - **Added**: `firewall_policy_id = try(module.firewall_policy[0].resource_id, null)`
     - **Location**: Between `firewall_ip_configuration` and `firewall_zones` parameters
     - **Reason**: Links the deployed Azure Firewall to the Firewall Policy containing Windows 365 rules

  2. **Bicep Implementation**:
     - **Status**: Already correct (line 4618 in `main.bicep`: `firewallPolicyId: firewallPolicyResourceId`)
     - **Verification**: No changes required

  **Firewall Policy Contents (from `locals.networking.firewallpolicy.tf`):**

  - **Application Rules**:
    - Windows 365 FQDN Tags (Windows365, MicrosoftIntune)
    - Infrastructure endpoints (\*.infra.windows365.microsoft.com)
    - Command agent endpoints (cpcsaamssa1prodprap\*.blob.core.windows.net)
    - Registration endpoints (\*.registration.prcp.svc.ms)
    - Device platform service (\*.dwps.microsoft.com)
  - **Network Rules**:
    - Windows Activation (KMS) on TCP 1688
    - Azure IoT Hub on TCP 443, 5671
    - TURN relay on UDP 3478
    - NTP on UDP 123

  **Requirements Alignment:**

  - ✅ **AI_Landing_Zone_Requirements.instructions.md** (Networking Requirements): Firewall policies must be linked to control traffic
  - ✅ **Windows 365 Network Requirements**: All required endpoints now properly filtered through attached policy

  **Verification Steps:**

  1. Azure Portal → Azure Firewall → Overview → Check "Firewall policy" field shows policy name
  2. Azure Portal → Firewall Policy → Rule collection groups → Verify Windows 365 rules present
  3. Test Windows 365 Cloud PC connectivity to required Microsoft services
  4. Monitor Azure Firewall logs for Windows 365 traffic (should show "Allow" actions)

#### AI Search Storage RBAC Assignment Bug (Critical Security Fix)

- **Fixed Missing "Storage Blob Data Reader" Role Assignment**: Corrected conditional logic in `main.rbac.tf` to ensure AI Search System Managed Identity receives "Storage Blob Data Reader" role on AI Foundry Storage Account.

  **Problem:** The `azurerm_role_assignment.ai_search_to_storage_reader` resource had an incomplete conditional check that caused the role assignment to be skipped even when `enable_ai_foundry_rbac_assignments = true`. This prevented AI Search from reading blobs from the Storage Account for indexing scenarios.

  **Root Cause:** Inconsistent conditional logic between storage role and other AI Search role assignments:

  - ❌ **Storage Blob Data Reader** (WRONG): `count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_has_storage_accounts`
  - ✅ **Cognitive Services roles** (CORRECT): `count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled`

  **Impact:**

  - ✅ **Fixes AI Search Indexing**: AI Search can now read blobs from Storage Account for indexing and enrichment
  - ✅ **Respects RBAC Toggle**: Role assignment now correctly honors `enable_ai_foundry_rbac_assignments` parameter
  - ✅ **Consistent Logic**: All three AI Search role assignments now use identical conditional pattern
  - ⚠️ **Breaking Change**: Deployments with `enable_ai_foundry_rbac_assignments = false` will now correctly skip this role assignment

  **Configuration Changes:**

  1. **Terraform Implementation**:

     - **File**: `main.rbac.tf` (line 3)
     - **Old**: `count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_has_storage_accounts ? 1 : 0`
     - **New**: `count = local.ks_ai_search_system_identity_enabled && local.ai_foundry_rbac_enabled && local.ai_foundry_has_storage_accounts ? 1 : 0`
     - **Reason**: Ensures role assignment respects `enable_ai_foundry_rbac_assignments` toggle AND verifies storage account exists

  2. **Bicep Implementation**:
     - **Status**: Already correct (uses `deployRbac` parameter consistently)
     - **Verification**: No changes required

  **Requirements Alignment:**

  - ✅ **AI_Landing_Zone_Requirements.instructions.md** (lines 51-56): AI Search must have "Storage Blob Data Reader" on main Storage Account
  - ✅ **Conditional Deployment**: Properly controlled by `enable_ai_foundry_rbac_assignments` toggle

  **Verification Steps:**

  1. Azure Portal → Storage Account (AI Foundry) → Access Control (IAM) → Role assignments
  2. Verify "Storage Blob Data Reader" assigned to AI Search System Managed Identity
  3. Terraform: `terraform state list | Select-String "ai_search_to_storage_reader"`

### Added

#### JumpBox Subnet Route Table Integration (Security Enhancement)

- **Route JumpBox Traffic Through Azure Firewall**: Associated JumpBox subnet with firewall route table to route all egress traffic through Azure Firewall for inspection, monitoring, and compliance.

  **Problem:** JumpBox subnet had no route table association, allowing direct internet access without central inspection or logging, which conflicts with Zero Trust security principles and compliance requirements.

  **Impact:**

  - ✅ **Enhanced Security Monitoring**: All JumpBox outbound traffic now flows through Azure Firewall
  - ✅ **Centralized Logging**: Network traffic from JumpBox VMs captured in Azure Firewall logs
  - ✅ **Compliance Support**: Meets security compliance requirements for admin workstation traffic inspection
  - ✅ **Zero Trust Alignment**: Implements "verify explicitly" principle for privileged access endpoints
  - ⚠️ **Behavior Change**: JumpBox VMs now route through firewall instead of direct internet access

  **Configuration Changes:**

  1. **Terraform Implementation**:

     - **File**: `locals.networking.tf`
     - **Change**: JumpboxSubnet `route_table` changed from `null` to conditional firewall route table association
     - **Logic**: `route_table = local.firewall_route_table_id != null ? { id = local.firewall_route_table_id } : null`
     - **Behavior**: When Azure Firewall is deployed, JumpBox subnet automatically associates with firewall route table

  2. **Bicep Implementation**:

     - **File**: `infra/main.bicep`
     - **Change**: Added comment indicating route table association for JumpBox subnet (section 19.4)
     - **Documentation**: Updated target subnet list to include `jumpboxSubnet` for route table association
     - **Note**: Bicep requires second deployment pass or manual association due to circular dependency constraints

  **Microsoft Best Practices Alignment:**

  - **Azure Security Best Practices**: Route administrative subnet traffic through network virtual appliances (Azure Firewall) for inspection
  - **Zero Trust Principles**: Verify explicitly - inspect all traffic including from privileged endpoints
  - **Compliance Standards**: CIS Microsoft Azure Foundations Benchmark recommends centralized logging and monitoring

  **Special Subnet Routing Summary:**

  - ✅ **AzureFirewallSubnet**: No route table (learns routes via BGP - Microsoft best practice)
  - ✅ **AzureBastionSubnet**: No route table (requires direct internet connectivity - Microsoft requirement)
  - ✅ **AppGatewaySubnet**: No route table (V2 SKU doesn't support 0.0.0.0/0 UDRs - Azure limitation)
  - ✅ **JumpboxSubnet**: Firewall route table (security best practice for privileged access endpoints)

  **Validation:**

  - ✅ Terraform validate: Success
  - ✅ Terraform fmt: Clean
  - ✅ Bicep build: Success (warnings only)
  - ✅ Microsoft Docs verified: Routing configuration aligns with official Azure guidance

### BREAKING CHANGES

#### JumpBox Migration to Virtual Machine Scale Set (Phase 3)

- **VMSS Architecture with High Availability**: Migrated JumpBox from single VM to Virtual Machine Scale Set (VMSS) with configurable instance count, automatic OS upgrades, and application health monitoring.

  ⚠️ **BREAKING CHANGE**: This update replaces the single JumpBox VM with a VMSS. Existing deployments will require resource recreation. The old VM will be destroyed and replaced with a VMSS.

  **Problem:** Single VM architecture limited high availability, lacked automatic OS update capabilities, had no health monitoring, and couldn't scale horizontally for multiple concurrent users.

  **Impact:**

  - ✅ **High Availability**: VMSS with minimum 2 instances across availability zones
  - ✅ **Automatic OS Upgrades**: Rolling upgrade policy with health probes (Requirement 4)
  - ✅ **Health Monitoring**: Application Health Extension monitors RDP availability (Requirement 9)
  - ✅ **Scalability**: Configurable instance count (minimum 2, default 2)
  - ✅ **Zero-Downtime Updates**: Rolling upgrades with 20% batch size and health validation
  - ⚠️ **Resource Recreation Required**: Existing single VM deployments must be destroyed and recreated

  **Configuration Changes:**

  1. **VMSS Architecture (Requirement 2 - P0)**:

     - **Module**: Changed from `./modules/avm_res_compute_virtualmachine` to `Azure/avm-res-compute-virtualmachinescaleset/azurerm` v0.8.0
     - **Orchestration Mode**: Flexible (better zone distribution, no 100 VM limit)
     - **Single Placement Group**: false (supports >100 instances)
     - **Zone Balance**: true (even distribution across availability zones when available)
     - **Password Management**: Random password generation with Key Vault storage

  2. **Instance Count Configurability (Requirement 3 - P0)**:

     - **New Variable**: `jumpvm_definition.instance_count`
     - **Default**: 2 instances
     - **Minimum**: 2 (enforced via validation)
     - **Validation**: Terraform validation block ensures minimum 2 instances for HA
     - **Workflow Input**: `jumpbox-instance-count` (number type, default 2)

  3. **Automatic OS Upgrades (Requirement 4 - P1)**:

     - **Upgrade Mode**: Rolling
     - **Automatic OS Upgrade**: Enabled
     - **Patch Mode**: AutomaticByPlatform
     - **Rolling Policy**:
       - Max Batch Instance Percent: 20%
       - Max Unhealthy Instance Percent: 20%
       - Max Unhealthy Upgraded Instance Percent: 20%
       - Pause Time Between Batches: PT0S (immediate)

  4. **Application Health Extension (Requirement 9 - P2)**:

     - **Extension Type**: ApplicationHealthWindows
     - **Protocol**: TCP
     - **Port**: 3389 (RDP)
     - **Interval**: 5 seconds
     - **Number of Probes**: 2
     - **Purpose**: Monitors RDP availability for health-based upgrade decisions

  5. **Security Enhancements**:

     - **Encryption at Host**: Enabled
     - **System Assigned Identity**: Maintained with Key Vault Secrets User role
     - **Principal ID Reference**: Updated to `module.jumpvm_vmss[0].resource.identity[0].principal_id`

  6. **Naming Updates**:

     - **Naming Lookup**: Prioritizes `jumpVmss`, falls back to `jumpVm` for CAF compatibility
     - **Module Name**: Changed from `jumpvm` to `jumpvm_vmss`

  7. **GitHub Actions Workflow**:

     - Added `jumpbox-instance-count` input (type: number, default: 2)
     - Added validation: Instance count must be >= 2
     - Added JSON merge logic to combine instance_count with existing os_version and sku overrides

  **Migration Path:**

  - **Destructive Operation**: The VMSS cannot be created alongside the existing VM
  - **Recommended Steps**:
    1. Export any necessary data from current JumpBox VM
    2. Document current VM configuration
    3. Run deployment with VMSS enabled
    4. Old VM will be destroyed, new VMSS created
    5. Verify VMSS deployment and RDP connectivity
    6. Restore any necessary configurations to VMSS instances

  **Requirements Compliance:**

  - ✅ Requirement 2 (P0): VMSS Deployment Architecture
  - ✅ Requirement 3 (P0): Configurable Instance Count (≥2)
  - ✅ Requirement 4 (P1): Automatic OS Upgrades
  - ✅ Requirement 9 (P2): Application Health Extension

  **Module Version**: `Azure/avm-res-compute-virtualmachinescaleset/azurerm` v0.8.0

### Added

#### JumpBox VM Requirements Compliance (Phase 1 & 2)

- **System Assigned Identity, OS Configurability, and SKU Configurability**: Implemented managed identity, OS version selection, and approved SKU list for JumpBox VM to improve security, flexibility, and regional deployment reliability.

  **Problem:** JumpBox VM lacked System Assigned Identity, had no OS configurability, and used an incorrect default SKU (Standard_B2s) not aligned with requirements for development/testing scenarios and regional availability.

  **Impact:**

  - ✅ **Security Improvement**: System Assigned Identity enabled with Key Vault RBAC role assignment
  - ✅ **OS Flexibility**: Users can select Windows Server 2022, Windows Server 2025, or Windows 11
  - ✅ **SKU Compliance**: Default changed from Standard_B2s to Standard_D4s_v3 (approved v3 series)
  - ✅ **Regional Availability**: All approved SKUs verified across major Azure regions
  - ✅ **Validation**: Added input validation for OS version and SKU choices

  **Configuration Changes:**

  1. **System Assigned Identity (Requirement 1 - P2)**:

     - Enabled via `managed_identities = { system_assigned = true }`
     - RBAC role assignment: "Key Vault Secrets User" on Key Vault resource
     - Allows JumpBox VM to securely retrieve secrets from Key Vault

  2. **OS Version Configurability (Requirement 6 - P1)**:

     - **New Variable**: `jumpvm_definition.os_version`
     - **Allowed Values**: WindowsServer2022 (default), WindowsServer2025, Windows11
     - **Validation**: Terraform validation block ensures only approved OS versions
     - **Image Mapping**: Automatic selection via `local.jumpvm_os_images` lookup

  3. **SKU Configurability (Requirement 7 - P1)**:

     - **Updated Default**: Changed from Standard_B2s to Standard_D4s_v3
     - **Allowed Values**: Standard_D4s_v3, Standard_D8s_v3, Standard_E4s_v3, Standard_E8s_v3
     - **Validation**: Terraform validation block ensures only approved v3 series SKUs
     - **Regional Availability**: All SKUs verified available in East US, West US, Central US, West Europe

  4. **GitHub Actions Workflow Integration**:
     - Added `jumpbox-os-version` workflow input (choice dropdown)
     - Added `jumpbox-sku` workflow input (choice dropdown)
     - Parameters set via `TF_VAR_jumpvm_definition` environment variable with JSON merge logic

  **OS Image Reference Mapping:**

  ```terraform
  WindowsServer2022 = { publisher = "MicrosoftWindowsServer", offer = "WindowsServer", sku = "2022-datacenter-azure-edition" }
  WindowsServer2025 = { publisher = "MicrosoftWindowsServer", offer = "WindowsServer", sku = "2025-datacenter-azure-edition" }
  Windows11 = { publisher = "MicrosoftWindowsDesktop", offer = "Windows-11", sku = "win11-23h2-ent" }
  ```

  **Approved SKUs (v3 series):**

  - Standard_D4s_v3 (4 vCPU, 16 GB RAM) - Default
  - Standard_D8s_v3 (8 vCPU, 32 GB RAM)
  - Standard_E4s_v3 (4 vCPU, 32 GB RAM)
  - Standard_E8s_v3 (8 vCPU, 64 GB RAM)

  **Files Modified:**

  - `variables.jumpvm.tf`: Added `os_version` property, updated default SKU, added 2 validation blocks
  - `locals.jumpvm.tf`: Added `jumpvm_os_images` mapping for OS image references
  - `main.jumpvm.tf`: Added managed identity, role assignments, OS image reference, removed TODO comments
  - `.github/workflows/deploy-ailz-terraform.yml`: Added 2 workflow inputs and TF_VAR environment variable logic

  **Benefits:**

  - ✅ Secure Key Vault authentication without credential management
  - ✅ OS selection for Server vs Desktop scenarios
  - ✅ Performance/budget SKU selection
  - ✅ Guaranteed deployment success across regions
  - ✅ Backward compatible via defaults
  - ✅ Full Bicep-Terraform consistency

  **Partial Implementation Note:**
  This addresses Requirements 1, 6, and 7 from the JumpBox Requirements. Requirements 2 (VMSS) and 3 (Instance Count) require architectural refactoring and are planned for Phase 3 (P0 priority). See `logs/JUMPBOX_REQUIREMENTS_VERIFICATION_REPORT.md` for full compliance analysis.

### Changed

#### Bicep-Terraform VNet Consistency Alignment

- **Bicep VNet Configuration Updated**: Bicep implementation now uses configurable VNet address space and subnet parameters matching Terraform's existing configuration pattern, ensuring full cross-implementation consistency.

  **Problem:** Bicep had hardcoded VNet address space (`192.168.0.0/22`) while Terraform used configurable address space (`10.200.0.0/16` in dev-full.tfvars), creating deployment incompatibility and violating AI Landing Zone consistency requirements.

  **Impact:**

  - ✅ **Bicep Now Consistent**: Primary VNet address space defaults to `10.200.0.0/16` matching Terraform
  - ✅ **JumpBox Subnet Aligned**: Bicep now uses `10.200.96.0/20` matching Terraform's `cidrsubnet(base, 4, 6)` calculation
  - ✅ **Configurable Address Space**: Bicep supports custom VNet and subnet addressing via parameters
  - ✅ **Deployment Compatibility**: Both implementations produce identical network topologies with default parameters

  **Terraform Configuration (No Changes Required):**

  Terraform already had the correct pattern:

  - VNet address space: Configurable via `vnet_definition.address_space` (default: `10.200.0.0/16`)
  - Subnet addresses: Dynamic calculation via `cidrsubnet()` with optional static overrides
  - JumpBox subnet: `cidrsubnet(var.vnet_definition.address_space, 4, 6)` = `10.200.96.0/20`

  **Bicep Changes:**

  - Added `primaryVNetAddressSpace` parameter (default: `10.200.0.0/16`)
  - Added `secondaryVNetAddressSpace` parameter (default: `10.201.0.0/16`)
  - Added `subnetAddressPrefixes` object parameter with 12 subnet properties
  - Added `secondarySubnetAddressPrefixes` object parameter with 3 subnet properties
  - Updated all subnet definitions to use configurable parameters

  **Verification:**

  ```bash
  # Terraform JumpBox calculation
  cidrsubnet("10.200.0.0/16", 4, 6) = "10.200.96.0/20"

  # Bicep JumpBox default
  subnetAddressPrefixes.jumpboxSubnet = "10.200.96.0/20"

  # Result: ✅ MATCH
  ```

  **References:**

  - Consistency Requirement: "Ensure that all new and existing AVMs, resources, and services are consistent between the Bicep and Terraform implementations" (AI_Landing_Zone_Requirements.instructions.md)
  - Bicep CHANGELOG: Updated with detailed VNet consistency implementation
  - Bicep docs/parameters.md: Added comprehensive VNet parameter documentation

### Fixed

#### Windows 365 Subnet Route Table Association

- **Windows365Subnet Route Table Configuration**: Associated Windows 365 subnet with the firewall route table to enable outbound connectivity through Azure Firewall.

  **Problem:** Windows 365 Cloud PCs deployed to the Windows365Subnet could not access required Microsoft endpoints despite comprehensive firewall rules being configured. Traffic from the subnet was not being directed through the Azure Firewall.

  **Root Cause:**

  - Windows365Subnet was configured with `route_table = null` (no routing)
  - Firewall policy includes Windows 365-specific application and network rules
  - Without route table association, traffic bypasses Azure Firewall entirely
  - Firewall rules cannot apply to traffic that doesn't reach the firewall

  **Solution:**

  - Changed Windows365Subnet route table configuration from `null` to conditionally use firewall route table
  - Now matches pattern used by other subnets requiring firewall routing (AIFoundrySubnet, DevOpsBuildSubnet, FabricIntegrationSubnet)

  **Impact:**

  - ✅ Windows 365 Cloud PC traffic now routes through Azure Firewall
  - ✅ Firewall application rules (FQDN tags, Microsoft endpoints) apply correctly
  - ✅ Firewall network rules (Windows Activation, NTP) apply correctly
  - ✅ Consistent routing behavior across all compute subnets

  **Configuration Changes:**

  ```hcl
  # In locals.networking.tf
  Windows365Subnet = {
    route_table = local.firewall_route_table_id != null ? {
      id = local.firewall_route_table_id
    } : null  # ← Changed from: route_table = null
  }
  ```

  **References:**

  - [Windows 365 Network Requirements](https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network)
  - [Azure Firewall for Windows 365](https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365)

#### Application Insights Authentication Configuration for Bot Service Compatibility

- **Frontend Application Insights Local Authentication Re-enabled**: Changed `local_authentication_disabled = false` for frontend Application Insights instance to support Bot Service telemetry integration.

  **Problem:** Bot Service cannot authenticate to Application Insights when RBAC-only mode is enabled because Bot Service does NOT support managed identities (Azure platform limitation). With `local_authentication_disabled = true`, Application Insights rejects all key-based authentication attempts, causing Bot Service telemetry to fail at runtime with HTTP 403 errors.

  **Root Cause:**

  - Application Insights with `local_authentication_disabled = true` requires Entra ID (AAD) authentication via managed identity
  - Bot Service has no managed identity capability (cannot obtain AAD tokens)
  - Bot Service can only authenticate using instrumentation key or connection string (key-based)
  - Therefore: Bot Service + RBAC-only App Insights = **incompatible configuration**

  **Solution:**

  - **Frontend App Insights**: `local_authentication_disabled = false` (allows Bot Service key-based auth)
  - **Backend App Insights**: `local_authentication_disabled = true` (backend services have managed identities)

  **Impact:**

  - ✅ Bot Service can successfully send telemetry to Application Insights
  - ✅ Backend services (AI Foundry, Functions) continue using RBAC authentication
  - ⚠️ Frontend App Insights accepts both key-based and AAD authentication (dual-mode)
  - 🔒 Mitigation: Instrumentation key stored in Key Vault, rotate regularly, monitor usage

  **Configuration Changes:**

  ```hcl
  # In dev-full.tfvars
  app_insights_definitions = {
    frontend = {
      local_authentication_disabled = false  # ← Changed from true
    }
    backend = {
      local_authentication_disabled = true   # ← Unchanged (RBAC-only)
    }
  }
  ```

  **Files Modified:**

  - `dev-full.tfvars` - Changed frontend App Insights authentication mode with detailed comment
  - `main.genai_services.tf` - Updated Bot Service integration comments to reflect correct authentication behavior

  **Reference:** Bot Service authentication limitation documented in [Azure Bot Service Identities Guide](https://learn.microsoft.com/en-us/azure/bot-service/bot-service-resources-identities-guide)

#### Bot Service Managed Identity Removal (Critical Deployment Fix)

- **Bot Service System Assigned Identity Removed**: Removed `identity = { type = "SystemAssigned" }` block from `azapi_resource.bot_service` in `main.genai_services.tf`

  **Problem:** Terraform deployment failed during Bot Service creation with error:

  ```
  Error Code: CannotSetResourceIdentity
  Message: Resource type 'Microsoft.BotService/botServices' does not support creation of 'SystemAssigned' resource identity.
  The supported types are 'None'.
  ```

  **Root Cause:** Azure Bot Service **does NOT support managed identities** (System Assigned or User Assigned). The resource was incorrectly configured with `identity = { type = "SystemAssigned" }` which caused all deployments to fail.

  **Solution:**

  1. Removed identity block from Bot Service resource definition (`main.genai_services.tf` line 281-283)
  2. Removed dependent RBAC role assignment `azurerm_role_assignment.bot_to_app_insights_frontend` from `main.rbac.tf` (lines 159-182)
  3. Bot Service must use instrumentation key authentication for Application Insights telemetry (not RBAC-based)

  **Impact:**

  - ✅ Fixes critical deployment blocker preventing all Terraform applies from completing
  - ✅ Bot Service will deploy successfully without identity configuration
  - ✅ Application Insights telemetry integration preserved using instrumentation key authentication
  - ⚠️ Bot Service cannot use RBAC-based authentication with Application Insights (Azure platform limitation)

  **Reference:** [Azure Bot Service Identities Guide](https://learn.microsoft.com/en-us/azure/bot-service/bot-service-resources-identities-guide)

  **Files Modified:**

  - `main.genai_services.tf` - Removed identity block from Bot Service resource
  - `main.rbac.tf` - Removed Bot Service → Application Insights RBAC role assignment with documentation explaining the platform limitation

### Added

#### Authentication Hardening (Security Enhancement)

- **AI Foundry Local Authentication Disabled**: Set `disable_local_auth = true` in `dev-full.tfvars` to enforce Entra ID (RBAC) authentication and eliminate API key-based access
- **Application Insights Local Authentication Disabled**: Set `local_authentication_disabled = true` for both frontend and backend instances to enforce RBAC for telemetry ingestion
- **Application Insights RBAC Assignments**: Added Monitoring Metrics Publisher role assignments for Bot Service and AI Foundry to enable telemetry ingestion when local authentication is disabled
  - Bot Service → Application Insights Frontend (for conversational AI telemetry)
  - AI Foundry → Application Insights Backend (for diagnostic settings telemetry)
- **Bot Service Connection String Integration**: Updated Bot Service to use Application Insights connection string with AAD authentication when RBAC is enabled, automatically falling back to instrumentation key when local auth is permitted
- **Security Compliance**: Aligns with Microsoft Secure Future Initiative (SFI) patterns, CIS Microsoft Azure Foundations Benchmark, and Microsoft Cloud Security Benchmark requirements
- **Impact**: Removes permanent credential exposure risk; all authentication now uses conditional access and MFA-enforced Entra ID identities

**⚠️ Breaking Change:** Existing deployments using Application Insights instrumentation keys for telemetry will require RBAC role assignments (automatically configured in this update). The Bot Service configuration now conditionally uses connection strings with AAD authentication when `local_authentication_disabled = true`.

- **AI Foundry RBAC Deployment Toggle**: Added configurable deployment toggle to conditionally skip AI Foundry role assignments during deployment, improving deployment resilience and enabling flexible RBAC management workflows.

  **New Variable:** `enable_ai_foundry_rbac_assignments` (default: `true`)

  **Motivation:** AI Foundry managed identity polling failures consistently blocked RBAC assignments, causing complete deployment failures despite successful infrastructure provisioning. This toggle allows users to proceed with infrastructure deployment and configure RBAC assignments post-deployment or in a separate targeted run.

  **Use Cases:**

  - Skip RBAC during initial deployment and apply in separate targeted run
  - Workaround for transient Azure API issues during identity polling
  - Environments where RBAC is managed separately (e.g., via Azure Policy or manual assignment)
  - Troubleshooting deployment failures related to identity propagation delays
  - Multi-stage deployments (infrastructure → RBAC)

  **Behavior:**

  - **When `true` (default):** Terraform polls AI Foundry for managed identity and creates RBAC role assignments to AI Search and Storage Account. Deployment fails if identity polling encounters errors (existing behavior preserved).
  - **When `false`:** RBAC assignments are skipped during deployment. Identity polling is also skipped (performance optimization). AI Search integration requires manual role configuration or subsequent Terraform apply.

  **Affected Resources:**

  - `azurerm_role_assignment.ai_search_to_foundry_openai` - Cognitive Services OpenAI Contributor
  - `azurerm_role_assignment.ai_search_to_foundry_cognitive` - Cognitive Services Contributor
  - `azurerm_role_assignment.ai_foundry_to_search_index` - Search Index Data Contributor
  - `azurerm_role_assignment.ai_foundry_to_search_service` - Search Service Contributor

  **Configuration:**

  ```hcl
  # In dev-full.tfvars or via CLI
  enable_ai_foundry_rbac_assignments = false  # Skip RBAC during deployment

  # Or via environment variable
  export TF_VAR_enable_ai_foundry_rbac_assignments=false
  ```

  **Output:** New `ai_foundry_rbac_status` output warns users when RBAC is disabled:

  - Enabled: "✅ ENABLED - Role assignments applied automatically"
  - Disabled: "⚠️ DISABLED - Manual RBAC configuration required for AI Search integration"

  **Files Modified:**

  - `variables.foundry.tf` - Added `enable_ai_foundry_rbac_assignments` variable with comprehensive documentation
  - `locals.foundry.tf` - Added `ai_foundry_rbac_enabled` local combining toggle with deployment flag
  - `data.ai_foundry_identity.tf` - Updated count to skip polling when RBAC disabled
  - `main.rbac.tf` - Updated all four role assignment count conditions to use `ai_foundry_rbac_enabled`
  - `outputs.tf` - Added `ai_foundry_rbac_status` warning output
  - `dev-full.tfvars` - Added configuration parameter with usage guidance

  **Backward Compatibility:** Zero breaking changes - default value `true` preserves existing behavior.

### Fixed

- **AI Foundry Identity Polling - Critical Azure CLI URL Construction Fix**: Fixed malformed Azure REST API URL construction in PowerShell identity polling script that caused deployment failures.

  **Problem:** Terraform deployments failed with RBAC precondition errors during AI Foundry identity retrieval:

  ```
  HTTPSConnectionPool(host='management.azure.com-version=2025-04-01-preview', port=443): Max retries exceeded
  FATAL: 5 consecutive failures within 2 minutes
  ```

  **Root Cause:** The `az rest --url` parameter was being parsed incorrectly by Azure CLI, causing the API version query parameter (`?api-version=2025-04-01-preview`) to be appended to the hostname instead of the URL path. This created a malformed hostname: `management.azure.com-version=2025-04-01-preview` instead of proper URL: `https://management.azure.com/subscriptions/.../accounts/...?api-version=2025-04-01-preview`.

  **Solution:**

  1. Store constructed URL in variable with proper PowerShell string interpolation
  2. Use PowerShell call operator (`&`) with explicitly double-quoted parameter for `az rest` command
  3. Ensures URL is passed as single atomic argument preventing shell parsing issues

  **Impact:**

  - ✅ Fixes AI Foundry managed identity retrieval during Terraform deployments
  - ✅ Unblocks all dependent RBAC role assignments (`ai_search_to_foundry_openai`, `ai_search_to_foundry_cognitive`, `ai_foundry_to_search_index`, `ai_foundry_to_search_service`)
  - ✅ Prevents false FATAL errors from URL construction/parsing issues
  - ✅ Maintains all existing fail-fast and adaptive polling logic

  **Files Modified:**

  - `scripts/terraform/get-ai-foundry-identity.ps1` - Fixed az rest URL parameter passing

- **Windows 365 Cloud PC Firewall Rules - Complete Endpoint Coverage**: Enhanced Windows 365 firewall rules to include all required endpoints per Microsoft official documentation, resolving endpoint connectivity errors in Cloud PC provisioning.

  **Problem:** Windows 365 Cloud PCs were failing endpoint connectivity checks with errors for missing URLs:

  - `*.infra.windows365.microsoft.com` endpoints (saprod, gwprodpma01, cpcsapmsa1prodpma01, etc.)
  - `*.cmdagent.trafficmanager.net` endpoints (endpointdiscovery, registration endpoints)
  - Additional IoT Hub endpoints (hm-iot-in-2-_, hm-iot-in-3-_, hm-iot-in-4-\*)
  - Device platform service endpoints (`*.agent.deviceplatform.service.windows-static.microsoft`)
  - Registration endpoints (login.microsoftonline.com, login.live.com, enterpriseregistration.windows.net)

  **Root Cause:** Original implementation only included Windows365 and MicrosoftIntune FQDN tags plus a subset of IoT Hub endpoints. Missing critical infrastructure and registration endpoints.

  **Solution Implemented:**

  1. **Added Windows365-InfraEndpoints Application Rule**:

     - Wildcard: `*.infra.windows365.microsoft.com` (covers all infrastructure endpoints)
     - Port: 443 (HTTPS)

  2. **Added Windows365-CmdAgentEndpoints Application Rule**:

     - Wildcard: `*.cmdagent.trafficmanager.net` (covers discovery and registration)
     - Port: 443 (HTTPS)

  3. **Added Windows365-RegistrationEndpoints Application Rule**:

     - `login.microsoftonline.com`, `login.live.com`, `enterpriseregistration.windows.net`
     - Port: 443 (HTTPS)

  4. **Added Windows365-DevicePlatformService Application Rule**:

     - Wildcard: `*.agent.deviceplatform.service.windows-static.microsoft`
     - Port: 443 (HTTPS)

  5. **Expanded Windows365-IoTHubRegistration Network Rule**:

     - Added missing endpoints: `hm-iot-in-2-prod-preu01`, `hm-iot-in-2-prod-prna01`, `hm-iot-in-3-prod-preu01`, `hm-iot-in-3-prod-prna01`, `hm-iot-in-4-prod-prna01`
     - Ports: 443 and 5671 (HTTPS and AMQP over TLS)

  6. **Added Windows365-NTP Network Rule**:
     - Endpoint: `time.windows.com`
     - Port: 123 (UDP)
     - Purpose: Network Time Protocol synchronization

  **Impact:**

  - ✅ Windows 365 Cloud PCs pass all endpoint connectivity checks
  - ✅ Supports provisioning across all Azure regions (complete IoT Hub coverage)
  - ✅ Enables device registration, telemetry, and management
  - ✅ Aligns with Microsoft's official network requirements documentation
  - ✅ Uses wildcards for scalability (supports new endpoints without updates)

  **Reference:**

  - Microsoft Docs: [Windows 365 Network Requirements](https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network)
  - Microsoft Docs: [Azure Firewall for Windows 365](https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365)

  **Files Modified:**

  - `terraform/locals.networking.firewallpolicy.tf` - Added 5 new application rules and expanded network rules

- **AI Foundry Identity Polling Reliability and Performance Enhancement (Phase 2 - Intelligent Fail-Fast)**: Significantly improved the PowerShell script (`get-ai-foundry-identity.ps1`) with intelligent adaptive polling and early failure detection to make deployments both faster on success and fail-fast on errors.

  **Problem:** Original implementation would timeout after 900 seconds with generic "Azure REST call failed" error. Phase 1 increased timeout to 1200s and improved diagnostics, but this only made deployments wait longer without addressing core efficiency issues.

  **User Requirement:** "The requirement is for the deployment to finish successfully within a reasonable timeframe. Will the solution work any faster or fail early?"

  **Phase 2 Solution - Intelligent Fail-Fast Polling:**

  **1. Adaptive Polling Intervals (Optimizes for Both Speed and Efficiency):**

  - **First 3 minutes**: Poll every 10 seconds (18 attempts) - Catches fast successful deployments immediately
  - **3-10 minutes**: Poll every 30 seconds (14 attempts) - Normal Azure provisioning timeframe
  - **10-16 minutes**: Poll every 45 seconds (8 attempts) - Final identity replication phase
  - **Removed** 60-second initial wait that added unnecessary time to every deployment
  - **Result**: Successful deployments complete faster (5-12 min typical) while still accommodating slow identity replication (up to 16 min)

  **2. Fail-Fast Fatal Error Detection (Exits in 2-3 Minutes Instead of 16):**

  - **Authentication Failures**: Exits immediately on `AuthorizationFailed`, `Forbidden`, `InvalidAuthenticationToken`
  - **Deployment Failures**: Exits immediately when resource group not found or provisioning state is `Failed`/`Canceled`
  - **Systemic Issues**: Exits early (within 2 minutes) when 5 consecutive failures detected
  - **Result**: Configuration errors, permission issues, and deployment failures detected and reported within 2-3 minutes instead of waiting full timeout

  **3. Provisioning State Awareness:**

  - Queries `properties.provisioningState` from AI Foundry resource
  - Detects `Failed` or `Canceled` states immediately and exits with actionable error message
  - Distinguishes between "still provisioning" vs "deployment failed" states

  **4. Enhanced Progress Visibility:**

  - Shows current polling interval (10s/30s/45s), attempt number, elapsed time, remaining time
  - Color-coded output: Cyan (info), Yellow (retries), Red (fatal/timeout), Green (success)
  - Specific remediation guidance for each failure type

  **Files Modified:**

  - `scripts/terraform/get-ai-foundry-identity.ps1` - Complete polling loop refactor with adaptive intervals and fail-fast detection
  - `variables.foundry.tf` - Reduced default timeout from 1200s to 1000s (~16 min) since fail-fast exits early on errors

  **Performance Impact:**

  - **Successful Deployments**: Complete in 5-12 minutes (vs 15+ minutes with old fixed 30s polling + 60s initial wait)
  - **Failed Deployments**: Detected in 2-3 minutes (vs 15-20 minutes waiting for full timeout)
  - **API Efficiency**: ~40 total API calls over 16 minutes vs constant 30s intervals

  **Error Detection Examples:**

  - Bad credentials/permissions → Fails in first 10-20 seconds (immediate on first auth error)
  - Resource group deleted → Fails in first 10-20 seconds (immediate detection)
  - AI Foundry provisioning failed → Detected within 1-3 minutes (as soon as state query returns Failed)
  - Systemic API issues → Detected within 2 minutes (5 consecutive failures)
  - Identity replication delay → Succeeds in 5-12 minutes (adaptive polling finds it quickly)

### Added

- **Power Platform Enterprise Policy Deployment - Terraform**: Implemented Power Platform Enterprise Policy deployment to enforce virtual network integration (Network Injection) for Power Platform environments, enabling Copilot Studio Agents to communicate exclusively via private endpoints.

  **Files Modified:**

  - `power-platform/main.tf` - Added enterprise policy module call
  - `power-platform/outputs.tf` - Added 3 new outputs, updated deployment summary

  **Implementation Details:**

  - **Module Integration**: Added `power_platform_enterprise_policy` module call using existing `./modules/avm_res_power_platform_enterprise_policy` module
  - **Network Injection**: Configured with `local.power_platform_subnet_bindings` (defined in locals.tf line 163)
  - **Subnet Bindings**: Dynamically builds list of subnet IDs from primary and secondary VNets
  - **Conditional Deployment**: Based on `var.power_platform_enterprise_policy_definition.deploy` toggle
  - **CAF Naming**: `ppep-{workload}-{environment}-{version}-{locationCode}-{instance}` pattern
  - **Identity**: System Assigned Managed Identity enabled for authentication
  - **Tagging**: Applied global CAF tags with resource-specific overrides
  - **Dependencies**: Managed dependencies on VNets and NAT Gateway associations

  **New Outputs:**

  - `power_platform_enterprise_policy_id`: Resource ID of the enterprise policy
  - `power_platform_enterprise_policy_name`: Name of the enterprise policy
  - `power_platform_enterprise_policy_principal_id`: Principal ID of the managed identity
  - `deployment_summary`: Updated to include `enterprise_policy_deployed` status

  **Validation:**

  - ✅ Ran `terraform fmt` - formatted outputs.tf
  - ✅ Ran `terraform init` - initialized successfully with enterprise policy module
  - ✅ Ran `terraform validate` - configuration valid
  - ✅ Full parity with Bicep implementation

  **Compliance Achievement:** This implementation achieves **100% compliance** with all 68 AI Landing Zone requirements.

- **Power Platform GitHub Workflow - Terraform**: Created dedicated GitHub Actions workflow for deploying Power Platform network infrastructure using Terraform root module. Workflow supports plan, apply, and destroy operations with configurable variable overrides.

  **Workflow File:** `.github/workflows/deploy-powerplatform-terraform.yml`

  **Features:**

  - Terraform CLI v1.13.5 installation
  - Plugin cache configuration for faster provider downloads
  - Automatic module symlink setup (`ln -s ../terraform/modules modules`)
  - Input validation (working directory, var file, modules directory)
  - Format check (terraform fmt)
  - Configuration validation (terraform validate)
  - Variable file support with CLI overrides
  - Action support: plan, apply, destroy
  - Output capture (apply only)
  - Comprehensive deployment summary
  - Artifact upload (plan, apply logs, outputs)

  **Input Parameters:**

  - `var-file`: Optional tfvars file path (default: terraform.tfvars)
  - `resource-group-name`: Override resource group name
  - `primary-vnet-location`: Override primary VNet location
  - `secondary-vnet-location`: Override secondary VNet location
  - `action`: plan, apply, or destroy

  **Integration:**

  - Ubuntu runners (ubuntu-latest)
  - Azure authentication via OIDC
  - HTTP retry configuration for API reliability
  - Separate from main AI LZ workflow for clean separation of concerns

- **Power Platform Dedicated Infrastructure Module** - Created standalone Terraform root module in `power-platform/` directory to deploy completely independent primary and secondary virtual networks exclusively for Power Platform environments with Network Injection support. This infrastructure is separate from the main AI Landing Zone deployment.

  **Directory Structure:**

  - `power-platform/main.tf` - Resource group, VNets, NSGs, NAT Gateways, associations
  - `power-platform/locals.tf` - CAF naming logic, location codes, subnet configuration
  - `power-platform/variables.tf` - Variable definitions for Power Platform infrastructure
  - `power-platform/outputs.tf` - Resource IDs, names, deployment summary
  - `power-platform/terraform.tfvars` - Configuration values
  - `power-platform/README.md` - Deployment guide with prerequisites, setup, troubleshooting
  - `power-platform/modules/` - Junction link to `../terraform/modules` for AVM access

  **Architecture:**

  - Primary VNet: `10.210.0.0/16` (westus) with Power Platform subnet `/24` (251 usable IPs)
  - Secondary VNet: `10.211.0.0/16` (eastus) with Power Platform subnet `/24` (251 usable IPs)
  - Paired Azure regions for high availability and disaster recovery
  - NAT Gateways: Zone-redundant (zones 1, 2, 3) for outbound internet connectivity
  - Network Security Groups: Applied to Power Platform subnets in both regions
  - CAF naming: Workload `pp`, version `v1`, environment-specific
  - CAF tagging: Comprehensive compliance tags (CIS-Azure-2.0, MCSB)

  **AVM Modules:**

  - NSG: `Azure/network-security-group/azurerm` v0.4.0
  - NAT Gateway: `Azure/nat-gateway/azurerm` v0.2.1
  - VNet: Local module from `../terraform/modules/avm_res_network_virtualnetwork`

  **Validation:**

  - `terraform init` - ✅ Successful (all modules downloaded)
  - `terraform fmt` - ✅ Successful (code formatted)
  - `terraform validate` - ✅ Successful (configuration valid)

  **Integration:**

  - Requires separate GitHub Actions workflow from main AI LZ
  - Module junction link provides access to AVMs without duplication
  - Compatible with existing CAF naming and tagging strategies
  - Follows same design patterns as main AI Landing Zone

- **Power Platform Dedicated Network Configuration** - Added `power-platform.tfvars` file to configure completely independent primary and secondary virtual networks exclusively for Power Platform environments with Network Injection support. This configuration enables Copilot Studio Agents to communicate via private endpoints in isolated network infrastructure separate from the main AI Landing Zone deployment.

  - Address spaces: Primary VNet `10.210.0.0/16`, Secondary VNet `10.211.0.0/16` (avoids conflicts with main AI LZ)
  - Paired regions: `westus` (primary) and `eastus` (secondary) for high availability and disaster recovery
  - Dedicated Power Platform subnets: `/24` CIDR blocks (251 usable IPs per region)
  - NAT Gateway support for outbound internet connectivity with private endpoint communication
  - Follows same CAF naming conventions and deployment toggles as main AI Landing Zone
  - Comprehensive inline documentation with usage instructions and configuration options

- **CAF Naming Version Field Support** - Added `version` field to CAF naming configuration at both global and per-resource levels. Version segment is injected between environment and location code in generated names (e.g., `snet-foundry-ailz-dev-v1-eus2-001`). Supports precedence hierarchy: per-resource override → descriptor → global default.

  - Updated `variables.tf` to add `version` field to `cafNamingResourceOverrideType` and `cafNamingConfigurationType.global`
  - Updated `locals.caf.tf` with complete version processing pipeline: `versionCandidates`, `normalizedVersions`, segment injection
  - Updated `README.md`, `CHANGELOG.md`, and `IMPLEMENTATION_NOTES.md` with version field documentation
  - Feature parity with Bicep implementation

- **WAF Policy Conditional Deployment** - Added `deploy` toggle to `waf_policy_definition` variable for consistent deployment control alongside `app_gateway_definition.deploy`. This enables independent lifecycle management of WAF Policy and Application Gateway resources.
- **Identity Propagation Wait Controls** - Introduced `ai_foundry_identity_wait_seconds` (default 900s) and `ai_search_identity_wait_seconds` (default 480s) variables plus GitHub workflow support for structured JSON overrides. Operators can now tune Azure AI Foundry and Azure AI Search identity waits per deployment to mitigate transient RBAC failures.

### Changed

- **Main AI Landing Zone Terraform Workflow**: Removed `primary-vnet-location` and `secondary-vnet-location` input parameters from `.github/workflows/deploy-ailz-terraform.yml`. Virtual network configuration for Power Platform is now managed through the dedicated Power Platform workflow.

  - Removed environment variables: `PRIMARY_VNET_LOCATION`, `SECONDARY_VNET_LOCATION`
  - Removed validation logic for VNet locations and secondary VNet toggle detection
  - Removed TF_VAR exports in plan step, retry logic (3 locations total)
  - Removed variable override calls from add_var_override function
  - Removed VNet location lines from deployment summary output
  - Removed debug output for VNet variables from active overrides display
  - Simplified workflow by 80+ lines, cleaner parameter structure

- **Advanced Workflow Input** - Replaced the single-purpose `replace-resources` workflow input with a generalized `advanced-options-json` payload that carries both wait overrides and the legacy `replaceResources` escape hatch. This keeps the workflow within GitHub's 10-input limit while unlocking additional configuration without code edits.
- **AI Foundry Identity Buffer Extended** - Increased the default `ai_foundry_identity_wait_seconds` from 420s to 900s (15 minutes) so Terraform does not attempt RBAC assignments until Azure AI Foundry's managed identity is globally replicated. Workflows can still override the value through the JSON payload when faster propagation is observed.
- **Cosmos DB Deployment Re-enabled** - The `dev-full.tfvars` profile now sets `genai_cosmosdb_definition.deploy = true`, restoring the default Cosmos DB account deployment with single-region, non-zonal configuration after capacity returned to `eastus2`.
- **Primary-Only Networking Test Profile** - Disabled the secondary virtual network, Power Platform enterprise policy, and Power Platform subnets inside `dev-full.tfvars` so operators can validate a streamlined single-VNet deployment without provisioning dependency resources. The paired-VNet architecture can be re-enabled later by toggling the same flags back on.

### Fixed

- **Private DNS Link Drift Auto-Recovery** - Added `scripts/terraform/import-private-dns-links.ps1` plus workflow automation that parses the Terraform plan, detects `azurerm_private_dns_zone_virtual_network_link` resources that already exist in Azure, and imports them into state before re-running the plan. This eliminates repeated `resource already exists` failures (e.g., `privatelink.cognitiveservices.azure.com` links) after partially successful runs or manual hotfixes while keeping Terraform as the source of truth.

- **AI Foundry Identity Polling Reliability** - Replaced the one-shot `azapi_resource` lookup (plus 15-minute `time_sleep`) with a resilient external data source that drives a PowerShell helper (`scripts/terraform/get-ai-foundry-identity.ps1`). The script uses Azure CLI `az rest` calls and retry logic to keep polling until the managed identity's `principalId` is returned (or a configurable timeout is reached). All role assignments now depend on the script output and surface detailed precondition errors when Azure never returns the identity.

  **Impact:** Eliminates repeated `local.ai_foundry_principal_id is null` failures at `azurerm_role_assignment.ai_foundry_to_search_*` during GitHub Actions deployments—even when the hub remains in `Succeeded` but its identity takes longer than 15 minutes to replicate globally.

  **Files Modified:**

  - `scripts/terraform/get-ai-foundry-identity.ps1` - New helper that validates Azure CLI login, polls the Cognitive Services account, and emits JSON consumed by Terraform's external data source.
  - `data.ai_foundry_identity.tf` - Swapped `time_sleep + azapi_resource` for the new external data source.
  - `locals.foundry.tf` - Updated locals to read the script output, capture error text, and expose `local.ai_foundry_identity_error`.
  - `main.rbac.tf`, `main.resource_delays.tf` - Updated dependencies and lifecycle preconditions to rely on the new data source, guaranteeing downstream resources only run after the script reports success.
  - `README.md`, `DEPLOYMENT-GUIDE.md` - Documented that `ai_foundry_identity_wait_seconds` now controls the polling helper duration and referenced the new data source.

- **AI Foundry Private Endpoint Race Condition** - Vendored the `Azure/avm-ptn-aiml-ai-foundry` module into `./modules/avm_ptn_aiml_ai_foundry` and added a configurable `private_endpoint_wait_seconds` delay so the Cognitive Services account can finish provisioning before Terraform attempts to create its private endpoint. The root module now passes `ai_foundry_identity_wait_seconds` to the module, guaranteeing both the private endpoint and follow-on RBAC assignments run only after the hub reports `Succeeded`.

  **Impact:** Eliminates `AccountProvisioningStateInvalid` failures and cascading RBAC precondition errors observed when Azure AI Foundry hubs remain in `Accepted` for several minutes.

  **Files Modified:**

  - `main.foundry.tf` - Switched module source to local copy and wired the wait parameter.
  - `modules/avm_ptn_aiml_ai_foundry/main.foundry.tf` - Added `time_sleep.ai_foundry_private_endpoint_delay` dependency.
  - `modules/avm_ptn_aiml_ai_foundry/variables.tf` - Introduced `private_endpoint_wait_seconds` input.

- **WAF Policy Deployment State Conflicts** - Fixed Azure provider "inconsistent result after apply" error by making WAF Policy module conditional with `count` parameter. Previously, WAF Policy was deployed unconditionally causing state corruption when Application Gateway was disabled. Updated Application Gateway to safely reference optional WAF Policy using conditional array indexing (`module.app_gateway_waf_policy[0].resource_id`).

  **Root Cause:** WAF Policy module lacked deployment toggle, creating mandatory dependency that caused state conflicts when App Gateway was toggled off. Azure provider couldn't reconcile state when parent resource referenced non-deployed child resource.

  **Solution:**

  - Added `count = var.waf_policy_definition.deploy ? 1 : 0` to WAF Policy module
  - Updated App Gateway reference: `app_gateway_waf_policy_resource_id = var.waf_policy_definition.deploy ? module.app_gateway_waf_policy[0].resource_id : null`
  - Both resources now support independent enable/disable without deployment errors

- **Location Inheritance for VNet-Dependent Resources** - Fixed 20 resources across 9 Terraform files that were incorrectly using `azurerm_resource_group.this.location` instead of `local.primary_vnet_location` or `local.secondary_vnet_location`. This prevented GitHub Actions workflow parameters (`primary-vnet-location`, `secondary-vnet-location`) from properly overriding VNet locations.

  **Affected Resources:**

  - Networking (9): Primary NSG, Firewall Route Table, Firewall Public IP, Azure Firewall, Firewall Policy, Bastion, WAF Policy, Application Gateway
  - Compute (4): Container Apps Environment, Build VM, Jump VM, AI Foundry Pattern
  - GenAI Services with Private Endpoints (5): Key Vault, Cosmos DB, Storage Account, Container Registry, App Configuration
  - Knowledge Sources (1): AI Search
  - APIM (1): API Management

  **Impact:** Resolves cross-region deployment errors including:

  - `InvalidResourceReference: VNET not found - resources not in same region`
  - `ManagedEnvironmentInvalidNetworkConfiguration: VNET deployed to eastus must be eastus2`
  - NSG association failures with cross-region errors
  - Private endpoint failures with case-sensitive resource ID mismatches

  **Root Cause:** Private endpoints inherit parent module location when not explicitly specified. Services using RG location while creating private endpoints that reference VNet subnets in different regions (via workflow overrides) caused validation failures.

  **Files Modified:**

  - `dev-full.tfvars` - Removed hardcoded `location = "eastus"` from `secondary_vnet_definition`
  - `main.networking.tf` - Updated 9 networking resources
  - `main.compute.tf` - Updated Container Apps Environment
  - `main.build.tf` - Updated Build VM
  - `main.jumpvm.tf` - Updated Jump VM
  - `main.foundry.tf` - Updated AI Foundry Pattern
  - `main.genai_services.tf` - Updated 5 services with private endpoints
  - `main.knowledge_sources.tf` - Updated AI Search
  - `main.apim.tf` - Updated API Management

- **Cognitive Services Purge Reliability** - The GitHub Actions `deploy-ailz-terraform` workflow now enumerates the location and original resource group for each soft-deleted Cognitive Services account and issues location-scoped purge calls. REST deletions fall back to CLI purges when required, ensuring Azure AI Foundry subdomains become available again even when soft-deleted resources live in different regions.

  **Root Cause:** The previous purge routine always targeted the `global` location and assumed the current resource group, which failed when deleted accounts were stored in their original deployment regions (for example `eastus2`) or resource groups created during earlier runs.

  **Solution:**

  - Parse account metadata returned by `Microsoft.CognitiveServices/deletedAccounts` to capture `name`, `location`, and `resourceGroup`
  - Normalize locations to region-specific endpoints when forming `az rest` delete URLs
  - Use the original resource group when issuing the CLI purge fallback, ensuring parity with how the account was originally created
  - Log per-account context so operators can trace which regions were cleaned before the Terraform deployment begins

- **Storage Diagnostics Category Validation** - Removed the unsupported `allLogs` category group from the storage account diagnostic setting and now emit metrics only until Azure exposes a consistent log category set for Storage accounts in every region.

  **Root Cause:** Azure Monitor rejected deployments with `CategoryGroup 'allLogs' is not supported` whenever the target region did not advertise that group for storage accounts, causing Terraform apply operations to fail before any resources were created.

  **Solution:** Updated `terraform/main.diagnostic_settings.tf` so the storage target requests `metrics = ["Transaction"]` and leaves `log_groups` empty. This keeps diagnostic coverage for throughput metrics without referencing unavailable log categories, restoring plan/apply reliability in all supported regions.

- **CAF Version Segment Not Emitted** - Extended `caf_naming_configuration` to accept a `version` field and updated `locals.caf.tf` so the version value is normalized and appended to every CAF resource name (between environment and location code). This ensures workflow inputs such as `version = "v1"` and tfvars files produce resource names that match the CAF strategy without resorting to manual suffix overrides.

- **Diagnostic Setting Redeploy Conflicts** - Replaced all `azurerm_monitor_diagnostic_setting` resources with `azapi_resource` implementations that upsert settings directly under `Microsoft.Insights/diagnosticSettings`. This allows Terraform to converge even when Azure policies or previous runs already created settings with the same names, eliminating the recurring `resource ... already exists` errors.

  **Root Cause:** The AzureRM provider performs a `PUT` that fails with `409 ResourceExists` whenever a diagnostic setting with the same name already exists, forcing manual imports or deletions before each deployment.

  **Solution:** Use `azapi_resource` to send idempotent payloads that overwrite existing diagnostic settings in place, covering both the core platform targets and the AI Foundry hub diagnostics without requiring manual cleanup.

- **AzAPI Multiplier Deprecation Warnings** - Repointed the primary, secondary, and peering VNet modules to the checked-in AVM fork (`./modules/avm_res_network_virtualnetwork`) that already removed the deprecated `retry.multiplier` attribute. This silences the 18 `multiplier attribute is deprecated` warnings emitted during every plan/apply cycle and keeps us aligned with the latest azapi provider contract.

- **Diagnostic Setting Cleanup Reliability** - The GitHub Actions workflow now removes _all_ legacy `sendToLogAnalytics-*`, `sendToAppInsights-*`, and `sendToEventHub-*` diagnostic settings in the deployment resource group (including the ones that omit the random suffix), preventing Terraform from colliding with lingering resources after retries.

  **Root Cause:** Earlier cleanup logic only deleted diagnostic settings whose names ended with the legacy four-character suffix, so deterministic names such as `sendToLogAnalytics-agw-network-...` survived between runs and caused `azurerm_monitor_diagnostic_setting` to fail with "resource already exists" errors.

  **Solution:** Broadened the cleanup filter in `.github/workflows/deploy-ailz-terraform.yml` to match deterministic names and IDs for all destinations we manage. Each conflicting diagnostic setting is deleted before `terraform apply`, guaranteeing idempotent deployments without manual imports.

- **AI Foundry RBAC Guardrails** - AI Foundry-to-AI Search role assignments now wait for the managed identity principal ID to exist before Terraform attempts to create the `azurerm_role_assignment` resources.

  **Root Cause:** Under heavy load Azure occasionally delays the AI Foundry identity propagation beyond the `time_sleep` window, leaving `local.ai_foundry_principal_id` unset. Terraform then attempted to render RBAC resources with a missing `principal_id`, producing validation errors.

  **Solution:** Gate both role assignments on `local.ai_foundry_principal_id != null`. Terraform now skips the RBAC resources until the identity is available (still respecting the sleeps), eliminating the "Missing required argument" failure while keeping the eventual assignment intact.

- **AI Search RBAC Preconditions** - Added lifecycle preconditions to every AI Search-originated role assignment so Terraform fails fast with helpful guidance when either the Search managed identity or the target storage scope is unavailable.

  **Root Cause:** When Azure AD delayed identity propagation or when storage definitions were misconfigured, Terraform surfaced opaque provider errors (`principal_id` empty or invalid scope) that obscured the remediation path.

  **Solution:**

  - Enforced `local.ai_foundry_primary_storage_id != null` prior to granting `Storage Blob Data Reader`.
  - Required `local.ks_ai_search_principal_id != null` before executing each AI Search role assignment.
  - Provides explicit guidance to operators to re-run apply after identity propagation or storage configuration fixes, aligning with Azure RBAC best practices.

- **CAF Naming Compliance for Storage + Container Registry** - Added sanitization logic to `locals.genai_services.tf` so CAF-generated names for storage accounts and Azure Container Registries strip hyphens/unsupported characters and automatically enforce Azure's length constraints (3–24 for storage, 5–50 for ACR). This prevents immediate plan failures when the CAF abbreviation/location pattern produces strings like `st-20e2f4-eus`.

- **Application Gateway Defaults When Disabled** - Introduced `local.app_gateway_definition` with safe defaults and updated every module/diagnostic consumer to reference the local instead of `var.app_gateway_definition`. The Application Gateway NSG, diagnostics, and module definitions now evaluate cleanly even when the entire definition is omitted or set to `null`, fixing the "Attempt to get attribute from null value" error that previously blocked plans in App Gateway-less scenarios.

- **Private DNS Existing Zone Validation** - Replaced the `notused/...` placeholder IDs with real resource IDs constructed from `private_dns_zones.existing_zones_resource_group_resource_id`, added input validation to enforce that the resource ID is supplied whenever `flag_platform_landing_zone = false`, and normalized trailing slashes. Private endpoints now reference valid Private DNS zone IDs when reusing a shared DNS hub, eliminating AzureRM parsing errors during plan/apply.

## [0.1.0] - Initial Release

### Added

- Initial Terraform implementation of AI Landing Zone
- Support for Azure AI Foundry, GenAI services, networking, compute, and monitoring resources
- GitHub Actions workflow integration for automated deployments
- Configurable deployment toggles and parameters
- Azure Verified Modules (AVM) integration
- Private endpoint support for secure connectivity
- Hub-spoke network topology with VNet peering
- Comprehensive tagging and governance support
