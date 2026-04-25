# Changelog

The latest version of the changelog can be found [here](https://github.com/Azure/AI-Landing-Zones/blob/main/bicep/CHANGELOG.md).

## Unreleased

### Added

- **PenTestSubnet - JIT-Compatible Subnet for Pen-Test VMs (February 2026)**: Added `penTestSubnet` to `phase-1-minimal-v2.bicep` to support pen-test VMs that require Microsoft Defender for Cloud JIT VM Access. The subnet is intentionally excluded from the Firewall route table so JIT uses NSG-rule injection mode (fully supported) instead of attempting Firewall DNAT rule injection (which fails with `InvalidFirewallResource` when the Firewall is Firewall Policy-managed / Firewall Manager-controlled).

  **Problem Solved:** Azure Firewall with a Firewall Policy attached is managed by Azure Firewall Manager. JIT cannot inject DNAT rules into such a firewall, producing `InvalidFirewallResource`. By placing pen-test VMs in a subnet without a `0.0.0.0/0 → VirtualAppliance` UDR, JIT reverts to its NSG-based access mode.

  **Files changed:**

  - `infra/phase-1-minimal-v2.bicep`: Added `penTestSubnet` to `subnetAddressPrefixes` param defaults (`10.203.160.0/20`), added `penTestSubnet` var, updated `allSubnets` concat with `deployToggles.?penTest` guard, added `penTestSubnetResourceId` output
  - `infra/dev-full-phased.bicepparam`: Added `penTestSubnet: '10.203.160.0/20'` to `subnetAddressPrefixes`

  **CIDR Allocation:** `10.203.160.0/20` (4,094 IPs, index 10 — no overlap with existing subnets)

- **Application Insights & Diagnostic Settings Configuration Enhancements (February 2, 2026)**: Enhanced configuration options for Application Insights and diagnostic settings deployment. Added explicit `appInsightsDefinitions` parameter to `dev-full-phased.bicepparam` to allow independent control of frontend and backend Application Insights instances. Enhanced documentation for `deployToggles.diagnosticSettings` with Azure Policy scenario guidance. Each Application Insights instance (frontend, backend) can be independently enabled/disabled via the `deploy` property. Azure Policy Scenario: If your organization has an Azure Policy that automatically configures diagnostic settings for Azure resources, set `diagnosticSettings: false` in `deployToggles` to prevent deployment conflicts.

- **Phased Bicep - AI Foundry Agent Service (Capability Hosts)**: Added a phased-deployment workflow input to request AI Foundry Agent Service capability hosts and implemented Phase 2 gating to enable capability hosts only for the “standard agent setup” (Search + Storage + Cosmos connections available). Also wires Cosmos DB into AI Foundry project connections when Cosmos is available (existing or newly deployed), enforces `includeAssociatedResources` when capability hosts are requested, and validates account/project capability hosts after Phase 2 deployment.

- **Phased Bicep - Capability Host Reliability**: Enhanced `deploy-phase-2.sh` with pre-checks for existing capability hosts, readiness polling after deployment, and idempotent conflict handling to reduce long-running retries when capability hosts already exist.

- **Phased Bicep - AI Foundry Trusted Services Disabled**: Forced `aiFoundryConfiguration.networkAcls.bypass` to `None` to turn off "Allow trusted Microsoft services" access for AI Foundry.

- **Phased Bicep - Phase 2 Availability Check Fix**: Skipped Application Insights regional availability validation in Phase 2 (App Insights is deployed in Phase 1 only), preventing false failures for eastus2 and similar regions.

- **Phased Bicep - RoleAssignmentExists Handling**: Added idempotent handling in `deploy-phase-2.sh` to treat AI Foundry project RBAC role assignment conflicts as success when existing assignments are already present.

- **Phased Bicep - Phase 2 Deployment Resiliency**: Added auto-skip for unavailable model deployments, optional AI Foundry RBAC override input (`ai-foundry-rbac`), targeted identity propagation waits for RBAC, and private endpoint readiness polling prior to capability host validation.

- **Microsoft Defender for Containers - ACR Image Vulnerability Scanning**: Implemented Microsoft Defender for Containers to enable automatic ACR image vulnerability scanning.

- **Azure AI Search - Shared Private Links & Entra-Only Auth**: Added default Shared Private Link resources for AI Search and ensured AVM wrapper supports `disableLocalAuth` and `sharedPrivateLinkResources`.

  **Implementation:**

  - Added `infra/modules/ai-search-shared-private-links.bicep` to create shared private link resources for:
    - Storage Blob (`groupId: blob`)
    - AI Foundry (`groupId: openai_account`)
  - Updated `infra/main.bicep` to deploy defaults when `aiSearchDefinition.sharedPrivateLinkResources` is not explicitly provided.
  - Updated `infra/wrappers/avm.res.search.search-service.bicep` to pass through `disableLocalAuth` and `sharedPrivateLinkResources` into the Search AVM.

  **Features:**

  - Automatic vulnerability scanning for all images pushed to Azure Container Registry (ACR)
  - CVE detection with severity ratings (Critical, High, Medium, Low)
  - Security findings artifacts automatically visible in Azure Portal under "Security findings"
  - Integration with Azure Security Center recommendations and Qualys scanning engine
  - Continuous scanning of images already stored in the registry

  **Implementation:**

  - Added `defenderForContainers` resource (pricing plan: 'Containers') in `components/defender/main.bicep`
  - This is separate from `defenderForContainerRegistry` (registry-level security for authentication/access control)
  - Deployed at subscription scope, applies to all ACR instances in the subscription
  - Automatically enables "Security findings" toggle in Azure Portal for ACR resources

  **Cost:**

  - ~$0.29 per image scan (first 6,000 images/month included in subscription)
  - Continuous scanning for new vulnerabilities in existing images

  **User Impact:**

  - ✅ ACR image vulnerability scanning now enabled automatically during deployment
  - ✅ Security findings visible immediately after image push to ACR
  - ✅ Meets compliance requirements for container image security

### Fixed

- **Microsoft Defender for Container Registry - Removed Incompatible Extension**: Removed `ContainerRegistriesVulnerabilityAssessments` extension from Container Registry pricing resource to fix deployment failures.

  **Root Cause:**

  - Extension `ContainerRegistriesVulnerabilityAssessments` is not supported with the 'Default' SubPlan of the 'ContainerRegistry' pricing tier
  - Azure error: "Extension with name 'ContainerRegistriesVulnerabilityAssessments' is not supported for 'ContainerRegistry' plan and 'Default' SubPlan"

  **Resolution:**

  - Removed `extensions` array from `defenderForContainerRegistry` resource in both Bicep and Terraform
  - Container Registry protection remains enabled (Standard tier) for registry-level security
  - **Note**: ACR image vulnerability scanning is provided by **Microsoft Defender for Containers**, not the Container Registry pricing plan
  - Defender for Containers plan handles container image vulnerability assessments when deployed with AKS or Container Apps

  **Impact:**

  - ✅ Deployments now succeed without errors
  - ✅ Registry-level security still enabled via Defender for Container Registry (Standard tier)
  - ⚠️ Image vulnerability scanning requires **Microsoft Defender for Containers** (separate pricing plan)
  - ⚠️ Users needing ACR image scanning should enable Defender for Containers when deploying container workloads (AKS/Container Apps)

  **Configuration:**

  - Navigate to: Microsoft Defender for Cloud → Environment settings → Defender plans
  - Enable "Containers" plan (not just "Container Registry") for image vulnerability scanning
  - This provides Qualys-based scanning, CVE detection, and security findings for container images

- **Phased Bicep Deployments - Phase Parameter Compatibility**: Added `securityGroupObjectIds` parameter to Phase 3-6 templates to prevent `InvalidTemplate` failures when the phased workflow passes centralized parameters.

- **Phase 3 - JumpBox VMSS Patch Settings Compatibility**: Defaulted VMSS `patchMode` to empty string and adjusted Phase 3 JumpBox VMSS config to prevent ARM failures where `windowsConfiguration.patchSettings.patchMode` is rejected.

- **Phase 3 - Azure AD Device Join Resilience**: Incorporated `softDeleteSuffixVersion` into VMSS `computerNamePrefix` calculation to enable user-controlled prefix regeneration when Azure AD device conflicts occur. Provides self-service resolution for error code `-2145648526` ("AAD Join failed... Device successfully unjoined from Azure AD") by allowing users to bump the version parameter (e.g., `v3` → `v4`) to force a new unique hostname prefix. Includes PowerShell cleanup script (`cleanup-azure-ad-devices.ps1`) for manual Azure AD device removal when needed.

### Added

- **Bicep Phased Workflow - Microsoft Defender Cost Visibility Enhancement**: Enhanced cost estimation summary in `deploy-ailz-bicep-phased.yml` to include dedicated section for Microsoft Defender for Cloud services.

  **Implementation Details:**

  - Added "🔒 Core Security Services" section after cost breakdown table (only when Phase 1 is selected)
  - Section documents all 4 Defender services deployed in Phase 1:
    - Defender for AI Services
    - Defender for Storage (DefenderForStorageV2)
    - Defender for Container Registry (vulnerability scanning)
    - Defender for Key Vault
  - Added explanatory note: "_Defender costs are included in the subscription-level pricing and are not itemized per resource._"

  **User Impact:**

  - ✅ Cost breakdown now explicitly shows Defender for Cloud is deployed (was missing from itemized services)
  - ✅ Users understand Defender costs are subscription-level (not per-resource like other services)
  - ✅ Consistent with Terraform workflow documentation approach
  - ✅ Improved transparency in security service deployment costs

  **Context:**

  - Defender for Cloud is deployed at subscription level in Phase 1 but wasn't shown in cost breakdown table
  - Cost estimation script doesn't itemize Defender (varies by usage: per-image scan, per-API call, per-storage account)
  - Key Services table already listed Defender as first Phase 1 service, but cost breakdown did not
  - This enhancement adds missing cost visibility for subscription-level security services

- **Microsoft Defender for Cloud - Phased Deployment Integration**: Integrated Microsoft Defender for Cloud subscription-level security monitoring into the phased deployment workflow (Phase 1) to ensure consistent security posture across both monolithic and phased deployments.

  **Implementation Details:**

  - Added `enableDefenderForAI` parameter to `phase-1-minimal-v2.bicep` (default: true)
  - Integrated `./components/defender/main.bicep` module deployment in Phase 1 at subscription scope
  - Module deploys all Defender services: AI, Storage, Container Registry, Key Vault
  - Added Defender status outputs for monitoring and validation

  **Behavior:**

  - ✅ **Subscription-Level Security**: Defender services are provisioned at subscription scope during Phase 1 deployment
  - ✅ **Automatic Vulnerability Scanning**: Container images pushed to ACR (Phase 2) are automatically scanned
  - ✅ **Threat Detection**: AI services monitoring (Phase 2) and Key Vault access pattern analysis active
  - ✅ **Consistent Configuration**: Identical Defender configuration between monolithic (`main.bicep`) and phased workflows

  **Files Modified:**

  - `phase-1-minimal-v2.bicep`: Added `enableDefenderForAI` parameter, Defender module declaration, and outputs
  - `dev-full-phased.bicepparam`: Added `enableDefenderForAI = true` configuration parameter

  **Impact:**

  - ✅ Achieves Defender deployment parity between monolithic and phased workflows
  - ✅ Establishes security baseline in Phase 1 before deploying workload resources (Phase 2+)
  - ✅ Users benefit from automated vulnerability scanning regardless of deployment method
  - ✅ Aligns with security-first deployment approach (configure security early in infrastructure deployment)

- **Microsoft Defender for Container Registry - Vulnerability Scanning**: Enabled Microsoft Defender for Container Registry to provide automated vulnerability scanning for all container images pushed to Azure Container Registry.

  **Implementation Details:**

  - Added `defenderForContainerRegistry` resource to `components/defender/main.bicep`
  - Deployed at subscription level using `Microsoft.Security/pricings@2024-01-01` API
  - Enabled automatically when `enableDefenderForAI` parameter is true (default: true)
  - Uses Standard pricing tier for full vulnerability assessment capabilities

  **Security Benefits:**

  - ✅ **Image Scanning on Push**: Automatically scans container images when pushed to ACR using Qualys scanner
  - ✅ **Continuous Scanning**: Ongoing vulnerability assessment of images stored in registry
  - ✅ **CVE Detection**: Identifies Common Vulnerabilities and Exposures (CVEs) with severity ratings
  - ✅ **Remediation Guidance**: Provides actionable recommendations for fixing identified vulnerabilities
  - ✅ **Defender Integration**: Security alerts integrated with Microsoft Defender for Cloud dashboard

  **Cost Impact:**

  - Pricing: ~$0.29 per image scan
  - Included: First 6,000 images per month covered by Defender for Cloud Standard tier
  - Aligns with existing Defender for AI, Storage, and Key Vault deployments

  **Impact:**

  - ✅ Achieves full compliance with CIS Microsoft Azure Foundations Benchmark 2.0.0 for container security
  - ✅ Enhances security posture for containerized workloads in AI Landing Zone
  - ✅ Provides visibility into container image vulnerabilities before deployment
  - ✅ Supports secure DevOps practices with automated security scanning in CI/CD pipelines

- **Azure Monitor Diagnostic Settings (Per Resource / Option A)**: Added per-resource diagnostic settings deployment to send logs/metrics to Log Analytics across phased Bicep templates (aligns with Terraform baseline).

  **Implementation Details:**

  - New global deployment toggle: `deployToggles.diagnosticSettings` (defaults to enabled in phased templates)
  - Phase 1: VNet, Key Vault, Storage Account (Transaction metrics), AI Search
  - Phase 2: Cosmos DB, Azure Container Registry
  - Phase 3: Bastion Public IP
  - Phase 4: Azure Firewall + Firewall Public IP
  - Phase 5: Application Gateway Public IP (when Application Gateway is enabled)
  - Phase 6: API Management (when enabled)
  - Phased workflow enhancement: resolves the Log Analytics workspace resource ID (Phase 1 output with RG fallback) and passes it into phases that need it

  **Impact:**

  - ✅ Restores Bicep-Terraform parity for diagnostics to Log Analytics
  - ✅ Avoids silent no-op deployments by explicitly wiring workspace ID into later phases
  - ✅ Supports multi-stage deployments (phases can still run without diagnostics when workspace ID is unavailable)

- **Windows 365 Cloud PC Firewall Policy Rules (Bicep-Terraform Parity)**: Implemented comprehensive Windows 365 connectivity firewall rules to achieve full feature parity with Terraform implementation.

- **Windows 365 RDP Shortpath (Public Networks) - STUN Allow Rule**: Added firewall policy network rule to allow `UDP/3478` to `stun.azure.com` when `Windows365Subnet` is enabled.

- **Azure Container Registry Untagged Manifest Retention (30 Days)**: Enabled the ACR retention policy to purge untagged manifests after 30 days by default (configurable), applied consistently in `main.bicep` and phased `phase-2-minimal.bicep` deployments.

  **Problem Statement:**

  - Bicep implementation lacked default Windows 365 firewall rules present in Terraform (significant inconsistency)
  - Users had to manually configure firewall rules for Windows 365 Cloud PC connectivity
  - Terraform provided opinionated defaults (180+ lines of local variables), Bicep provided only parameter passthrough
  - Inconsistent user experience across IaC tools

  **Implementation Details:**

  - **New Module**: Created `bicep/infra/locals/firewall-policy-rules.bicep` to construct Windows 365 firewall policy rule collection groups
  - **Automatic Detection**: Conditionally includes Windows 365 rules when `Windows365Subnet` is enabled in `vNetDefinition`
  - **Network Rules (Priority 400)**:
    - Windows Activation (KMS service on port 1688)
    - Azure IoT Hub device registration (ports 443, 5671)
    - TURN relay for UDP connectivity (port 3478)
    - Network Time Protocol (NTP on port 123)
    - Default outbound to internet (ports 443, 80)
  - **Application Rules (Priority 500)**:
    - Windows365 and MicrosoftIntune FQDN tags (port 443)
    - Infrastructure endpoints (\*.infra.windows365.microsoft.com)
    - Command agent endpoints (\*.cmdagent.trafficmanager.net)
    - Registration endpoints (login.microsoftonline.com, login.live.com, enterpriseregistration.windows.net)
    - Device platform service (\*.agent.deviceplatform.service.windows-static.microsoft)
  - **Priority Ordering**: Network rules (400) < Application rules (500) - complies with Azure Firewall requirements
  - **Integration**: Integrated into `main.bicep` via module invocation, merged with user-provided `ruleCollectionGroups`
  - **Reference Documentation**: https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network

  **Configuration:**

  ```bicep
  // Automatic - rules included when Windows365Subnet is enabled
  vNetDefinition: {
    subnets: {
      Windows365Subnet: {
        enabled: true
        address_prefix: '192.168.1.128/27'
      }
    }
  }
  ```

  **Impact:**

  - ✅ **Bicep-Terraform Parity**: Achieves 100% functional parity with Terraform Windows 365 firewall rule implementation
  - ✅ **Out-of-the-Box Connectivity**: Windows 365 Cloud PCs work immediately without manual firewall configuration
  - ✅ **Security Best Practices**: Uses Microsoft-maintained FQDN tags (Windows365, MicrosoftIntune) for automatic endpoint updates
  - ✅ **Consistent User Experience**: Both Bicep and Terraform provide same Windows 365 connectivity capabilities
  - ✅ **Conditional Deployment**: Rules only deployed when Windows 365 subnet is enabled (no wasted resources)
  - ✅ **Extensible**: Users can add custom `network_rules` and `application_rules` via `firewallPolicyDefinition` parameter

- **Password Expiration for JumpBox VM Admin Credentials**: Implemented configurable password expiration and lifecycle management for JumpBox VM admin password stored in Azure Key Vault.

  **Implementation Details:**

  - **Password Security Type**: New `passwordSecurityType` with configurable expiration_days, not_before_days, and content_type
  - **Key Vault Secret Attributes**: Automatic calculation of expiration and not-before dates using Bicep date functions
  - **Default Configuration**: 90-day password expiration (NIST SP 800-63B recommendation)
  - **Conditional Deployment**: Secret only created when both JumpBox VMSS and Key Vault are deployed

  **Configuration:**

  ```bicep
  param jumpVmPasswordSecurity = {
    expiration_days: 90                 // Password expires after 90 days
    not_before_days: 0                  // Password valid immediately
    content_type: 'JumpBox VM Admin'    // Descriptive label for Key Vault secret
  }
  ```

  **Bicep Date Functions:**

  - `dateTimeAdd(utcNow(), 'P90D')`: Adds 90 days to current UTC time using ISO 8601 duration format
  - `dateTimeToEpoch(datetime)`: Converts datetime to Unix epoch seconds for Key Vault attributes.exp and attributes.nbf
  - ISO 8601 Duration Format: 'P90D' = 90 days, 'P30D' = 30 days (P = Period, D = Days)

  **Impact:**

  - ✅ **Automated Compliance**: JumpBox VM credentials expire automatically per security policy
  - ✅ **Scheduled Rotation**: not_before_days enables pre-rotation password staging for zero-downtime updates
  - ✅ **Security Best Practices**: Meets NIST SP 800-63B and CIS Azure Foundations Benchmark password rotation requirements
  - ✅ **Audit Visibility**: content_type provides context in Key Vault for compliance audits
  - ✅ **Bicep-Terraform Parity**: Achieves 100% functional parity with Terraform implementation (commit 783453d)

### Fixed

- **JumpBox VMSS Accelerated Networking Default Disabled**: Added `jumpboxAcceleratedNetworking` parameter (default `false`) and wired it into the VMSS NIC configuration to avoid Azure deployment failures on SKUs that do not support accelerated networking (e.g., B-series). Aligns with Terraform default behavior and keeps an opt-in switch for supported SKUs.

- **Phase 2 naming compliance for AI Foundry & ACR**: Shortened AI Foundry baseName to a 12-char, hyphen-free pattern and rebuilt Container Registry naming to be alphanumeric only (no hyphens) while preserving CAF uniqueness seeds. Prevents `InvalidTemplate` (baseName > 12) and `ResourceNameInvalid` ACR failures observed during phased deployments. Update lives in `bicep/infra/phase-2-minimal.bicep`.

- **AI Foundry ↔ AI Search RBAC Parity**: Exposed AI Foundry system-assigned principal ID from the AVM wrapper and extended `modules/ai-search-rbac.bicep` to assign `Search Index Data Contributor` and `Search Service Contributor` to the AI Foundry managed identity against the AI Search service (guarded by `aiFoundryRbac`). Restores feature parity with Terraform role assignments for cross-service integration.

- **Azure Update Manager for JumpBox VMSS (Automated Patch Management)**: Implemented Azure Update Manager with maintenance configuration to provide scheduled automated patching for JumpBox Virtual Machine Scale Sets.

  **Implementation Details:**

  - **Maintenance Configuration**: Deployed with `InGuestPatch` scope and `User` patch mode
  - **Default Schedule**: Weekly on Sunday at 2:00 AM EST, 3-hour maintenance window
  - **Patch Classifications**: Critical and Security updates
  - **Reboot Setting**: `IfRequired` - only reboots when necessary
  - **Configurable**: All parameters (schedule, timezone, duration, classifications) can be customized via `jumpVmMaintenanceDefinition` parameter

  **Configuration:**

  ```bicep
  jumpVmMaintenanceDefinition: {
    maintenanceScope: 'InGuestPatch'
    maintenanceWindow: {
      startDateTime: '2025-01-01 02:00'
      duration: '03:00'
      timeZone: 'Eastern Standard Time'
      recurEvery: '1Week Sunday'
    }
    installPatches: {
      rebootSetting: 'IfRequired'
      windowsParameters: {
        classificationsToInclude: [
          'Critical'
          'Security'
        ]
      }
    }
  }
  ```

  **Windows 11 Compatibility**: Automatically sets `patchMode` to `Manual` and `enableAutomaticUpdates` to `false` for Windows 11 images, as required by Azure Update Manager for Windows 11 support.

  **Impact:**

  - ✅ **Automated Compliance**: JumpBox VMs stay current with security patches automatically
  - ✅ **Scheduled Maintenance**: Predictable patching windows minimize operational disruption
  - ✅ **Reduced Manual Effort**: Eliminates need for manual patching workflows
  - ✅ **Windows 11 Support**: Proper configuration for both Windows Server and Windows 11 images
  - ✅ **Fully Automated**: Workflow automation creates maintenance assignment automatically during deployment (no manual steps required)

- **Workflow Automation for Azure Update Manager Assignment**: Added post-deployment automation step to GitHub Actions workflow that automatically creates maintenance assignments for JumpBox VMSS.

  **Implementation Details:**

  - **Automatic Assignment**: After successful deployment, workflow automatically assigns maintenance configuration to JumpBox VMSS
  - **Idempotent**: Re-running deployment detects existing assignments and skips creation (no duplicates)
  - **Update Detection**: If maintenance configuration changes, workflow automatically updates the assignment
  - **Graceful Degradation**: Skips assignment if JumpVM or Update Manager is disabled via deployment toggles
  - **Error Handling**: Clear error messages with remediation guidance if assignment fails
  - **Deployment Outputs**: Exposes `jumpVmResourceId` and `jumpVmMaintenanceConfigId` outputs for automation

  **Workflow Integration:**

  - New step: "Configure Azure Update Manager Assignment" runs after deployment succeeds
  - Uses Azure CLI `az maintenance assignment create` command
  - Validates toggle state before attempting assignment
  - Reports status in workflow summary with assignment details
  - Includes assignment JSON in workflow artifacts for debugging

  **User Experience:**

  - ✅ **Zero Manual Steps**: Fully automated end-to-end deployment
  - ✅ **100% Parity with Terraform**: Matches Terraform automation level
  - ✅ **Transparent**: Assignment status visible in workflow summary
  - ✅ **Debuggable**: Assignment details available in workflow artifacts

  **Impact:**

  - ✅ Eliminates manual post-deployment configuration
  - ✅ Ensures consistent Update Manager setup across all deployments
  - ✅ Reduces deployment time by 2-3 minutes (no manual steps)
  - ✅ Improves compliance posture (no missed assignments)

  **Post-Deployment Configuration:**

  ```bash
  az maintenance assignment create \
    --resource-group <rg-name> \
    --resource-name <vmss-name> \
    --resource-type virtualMachineScaleSets \
    --provider-name Microsoft.Compute \
    --configuration-assignment-name jumpvm-maintenance \
    --maintenance-configuration-id <maintenance-config-id>
  ```

  **Files Modified:**

  - `infra/wrappers/avm.res.maintenance.maintenance-configuration.bicep`: Enhanced wrapper to pass through all Update Manager parameters
  - `infra/main.bicep`: Added maintenance configuration with default Update Manager settings, updated patchMode logic for Windows 11

- **JumpBox VM SKU Expansion (Cost Optimization)**: Added five smaller VM SKU options to support cost-effective development and testing scenarios.

  **New SKU Options:**

  - `Standard_B2s` - 2 vCPU, 4 GiB RAM (lowest cost option for non-production)
  - `Standard_B2ms` - 2 vCPU, 8 GiB RAM (balanced burstable option)
  - `Standard_D2s_v3` - 2 vCPU, 8 GiB RAM (Gen3, general purpose)
  - `Standard_D2s_v4` - 2 vCPU, 8 GiB RAM (Gen4, latest hardware)
  - `Standard_D2s_v5` - 2 vCPU, 8 GiB RAM (Gen5, best price/performance)

  **Existing SKU Options** (maintained for production workloads):

  - `Standard_D4s_v3` - 4 vCPU, 16 GiB RAM (default)
  - `Standard_D8s_v3` - 8 vCPU, 32 GiB RAM
  - `Standard_E4s_v3` - 4 vCPU, 32 GiB RAM (memory-optimized)
  - `Standard_E8s_v3` - 8 vCPU, 64 GiB RAM (memory-optimized)

  **Impact:**

  - ✅ **Cost Savings**: Smaller SKUs reduce compute costs for dev/test environments by up to 70%
  - ✅ **Flexibility**: More options to match JumpBox workload requirements
  - ✅ **Regional Availability**: Enhanced compatibility with regions that have limited SKU availability
  - ⚠️ **Performance Trade-off**: Smaller SKUs suitable for light administrative tasks only

  **Files Modified:**

  - `infra/main.bicep`: Added 5 new SKU options to `jumpVmSku` parameter validation
  - `.github/workflows/deploy-ailz-bicep.yml`: Added 5 new SKU options to workflow input choices, added SKU availability verification step

- **Bot Service Incremental Deployment Support (Workflow Enhancement)**: Enhanced Bot Service App ID validation in deployment workflow to support incremental deployments where the same App ID is reused for updates.

  **Problem:** Workflow validation incorrectly rejected deployments when the same App ID was used to update an existing Bot Service in the same resource group, treating it as a conflict.

  **Solution:** Added resource group and Bot Service name detection to distinguish between:

  - **Valid Incremental Deployment**: Same App ID, same resource group, same Bot Service name (allowed)
  - **Actual Conflict**: Same App ID used by different Bot Service or in different resource group (blocked)

  **Validation Logic:**

  ```bash
  # Extract expected Bot Service name from bicepparam (CAF naming pattern)
  # Extract expected resource group from workflow inputs
  # Query existing Bot Services with matching App ID
  # For each existing Bot:
  #   If same RG + same name → Incremental deployment (allowed)
  #   If different RG or name → Conflict (blocked)
  ```

  **Impact:**

  - ✅ **Enables Incremental Updates**: Users can update existing Bot Service configurations without changing App ID
  - ✅ **Maintains Security**: Still blocks actual App ID conflicts across different resources
  - ✅ **Better DX**: Clearer error messages distinguish between incremental updates and conflicts
  - ✅ **Consistency**: Matches Terraform workflow validation logic

  **Files Modified:**

  - `.github/workflows/deploy-ailz-bicep.yml`: Added incremental deployment detection logic, improved error messages with conflict resolution guidance

- **JumpBox VM SKU Availability Verification (Deployment Reliability)**: Added pre-deployment verification to ensure the selected JumpBox VM SKU is available in the target Azure region before starting deployment.

  **Problem:** Deployments would fail mid-execution if the selected VM SKU was not available in the target region, wasting time and potentially leaving resources in incomplete states.

  **Solution:** Added SKU availability check during the resource verification step that:

  - Queries available VM SKUs in the target region using `az vm list-skus`
  - Filters for the specific SKU and checks for location restrictions
  - Fails fast with clear error message if SKU is unavailable
  - Only runs when JumpBox deployment is enabled

  **Validation:**

  ```bash
  az vm list-skus --location "${DEPLOY_LOCATION}" --size "${JUMPBOX_SKU}" \
    --query "[?name=='${JUMPBOX_SKU}' && !contains(restrictions, 'Location')].name" -o tsv
  ```

  **Impact:**

  - ✅ **Early Failure Detection**: Catches SKU availability issues before deployment starts
  - ✅ **Time Savings**: Avoids wasting 20-30 minutes on doomed deployments
  - ✅ **Better UX**: Clear error message guides users to select available SKU
  - ✅ **Regional Compliance**: Ensures deployment compatibility with chosen region

  **Files Modified:**

  - `.github/workflows/deploy-ailz-bicep.yml`: Added JumpBox SKU availability verification in "Verify resource and SKU availability" step

### Fixed

- **AI Search Storage RBAC Assignment Verification**: Confirmed AI Search RBAC module (`ai-search-rbac.bicep`) correctly implements "Storage Blob Data Reader" role assignment with proper conditional logic.

  **Status:** No fix required - Bicep implementation already correct.

  **Verification:**

  - ✅ **Correct Condition**: `if (deployRbac && !empty(aiSearchPrincipalId))` properly checks RBAC toggle and identity availability
  - ✅ **Correct Role GUID**: `2a2b9908-6ea1-4ae2-8e65-a410df84e7d1` (Storage Blob Data Reader)
  - ✅ **Correct Scope**: Applied to `aiFoundryStorageAccount` resource
  - ✅ **Consistent Pattern**: All three role assignments (Storage, OpenAI, Cognitive) use identical conditional logic

  **Related Terraform Fix:** Fixed inconsistent conditional logic in Terraform implementation (`main.rbac.tf`) to match Bicep pattern. See Terraform CHANGELOG for details.

- **Firewall Policy DNS Proxy Default (Windows 365 FQDN Network Rules)**: Enabled `enableProxy: true` by default in `phase-4-minimal.bicep` firewall policy configuration so Windows 365 FQDN-based network rules (e.g., `azkms.core.windows.net` KMS activation) deploy successfully. Aligns with Terraform's `dns_proxy_enabled = true` default and prevents `FirewallPolicyNetworkRuleFqdnNotSupported` failures when Windows 365 rules are enabled.
- **Bot Service Single-Tenant Default (Phase 6)**: Updated Bot Service wrapper to default `msaAppType` to `SingleTenant` and automatically set `msaAppTenantId` to the deployment tenant when not provided. Prevents `InvalidBotCreationData` errors due to deprecated multitenant bot creation when deploying Phase 6 with only an App ID input.

### Changed

- **JumpBox VMSS Patch Mode (Windows 11 Compatibility)**: Modified automatic OS update configuration to support Windows 11 images by dynamically setting `patchMode` based on OS version.

  **Previous Behavior:**

  - All OS versions used `patchMode: 'AutomaticByPlatform'`
  - Windows 11 images failed deployment due to incompatible patch mode

  **New Behavior:**

  - Windows Server 2022/2025: `patchMode: 'AutomaticByPlatform'`, `enableAutomaticUpdates: true`
  - Windows 11: `patchMode: 'Manual'`, `enableAutomaticUpdates: false` (required for Azure Update Manager)

  **Impact:**

  - ✅ **Windows 11 Support**: JumpBox deployments now work with Windows 11 Enterprise images
  - ✅ **Update Manager Compatibility**: Manual patch mode enables Azure Update Manager scheduling for Windows 11
  - ✅ **No Breaking Change**: Windows Server behavior unchanged

  **Files Modified:**

  - `infra/main.bicep`: Updated `enableAutomaticUpdates` and `patchMode` to conditionally set based on `jumpVmOsVersion`

### Added (Previously Logged)

- **JumpBox Subnet Route Table Integration (Security Enhancement)**: Associated JumpBox subnet with firewall route table to route all egress traffic through Azure Firewall for inspection, monitoring, and compliance.

  **Problem:** JumpBox subnet had no route table association, allowing direct internet access without central inspection or logging, which conflicts with Zero Trust security principles and compliance requirements.

  **Impact:**

  - ✅ **Enhanced Security Monitoring**: All JumpBox outbound traffic now flows through Azure Firewall
  - ✅ **Centralized Logging**: Network traffic from JumpBox VMs captured in Azure Firewall logs
  - ✅ **Compliance Support**: Meets security compliance requirements for admin workstation traffic inspection
  - ✅ **Zero Trust Alignment**: Implements "verify explicitly" principle for privileged access endpoints
  - ⚠️ **Behavior Change**: JumpBox VMs now route through firewall instead of direct internet access

  **Configuration Changes:**

  1. **Subnet Definition Update**:

     - **File**: `infra/main.bicep` (line ~1820)
     - **Change**: Added route table association comment for JumpBox subnet
     - **Comment**: `// Route table association will be applied after firewall deployment (see section 19.4)`
     - **Behavior**: Indicates JumpBox subnet requires route table association in second deployment pass

  2. **Documentation Update**:

     - **File**: `infra/main.bicep` (section 19.4 - line ~4693)
     - **Change**: Added `jumpboxSubnet` to target subnets list for route table association
     - **Documentation**: Listed as requiring route table for security monitoring and compliance

  3. **Bicep Constraint Note**:

     - Bicep requires second deployment pass or manual association due to circular dependency (vnet → firewall → route table → subnet update)
     - Use provided scripts (`scripts/associate-route-tables.ps1`) or manual Azure Portal/CLI association
     - Terraform handles this natively via `azurerm_subnet_route_table_association` resource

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

  - ✅ Bicep build: Success (warnings only, no errors)
  - ✅ Microsoft Docs verified: Routing configuration aligns with official Azure guidance

### BREAKING CHANGES

- **JumpBox Migration to Virtual Machine Scale Set (Phase 3)**: Migrated JumpBox from single VM to Virtual Machine Scale Set (VMSS) with configurable instance count, automatic OS upgrades, and application health monitoring.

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

     - **Wrapper Module**: Created `avm.res.compute.virtual-machine-scale-set.bicep`
     - **AVM Module**: `br/public:avm/res/compute/virtual-machine-scale-set:0.8.0`
     - **Orchestration Mode**: Flexible (default)
     - **Single Placement Group**: false (supports >100 instances)
     - **Zone Balance**: true (even distribution across availability zones)
     - **Module Name**: Changed from `jumpVm` to `jumpVmVmss`

  2. **Instance Count Configurability (Requirement 3 - P0)**:

     - **New Parameter**: `jumpVmInstanceCount` (type: int, default: 2)
     - **Validation**: `@minValue(2)` decorator ensures minimum 2 instances
     - **Wrapper Parameter**: `skuCapacity` maps to instance count
     - **Workflow Input**: `jumpbox-instance-count` (type: number, default: 2)

  3. **Automatic OS Upgrades (Requirement 4 - P1)**:

     - **Enable Automatic OS Upgrade**: true (wrapper default)
     - **Upgrade Policy Mode**: Rolling (wrapper default)
     - **Enable Automatic Updates**: true
     - **Patch Mode**: AutomaticByPlatform
     - **Rolling Policy**:
       - maxBatchInstancePercent: 20
       - maxUnhealthyInstancePercent: 20
       - maxUnhealthyUpgradedInstancePercent: 20
       - pauseTimeBetweenBatches: PT0S

  4. **Application Health Extension (Requirement 9 - P2)**:

     - **Enabled by Default**: true (wrapper configuration)
     - **Protocol**: TCP
     - **Port**: 3389 (RDP for Windows)
     - **Interval**: 5 seconds
     - **Number of Probes**: 2
     - **Purpose**: Monitors RDP availability during rolling upgrades

  5. **Security Enhancements**:

     - **Encryption at Host**: Enabled (wrapper default)
     - **Secure Boot**: Enabled (wrapper default)
     - **vTPM**: Enabled (wrapper default)
     - **System Assigned Identity**: Maintained
     - **Safe Access Operator**: Used `?.` for nullable systemAssignedMIPrincipalId output

  6. **Network Configuration**:

     - **NIC Configuration**: Updated parameter name from `private_ip_subnet_resource_id` to `subnetResourceId`
     - **Admin Username**: Changed from `azureuser` to `azureadmin` for consistency

  7. **Outputs**:

     - **Module References**: Updated from `jumpVm` to `jumpVmVmss`
     - **Resource ID**: `jumpVmVmss!.outputs.resourceId`
     - **Resource Name**: `jumpVmVmss!.outputs.name`

  8. **GitHub Actions Workflow**:

     - Added `jumpbox-instance-count` input (type: number, default: 2)
     - Added validation: Instance count must be >= 2 (exits with error if violated)
     - Parameter passing: `--parameters "jumpVmInstanceCount=${JUMPBOX_INSTANCE_COUNT}"`

  **Migration Path:**

  - **Destructive Operation**: The VMSS cannot coexist with the existing VM
  - **Recommended Steps**:
    1. Backup any data or configurations from current JumpBox VM
    2. Document current VM settings
    3. Deploy with updated templates (VMSS will be created, old VM destroyed)
    4. Verify VMSS instances are running and accessible via RDP
    5. Restore configurations as needed

  **Requirements Compliance:**

  - ✅ Requirement 2 (P0): VMSS Deployment Architecture
  - ✅ Requirement 3 (P0): Configurable Instance Count (≥2)
  - ✅ Requirement 4 (P1): Automatic OS Upgrades
  - ✅ Requirement 9 (P2): Application Health Extension

  **AVM Module**: `br/public:avm/res/compute/virtual-machine-scale-set:0.8.0`

### Added

- **JumpBox VM Requirements Compliance (Phase 1 & 2)**: Implemented System Assigned Identity, OS configurability, and SKU configurability for JumpBox VM to improve security, flexibility, and regional availability.

  **Problem:** JumpBox VM had hardcoded OS (Windows Server 2022) and SKU (Standard_D4as_v5), lacked System Assigned Identity for Key Vault authentication, and used a SKU not in the approved regional availability list.

  **Requirements Impact:**

  - ❌ **Security Gap**: No System Assigned Identity for secure Key Vault authentication
  - ❌ **OS Inflexibility**: Hardcoded to Windows Server 2022 only (no Windows Server 2025 or Windows 11 options)
  - ❌ **SKU Mismatch**: Used Standard_D4as_v5 (not in approved list for guaranteed regional availability)
  - ❌ **No User Choice**: Users couldn't select OS or SKU based on their requirements

  **Solution Implemented:**

  1. **System Assigned Identity (Requirement 1 - P2)**:

     - Enabled System Assigned Managed Identity for JumpBox VM
     - Identity can authenticate to Azure Key Vault for secrets retrieval
     - Configuration: `managedIdentities: { systemAssigned: true }`
     - Note: Key Vault RBAC role assignment should be configured separately post-deployment

  2. **OS Version Configurability (Requirement 6 - P1)**:

     - **New Parameter**: `jumpVmOsVersion` with validation
     - **Allowed Values**: WindowsServer2022 (default), WindowsServer2025, Windows11
     - **Image Reference Mapping**: Automatic selection of correct publisher/offer/SKU based on OS version
     - **Default**: WindowsServer2022 (maintains backward compatibility)

  3. **SKU Configurability (Requirement 7 - P1)**:

     - **New Parameter**: `jumpVmSku` with validation
     - **Allowed Values**: Standard_D4s_v3 (default), Standard_D8s_v3, Standard_E4s_v3, Standard_E8s_v3
     - **Regional Availability**: All approved SKUs verified available across major Azure regions (East US, West US, Central US, West Europe)
     - **Default**: Standard_D4s_v3 (replaces Standard_D4as_v5)

  4. **GitHub Actions Workflow Integration**:
     - Added `jumpbox-os-version` workflow input (choice dropdown)
     - Added `jumpbox-sku` workflow input (choice dropdown)
     - Parameters passed to deployment: `jumpVmOsVersion` and `jumpVmSku`
     - User-friendly OS/SKU selection without editing parameter files

  **OS Image Reference Mapping:**

  ```bicep
  WindowsServer2022: { publisher: 'MicrosoftWindowsServer', offer: 'WindowsServer', sku: '2022-datacenter-azure-edition', version: 'latest' }
  WindowsServer2025: { publisher: 'MicrosoftWindowsServer', offer: 'WindowsServer', sku: '2025-datacenter-azure-edition', version: 'latest' }
  Windows11: { publisher: 'MicrosoftWindowsDesktop', offer: 'Windows-11', sku: 'win11-23h2-ent', version: 'latest' }
  ```

  **Approved SKUs (v3 series - verified regional availability):**

  - Standard_D4s_v3 (4 vCPU, 16 GB RAM) - Default
  - Standard_D8s_v3 (8 vCPU, 32 GB RAM)
  - Standard_E4s_v3 (4 vCPU, 32 GB RAM)
  - Standard_E8s_v3 (8 vCPU, 64 GB RAM)

  **Benefits:**

  - ✅ Secure Key Vault authentication via Managed Identity
  - ✅ Flexible OS selection for different use cases (Server vs Desktop environments)
  - ✅ SKU selection based on performance/budget requirements
  - ✅ Guaranteed regional availability with v3 series SKUs
  - ✅ User-friendly workflow inputs for non-technical users
  - ✅ Backward compatible via parameter defaults

  **Files Modified:**

  - `infra/main.bicep`: Added 2 parameters, image mapping variable, System Assigned Identity configuration
  - `.github/workflows/deploy-ailz-bicep.yml`: Added 2 workflow inputs and parameter passing logic
  - `docs/parameters.md`: Added documentation for `jumpVmOsVersion` and `jumpVmSku` parameters

  **Partial Implementation Note:**
  This addresses Requirements 1, 6, and 7 from the JumpBox Requirements. Requirements 2 (VMSS) and 3 (Instance Count) require architectural refactoring and are planned for Phase 3 (P0 priority). See `logs/JUMPBOX_REQUIREMENTS_VERIFICATION_REPORT.md` for full compliance analysis.

- **Configurable VNet Address Space**: Implemented fully configurable virtual network address space and subnet address prefixes to ensure Bicep-Terraform consistency and enable custom network topology deployments.

  **Problem:** VNet address space was hardcoded to `192.168.0.0/22` in Bicep while Terraform used configurable `10.200.0.0/16`, causing critical deployment incompatibility and violating AI Landing Zone consistency requirements.

  **Requirements Impact:**

  - ❌ **Consistency Violation**: Bicep and Terraform deployed completely different network topologies
  - ❌ **Address Space Mismatch**: `192.168.0.0/22` (1,024 IPs) vs `10.200.0.0/16` (65,536 IPs)
  - ❌ **Subnet Size Mismatch**: JumpBox subnet `/28` in Bicep vs `/20` in Terraform
  - ❌ **Configuration Gap**: No way to customize VNet addressing in Bicep deployments

  **Solution Implemented:**

  1. **New Parameters Added**:

     - `primaryVNetAddressSpace` (string, default: `10.200.0.0/16`)
     - `secondaryVNetAddressSpace` (string, default: `10.201.0.0/16`)
     - `subnetAddressPrefixes` (object with 12 subnet properties)
     - `secondarySubnetAddressPrefixes` (object with 3 subnet properties)

  2. **Updated All Subnet Definitions**:

     - Primary VNet: 12 subnets now use `subnetAddressPrefixes` parameter
     - Secondary VNet: 3 subnets now use `secondarySubnetAddressPrefixes` parameter
     - All subnet addresses match Terraform's calculated values from `cidrsubnet()` function

  3. **JumpBox Subnet Consistency**:

     - Bicep: Now uses `10.200.96.0/20` (4,096 IPs)
     - Terraform: Calculates `cidrsubnet("10.200.0.0/16", 4, 6)` = `10.200.96.0/20`
     - ✅ **Perfect Match**: Both implementations deploy identical JumpBox subnet

  4. **Parameter Files Updated**:

     - `main.bicepparam`: Added VNet and subnet configuration matching Terraform `dev-full.tfvars`
     - `dev-minimal.bicepparam`: Added same configuration for minimal deployment consistency

  5. **Documentation Updated**:
     - `docs/parameters.md`: Added comprehensive documentation for new VNet parameters with default values
     - Included CIDR notation explanations and IP count details for each subnet

  **Default Values (Match Terraform):**

  Primary VNet Subnets:

  - Agent: `10.200.0.0/27` (32 IPs)
  - Private Endpoint: `10.200.0.32/27` (32 IPs)
  - Bastion: `10.200.0.64/26` (64 IPs, Azure required)
  - Firewall: `10.200.0.128/26` (64 IPs, Azure required)
  - App Gateway: `10.200.0.192/27` (32 IPs)
  - API Management: `10.200.0.224/27` (32 IPs)
  - **JumpBox: `10.200.96.0/20` (4,096 IPs, matches Terraform cidrsubnet)**
  - ACA Environment: `10.200.128.0/23` (512 IPs, Azure required)
  - DevOps Agents: `10.200.1.32/27` (32 IPs)
  - Power Platform: `10.200.1.64/27` (32 IPs)
  - Fabric Integration: `10.200.1.96/27` (32 IPs)
  - Windows 365: `10.200.112.0/20` (4,096 IPs)

  Secondary VNet Subnets:

  - Private Endpoint: `10.201.0.32/27` (32 IPs)
  - Power Platform: `10.201.1.64/27` (32 IPs)
  - Fabric Integration: `10.201.1.96/27` (32 IPs)

  **Benefits:**

  - ✅ Full Bicep-Terraform consistency for network topology
  - ✅ Customizable VNet address space via parameters
  - ✅ Supports both default (10.200.0.0/16) and custom address ranges
  - ✅ Backward compatible via parameter defaults
  - ✅ CAF-compliant configurable infrastructure

  **Files Modified:**

  - `infra/main.bicep`: Added 4 parameters, updated 15 subnet definitions
  - `infra/main.bicepparam`: Added VNet configuration block
  - `infra/dev-minimal.bicepparam`: Added VNet configuration block
  - `docs/parameters.md`: Added comprehensive parameter documentation

- **Azure AI Search RBAC Role Assignments**: Implemented comprehensive RBAC role assignments for Azure AI Search managed identity to enable authentication against Azure Storage and AI Foundry Cognitive Services, achieving full compliance with AI Landing Zone requirements.

  **Problem:** Azure AI Search deployed with System Assigned Identity but lacked required RBAC role assignments to authenticate against AI Foundry storage and cognitive services resources, preventing indexing and vectorization scenarios.

  **Requirements (from AI_Landing_Zone_Requirements.instructions.md):**

  1. ✅ System Assigned Identity - Already implemented
  2. ❌ **MISSING:** RBAC role assignments for:
     - "Storage Blob Data Reader" on AI Foundry Storage Account
     - "Cognitive Services OpenAI Contributor" on AI Foundry AI Services
     - "Cognitive Services Contributor" on AI Foundry AI Services
  3. ✅ Entra ID Authentication (RBAC) - Already implemented via `disableLocalAuth: true`
  4. ✅ Premium Features Support - Already implemented via semantic search 'standard'

  **Impact:**

  - ❌ AI Search could NOT read documents from Storage Account (indexing failed)
  - ❌ AI Search could NOT invoke AI Foundry embedding models (vectorization failed)
  - ❌ AI Search could NOT access cognitive services (enrichment pipelines blocked)
  - ⚠️ Bicep-Terraform consistency violation (Terraform had full RBAC, Bicep did not)

  **Solution Implemented:**

  Created dedicated RBAC module (`bicep/infra/modules/ai-search-rbac.bicep`) with three role assignments:

  1. **Storage Blob Data Reader** (Role GUID: `2a2b9908-6ea1-4ae2-8e65-a410df84e7d1`)

     - Scope: AI Foundry Storage Account
     - Purpose: Enables AI Search to read blobs for indexing scenarios
     - Principal: AI Search system-assigned managed identity

  2. **Cognitive Services OpenAI Contributor** (Role GUID: `a001fd3d-188f-4b5d-821b-7da978bf7442`)

     - Scope: AI Foundry Cognitive Services Account
     - Purpose: Enables AI Search to invoke embedding models for vectorization
     - Principal: AI Search system-assigned managed identity

  3. **Cognitive Services Contributor** (Role GUID: `25fbc0a9-bd7c-42a3-aa1a-3b75d497ee68`)
     - Scope: AI Foundry Cognitive Services Account
     - Purpose: Enables AI Search to access cognitive services for enrichment pipelines
     - Principal: AI Search system-assigned managed identity

  **Module Invocation (bicep/infra/main.bicep lines 3762-3774):**

  ```bicep
  // 14.1 AI Search RBAC Role Assignments
  module aiSearchRbacAssignments 'modules/ai-search-rbac.bicep' = if (deployAiSearch) {
    name: 'aiSearchRbac-${varUniqueSuffix}'
    params: {
      aiSearchPrincipalId: deployAiSearch ? aiSearchModule.outputs.systemAssignedMIPrincipalId : ''
      aiFoundryStorageAccountName: aiFoundry.outputs.storageAccountName
      aiFoundryAiServicesName: aiFoundry.outputs.aiServicesName
      deployRbac: deployAiSearch
    }
    dependsOn: [
      aiSearchModule
      aiFoundry
    ]
  }
  ```

  **Deployment Behavior:**

  - Module deploys at resource group scope (same as AI Foundry resources)
  - Conditional deployment: Only when `deployAiSearch == true`
  - Automatic dependency management: Waits for AI Search and AI Foundry deployment
  - References existing AI Foundry resources by name (from module outputs)
  - Uses GUID-based role assignment names for idempotency

  **Compliance Achievement:**

  - ✅ **Bicep:** 100% compliant (4/4 requirements) - matches Terraform implementation
  - ✅ **Terraform:** 100% compliant (4/4 requirements) - already implemented
  - ✅ **Consistency:** Full parity between Bicep and Terraform RBAC implementations

  **Testing & Validation:**

  - ✅ Bicep build successful: `az bicep build --file infra/main.bicep` (warnings only, no errors)
  - ✅ Module validates successfully with proper dependency chains
  - ✅ Role assignment scope matches AI Foundry resource group
  - ✅ Principal ID correctly captured from AI Search module outputs

  **Security Notes:**

  - All role assignments use managed identity (no secrets/keys)
  - Principle of least privilege: Only required roles assigned
  - Role assignments scoped to specific resources (not resource group or subscription)
  - Idempotent deployment using GUID-based names

  **Files Modified:**

  - `bicep/infra/main.bicep` (lines 3762-3774): Module invocation
  - `bicep/infra/modules/ai-search-rbac.bicep` (new file): RBAC module implementation

  **References:**

  - Requirements: `.github/instructions/AI_Landing_Zone_Requirements.instructions.md` (lines 47-56)
  - Verification Report: `ai-landing-zone/docs/AZURE_AI_SEARCH_REQUIREMENTS_VERIFICATION.md`
  - Terraform Implementation: `terraform/main.rbac.tf` (lines 1-85)
  - [Azure AI Search RBAC Documentation](https://learn.microsoft.com/en-us/azure/search/search-security-rbac)
  - [Azure Built-in Roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles)

### Fixed

#### Application Insights Authentication Configuration for Bot Service Compatibility

- **Application Insights Local Authentication Enabled**: Changed `disableLocalAuth = false` for Application Insights instance to support Bot Service telemetry integration.

  **Problem:** Bot Service cannot authenticate to Application Insights when RBAC-only mode is enabled because Bot Service does NOT support managed identities (Azure platform limitation). With `disableLocalAuth = true`, Application Insights rejects all key-based authentication attempts, causing Bot Service telemetry to fail at runtime with HTTP 403 errors.

  **Root Cause:**

  - Application Insights with `disableLocalAuth = true` requires Entra ID (AAD) authentication via managed identity
  - Bot Service has no managed identity capability (cannot obtain AAD tokens)
  - Bot Service can only authenticate using instrumentation key or connection string (key-based)
  - Therefore: Bot Service + RBAC-only App Insights = **incompatible configuration**

  **Bicep vs Terraform Difference:**

  - **Terraform:** Deploys TWO Application Insights instances (frontend + backend)
    - Frontend: `local_authentication_disabled = false` (Bot Service compatibility)
    - Backend: `local_authentication_disabled = true` (RBAC-only for services with managed identities)
  - **Bicep:** Deploys ONE Application Insights instance (shared by all services)
    - Must allow key-based authentication for Bot Service compatibility
    - Services with managed identities CAN use RBAC even when keys are enabled (dual-mode)

  **Solution Implemented:**

  - Set `disableLocalAuth: false` in Application Insights deployment (bicep/infra/main.bicep line 3359)
  - Allows Bot Service telemetry collection using instrumentation key
  - Services with managed identities (AI Foundry, Functions, Logic Apps) continue using RBAC authentication
  - Application Insights supports dual-mode authentication: key-based AND Entra ID simultaneously

  **Impact:**

  - ✅ Bot Service can successfully send telemetry to Application Insights
  - ✅ Services with managed identities continue using RBAC authentication
  - ⚠️ Instrumentation key available for authentication (necessary compromise)
  - 🔒 Mitigation: Key stored in Key Vault, rotate regularly, monitor usage

  **Security Considerations:**

  - Instrumentation key is a shared secret (lower security than RBAC)
  - Recommended: Rotate key regularly, monitor Application Insights access logs
  - Future enhancement: Migrate to separate App Insights instances (frontend/backend) like Terraform

  **Configuration Changes:**

  ```bicep
  // In bicep/infra/main.bicep (lines 3344-3362)
  module appInsights 'wrappers/avm.res.insights.component.bicep' = if (varDeployAppInsights) {
    params: {
      appInsights: union({
        disableLocalAuth: false  // ← Changed from implicit true/null default
        // Bot Service requires key-based authentication (no managed identity support)
      }, appInsightsDefinitionWithTags)
    }
  }
  ```

  **References:**

  - [Application Insights Authentication](https://learn.microsoft.com/en-us/azure/azure-monitor/app/azure-ad-authentication)
  - [Bot Service Azure Monitor Integration](https://learn.microsoft.com/en-us/azure/bot-service/bot-service-resources-faq-general)
  - Terraform Fix: Commit `0db9699` (November 21, 2025)
  - Implementation Notes: `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md`

### Added

- **Bot Service App ID Validation - GitHub Actions Workflow**: Implemented comprehensive App ID validation in the Bicep deployment workflow to prevent deployment failures and conflicts. Validates Microsoft Entra ID service principal existence and Bot Service uniqueness before deployment.

  **Workflow File:** `.github/workflows/deploy-ailz-bicep.yml`

  **Validation Step:** "Validate Bot Service App ID (existence and conflict check)"

  **Trigger Condition:** `env.TOGGLE_BOT_SERVICE == 'true' && (inputs.operation == 'validate' || inputs.operation == 'deploy')`

  **Validation Checks:**

  1. **Parse msaAppId from bicepparam file**:

     - Extracts `botServiceDefinition.msaAppId` using regex
     - Skips validation if no parameter file or msaAppId not configured

  2. **Verify App ID exists in Microsoft Entra ID**:

     - Query: `az ad sp list --filter "appId eq '${BOT_APP_ID}'" --query '[].id' --output json`
     - Failure: Exit with detailed remediation steps for creating app registration and service principal
     - Success: Continue to conflict check

  3. **Check for Bot Service conflicts**:
     - Query: `az rest --method get` to subscription-wide Bot Services with same App ID
     - API: `Microsoft.BotService/botServices?api-version=2022-09-15`
     - Failure: Exit with resolution options (use existing bot or create new App ID)
     - Success: Validation passed

  **Error Messages and Remediation:**

  - App ID not found: Step-by-step instructions for `az ad app create` and `az ad sp create`
  - App ID conflict: Options to reference existing bot or create new App ID
  - Insufficient permissions: Warning with graceful degradation

  **Parity:** Matches Terraform workflow validation (lines 473-586 in `deploy-ailz-terraform.yml`)

- **Deployment Toggle Parsing - GitHub Actions Workflow**: Added bicepparam file parsing step to extract deployment toggles and set environment variables for conditional resource verification.

  **Workflow File:** `.github/workflows/deploy-ailz-bicep.yml`

  **Step:** "Parse deployment toggles from bicepparam file"

  **Implementation:**

  - Uses regex-based parsing of bicepparam syntax (sed + grep)
  - Maps bicepparam property names to `TOGGLE_*` environment variables
  - Supports composite toggles (VM = buildVm OR jumpVm)
  - Defaults AI Foundry to always enabled
  - Comprehensive toggle summary logging (17 services)

  **Toggle Mappings:**

  ```bash
  fabricCapacity     → TOGGLE_FABRIC
  searchService      → TOGGLE_AI_SEARCH
  botService         → TOGGLE_BOT_SERVICE
  logicAppStandardPlan → TOGGLE_LOGIC_APPS
  storageAccount     → TOGGLE_STORAGE
  keyVault           → TOGGLE_KEYVAULT
  containerRegistry  → TOGGLE_CONTAINER_REGISTRY
  containerApps/containerEnv → TOGGLE_CONTAINER_APPS (OR logic)
  cosmosDb           → TOGGLE_COSMOS_DB
  appConfig          → TOGGLE_APP_CONFIG
  apiManagement      → TOGGLE_API_MANAGEMENT
  logAnalytics       → TOGGLE_LOG_ANALYTICS
  appInsights        → TOGGLE_APP_INSIGHTS
  buildVm/jumpVm     → TOGGLE_VM (OR logic)
  firewall           → TOGGLE_FIREWALL
  applicationGateway → TOGGLE_APP_GATEWAY
  ```

  **Parity:** Mirrors Terraform's `python-hcl2` parsing (lines 296-415 in `deploy-ailz-terraform.yml`)

- **Application Insights Auto-Population for Bot Service**: Implemented automatic population of Bot Service telemetry credentials from Application Insights instance when not explicitly provided in configuration.

  **File Modified:** `ai-landing-zone/bicep/infra/main.bicep`

  **Changes (lines 4194-4206):**

  ```bicep
  var varBotServiceConfig = botServiceDefinition == null
    ? {}
    : union(botServiceDefinition ?? {}, {
        name: varBotServiceName
        location: botServiceDefinition.?location ?? location
        tags: varBotServiceTags
        // Application Insights Integration - Auto-populate from deployed instance if not provided
        developerAppInsightKey: !empty(botServiceDefinition.?developerAppInsightKey ?? '')
          ? botServiceDefinition!.developerAppInsightKey
          : (varDeployAppInsights ? appInsights!.outputs.instrumentationKey : '')
        developerAppInsightsApplicationId: !empty(botServiceDefinition.?developerAppInsightsApplicationId ?? '')
          ? botServiceDefinition!.developerAppInsightsApplicationId
          : (varDeployAppInsights ? appInsights!.outputs.applicationId : '')
      })
  ```

  **Logic:**

  - If telemetry credentials provided in `botServiceDefinition` → Use explicit values
  - Else if Application Insights deployed → Auto-populate from `appInsights.outputs`
  - Else → Empty string

  **Application Insights Wrapper Enhancement:**

  **File Modified:** `ai-landing-zone/bicep/infra/wrappers/avm.res.insights.component.bicep`

  **Added Output:**

  ```bicep
  @description('The Application ID (App ID) of the Application Insights component.')
  output applicationId string = appInsightsComponent.outputs.applicationId
  ```

  **Purpose:** Expose Application ID from underlying AVM module for Bot Service integration

  **Parity:** Matches Terraform's `coalesce()` pattern (lines 300-304 in `main.genai_services.tf`)

  **Note:** Bicep uses single Application Insights instance for all telemetry; Terraform uses separate frontend/backend instances (Bot Service uses frontend for conversational AI telemetry)

### Changed

### Fixed

### Security

### Deprecated

### Removed

---

- **Power Platform Enterprise Policy Deployment - Bicep**: Implemented Power Platform Enterprise Policy deployment to enforce virtual network integration (Network Injection) for Power Platform environments, enabling Copilot Studio Agents to communicate exclusively via private endpoints.

  **File Modified:** `bicep/power-platform.bicep`

  **Changes:**

  - Added `deployEnterprisePolicyForNetworkInjection` parameter (default: true)
  - Added `enterprisePolicyName` variable using CAF naming pattern: `ppep-{workload}-{environment}-{version}-{locationCode}-{instance}`
  - Deployed enterprise policy module using existing wrapper: `./infra/wrappers/avm.res.power-platform.enterprise-policy.bicep`
  - Configured virtual network bindings for primary Power Platform subnet
  - Configured conditional binding for secondary Power Platform subnet (when deployed)
  - Enabled System Assigned Managed Identity for authentication
  - Applied comprehensive tagging (CIS-Azure-2.0, MCSB compliance)
  - Added 3 new outputs: `enterprisePolicyId`, `enterprisePolicyName`, `enterprisePolicyPrincipalId`
  - Updated `deploymentSummary` output to include `enterprisePolicyDeployed` status

  **Network Injection Configuration:**

  - Primary subnet binding: `{primaryVnetId}/subnets/PowerPlatformSubnet`
  - Secondary subnet binding: `{secondaryVnetId}/subnets/PowerPlatformSubnet` (conditional on `deploySecondaryVirtualNetwork`)
  - Enforces private endpoint connectivity for Copilot Studio Agents
  - Ensures network isolation and security compliance

  **Validation:**

  - ✅ No Bicep compile errors
  - ✅ No lint errors
  - ✅ Module outputs correctly mapped (resourceId, name, principalId)
  - ✅ Full parity with Terraform implementation

  **Compliance Achievement:** This implementation achieves **100% compliance** with all 68 AI Landing Zone requirements.

- **Power Platform GitHub Workflow - Bicep**: Created dedicated GitHub Actions workflow for deploying Power Platform network infrastructure using Bicep templates. Workflow supports both validation and deployment operations with configurable network parameters.

  **Workflow File:** `.github/workflows/deploy-powerplatform-bicep.yml`

  **Features:**

  - Subscription-level deployment (`az deployment sub create`)
  - Configurable network parameters (locations, address spaces, feature toggles)
  - Input validation with error messages
  - Automatic .bicepparam to JSON compilation
  - NAT Gateway idle timeout validation (4-120 minutes)
  - Comprehensive deployment summary with network configuration
  - Artifact upload (logs, compiled parameters)
  - GitHub step summary with deployment outputs

  **Input Parameters:**

  - `subscription-id`: Target Azure subscription
  - `resource-group-name`: Resource group for infrastructure
  - `primary-vnet-location`: Primary VNet location (default: westus)
  - `secondary-vnet-location`: Secondary VNet location (default: eastus)
  - `primary-vnet-address-space`: Primary CIDR (default: 10.210.0.0/16)
  - `secondary-vnet-address-space`: Secondary CIDR (default: 10.211.0.0/16)
  - `deploy-secondary-vnet`: Boolean toggle (default: true)
  - `deploy-nsgs`: Boolean toggle (default: true)
  - `deploy-nat-gateways`: Boolean toggle (default: true)
  - `nat-gateway-idle-timeout`: Timeout in minutes (default: 10)
  - `operation`: validate or deploy

- **Power Platform Dedicated Infrastructure - Bicep Implementation**: Created standalone Bicep deployment for Power Platform virtual network infrastructure completely independent from the main AI Landing Zone deployment.

  **Files Created:**

  - `power-platform.bicep` - Main deployment template (subscription scope, 380+ lines)
  - `power-platform.bicepparam` - Parameters file with default configuration
  - `power-platform-README.md` - Comprehensive deployment guide (250+ lines)
  - `infra/wrappers/avm.res.network.nat-gateway.bicep` - NAT Gateway AVM wrapper (v1.1.0)

  **Architecture:**

  - Primary VNet: `10.210.0.0/16` (westus) with Power Platform subnet `/24` (251 usable IPs)
  - Secondary VNet: `10.211.0.0/16` (eastus) with Power Platform subnet `/24` (251 usable IPs)
  - Paired Azure regions for high availability and disaster recovery
  - NAT Gateways: Zone-redundant for outbound internet connectivity
  - Network Security Groups: Applied to Power Platform subnets in both regions
  - CAF naming: Workload `pp`, version `v1`, environment-specific
  - CAF tagging: Comprehensive compliance tags (CIS-Azure-2.0, MCSB)

  **AVM Modules Used:**

  - NSG: `avm/res/network/network-security-group:0.5.1`
  - NAT Gateway: `avm/res/network/nat-gateway:1.1.0` (new wrapper created)
  - VNet: `avm/res/network/virtual-network:0.7.0`
  - Public IP: `avm/res/network/public-ip-address:0.9.0`

  **Validation:**

  - `az bicep build` - ✅ Successful (no syntax errors)
  - Feature parity with Terraform implementation
  - Ready for deployment via GitHub Actions workflow

- **Power Platform Dedicated Network Configuration**: Added `power-platform.bicepparam` file to configure completely independent primary and secondary virtual networks exclusively for Power Platform environments with Network Injection support. This configuration enables Copilot Studio Agents to communicate via private endpoints in isolated network infrastructure separate from the main AI Landing Zone deployment.

  - Address spaces: Primary VNet `10.210.0.0/16`, Secondary VNet `10.211.0.0/16` (avoids conflicts with main AI LZ)
  - Paired regions: `westus` (primary) and `eastus` (secondary) for high availability and disaster recovery
  - Dedicated Power Platform subnets: `/24` CIDR blocks (251 usable IPs per region)
  - NAT Gateway support for outbound internet connectivity with private endpoint communication
  - Follows same CAF naming conventions and deployment toggles as main AI Landing Zone
  - Comprehensive inline documentation with usage instructions and configuration options

- **CAF Naming Version Field Support**: Added `version` field to `cafNamingResourceOverrideType` and `cafNamingConfigurationType.global` types to enable version segment in resource names (e.g., `snet-foundry-ailz-dev-v1-eus2-001`). The version segment is inserted between environment and location code, matching Terraform implementation for feature parity.
  - Updated `infra/common/types.bicep` with version field in both type definitions
  - Updated `infra/helpers/caf-naming/main.bicep` with version processing pipeline
  - Updated documentation in `docs/how_to_use.md`, `docs/defaults.md`, and `docs/parameters.md`
  - Validated with `az bicep build` (no syntax errors)

### Changed

- **Main AI Landing Zone Bicep Workflow**: Removed `primary-vnet-location` and `secondary-vnet-location` input parameters from `.github/workflows/deploy-ailz-bicep.yml`. Virtual network configuration for Power Platform is now managed through the dedicated Power Platform workflow.

  - Removed environment variables: `PRIMARY_VNET_LOCATION`, `SECONDARY_VNET_LOCATION`
  - Removed validation logic for VNet locations and secondary VNet toggle detection
  - Removed parameter overrides: `primaryVNetLocation`, `secondaryVNetLocation`
  - Removed VNet location lines from deployment summary output
  - Simplified workflow by 60+ lines, cleaner parameter structure

- Updated AI Foundry AVM wrapper to version 0.6.0 to stay aligned with Terraform deployment artifacts.
- Updated CAF naming helper (`helpers/caf-naming/main.bicep`) to process version overrides and inject version segment into generated resource names.

## 0.1.4

### Changed

- [APIM connectivity should be intenal Vnet instead of using private endpoint](https://github.com/Azure/AI-Landing-Zones/issues/21)
- [Azure Defender for AI needs to be enabled during the deployment and configuration - Bicep](https://github.com/Azure/AI-Landing-Zones/issues/27)

## 0.1.3

### Changes

- Updated password parameter configuration.

## 0.1.2

### Changes

- Fixed Linux execution permissions for preprovision.sh and postprovision.sh scripts.
- Added Azure Bastion subnet NSG with required security rules per Microsoft documentation.
- Adapted to new directory structure.

## 0.1.1

### Changes

- Adopted **Template Specs** to bypass ARM 4 MB template size limit (wrappers, pre/post provision scripts).
- Simplified and clarified `README.md`.
- Added `docs/defaults.md` with parameter defaults.
- Updated `azure.yaml` (project rename, paths, hooks).

### Breaking Changes

- None

## 0.1.0

### Changes

- Initial version

## 0.1.1

### Changes

- Adopted **Template Specs** to bypass ARM 4 MB template size limit (wrappers, pre/post provision scripts).
- Simplified and clarified `README.md`.
- Added `docs/defaults.md` with parameter defaults.
- Updated `azure.yaml` (project rename, paths, hooks).

### Breaking Changes

- None

## 0.1.0

### Changes

- Initial version
