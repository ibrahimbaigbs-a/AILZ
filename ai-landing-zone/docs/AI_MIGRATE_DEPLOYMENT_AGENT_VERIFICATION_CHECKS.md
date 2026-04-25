# AI Migrate — Deployment Agent Pre/Post-Deployment Verification & Validation Checks

> **Version**: 2.0  
> **Last Updated**: February 20, 2026  
> **Author**: ISD (Microsoft Industry Solutions Delivery)  
> **Estimated Reading Time**: 90-120 minutes  
> **Difficulty Level**: ⭐⭐⭐ Advanced  
> **Scope**: All Azure services across all industries and regions

---

## 📚 Glossary of Terms

| Term | Definition |
|------|-----------|
| **AVM** | Azure Verified Module — pre-built, tested Bicep/Terraform modules for Azure resources |
| **CAF** | Cloud Adoption Framework — Microsoft's guidance for Azure cloud adoption |
| **IaC** | Infrastructure as Code — managing infrastructure through declarative template files |
| **RBAC** | Role-Based Access Control — Azure identity-based authorization model |
| **Soft-Delete** | Azure feature that retains deleted resources for a retention period before permanent deletion |
| **SPL** | Shared Private Link — AI Search feature enabling private connectivity to data sources |
| **HSPE** | High Scale Private Endpoints — Azure VNet feature allowing >16 PEs per subnet |
| **Preflight** | ARM validation checks performed before deployment execution begins |
| **WAF** | Well-Architected Framework — Microsoft's design guidance for Azure workloads |
| **SKU** | Stock Keeping Unit — Azure pricing tier/size identifier for a resource |
| **CNI** | Container Networking Interface — Kubernetes network plugin (Azure CNI, kubenet) |
| **DTU** | Database Transaction Unit — Azure SQL performance metric (legacy model) |
| **vCore** | Virtual Core — Azure SQL compute model aligned with on-prem SQL Server licensing |
| **ASE** | App Service Environment — isolated, dedicated hosting for App Service apps |
| **DPS** | Device Provisioning Service — IoT Hub automatic device enrollment |
| **SHIR** | Self-Hosted Integration Runtime — Data Factory on-premises data gateway |

---

## 1. Executive Summary

This document defines the comprehensive set of **pre-deployment** and **post-deployment** verification and validation checks that the **AI Migrate Deployment Agent** must implement to guarantee bulletproof, resilient, robust, and idempotent Azure infrastructure deployments **for any Azure service, any landing zone, any industry, and any region**.

These checks are derived from:
1. **Production-hardened patterns** from the AI Landing Zone (AILZ) Bicep and Terraform deployment workflows, scripts, and modules — representing 6+ months of real-world deployment learning, testing and troubleshooting.
2. **Microsoft official documentation** including the Azure Well-Architected Framework (WAF), Cloud Adoption Framework (CAF), Azure Resource Manager (ARM) deployment best practices, and individual Azure service documentation
3. **Cross-industry deployment experience** covering Financial Services, Healthcare, Manufacturing, Retail, Energy, Government, and Telecommunications regulatory and compliance requirements

The checks are organized into **10 categories** spanning the complete deployment lifecycle, covering **250+ individual checks** across **70+ Azure service categories**.

---

## 2. Universal Pre-Deployment Checks

These checks apply to **every** Azure deployment regardless of the services involved.

### 2.1 IaC Code Quality & Security Scanning

| # | Check | Description | Implementation | MS Doc Reference |
|---|-------|-------------|----------------|-----------------|
| 2.1.1 | **Bicep Template Compilation** | Validate Bicep templates compile without errors using `az bicep build --file`. Catches syntax errors, missing references, type mismatches. | `az bicep build` | [Bicep CLI](https://learn.microsoft.com/azure/azure-resource-manager/bicep/bicep-cli#build) |
| 2.1.2 | **Terraform Validate + Format** | Run `terraform validate` for configuration validity and `terraform fmt -check -recursive` for style consistency before any plan/apply. | `terraform validate`, `terraform fmt` | [Terraform validate](https://developer.hashicorp.com/terraform/cli/commands/validate) |
| 2.1.3 | **ARM Template Validation** | For raw ARM JSON templates, validate schema compliance using `az deployment group validate` or `az deployment sub validate`. | `az deployment group validate` | [ARM validation](https://learn.microsoft.com/azure/azure-resource-manager/templates/deploy-rest#validate) |
| 2.1.4 | **Checkov IaC Security Analysis** | Run Checkov static analysis to detect security misconfigurations: public access, missing encryption, missing logging, weak TLS, open NSG rules, unencrypted disks, missing HTTPS. | `checkov --directory --framework bicep/terraform` | [IaC Security](https://learn.microsoft.com/azure/defender-for-cloud/iac-vulnerabilities) |
| 2.1.5 | **tfsec / Trivy Scanning** | Run tfsec or Trivy for Terraform-specific security checks including AWS/GCP cross-cloud patterns that may indicate misconfigured multi-cloud IaC. | `trivy config .` | [Defender for IaC](https://learn.microsoft.com/azure/defender-for-cloud/iac-vulnerabilities) |
| 2.1.6 | **Secret Detection** | Scan IaC files for exposed credentials: passwords, API keys, secrets, tokens, connection strings, SAS tokens, Azure Storage keys, AWS keys, Google keys. Exclude comment lines. 7+ regex patterns. | `grep -rniE` patterns | [WAF: Security as code](https://learn.microsoft.com/azure/well-architected/operational-excellence/infrastructure-as-code-design#enforce-security-in-iac-code) |
| 2.1.7 | **Bicep/Terraform Module Restore** | Pre-fetch external modules (AVM from MCR, Terraform Registry) with exponential backoff retry (3 attempts, 30s→60s→120s) to handle HTTP 403 throttling. | `az bicep restore`, `terraform init -backend=false` | [Bicep restore](https://learn.microsoft.com/azure/azure-resource-manager/bicep/bicep-cli#restore) |
| 2.1.8 | **Plugin/Provider Cache** | Configure Terraform plugin cache directory, warm cache pre-download, use CI/CD caching (GitHub Actions `actions/cache@v4`, Azure Pipelines cache task). | `~/.terraformrc`, `actions/cache@v4` | N/A |
| 2.1.9 | **Parameter/Variable File Validation** | Verify `.bicepparam`, `.json`, `.tfvars` files exist and are parseable. Compile `.bicepparam` to JSON via `az bicep build-params`. Parse `.tfvars` with `python-hcl2`. | Various parsers | [Bicep parameters](https://learn.microsoft.com/azure/azure-resource-manager/bicep/parameter-files) |
| 2.1.10 | **Deployment Toggle Parsing** | Parse deployment toggles from parameter files to determine enabled resources. Only validate/deploy enabled resources. Reduces false failures and deployment time. | Custom parsing | N/A (AILZ pattern) |
| 2.1.11 | **Template Size Check** | Verify template size < 4 MB (ARM limit). If exceeded, use Template Specs or nested deployments. Auto-escalate large templates. | File size check | [Template limits](https://learn.microsoft.com/azure/azure-resource-manager/templates/best-practices#template-limits) |
| 2.1.12 | **Parameter Count Check** | Verify parameter count ≤ 256 (ARM limit). Consolidate parameters using objects if approaching limit. | Parameter count | [Template limits](https://learn.microsoft.com/azure/azure-resource-manager/templates/best-practices#template-limits) |

### 2.2 Azure Authentication & Permissions

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 2.2.1 | **Azure OIDC/SPN Authentication** | Validate Azure credentials (OIDC federated, Service Principal, Managed Identity) via `az account show`. Fail immediately if authentication fails. | [OIDC Login](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect) |
| 2.2.2 | **Subscription Context Verification** | Verify `az account show --query id` matches intended target subscription. Prevent accidental cross-subscription deployments. | [az account set](https://learn.microsoft.com/cli/azure/account) |
| 2.2.3 | **Deploying Identity RBAC Check** | Verify the deploying identity has sufficient RBAC roles: minimum `Contributor` on target resource group, `Owner` if RBAC assignments are included, `User Access Administrator` for role assignments. | [Azure RBAC roles](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles) |
| 2.2.4 | **Entra ID API Permissions** | Validate Microsoft Graph permissions (`Device.ReadWrite.All`, `Directory.Read.All`, `Application.Read.All`) for scenarios requiring Entra ID operations (VM AAD Login, App registrations, device queries). Non-blocking warning. | [Graph permissions](https://learn.microsoft.com/graph/permissions-reference) |
| 2.2.5 | **Entra ID Endpoint Connectivity** | Verify network connectivity to `login.microsoftonline.com`, `graph.microsoft.com`, `management.azure.com` from CI/CD runner. | [Graph endpoints](https://learn.microsoft.com/graph/deployments) |
| 2.2.6 | **Terraform Backend RBAC** | Verify `Storage Blob Data Contributor` on backend storage account. Auto-assign if missing, wait 60s for RBAC propagation. Temporarily enable public network access if restricted. | [RBAC propagation](https://learn.microsoft.com/azure/role-based-access-control/troubleshoot-limits) |
| 2.2.7 | **Management Group Permissions** | For management group-level deployments, verify `Management Group Contributor` or `Owner` at the target management group scope. | [Management groups](https://learn.microsoft.com/azure/governance/management-groups/overview) |
| 2.2.8 | **Subscription-Level Permissions** | For subscription-level deployments (policies, Defender, blueprints), verify `Owner` or relevant `Contributor` role at subscription scope. | [Subscription deployments](https://learn.microsoft.com/azure/azure-resource-manager/templates/deploy-to-subscription) |

### 2.3 Resource & SKU Availability (Universal)

| # | Check | Description | API/Command | MS Doc Reference |
|---|-------|-------------|-------------|-----------------|
| 2.3.1 | **Resource Provider Availability** | For each target resource, query `az provider show --namespace {provider}` and verify `resourceTypes[?resourceType=='{type}'].locations[]` contains the target region (normalized, case-insensitive). | `az provider show` | [Resource providers](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-providers-and-types) |
| 2.3.2 | **Resource Provider Registration** | Verify all required providers are in `Registered` state. Bulk-register unregistered providers in parallel. Wait for registration to complete or rely on ARM auto-registration. | `az provider register` | [Register providers](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-providers-and-types#register-resource-provider) |
| 2.3.3 | **Subscription Feature Registration** | Verify subscription-level features (e.g., `EncryptionAtHost`, `AKS-KedaPreview`, `EnablePodIdentityPreview`). Register with timeout polling (5 min). | `az feature register` | [Register features](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-providers-and-types#register-features) |
| 2.3.4 | **SKU Availability (Compute)** | Query `az vm list-skus --location --size` for VM/VMSS SKUs. Check `NotAvailableForSubscription` restrictions at location and zone levels. Report zone-restricted zones. | `az vm list-skus` | [VM SKU availability](https://learn.microsoft.com/azure/virtual-machines/vm-usage) |
| 2.3.5 | **vCPU Quota Check** | Query `az vm list-usage --location --query "[?name.value=='cores']"` for total/family-specific vCPU quotas. Calculate required vCPUs from SKU × instance count. Fail if insufficient. Also check family-level quotas (DSv3, ESv3, etc.). | `az vm list-usage` | [Check quotas](https://learn.microsoft.com/azure/quotas/view-quotas) |
| 2.3.6 | **Service-Specific Quota Check** | For non-compute resources, check service-specific quotas: Storage accounts per subscription (250), Key Vaults per subscription (400), VNets per region (1000), Public IPs per subscription, etc. | `az rest` (quota APIs) | [Subscription limits](https://learn.microsoft.com/azure/azure-resource-manager/management/azure-subscription-service-limits) |
| 2.3.7 | **Availability Zone Detection** | Detect available AZs for each resource type/SKU. Fall back to regional (non-zonal) deployment if zones unavailable. Not all services support zones in all regions. | `az vm list-skus`, service APIs | [Availability zones](https://learn.microsoft.com/azure/reliability/availability-zones-overview) |
| 2.3.8 | **Centralized Fail-Fast Validation** | Validate ALL resources across all phases/modules BEFORE any deployment begins. Prevents wasting time on partial deployments that will fail later. | Combined pre-checks | [WAF: Safe deployments](https://learn.microsoft.com/azure/well-architected/operational-excellence/principles) |
| 2.3.9 | **Cost Estimation** | Pre-deployment cost estimation using Azure Pricing API for all enabled services. Non-blocking but provides cost transparency. | Azure Pricing API | [Azure pricing](https://learn.microsoft.com/rest/api/cost-management/) |
| 2.3.10 | **Region Pair Awareness** | For services requiring region pairs (geo-redundant storage, multi-region deployments), verify the paired region is available and supports required services. | `az account list-locations` | [Azure region pairs](https://learn.microsoft.com/azure/reliability/cross-region-replication-azure) |

### 2.4 Naming & Conflict Resolution (Universal)

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 2.4.1 | **Resource Naming Rules Validation** | Validate every resource name against Azure naming rules: length limits, allowed characters, case sensitivity, global uniqueness requirements. Each service has different rules (e.g., Storage Account: 3-24 lowercase alphanumeric; Key Vault: 3-24 alphanumeric+hyphens; VM: 1-64 chars). | [Naming rules](https://learn.microsoft.com/azure/azure-resource-manager/management/resource-name-rules) |
| 2.4.2 | **Global Name Uniqueness Check** | For globally-unique resources (Storage Accounts, Key Vaults, Web Apps, Container Registries, Cosmos DB, SQL Servers, Event Hubs namespaces, Service Bus namespaces), verify name availability via service-specific APIs before deployment. | Various `check-name-availability` APIs |
| 2.4.3 | **Soft-Deleted Resource Purge — Cognitive Services** | Query and purge ALL soft-deleted Cognitive Services accounts via REST API (`/deletedAccounts`). Wait 180s + retry verification for propagation. ARM rejects new accounts with same name. | [Cognitive Services recovery](https://learn.microsoft.com/azure/ai-services/manage-resources) |
| 2.4.4 | **Soft-Deleted Resource Purge — Key Vault** | Query `az keyvault list-deleted`. Separate purge-protected from purgeable. Purge eligible vaults, wait 45s. Alert for purge-protected vaults requiring `softDeleteSuffixVersion` increment. | [Key Vault soft-delete](https://learn.microsoft.com/azure/key-vault/general/soft-delete-overview) |
| 2.4.5 | **Soft-Deleted Resource Detection — Cosmos DB** | Query `az cosmosdb restorable-database-account list --location`. Calculate days until 30-day retention expiry. Pattern-match against expected name. Provide remediation options. | [Cosmos DB recovery](https://learn.microsoft.com/azure/cosmos-db/configure-periodic-backup-restore) |
| 2.4.6 | **Soft-Deleted Resource Purge — API Management** | API Management instances use soft-delete. Query and purge via `az rest --method delete --url ".../deletedservices/{name}"`. | [APIM soft-delete](https://learn.microsoft.com/azure/api-management/soft-delete) |
| 2.4.7 | **Soft-Deleted Resource Purge — App Configuration** | App Configuration stores support soft-delete. Purge via `az appconfig purge-deleted`. | [App Config soft-delete](https://learn.microsoft.com/azure/azure-app-configuration/concept-soft-delete) |
| 2.4.8 | **Soft-Deleted Resource Detection — Azure SQL** | Dropped databases remain in soft-delete state. Check for naming conflicts with `az sql db list-deleted`. | [SQL Database restore](https://learn.microsoft.com/azure/azure-sql/database/recovery-using-backups) |
| 2.4.9 | **Custom Subdomain Availability** | For Cognitive Services/AI Foundry, check subdomain availability via `checkDomainAvailability` REST API. | [Custom subdomain](https://learn.microsoft.com/azure/ai-services/cognitive-services-custom-subdomains) |
| 2.4.10 | **Bot Service App ID Validation** | Verify Entra ID App ID exists and is not already used by another Bot Service. Allow incremental re-deployments (same RG). | [Bot Service auth](https://learn.microsoft.com/azure/bot-service/bot-builder-authentication) |
| 2.4.11 | **Entra Device Hostname Conflicts** | Query Entra ID for existing device objects matching VMSS hostname patterns. Fail if conflicts found. Provide remediation: delete stale devices or increment hostname version. | [Device registration](https://learn.microsoft.com/entra/identity/devices/overview) |
| 2.4.12 | **Private DNS Zone Conflict Detection** | Scan subscription for existing Private DNS zones across all RGs. Detect cross-RG conflicts. Report with remediation options (import, move, or reuse). | [Private DNS zones](https://learn.microsoft.com/azure/dns/private-dns-overview) |
| 2.4.13 | **Resource Group Create-If-Missing** | Check if target RG exists. If missing, create with location and tags from parameter file. Ensures idempotent behavior. | [Resource groups](https://learn.microsoft.com/azure/azure-resource-manager/management/manage-resource-groups-portal) |
| 2.4.14 | **Tag Validation** | Validate tags against organizational policy: required tags present (CostCenter, Owner, Environment, Application), tag value length ≤ 256 chars, max 50 tags per resource. | [Tag resources](https://learn.microsoft.com/azure/azure-resource-manager/management/tag-resources) |
| 2.4.15 | **Terraform Case-Sensitivity Cleanup** | For Terraform: find and delete resources with uppercase naming patterns that cause state conflicts (e.g., `NSG-*`, `VNET-*`). Wait 90s for propagation. | N/A (Terraform-specific) |

### 2.5 Network & Subnet Validation (Universal)

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 2.5.1 | **VNet Address Space Overlap** | Verify new VNet/subnet CIDRs don't overlap with existing subnets in same or peered VNets. Parse CIDR ranges and calculate IP range intersections. | [VNet planning](https://learn.microsoft.com/azure/virtual-network/virtual-network-vnet-plan-design-arm) |
| 2.5.2 | **Subnet Size Requirements** | Validate subnets meet minimum size requirements per Azure service: `AzureBastionSubnet` ≥ /26, `GatewaySubnet` ≥ /27, `AzureFirewallSubnet` = /26, AKS node subnet varies by CNI, delegated subnets per service. | [Subnet limits](https://learn.microsoft.com/azure/azure-resource-manager/management/azure-subscription-service-limits#networking-limits) |
| 2.5.3 | **PE Subnet IP Capacity** | Calculate usable IPs from CIDR (2^(32-prefix) - 5 reserved). Compare against current `ipConfigurations`. Alert at 75%, fail at 90%. Offer HSPE or expansion. | [Private endpoints](https://learn.microsoft.com/azure/private-link/private-endpoint-overview) |
| 2.5.4 | **HSPE Enablement** | Enable `privateEndpointVNetPolicies=Basic` on VNet for >16 PEs per subnet. Retry with backoff. Pre-update subnet `privateEndpointNetworkPolicies`. | [HSPE](https://learn.microsoft.com/azure/virtual-network/how-to-create-a-high-scale-private-endpoint-enabled-virtual-network) |
| 2.5.5 | **Subnet Existence & Delegation** | Verify required subnets exist. Validate delegations match service requirements (e.g., `Microsoft.App/environments` for Container Apps, `Microsoft.Sql/managedInstances` for SQL MI, `Microsoft.DBforPostgreSQL/flexibleServers` for PostgreSQL). | [Subnet delegation](https://learn.microsoft.com/azure/virtual-network/manage-subnet-delegation) |
| 2.5.6 | **NSG Compatibility** | Verify NSGs don't block required traffic for delegated subnets. Some services don't support NSGs on their subnets (e.g., `GatewaySubnet` should not have NSGs with some gateway configs). | [NSG rules](https://learn.microsoft.com/azure/virtual-network/manage-network-security-group) |
| 2.5.7 | **VNet Peering State** | If VNet peering is required, verify peering state is `Connected` not `Disconnected` or `Initiated`. Validate both sides of the peering. | [VNet peering](https://learn.microsoft.com/azure/virtual-network/virtual-network-peering-overview) |
| 2.5.8 | **DNS Configuration** | Verify custom DNS servers (if configured) are reachable before deploying PE-based services. Incorrect DNS prevents PE resolution. | [Private DNS](https://learn.microsoft.com/azure/private-link/private-endpoint-dns) |
| 2.5.9 | **Service Endpoint Compatibility** | Verify service endpoints and private endpoints aren't conflicting. Some configurations require one or the other, not both. | [Service endpoints](https://learn.microsoft.com/azure/virtual-network/virtual-network-service-endpoints-overview) |

### 2.6 Pre-Clean & State Remediation (Universal)

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 2.6.1 | **Orphaned Diagnostic Settings** | Remove stale diagnostic settings that reference deleted Log Analytics workspaces or Event Hubs. Query via REST API, delete orphaned entries. | [Diagnostic settings](https://learn.microsoft.com/azure/azure-monitor/essentials/diagnostic-settings) |
| 2.6.2 | **Key Vault Public Access Temporary Enable** | Temporarily enable Key Vault public access for deployment operations. Record original state for post-deployment restore. Wait 30s for ACL propagation. | [Key Vault networking](https://learn.microsoft.com/azure/key-vault/general/how-to-azure-key-vault-network-security) |
| 2.6.3 | **Backend Storage Network Enable** | For Terraform backends with restricted networking, temporarily enable access. Export flags for `always()` cleanup step. | [Storage networking](https://learn.microsoft.com/azure/storage/common/storage-network-security) |
| 2.6.4 | **Terraform State Import** | Import existing Azure resources into Terraform state before apply to prevent "already exists" errors. Check-before-import pattern. | [Terraform import](https://developer.hashicorp.com/terraform/cli/commands/import) |
| 2.6.5 | **Lock Removal for Updates** | Check for `CanNotDelete` or `ReadOnly` resource locks that prevent modifications. Log lock details, temporarily remove if authorized, restore after deployment. | [Resource locks](https://learn.microsoft.com/azure/azure-resource-manager/management/lock-resources) |
| 2.6.6 | **Policy Compliance Check** | Query Azure Policy compliance for target resource group. Identify policies that may block deployment (deny effects). Pre-test with what-if to detect policy violations. | [Azure Policy](https://learn.microsoft.com/azure/governance/policy/overview) |
| 2.6.7 | **Blueprint Assignment Check** | Verify no conflicting Azure Blueprint assignments that might override deployed configurations. | [Azure Blueprints](https://learn.microsoft.com/azure/governance/blueprints/overview) |

---

## 3. Deployment Execution Checks (Universal)

### 3.1 Deployment Mode & Strategy

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 3.1.1 | **ARM What-If Analysis** | Execute `az deployment group what-if` before deploy. Parse add/modify/delete resource counts. Non-blocking but provides change visibility. | [What-if](https://learn.microsoft.com/azure/azure-resource-manager/templates/deploy-what-if) |
| 3.1.2 | **ARM Validate Operation** | Execute `az deployment group validate` for template-only validation. Catches parameter, type, and reference errors. | [ARM validation](https://learn.microsoft.com/azure/azure-resource-manager/templates/deploy-rest#validate) |
| 3.1.3 | **Terraform Plan** | Generate `terraform plan -out=tfplan`. Parse resource counts. Store binary for apply. Detect destructive changes. | [Terraform plan](https://developer.hashicorp.com/terraform/cli/commands/plan) |
| 3.1.4 | **Incremental Deployment Mode** | Always use `--mode Incremental` for Bicep to preserve existing resources. Never use `Complete` mode in production without explicit approval. | [Deployment modes](https://learn.microsoft.com/azure/azure-resource-manager/templates/deployment-modes) |
| 3.1.5 | **Sequential Parallelism** | Use `-parallelism=1` for Terraform when deploying networking resources (prevents 409 Conflict errors). Increase for compute-only workloads. | N/A (best practice) |
| 3.1.6 | **Template Spec Fallback** | For templates exceeding ARM API size limits (HTTP 413), auto-create Template Spec. Deploy via `--template-spec`. Cleanup on success. | [Template Specs](https://learn.microsoft.com/azure/azure-resource-manager/templates/template-specs) |
| 3.1.7 | **Deployment Scope Validation** | Verify deployment scope matches template scope: resource group, subscription, management group, or tenant level. Mismatched scopes cause immediate failure. | [Deployment scopes](https://learn.microsoft.com/azure/azure-resource-manager/templates/deploy-to-subscription) |
| 3.1.8 | **Dependency Ordering** | Validate `dependsOn` chains are correct. Ensure parent resources deploy before children. For multi-module deployments, validate inter-module dependencies. | [Resource dependencies](https://learn.microsoft.com/azure/azure-resource-manager/templates/resource-dependency) |

### 3.2 Error Handling & Retry Logic (Universal)

| # | Error Pattern | Category | Retryable | Remediation | Wait Time |
|---|---------------|----------|-----------|-------------|-----------|
| 3.2.1 | `TooManyRequests` / `429` | ARM Throttling | Yes | Exponential backoff, respect `Retry-After` header | 30-300s |
| 3.2.2 | `ServiceUnavailable` / `503` | Transient | Yes | Exponential backoff with jitter | 30-180s |
| 3.2.3 | `InternalServerError` / `500` | Transient | Yes | Exponential backoff | 30-180s |
| 3.2.4 | `Conflict` / `409` | Race Condition | Yes | Wait + retry, check resource state | 60s |
| 3.2.5 | `Another update operation is in progress` | Concurrent | Yes | Wait for in-progress operation | 60-120s |
| 3.2.6 | `RetryableError` | Generic Transient | Yes | Exponential backoff | 30-180s |
| 3.2.7 | `CustomDomainInUse` | Soft-Delete Conflict | Yes | Re-purge soft-deleted resource + wait | 120s |
| 3.2.8 | `OperationNotAllowed` | Resource State | Yes | Cancel conflicting operation (e.g., VMSS rolling upgrade) | 45s |
| 3.2.9 | `PublicIPAddressCannotBeDeleted` | Resource Dependency | Yes | Detach from parent resource (firewall/gateway) first | 60s |
| 3.2.10 | `AccountProvisioningStateInvalid` | ARM Provisioning | Yes | Wait for provisioning to complete | 15-45s |
| 3.2.11 | `ResourceProviderExtensionError` | Provider | Yes | Wait + retry | 30s |
| 3.2.12 | `AuthorizationFailure` / `403` | RBAC Propagation | Yes | Wait 60s for Azure AD replication | 60s |
| 3.2.13 | `DeploymentActiveError` | Active Deployment | Yes | Wait for active deployment to finish | 120s |
| 3.2.14 | `SubscriptionNotRegistered` | Provider Missing | Yes | Register provider, wait, retry | 60-300s |
| 3.2.15 | `MissingSubscriptionRegistration` | Feature Missing | Yes | Register feature, wait, retry | 60-300s |
| 3.2.16 | `ResourceGroupNotFound` | Missing RG | No | Create RG first | N/A |
| 3.2.17 | `InvalidParameter` | Config Error | No | Fix parameter file | N/A |
| 3.2.18 | `InvalidTemplateDeployment` | Template Error | No | Fix template syntax/references | N/A |
| 3.2.19 | `QuotaExceeded` | Capacity | No | Request quota increase | N/A |
| 3.2.20 | `SkuNotAvailable` | Regional Limit | No | Choose different region/SKU | N/A |
| 3.2.21 | `SubnetIsFull` | IP Exhaustion | No | Expand subnet CIDR or enable HSPE | N/A |
| 3.2.22 | `NameConflict` (soft-delete) | Naming | No | Purge or increment version | N/A |
| 3.2.23 | `PolicyViolation` | Compliance | No | Modify resource config or request policy exemption | N/A |
| 3.2.24 | `LinkedAuthorizationFailed` | Cross-Scope RBAC | No | Grant permissions on linked resource | N/A |
| 3.2.25 | `LocationNotAvailableForResourceType` | Regional | No | Choose different region | N/A |
| 3.2.26 | `MarketplacePurchaseEligibility` | Marketplace | No | Accept marketplace terms or choose alternative | N/A |
| 3.2.27 | `OSProvisioningTimedOut` | VM Boot | Conditional | Extend timeout, check custom script, verify image | 300-600s |
| 3.2.28 | `VMExtensionProvisioningError` | VM Extension | Conditional | Check extension logs, verify prerequisites | 60-300s |

### 3.3 RBAC Propagation & Timing

| # | Check | Description | Wait Time | MS Doc Reference |
|---|-------|-------------|-----------|-----------------|
| 3.3.1 | **Azure AD Replication Delay** | After creating managed identities or role assignments, wait for Azure AD replication across all regions. | 60-300s (configurable) | [RBAC propagation](https://learn.microsoft.com/azure/role-based-access-control/troubleshoot-limits) |
| 3.3.2 | **AI Foundry Identity Polling** | Adaptive polling: 0-3min→10s intervals, 3-10min→30s, 10min+→45s. Configurable timeout (default 900s). Fatal error detection. Throttling backoff. | Up to 900s | [Managed identity](https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/overview) |
| 3.3.3 | **Service Principal Propagation** | After creating service principals, verify they're queryable via `az ad sp show` before using in deployments. | 30-120s | [Entra ID](https://learn.microsoft.com/entra/fundamentals/whatis) |
| 3.3.4 | **Cross-Tenant Permissions** | For multi-tenant scenarios, verify guest user permissions are propagated before deployment. | 60-300s | [B2B collaboration](https://learn.microsoft.com/entra/external-id/what-is-b2b) |

### 3.4 Idempotency Patterns (Universal)

| # | Pattern | Description | MS Doc Reference |
|---|---------|-------------|-----------------|
| 3.4.1 | **Check-Before-Create** | Use `az resource show --ids` or `terraform state list` to check existence before creation. Skip if exists. | [ARM incremental](https://learn.microsoft.com/azure/azure-resource-manager/templates/deployment-modes) |
| 3.4.2 | **State Cleanup Before Import** | Execute `terraform state rm` before `terraform import` to prevent "already in state" errors. | [Terraform import](https://developer.hashicorp.com/terraform/cli/commands/import) |
| 3.4.3 | **Idempotent ARM Deployment** | ARM Incremental mode is inherently idempotent — redeploys update existing resources. Verify by checking deployment provisioning state. | [Deployment modes](https://learn.microsoft.com/azure/azure-resource-manager/templates/deployment-modes) |
| 3.4.4 | **Private DNS Import Loop** | For Terraform: import Private DNS zones in a loop until plan converges (no new imports detected). | N/A (AILZ pattern) |
| 3.4.5 | **Defender First-Deploy Guard** | Deploy subscription-level resources only on first deployment (when marker resource doesn't exist). Skip on redeployments to avoid concurrent update conflicts. | N/A (AILZ pattern) |

---

## 4. Post-Deployment Validation Checks (Universal)

### 4.1 Resource Provisioning State Verification

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 4.1.1 | **Provisioning State Check (All Resources)** | For every deployed resource, verify `provisioningState == Succeeded`. Query via `az resource show --ids` or service-specific commands. Report non-succeeded states. | [Deployment history](https://learn.microsoft.com/azure/azure-resource-manager/templates/deployment-history) |
| 4.1.2 | **Deployment Output Capture** | Capture all deployment outputs for downstream consumers. For Terraform: `terraform output -json`. For Bicep: `az deployment group show --query properties.outputs`. Archive as CI/CD artifacts. | [Outputs](https://learn.microsoft.com/azure/azure-resource-manager/templates/outputs) |
| 4.1.3 | **Resource Health Check** | Query Azure Resource Health API for newly deployed resources to detect platform-level issues not visible in provisioning state. | [Resource Health](https://learn.microsoft.com/azure/service-health/resource-health-overview) |
| 4.1.4 | **Activity Log Review** | Query Activity Log for deployment timeframe to detect warnings or partial failures not reflected in provisioning state. | [Activity Log](https://learn.microsoft.com/azure/azure-monitor/essentials/activity-log) |

### 4.2 Private Endpoint & DNS Validation

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 4.2.1 | **PE Connection State** | Verify `privateLinkServiceConnectionState.status == Approved` and `provisioningState == Succeeded` for each PE. | [Private endpoints](https://learn.microsoft.com/azure/private-link/private-endpoint-overview) |
| 4.2.2 | **DNS Resolution to Private IP** | Resolve each PE-connected FQDN via `nslookup`. Verify result is a private IP (10.x.x.x, 172.16-31.x.x, 192.168.x.x). Alert if resolving to public IP. | [PE DNS](https://learn.microsoft.com/azure/private-link/private-endpoint-dns) |
| 4.2.3 | **DNS Zone Group Verification** | Verify DNS zone groups are configured on PEs for automatic A-record registration. | [DNS zone groups](https://learn.microsoft.com/azure/private-link/private-endpoint-dns) |
| 4.2.4 | **SPL Provisioning + Approval** | For AI Search: wait for SPL `provisioningState == Succeeded`, verify `status == Approved`. Auto-approve pending connections. | [Search SPL](https://learn.microsoft.com/azure/search/search-indexer-howto-access-private) |

### 4.3 Security Hardening (Post-Deployment)

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 4.3.1 | **Key Vault Public Access Disable** | Re-disable `publicNetworkAccess` after deployment. Restore original ACL. Verify = `Disabled`. | [Key Vault networking](https://learn.microsoft.com/azure/key-vault/general/how-to-azure-key-vault-network-security) |
| 4.3.2 | **Storage Shared Key Disable** | Disable `allowSharedKeyAccess`. Enforce RBAC-only authentication. | [Prevent shared key](https://learn.microsoft.com/azure/storage/common/shared-key-authorization-prevent) |
| 4.3.3 | **AI Foundry Network ACLs** | Set `networkAcls.bypass=None` and `defaultAction=Deny` to enforce PE-only access. | [Cognitive Services networking](https://learn.microsoft.com/azure/ai-services/cognitive-services-virtual-networks) |
| 4.3.4 | **Backend Storage Restore** | Always-run step to restore Terraform backend storage original network configuration. | [Storage networking](https://learn.microsoft.com/azure/storage/common/storage-network-security) |
| 4.3.5 | **TLS Version Enforcement** | Verify all deployed services enforce TLS 1.2+ minimum. Check Storage, SQL, Redis, Web Apps, Functions. | [TLS enforcement](https://learn.microsoft.com/azure/storage/common/transport-layer-security-configure-minimum-version) |
| 4.3.6 | **HTTPS-Only Enforcement** | Verify web-facing services (App Service, Functions, APIM, Application Gateway) enforce HTTPS-only. | [HTTPS enforcement](https://learn.microsoft.com/azure/app-service/configure-ssl-bindings) |
| 4.3.7 | **Managed Identity Verification** | Verify system-assigned managed identities are enabled on all applicable resources. Confirm `principalId` is non-empty. | [Managed identities](https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/overview) |
| 4.3.8 | **Encryption at Rest Verification** | Verify encryption is enabled: Storage (AES-256), SQL (TDE), Cosmos DB (always encrypted), Disks (SSE+PMK or CMK). | [Azure encryption](https://learn.microsoft.com/azure/security/fundamentals/encryption-overview) |
| 4.3.9 | **Public Access Audit** | Scan all deployed resources for unintended public access. Flag any resource with `publicNetworkAccess=Enabled` unless explicitly required. | [Network security](https://learn.microsoft.com/azure/security/fundamentals/network-overview) |
| 4.3.10 | **Diagnostic Settings Verification** | Verify diagnostic settings exist on all deployed resources routing to Log Analytics and/or Storage. | [Diagnostic settings](https://learn.microsoft.com/azure/azure-monitor/essentials/diagnostic-settings) |
| 4.3.11 | **Lock Application** | Apply `CanNotDelete` locks on production resource groups and critical resources (Key Vault, databases, storage) to prevent accidental deletion. | [Resource locks](https://learn.microsoft.com/azure/azure-resource-manager/management/lock-resources) |

### 4.4 Connectivity & Functional Validation

| # | Check | Description | MS Doc Reference |
|---|-------|-------------|-----------------|
| 4.4.1 | **Service Endpoint Reachability** | For each deployed service, verify its endpoint is reachable (HTTP 200/healthy) from the deployment context or a designated test agent. | N/A |
| 4.4.2 | **Database Connectivity** | For database services, verify connection using managed identity or connection string. Execute a simple query (`SELECT 1`). | N/A |
| 4.4.3 | **Key Vault Secret Access** | Verify the deploying identity can read a test secret from Key Vault to confirm RBAC and network configuration. | [Key Vault access](https://learn.microsoft.com/azure/key-vault/general/security-features) |
| 4.4.4 | **Storage Blob Access** | For Storage Accounts, verify blob read/write access via managed identity. Create and delete a test blob. | [Storage RBAC](https://learn.microsoft.com/azure/storage/blobs/authorize-access-azure-active-directory) |

---

## 5. Service-Specific Pre/Post-Deployment Checks

### 5.1 Compute Services

#### 5.1.1 Virtual Machines (VMs) & VM Scale Sets (VMSS)

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **VM Image Availability** | Verify publisher/offer/SKU/version exists in target region via `az vm image list`. Accept marketplace terms if required via `az vm image terms accept`. | [VM images](https://learn.microsoft.com/azure/virtual-machines/linux/cli-ps-findimage) |
| Pre | **VM SKU Capacity** | Check `NotAvailableForSubscription` restrictions via `az vm list-skus`. Report zone and location-level restrictions. | [VM SKU availability](https://learn.microsoft.com/azure/virtual-machines/vm-usage) |
| Pre | **vCPU Quota (Family-Level)** | Check family-specific quotas (Standard DSv3, Standard ESv4, etc.) not just total regional. `az vm list-usage --location --query "[?name.localizedValue=='Standard DSv3 Family vCPUs']"`. | [Quotas](https://learn.microsoft.com/azure/quotas/view-quotas) |
| Pre | **Availability Zone Support** | Detect AZs for selected SKU. Fall back to regional if no zones. | [AZ overview](https://learn.microsoft.com/azure/reliability/availability-zones-overview) |
| Pre | **Disk Encryption Support** | Verify `EncryptionAtHost` feature is registered for the subscription if host-level encryption is required. | [Encryption at host](https://learn.microsoft.com/azure/virtual-machines/linux/disks-enable-host-based-encryption-cli) |
| Pre | **Proximity Placement Group Compatibility** | Verify selected VM SKU is compatible with target proximity placement group (PPG) if specified. Not all SKUs can be co-located. | [PPG](https://learn.microsoft.com/azure/virtual-machines/co-location) |
| Pre | **Accelerated Networking Check** | Verify selected VM SKU supports accelerated networking if enabled. Check via `az vm list-skus --query "[?capabilities[?name=='AcceleratedNetworkingEnabled']]"`. | [Accelerated Networking](https://learn.microsoft.com/azure/virtual-network/accelerated-networking-overview) |
| Pre | **Entra Device Conflicts** | Query Entra ID for hostname conflicts matching VMSS prefix pattern. | [Device registration](https://learn.microsoft.com/entra/identity/devices/overview) |
| Pre | **VMSS Rolling Upgrade Cancel** | If replacing VMSS, cancel active rolling upgrades via REST API first. | [VMSS upgrades](https://learn.microsoft.com/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-upgrade-policy) |
| Post | **Provisioning State** | Verify VM/VMSS `provisioningState == Succeeded`. | N/A |
| Post | **AAD Login Extension Status** | Verify `AADLoginForWindows` or `AADSSHLoginForLinux` extension succeeded. Do NOT reinstall on failure (causes race condition). | [AAD Login](https://learn.microsoft.com/entra/identity/devices/howto-vm-sign-in-azure-ad-windows) |
| Post | **Instance Health** | For VMSS, verify all instances are in `Healthy` or `Running` state. | [Instance health](https://learn.microsoft.com/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-health-extension) |
| Post | **Update Manager Assignment** | Create maintenance assignment for scheduled patching. Check existing, update if wrong config. | [Update Manager](https://learn.microsoft.com/azure/update-manager/overview) |
| Post | **Extension Status** | Verify all VM extensions provisioned successfully. Check `az vm extension list`. | [VM extensions](https://learn.microsoft.com/azure/virtual-machines/extensions/overview) |

#### 5.1.2 Azure Kubernetes Service (AKS)

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **AKS Version Availability** | Verify target K8s version is available in region via `az aks get-versions --location`. | [AKS versions](https://learn.microsoft.com/azure/aks/supported-kubernetes-versions) |
| Pre | **Node Pool SKU Capacity** | Check VM SKU capacity for all node pools (system + user). Same checks as VMSS. | [Node pools](https://learn.microsoft.com/azure/aks/create-node-pools) |
| Pre | **Pod CIDR / Service CIDR / DNS CIDR** | Verify network CIDRs don't overlap with VNet, subnets, or existing AKS clusters. Validate per-CNI requirements (Azure CNI Overlay, kubenet, Azure CNI). | [AKS networking](https://learn.microsoft.com/azure/aks/concepts-network) |
| Pre | **Subnet Size for CNI** | Azure CNI: subnet must have enough IPs for max_pods × node_count + nodes. Kubenet: subnet only needs IPs for nodes. Azure CNI Overlay: minimal subnet requirements. | [Azure CNI](https://learn.microsoft.com/azure/aks/concepts-network#azure-cni-networking) |
| Pre | **AKS Feature Flags** | Verify preview features are registered (e.g., `EnableWorkloadIdentityPreview`). | [AKS features](https://learn.microsoft.com/azure/aks/cluster-configuration) |
| Pre | **Container Registry Access** | Verify AKS managed identity has `AcrPull` on target ACR. Or verify `--attach-acr` will be used. | [AKS + ACR](https://learn.microsoft.com/azure/aks/cluster-container-registry-integration) |
| Pre | **Authorized IP Ranges** | If `--api-server-authorized-ip-ranges` is set, verify CI/CD runner IP is included. | [AKS API access](https://learn.microsoft.com/azure/aks/api-server-authorized-ip-ranges) |
| Post | **Cluster Provisioning** | Verify `provisioningState == Succeeded` and `powerState.code == Running`. | N/A |
| Post | **Node Pool Health** | Verify all node pools have desired node count and nodes are `Ready`. | N/A |
| Post | **Kubectl Connectivity** | Retrieve kubeconfig and verify `kubectl get nodes` returns healthy nodes. | N/A |
| Post | **Workload Identity** | Verify federated identity credentials are configured if enabled. | [Workload identity](https://learn.microsoft.com/azure/aks/workload-identity-overview) |

#### 5.1.3 Azure App Service & Azure Functions

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **App Service Plan SKU** | Verify plan SKU (F1, B1, S1, P1v3, I1v2) is available in region. ASE requires dedicated subnet. | [App Service plans](https://learn.microsoft.com/azure/app-service/overview-hosting-plans) |
| Pre | **Runtime Stack Availability** | Verify runtime/version (.NET 8, Node 20, Python 3.11, Java 17) supported on target OS. | [Runtime versions](https://learn.microsoft.com/azure/app-service/configure-language-dotnetcore) |
| Pre | **Slot Limits** | Verify slot count within plan limit (Standard: 5, Premium: 20, Isolated: 20). | [Deployment slots](https://learn.microsoft.com/azure/app-service/deploy-staging-slots) |
| Pre | **VNet Integration Subnet** | Verify delegation `Microsoft.Web/serverFarms` and sufficient IPs (one per instance). | [VNet integration](https://learn.microsoft.com/azure/app-service/overview-vnet-integration) |
| Pre | **Functions Storage** | Azure Functions requires a Storage Account. Verify it exists for `AzureWebJobsStorage`. | [Functions storage](https://learn.microsoft.com/azure/azure-functions/storage-considerations) |
| Post | **Site Running State** | Verify `state == Running` via `az webapp show --query state`. | N/A |
| Post | **Health Endpoint** | Hit `/health` or `/` and verify HTTP 200. | N/A |
| Post | **Custom Domain/SSL** | Verify DNS resolution and SSL binding if configured. | [Custom domains](https://learn.microsoft.com/azure/app-service/app-service-web-tutorial-custom-domain) |
| Post | **Managed Identity** | Verify system-assigned MI enabled and `principalId` populated. | N/A |

#### 5.1.4 Azure Container Apps

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Environment State** | Verify environment exists or will be created. | [Container Apps](https://learn.microsoft.com/azure/container-apps/overview) |
| Pre | **Subnet Delegation** | Verify `Microsoft.App/environments` delegation. Subnet ≥ /23 consumption, /21 workload profiles. | [Networking](https://learn.microsoft.com/azure/container-apps/networking) |
| Pre | **Registry Access** | Verify managed identity or admin creds can pull from target registry. | N/A |
| Post | **App Running** | Verify `runningStatus == Running`. Check revision state. | N/A |
| Post | **Ingress Endpoint** | If ingress enabled, verify FQDN accessible. | N/A |

#### 5.1.5 Azure Batch

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Batch Account Quota** | Verify account quota (default 3/subscription/region). | [Batch quotas](https://learn.microsoft.com/azure/batch/batch-quota-limit) |
| Pre | **Pool VM SKU** | Verify pool SKU in Batch-supported sizes. | [Batch pool sizes](https://learn.microsoft.com/azure/batch/batch-pool-vm-sizes) |
| Post | **Account State** | Verify `provisioningState == Succeeded`. | N/A |

### 5.2 Data & AI Services

#### 5.2.1 Azure AI Foundry / OpenAI / Cognitive Services

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Model Availability** | Verify model via `az cognitiveservices model list --location`. Auto-skip unavailable. | [Models](https://learn.microsoft.com/azure/ai-services/openai/concepts/models) |
| Pre | **Subdomain Availability** | Check via `checkDomainAvailability` REST API. | [Subdomain](https://learn.microsoft.com/azure/ai-services/cognitive-services-custom-subdomains) |
| Pre | **Soft-Delete Purge** | Purge ALL soft-deleted. Wait 180s + verification. | [Recovery](https://learn.microsoft.com/azure/ai-services/manage-resources) |
| Pre | **TPM Quota** | Check tokens-per-minute quota for target models. | [Quotas](https://learn.microsoft.com/azure/ai-services/openai/how-to/quota) |
| Post | **Account Provisioning** | Verify succeeded. Check `publicNetworkAccess`, `disableLocalAuth`. | N/A |
| Post | **Model Deployments** | List models, verify each succeeded. | N/A |
| Post | **Network ACLs** | Verify `bypass=None`, `defaultAction=Deny` if PE-only. | [Networking](https://learn.microsoft.com/azure/ai-services/cognitive-services-virtual-networks) |
| Post | **Diagnostic Settings** | Verify Audit, RequestResponse, Trace to Log Analytics. | N/A |

#### 5.2.2 Azure SQL Database / SQL Managed Instance

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Server Name** | Globally unique. Check availability. | [SQL servers](https://learn.microsoft.com/azure/azure-sql/database/logical-servers) |
| Pre | **DTU/vCore Quota** | Verify DTU/vCore limits. `az sql elastic-pool list-editions --location`. | [SQL quotas](https://learn.microsoft.com/azure/azure-sql/database/resource-limits-logical-server) |
| Pre | **SQL MI Subnet** | Dedicated subnet, `Microsoft.Sql/managedInstances` delegation, ≥ /27, specific NSG rules. | [SQL MI networking](https://learn.microsoft.com/azure/azure-sql/managed-instance/connectivity-architecture-overview) |
| Pre | **Entra-Only Auth** | Verify AD admin set before disabling SQL auth. | [AD auth](https://learn.microsoft.com/azure/azure-sql/database/authentication-aad-only-authentication) |
| Pre | **Geo-Replication Region** | Verify secondary region supports same SKU/tier. | [Geo-replication](https://learn.microsoft.com/azure/azure-sql/database/active-geo-replication-overview) |
| Post | **Server Status** | Verify `state == Ready`. | N/A |
| Post | **TDE Enabled** | Verify Transparent Data Encryption on all databases. | [TDE](https://learn.microsoft.com/azure/azure-sql/database/transparent-data-encryption-tde-overview) |
| Post | **Firewall Rules** | No unintended `0.0.0.0-255.255.255.255`. PE approved. | N/A |
| Post | **Auditing** | Verify auditing to Log Analytics/Storage. | [SQL auditing](https://learn.microsoft.com/azure/azure-sql/database/auditing-overview) |

#### 5.2.3 Azure Database for PostgreSQL / MySQL Flexible Server

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Server Version** | Verify major version available in region. | [Supported versions](https://learn.microsoft.com/azure/postgresql/flexible-server/concepts-supported-versions) |
| Pre | **Network Mode** | Validate private access (VNet injection) requires delegated subnet. | [Networking](https://learn.microsoft.com/azure/postgresql/flexible-server/concepts-networking-private) |
| Pre | **HA Availability** | Zone-redundant HA not in all regions/SKUs. `az postgres flexible-server list-skus`. | [HA](https://learn.microsoft.com/azure/postgresql/flexible-server/concepts-high-availability) |
| Pre | **Storage Size** | Within limits (32 GB – 64 TB by SKU). | [Storage](https://learn.microsoft.com/azure/postgresql/flexible-server/concepts-storage) |
| Post | **Server State** | Verify `state == Ready`. | N/A |
| Post | **SSL Enforcement** | Verify `requireSecureTransport == ON`. | N/A |
| Post | **Backup Config** | Verify retention period and geo-redundant backup. | N/A |

#### 5.2.4 Azure Cosmos DB

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Soft-Delete Conflict** | Check restorable accounts for name conflicts. | [Recovery](https://learn.microsoft.com/azure/cosmos-db/configure-periodic-backup-restore) |
| Pre | **Name Availability** | Globally unique. `az cosmosdb check-name-exists`. | [Management](https://learn.microsoft.com/azure/cosmos-db/how-to-manage-database-account) |
| Pre | **Consistency Level** | Strong not available with multi-region writes. | [Consistency](https://learn.microsoft.com/azure/cosmos-db/consistency-levels) |
| Post | **Account Provisioning** | Verify succeeded. | N/A |
| Post | **Container Creation** | Verify containers/databases with correct partition keys. | N/A |
| Post | **RBAC Data Plane** | Verify `Cosmos DB Built-in Data Contributor` working. | [RBAC](https://learn.microsoft.com/azure/cosmos-db/how-to-setup-rbac) |

#### 5.2.5 Azure Cache for Redis

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **SKU Availability** | Premium required for VNet/PE/clustering. | [Redis SKUs](https://learn.microsoft.com/azure/azure-cache-for-redis/cache-overview#service-tiers) |
| Pre | **TLS Version** | TLS 1.2 minimum. | [Redis TLS](https://learn.microsoft.com/azure/azure-cache-for-redis/cache-remove-tls-10-11) |
| Pre | **Subnet (VNet)** | Premium with VNet requires dedicated subnet. | [Redis VNet](https://learn.microsoft.com/azure/azure-cache-for-redis/cache-how-to-premium-vnet) |
| Post | **Provisioning** | Verify succeeded. Check `hostName`, `sslPort`. | N/A |
| Post | **Connectivity** | Verify via redis-cli or SDK ping. | N/A |

#### 5.2.6 Azure Data Factory / Synapse Analytics

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Factory Name** | Globally unique. | [ADF naming](https://learn.microsoft.com/azure/data-factory/naming-rules) |
| Pre | **Managed VNet** | Verify region support if enabled. | [Managed VNet](https://learn.microsoft.com/azure/data-factory/managed-virtual-network-private-endpoint) |
| Pre | **SHIR Requirements** | On-premises connectivity/prerequisites. | [SHIR](https://learn.microsoft.com/azure/data-factory/create-self-hosted-integration-runtime) |
| Post | **Factory State** | Verify succeeded. | N/A |
| Post | **Linked Services** | Verify connectivity to target data stores. | N/A |

#### 5.2.7 Azure AI Search

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **SKU Capacity** | Query usages API. Fail if remaining = 0. | [Quotas](https://learn.microsoft.com/azure/search/search-limits-quotas-capacity) |
| Pre | **Semantic Search** | Verify semantic ranker available if required. | [Semantic search](https://learn.microsoft.com/azure/search/semantic-search-overview) |
| Post | **Status** | Verify `status == running`. | N/A |
| Post | **SPL Approval** | Verify provisioning + approval. Auto-approve pending. | [SPL](https://learn.microsoft.com/azure/search/search-indexer-howto-access-private) |

#### 5.2.8 Azure Databricks

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **VNet Injection Subnets** | Two subnets, `Microsoft.Databricks/workspaces` delegation, each ≥ /26. | [Databricks VNet](https://learn.microsoft.com/azure/databricks/administration-guide/cloud-configurations/azure/vnet-inject) |
| Pre | **Managed RG Name** | Verify auto-created managed RG name doesn't conflict. | N/A |
| Post | **Workspace State** | Verify succeeded. Workspace URL accessible. | N/A |

### 5.3 Networking Services

#### 5.3.1 Azure VPN Gateway / ExpressRoute

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **GatewaySubnet** | Exactly `GatewaySubnet`, ≥ /27, no NSGs. | [Gateway subnet](https://learn.microsoft.com/azure/vpn-gateway/vpn-gateway-about-vpn-gateway-settings#gwsub) |
| Pre | **Gateway SKU** | Verify SKU available. Zone-redundant requires AZ support. | [Gateway SKUs](https://learn.microsoft.com/azure/vpn-gateway/vpn-gateway-about-vpn-gateway-settings#gwsku) |
| Pre | **PIP Requirements** | Standard PIP for zone-redundant, Basic for non-zonal. | [Gateway PIP](https://learn.microsoft.com/azure/vpn-gateway/vpn-gateway-about-vpn-gateway-settings#pip) |
| Pre | **BGP ASN** | No conflict with Azure reserved ASN (65515). | [BGP](https://learn.microsoft.com/azure/vpn-gateway/vpn-gateway-bgp-overview) |
| Post | **Provisioning** | Takes 30-45 min. Verify succeeded. | N/A |
| Post | **Connection Status** | Verify `connectionStatus == Connected`. | N/A |
| Post | **BGP Peer Status** | Verify BGP peers and learned routes. | N/A |

#### 5.3.2 Azure Front Door / CDN / Traffic Manager

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Profile/Endpoint Name** | Globally unique (`{name}.azurefd.net`). | [Front Door](https://learn.microsoft.com/azure/frontdoor/front-door-overview) |
| Pre | **WAF Policy** | Verify mode and rule set compatibility. | [Front Door WAF](https://learn.microsoft.com/azure/web-application-firewall/afds/afds-overview) |
| Pre | **Custom Domain TXT** | Pre-configure `_dnsauth.{domain}` TXT record. | [Custom domains](https://learn.microsoft.com/azure/frontdoor/standard-premium/how-to-add-custom-domain) |
| Post | **Backend Health** | Verify health probes passing. | N/A |
| Post | **Routing** | Verify traffic routes correctly. | N/A |

#### 5.3.3 Azure Load Balancer

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **SKU** | Use Standard (Basic being retired). Standard requires Standard PIP. | [LB SKU](https://learn.microsoft.com/azure/load-balancer/skus) |
| Pre | **Backend Compatibility** | Same VNet. No mixing availability sets + VMSS. | [Backend pools](https://learn.microsoft.com/azure/load-balancer/backend-pool-management) |
| Post | **Health Probes** | Verify probes passing. | N/A |
| Post | **Backend Health** | Verify members `Healthy`. | N/A |

#### 5.3.4 Azure Firewall

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **AzureFirewallSubnet** | Exactly `/26`. | [Firewall deploy](https://learn.microsoft.com/azure/firewall/deploy-and-configure) |
| Pre | **PIP Detachment** | If replacing, detach PIP first. | N/A (AILZ pattern) |
| Pre | **Policy Hierarchy** | Verify parent policy inheritance. | [Firewall policy](https://learn.microsoft.com/azure/firewall/policy-rule-sets) |
| Post | **Provisioning** | Verify succeeded. | N/A |
| Post | **Route Propagation** | Verify 0.0.0.0/0 → Firewall on target subnets. | N/A |

#### 5.3.5 Azure Application Gateway / WAF

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Subnet** | Dedicated, ≥ /24 recommended. NSG: allow GatewayManager 65200-65535. | [App GW subnet](https://learn.microsoft.com/azure/application-gateway/configuration-infrastructure) |
| Pre | **SSL Certificate** | Verify valid, not expired. Key Vault access if KV integration. | [SSL config](https://learn.microsoft.com/azure/application-gateway/ssl-overview) |
| Post | **Backend Health** | `az network application-gateway show-backend-health`. | N/A |
| Post | **WAF Mode** | Verify correct mode (Detection/Prevention). | N/A |

### 5.4 Security & Identity Services

#### 5.4.1 Azure Key Vault

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Soft-Delete Purge** | Purge purgeable. Alert for purge-protected. | [Soft-delete](https://learn.microsoft.com/azure/key-vault/general/soft-delete-overview) |
| Pre | **Name Availability** | Globally unique. | N/A |
| Pre | **RBAC vs Access Policy** | Determine model. RBAC recommended. Can't mix both. | [RBAC](https://learn.microsoft.com/azure/key-vault/general/rbac-guide) |
| Pre | **Network Rules** | Temporarily enable public for deployment. | [Networking](https://learn.microsoft.com/azure/key-vault/general/how-to-azure-key-vault-network-security) |
| Post | **Public Access Disable** | Verify `publicNetworkAccess == Disabled`. | N/A |
| Post | **Purge Protection** | Verify `enablePurgeProtection == true` for prod. | N/A |
| Post | **RBAC Assignments** | Verify Secrets User/Officer, Crypto User/Officer. | N/A |

#### 5.4.2 Microsoft Defender for Cloud

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **First-Deploy Guard** | Skip on redeployments to avoid concurrent conflicts. | [Defender](https://learn.microsoft.com/azure/defender-for-cloud/defender-for-cloud-introduction) |
| Pre | **Pricing Tier** | Determine plans (AI, Storage, KV, ACR, SQL, K8s). | [Plans](https://learn.microsoft.com/azure/defender-for-cloud/defender-for-cloud-introduction#protect-cloud-workloads) |
| Post | **Plan Activation** | Verify active at subscription level. | N/A |

#### 5.4.3 Azure Policy

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Policy Compatibility** | Query deny-effect policies that may block deployment. | [Policy](https://learn.microsoft.com/azure/governance/policy/overview) |
| Pre | **Initiative Assignment** | Verify CIS/NIST/PCI DSS can assign without conflicts. | [Compliance](https://learn.microsoft.com/azure/governance/policy/samples/built-in-initiatives) |
| Post | **Compliance State** | Query compliance. Remediate non-compliant. | N/A |

### 5.5 Messaging & Integration Services

#### 5.5.1 Azure Event Hubs / Service Bus

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Namespace Name** | Globally unique. Check availability. | [Event Hubs](https://learn.microsoft.com/azure/event-hubs/event-hubs-create) |
| Pre | **Tier** | Premium required for VNet/PE, large messages, schema registry. | [Tiers](https://learn.microsoft.com/azure/event-hubs/event-hubs-quotas) |
| Pre | **Partition Count** | Immutable after creation. Plan correctly (2-32 Standard, up to 2000 Dedicated). | [Partitions](https://learn.microsoft.com/azure/event-hubs/event-hubs-scalability) |
| Pre | **Capture Storage** | Verify target Storage/Data Lake exists if Capture enabled. | [Capture](https://learn.microsoft.com/azure/event-hubs/event-hubs-capture-overview) |
| Post | **Namespace State** | Verify `status == Active`. | N/A |
| Post | **Entity Creation** | Verify Hubs/Queues/Topics created correctly. | N/A |

#### 5.5.2 Azure Logic Apps

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Plan Type** | Consumption vs. Standard. Standard requires dedicated hosting. | [Logic Apps](https://learn.microsoft.com/azure/logic-apps/logic-apps-overview) |
| Pre | **Connectors** | Verify required connectors available in region. | [Connectors](https://learn.microsoft.com/connectors/connector-reference/) |
| Post | **Workflow Status** | Verify definitions parseable and triggerable. | N/A |

### 5.6 IoT Services

#### 5.6.1 Azure IoT Hub

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Name** | Globally unique. | [IoT Hub](https://learn.microsoft.com/azure/iot-hub/iot-concepts-and-iot-hub) |
| Pre | **SKU & Units** | Within subscription limits. | [Quotas](https://learn.microsoft.com/azure/iot-hub/iot-hub-devguide-quotas-throttling) |
| Pre | **DPS Scope** | Verify DPS scope ID and enrollment config. | [DPS](https://learn.microsoft.com/azure/iot-dps/about-iot-dps) |
| Post | **Hub Status** | Verify `state == Active`. | N/A |
| Post | **Routing** | Verify routing endpoints connected. | N/A |

### 5.7 Storage Services

#### 5.7.1 Azure Storage Account

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **Name Availability** | 3-24 lowercase alphanumeric, globally unique. `az storage account check-name`. | [Overview](https://learn.microsoft.com/azure/storage/common/storage-account-overview) |
| Pre | **HNS Decision** | ADLS Gen2 HNS must be enabled at creation — cannot add later. Irreversible. | [ADLS Gen2](https://learn.microsoft.com/azure/storage/blobs/data-lake-storage-introduction) |
| Pre | **Replication Type** | Verify LRS/ZRS/GRS/GZRS available. ZRS requires AZ support. | [Redundancy](https://learn.microsoft.com/azure/storage/common/storage-redundancy) |
| Pre | **Kind** | `StorageV2` recommended. `BlockBlobStorage` for premium. | [Account types](https://learn.microsoft.com/azure/storage/common/storage-account-overview#types-of-storage-accounts) |
| Post | **Shared Key Disable** | Disable `allowSharedKeyAccess`. | [Prevent shared key](https://learn.microsoft.com/azure/storage/common/shared-key-authorization-prevent) |
| Post | **HTTPS Only** | Verify `supportsHttpsTrafficOnly == true`. | N/A |
| Post | **TLS Version** | Verify `minimumTlsVersion == TLS1_2`. | N/A |
| Post | **Blob Public Access** | Verify `allowBlobPublicAccess == false` unless required. | N/A |

### 5.8 Monitoring & Management

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **LA Workspace Quota** | Verify daily ingestion cap and retention. | [LA quotas](https://learn.microsoft.com/azure/azure-monitor/logs/daily-cap) |
| Pre | **Duplicate AppInsights Cleanup** | Remove AVM-created duplicates. | N/A (AILZ pattern) |
| Post | **Workspace State** | Verify succeeded. | N/A |
| Post | **Data Ingestion** | Verify data flowing (may take 5-15 min). | N/A |
| Post | **Diagnostic Settings** | Verify all resources have settings. | [Diagnostics](https://learn.microsoft.com/azure/azure-monitor/essentials/diagnostic-settings) |

### 5.9 Migration-Specific Services

| Phase | Check | Description | MS Doc Reference |
|-------|-------|-------------|-----------------|
| Pre | **DMS SKU** | Premium for online/continuous migration. | [DMS](https://learn.microsoft.com/azure/dms/dms-overview) |
| Pre | **Source Connectivity** | Verify DMS can reach source databases. | [DMS networking](https://learn.microsoft.com/azure/dms/known-issues-troubleshooting-dms) |
| Pre | **Target Readiness** | Verify target Azure database provisioned. | N/A |
| Pre | **ASR Vault** | Verify vault in target region. Check replication policy. | [ASR](https://learn.microsoft.com/azure/site-recovery/site-recovery-overview) |
| Pre | **ASR Target Capacity** | Verify target region has VM SKU capacity. | [Support matrix](https://learn.microsoft.com/azure/site-recovery/azure-to-azure-support-matrix) |
| Post | **Migration Status** | Verify `state == Succeeded`. | N/A |
| Post | **Replication Health** | Verify `replicationHealth == Normal`. Check RPO. | N/A |

### 5.10 Additional Services

#### APIM, ACR, Fabric, SignalR, Notification Hubs, Bot Service

| Service | Pre Checks | Post Checks | Key MS Doc |
|---------|-----------|-------------|-----------|
| **API Management** | Soft-delete purge, SKU availability, VNet mode (External/Internal), subnet for Premium | Gateway endpoint accessible, PE connectivity | [APIM tiers](https://learn.microsoft.com/azure/api-management/api-management-features) |
| **Container Registry** | Name availability (5-50 alphanumeric), SKU features (Premium for geo-rep/PE/CMK) | Login verification, admin disabled | [ACR SKUs](https://learn.microsoft.com/azure/container-registry/container-registry-skus) |
| **Microsoft Fabric** | Region availability, SKU selection (F2-F64) | Capacity active | [Fabric regions](https://learn.microsoft.com/fabric/admin/region-availability) |
| **Azure SignalR** | Name availability, SKU (Premium for PE) | Service healthy | [SignalR](https://learn.microsoft.com/azure/azure-signalr/signalr-overview) |
| **Notification Hubs** | Namespace name, platform credentials (APNs/FCM/WNS) | Hub accessible | [Notification Hubs](https://learn.microsoft.com/azure/notification-hubs/notification-hubs-push-notification-overview) |
| **Bot Service** | App ID existence+conflict, endpoint validation, Entra SP | Channels configured, telemetry wired | [Bot Service](https://learn.microsoft.com/azure/bot-service/bot-builder-authentication) |

---

## 6. Cross-Cutting Deployment Patterns

### 6.1 Dependency-Aware Ordering (Recommended Universal Sequence)

| Order | Category | Resources | Depends On |
|-------|----------|-----------|------------|
| 1 | **Foundation** | Resource Groups, Management Groups, Policy Assignments, RBAC | None |
| 2 | **Networking Core** | VNets, Subnets, NSGs, Route Tables, Private DNS Zones | Foundation |
| 3 | **Networking Advanced** | VPN/ExpressRoute Gateways, Firewall, NAT Gateway, Load Balancers | Networking Core |
| 4 | **Identity & Security** | Key Vault, Managed Identities, Certificates, Defender for Cloud | Foundation, Networking |
| 5 | **Monitoring** | Log Analytics, App Insights, Diagnostic Settings | Foundation |
| 6 | **Data Platform** | Storage, SQL, CosmosDB, PostgreSQL, MySQL, Redis, Event Hubs | Networking, Identity |
| 7 | **AI/ML Platform** | AI Foundry, OpenAI, AI Search, Cognitive Services, Databricks | Networking, Data, Identity |
| 8 | **Compute & Containers** | VMs/VMSS, AKS, App Service, Container Apps, Functions, Batch | Networking, Identity, Data |
| 9 | **Integration** | APIM, Logic Apps, Data Factory, Event Grid, Service Bus | Compute, Data |
| 10 | **Edge & IoT** | IoT Hub, Edge, Digital Twins, DPS | Networking, Identity |
| 11 | **Private Endpoints** | All PE resources (dedicated phase to avoid dependency cycles) | Networking, Target Resources |
| 12 | **Security Hardening** | Disable public access, shared keys, apply locks, final audits | All resources deployed |

### 6.2 Multi-Region Deployment Checks

| # | Check | Description |
|---|-------|-------------|
| 6.2.1 | **Region Pair Validation** | Verify primary and secondary regions are Azure paired for GRS/GZRS. |
| 6.2.2 | **Service Parity** | Verify all required services/SKUs available in BOTH regions. |
| 6.2.3 | **Network Connectivity** | Verify VNet peering or VPN between regions. |
| 6.2.4 | **DNS Failover** | Verify global DNS (Traffic Manager/Front Door) configured. |
| 6.2.5 | **Data Replication** | Verify geo-replication healthy (SQL, Cosmos DB, Storage). |
| 6.2.6 | **Latency Baseline** | Measure cross-region latency for SLA compliance. |

### 6.3 Compliance & Regulatory Checks

| # | Check | Industries | Description |
|---|-------|-----------|-------------|
| 6.3.1 | **Data Residency** | All | Verify data-at-rest within specified boundaries (EU, US, country). |
| 6.3.2 | **Encryption Standards** | Financial, Healthcare, GOV | AES-256, RSA-2048+, TLS 1.2+. CMK where required. |
| 6.3.3 | **Audit Logging** | All regulated | All operations logged. Retention ≥ 90 days (365+ for regulated). |
| 6.3.4 | **Network Isolation** | Financial, Healthcare, GOV | PE-only access. No public endpoints. |
| 6.3.5 | **Identity Governance** | All | Named identities only, MFA, JIT for admin. |
| 6.3.6 | **HIPAA BAA** | Healthcare | Services HIPAA BAA-eligible, BAA in place. |
| 6.3.7 | **PCI DSS** | Financial/Retail | CDE isolation, segmentation, logging. |
| 6.3.8 | **SOC 2** | All | Logical access controls, change management, monitoring. |
| 6.3.9 | **FedRAMP/ITAR** | Government | Azure Government regions if required. FedRAMP authorized services. |
| 6.3.10 | **GDPR** | EU operations | Data processing agreements, right-to-erasure, DPO notification. |

### 6.4 Artifact Management

| Artifact | Purpose | Retention |
|----------|---------|-----------|
| IaC Security Scan Results | Checkov/tfsec for audit | 90 days |
| Deployment Outputs (JSON) | Resource IDs, connection info | 90 days |
| Terraform Plan | Change visibility | 30 days |
| PE Backup Configs | Migration recovery | 30 days |
| Retry Attempt Logs | Debugging | 30 days |
| Cost Estimation | Financial planning | Permanent |
| Compliance Evidence | Regulatory audit trail | Per regulation (1-7 years) |
| Deployment Summary | CI/CD summary | Permanent |

---

## 7. Implementation Priority Matrix

| Priority | Category | Impact if Skipped |
|----------|----------|-------------------|
| **P0 — Critical** | Authentication, Template Compilation, Resource Provider Availability, Naming Validation | Deployment fails immediately |
| **P1 — High** | Soft-Delete Purge, Quota Checks, SKU Validation, Subnet Sizing, Global Name Uniqueness | Fails mid-execution (waste) |
| **P2 — Medium** | DNS Conflicts, State Import, Pre-Clean, Retry Logic, Error Classification | Intermittent failures, corruption |
| **P3 — Important** | Security Hardening, PE/DNS Validation, Health Checks, Compliance | Security gaps, compliance risk |
| **P4 — Recommended** | Cost Estimation, Multi-Region, Artifacts, Activity Log | Governance gaps |

---

## 8. Microsoft Documentation References

### Core Platform
| Topic | URL |
|-------|-----|
| Resource Naming Rules (All Services) | https://learn.microsoft.com/azure/azure-resource-manager/management/resource-name-rules |
| Subscription Limits (All Services) | https://learn.microsoft.com/azure/azure-resource-manager/management/azure-subscription-service-limits |
| Resource Providers & Types | https://learn.microsoft.com/azure/azure-resource-manager/management/resource-providers-and-types |
| Deployment Modes | https://learn.microsoft.com/azure/azure-resource-manager/templates/deployment-modes |
| What-if Deployment | https://learn.microsoft.com/azure/azure-resource-manager/templates/deploy-what-if |
| Common Deployment Errors | https://learn.microsoft.com/azure/azure-resource-manager/troubleshooting/common-deployment-errors |
| Request Throttling | https://learn.microsoft.com/azure/azure-resource-manager/management/request-limits-and-throttling |
| Template Specs | https://learn.microsoft.com/azure/azure-resource-manager/templates/template-specs |
| Resource Locks | https://learn.microsoft.com/azure/azure-resource-manager/management/lock-resources |
| Tag Resources | https://learn.microsoft.com/azure/azure-resource-manager/management/tag-resources |

### Well-Architected Framework
| Topic | URL |
|-------|-----|
| Safe Deployment Practices | https://learn.microsoft.com/azure/well-architected/operational-excellence/principles |
| IaC Design Strategies | https://learn.microsoft.com/azure/well-architected/operational-excellence/infrastructure-as-code-design |
| Availability Zones | https://learn.microsoft.com/azure/reliability/availability-zones-overview |
| Cross-Region Replication | https://learn.microsoft.com/azure/reliability/cross-region-replication-azure |

### Networking
| Topic | URL |
|-------|-----|
| Private Endpoint Overview | https://learn.microsoft.com/azure/private-link/private-endpoint-overview |
| Private Endpoint DNS | https://learn.microsoft.com/azure/private-link/private-endpoint-dns |
| High Scale Private Endpoints | https://learn.microsoft.com/azure/virtual-network/how-to-create-a-high-scale-private-endpoint-enabled-virtual-network |
| VNet Planning | https://learn.microsoft.com/azure/virtual-network/virtual-network-vnet-plan-design-arm |
| Subnet Delegation | https://learn.microsoft.com/azure/virtual-network/manage-subnet-delegation |
| NSG Service Tags | https://learn.microsoft.com/azure/virtual-network/service-tags-overview |
| VPN Gateway Settings | https://learn.microsoft.com/azure/vpn-gateway/vpn-gateway-about-vpn-gateway-settings |
| App Gateway Infrastructure | https://learn.microsoft.com/azure/application-gateway/configuration-infrastructure |
| Load Balancer SKUs | https://learn.microsoft.com/azure/load-balancer/skus |

### Security & Identity
| Topic | URL |
|-------|-----|
| RBAC Built-in Roles | https://learn.microsoft.com/azure/role-based-access-control/built-in-roles |
| RBAC Propagation | https://learn.microsoft.com/azure/role-based-access-control/troubleshoot-limits |
| Key Vault Networking | https://learn.microsoft.com/azure/key-vault/general/how-to-azure-key-vault-network-security |
| Key Vault Soft-Delete | https://learn.microsoft.com/azure/key-vault/general/soft-delete-overview |
| Storage Shared Key Prevention | https://learn.microsoft.com/azure/storage/common/shared-key-authorization-prevent |
| Encryption Overview | https://learn.microsoft.com/azure/security/fundamentals/encryption-overview |
| Azure Policy | https://learn.microsoft.com/azure/governance/policy/overview |
| Defender for Cloud | https://learn.microsoft.com/azure/defender-for-cloud/defender-for-cloud-introduction |
| Managed Identities | https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/overview |

### Compute
| Topic | URL |
|-------|-----|
| VM SKU Availability | https://learn.microsoft.com/azure/virtual-machines/vm-usage |
| VM Images | https://learn.microsoft.com/azure/virtual-machines/linux/cli-ps-findimage |
| AKS Networking | https://learn.microsoft.com/azure/aks/concepts-network |
| AKS Versions | https://learn.microsoft.com/azure/aks/supported-kubernetes-versions |
| App Service Plans | https://learn.microsoft.com/azure/app-service/overview-hosting-plans |
| Container Apps Networking | https://learn.microsoft.com/azure/container-apps/networking |
| Functions Storage | https://learn.microsoft.com/azure/azure-functions/storage-considerations |

### Data & AI
| Topic | URL |
|-------|-----|
| AI Model Availability | https://learn.microsoft.com/azure/ai-services/openai/concepts/models |
| AI Search Quotas | https://learn.microsoft.com/azure/search/search-limits-quotas-capacity |
| SQL Database Limits | https://learn.microsoft.com/azure/azure-sql/database/resource-limits-logical-server |
| SQL MI Connectivity | https://learn.microsoft.com/azure/azure-sql/managed-instance/connectivity-architecture-overview |
| PostgreSQL Flexible Server | https://learn.microsoft.com/azure/postgresql/flexible-server/concepts-networking-private |
| Cosmos DB Consistency | https://learn.microsoft.com/azure/cosmos-db/consistency-levels |
| Redis Cache Tiers | https://learn.microsoft.com/azure/azure-cache-for-redis/cache-overview |
| Storage Redundancy | https://learn.microsoft.com/azure/storage/common/storage-redundancy |
| Data Factory Naming | https://learn.microsoft.com/azure/data-factory/naming-rules |
| Databricks VNet Injection | https://learn.microsoft.com/azure/databricks/administration-guide/cloud-configurations/azure/vnet-inject |

### Messaging & Integration
| Topic | URL |
|-------|-----|
| Event Hubs Quotas | https://learn.microsoft.com/azure/event-hubs/event-hubs-quotas |
| APIM Features by Tier | https://learn.microsoft.com/azure/api-management/api-management-features |
| APIM Soft-Delete | https://learn.microsoft.com/azure/api-management/soft-delete |

### Monitoring
| Topic | URL |
|-------|-----|
| Diagnostic Settings | https://learn.microsoft.com/azure/azure-monitor/essentials/diagnostic-settings |
| Application Insights | https://learn.microsoft.com/azure/azure-monitor/app/app-insights-overview |
| Resource Health | https://learn.microsoft.com/azure/service-health/resource-health-overview |

### Migration
| Topic | URL |
|-------|-----|
| Database Migration Service | https://learn.microsoft.com/azure/dms/dms-overview |
| Azure Site Recovery | https://learn.microsoft.com/azure/site-recovery/site-recovery-overview |

---

## 9. Summary Statistics

| Metric | Count |
|--------|-------|
| **Total Universal Checks** | 95 |
| **Total Service-Specific Checks** | 160+ |
| **Total Checks** | **255+** |
| **Azure Service Categories** | 30+ |
| **Individual Azure Services** | 70+ |
| **Error Patterns Classified** | 28 |
| **Compliance Frameworks** | 6 (HIPAA, PCI DSS, SOC 2, FedRAMP, GDPR, CIS) |
| **Microsoft Doc References** | 80+ |
| **Industry Verticals** | 7 (Financial, Healthcare, Manufacturing, Retail, Energy, Government, Telecom) |
| **Deployment Scope Levels** | 4 (Tenant, Management Group, Subscription, Resource Group) |

---

*This document is a living artifact maintained by ISD. As the AI Migrate Deployment Agent encounters new failure modes and the Azure platform evolves, these checks will be updated. Last comprehensive review: February 20, 2026.*
