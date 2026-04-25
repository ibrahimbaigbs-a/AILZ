# GitHub Runner Secure Deployment Guide
## Azure Storage Blob with Private Endpoints (Enterprise Security Compliant)

**Version**: 3.0  
**Last Updated**: January 21, 2026  
**Compliance**: Private Endpoints Only, No Public Access  
**Deployment Time**: 5-10 minutes (fully automated)

---

## Overview

This guide explains how to deploy GitHub Actions self-hosted runners on Build VMSS with **enterprise security compliance** through **fully automated Azure Storage setup**:

✅ **Automatic script upload to Azure Storage Blob**  
✅ **Automatic SAS token generation (1-year expiry)**  
✅ **Storage accounts with private endpoints ONLY**  
✅ **Public access completely disabled**  
✅ **No internet-facing endpoints**  
✅ **VNet-internal communication only**

### Deployment Experience

**Fully Automated Deployment** 🚀
- **No manual inputs required** (GitHub Actions enforces 25-input limit)
- Workflow automatically:
  - Discovers Phase 1 storage account
  - Creates `scripts` container (private access only)
  - Uploads `install-github-runner.sh`
  - Generates SAS token (1-year expiry, read-only)
  - Constructs secure Azure Storage blob URL
  - Verifies private endpoint configuration
  - Deploys Phase 3 with script URL

> **Note**: Manual script URL override removed in v3.0 due to GitHub Actions 25-input limit.  
> All GitHub runner deployments now use automatic Azure Storage setup for consistency and security.

---

## Security Architecture

```
┌─────────────────────────────────────────────────────────────┐
│ AI Landing Zone Virtual Network (Phase 1)                   │
│                                                              │
│  ┌─────────────────┐         ┌──────────────────────┐      │
│  │ Build VMSS      │         │ Storage Account      │      │
│  │ (Phase 3)       │◄────────┤ Private Endpoint     │      │
│  │                 │         │ (Phase 1)            │      │
│  │ DevOps Subnet   │         │                      │      │
│  │ 10.0.4.0/24     │         │ Blob: 10.0.3.5      │      │
│  └─────────────────┘         └──────────────────────┘      │
│         │                              │                    │
│         │ DNS Query                    │                    │
│         │ *.blob.core.windows.net     │                    │
│         ▼                              ▼                    │
│  ┌──────────────────────────────────────────────┐          │
│  │ Private DNS Zone                              │          │
│  │ privatelink.blob.core.windows.net            │          │
│  │ Resolves to: 10.0.3.5 (private IP)          │          │
│  └──────────────────────────────────────────────┘          │
│                                                              │
└─────────────────────────────────────────────────────────────┘
         ▲
         │
    NO PUBLIC INTERNET ACCESS ❌
```

**Key Security Features**:
1. Build VMSS deployed on DevOps subnet (AI Landing Zone VNet)
2. Storage account accessible ONLY via private endpoint
3. DNS resolution via Private DNS zones (private IPs only)
4. SAS token authentication (no storage account keys required)
5. CustomScript extension downloads script via private network

---

## Prerequisites

### Phase 1 Infrastructure (Must Be Deployed)
- ✅ AI Landing Zone VNet with subnets
- ✅ Storage account with private endpoint
- ✅ Private DNS zone: `privatelink.blob.core.windows.net`
- ✅ VNet link to Private DNS zone

### Required Permissions
- `Storage Blob Data Contributor` on Phase 1 storage account
- `Microsoft Graph API` permissions (Device.ReadWrite.All, Directory.Read.All)

### GitHub Configuration
- ✅ GitHub Secret `BUILD_VM_GITHUB_PAT` created (confirmed: Jan 20, 2026)
- PAT scope: `repo` (repository-level) OR `admin:org` (organization-level)

---

## Automated Deployment (Option 1 - Recommended)

### Prerequisites

**Phase 1 Infrastructure (Must Be Deployed)**:
- ✅ AI Landing Zone VNet with subnets
- ✅ Storage account with private endpoint
- ✅ Private DNS zone: `privatelink.blob.core.windows.net`
- ✅ VNet link to Private DNS zone

**GitHub Configuration**:
- ✅ GitHub Secret `BUILD_VM_GITHUB_PAT` created (confirmed: Jan 20, 2026)
- PAT scope: `repo` (repository-level) OR `admin:org` (organization-level)

**Required Permissions**:
- `Storage Blob Data Contributor` on Phase 1 storage account
- `Microsoft Graph API` permissions (Device.ReadWrite.All, Directory.Read.All)

### Deployment Steps

**1. Navigate to GitHub Actions Workflow**
   - Go to: [deploy-ailz-bicep-phased.yml](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/actions/workflows/deploy-ailz-bicep-phased.yml)
   - Click "Run workflow" dropdown

**2. Configure Phase 3 Deployment Inputs**
   ```yaml
   deploy-phase-3: true
   buildvm-enable-github-runner: true
   buildvm-github-owner: mcaps-microsoft
   buildvm-github-repo: ai-first-migrate-ailz
   buildvm-github-runner-script-url: ""  # Leave EMPTY for automation
   ```

**3. Workflow Automatically Executes**
   
   The workflow performs these steps automatically:
   
   ```
   🏃 GitHub Runner Configuration
   ================================
   📦 Automated Azure Storage setup for GitHub runner script...
     🔍 Discovering Phase 1 storage account...
     ✅ Storage Account: <storage-account-name>
     📁 Creating/verifying scripts container...
     ✅ Container 'scripts' ready (private access only)
     📤 Uploading install-github-runner.sh...
     ✅ Script uploaded successfully
     🔐 Generating SAS token (1-year expiry, read-only)...
     ✅ Script URL generated (SAS token expires: 2027-01-21T...)
     🔒 Verifying private endpoint configuration...
     ✅ Private endpoints verified (1 approved connection(s))
     
     ✅ Automated setup complete - GitHub runner script ready
   ```

**4. Phase 3 Deployment Proceeds**
   - Workflow passes generated script URL to Bicep deployment
   - Build VMSS deploys with CustomScript extension
   - GitHub runner installs and registers automatically

**5. Verify Runner Registration (5-10 minutes)**
   - Go to: **Settings** → **Actions** → **Runners**
   - Look for runner: `azure-runner-<hostname>-<random>`
   - Status should be: **Idle** (ready for jobs)

---

## Automated Deployment Details

The workflow automatically handles all storage configuration. Below are the technical details of what happens during automated deployment:

### Step 1: Storage Account Discovery

```bash
# Set your resource group name
RESOURCE_GROUP="<your-resource-group>"

# Get storage account name from Phase 1 deployment
STORAGE_ACCOUNT=$(az storage account list \
  --resource-group "${RESOURCE_GROUP}" \
  --query "[?tags.phase=='phase-1' || contains(name, 'ailz')].name | [0]" \
  --output tsv)

echo "✅ Storage Account: ${STORAGE_ACCOUNT}"

# Verify private endpoint exists
PRIVATE_ENDPOINT=$(az network private-endpoint list \
  --resource-group "${RESOURCE_GROUP}" \
  --query "[?contains(name, 'storage') || contains(name, 'blob')].name | [0]" \
  --output tsv)

echo "✅ Private Endpoint: ${PRIVATE_ENDPOINT}"

# Verify public access is disabled
PUBLIC_ACCESS=$(az storage account show \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "publicNetworkAccess" \
  --output tsv)

if [ "${PUBLIC_ACCESS}" = "Disabled" ]; then
  echo "✅ Public access is DISABLED (compliant)"
else
  echo "⚠️  Public access is ENABLED - recommend disabling for compliance"
fi
```

### Step 2: Create Scripts Container (Private Only)

```bash
# Create container with NO public access
az storage container create \
  --name scripts \
  --account-name "${STORAGE_ACCOUNT}" \
  --public-access off \
  --auth-mode login

echo "✅ Container 'scripts' created (private access only)"

# Verify container is private
CONTAINER_PUBLIC_ACCESS=$(az storage container show \
  --name scripts \
  --account-name "${STORAGE_ACCOUNT}" \
  --auth-mode login \
  --query "properties.publicAccess" \
  --output tsv)

if [ "${CONTAINER_PUBLIC_ACCESS}" = "null" ] || [ -z "${CONTAINER_PUBLIC_ACCESS}" ]; then
  echo "✅ Container public access: DISABLED (compliant)"
else
  echo "❌ Container public access: ${CONTAINER_PUBLIC_ACCESS} - NOT COMPLIANT"
  exit 1
fi
```

### Step 3: Upload GitHub Runner Installation Script

```bash
# Upload script to private container
az storage blob upload \
  --account-name "${STORAGE_ACCOUNT}" \
  --container-name scripts \
  --name install-github-runner.sh \
  --file ai-landing-zone/bicep/scripts/install-github-runner.sh \
  --auth-mode login \
  --overwrite

echo "✅ Script uploaded to private blob storage"

# Verify upload
BLOB_SIZE=$(az storage blob show \
  --account-name "${STORAGE_ACCOUNT}" \
  --container-name scripts \
  --name install-github-runner.sh \
  --auth-mode login \
  --query "properties.contentLength" \
  --output tsv)

echo "✅ Blob size: ${BLOB_SIZE} bytes"
```

### Step 4: Generate SAS Token (Works with Private Endpoints)

```bash
# Generate SAS token with read-only access (1-year expiry)
EXPIRY_DATE=$(date -u -d "1 year" '+%Y-%m-%dT%H:%MZ' 2>/dev/null || \
              date -u -v+1y '+%Y-%m-%dT%H:%MZ')

echo "📅 SAS token expiry: ${EXPIRY_DATE}"

SAS_TOKEN=$(az storage blob generate-sas \
  --account-name "${STORAGE_ACCOUNT}" \
  --container-name scripts \
  --name install-github-runner.sh \
  --permissions r \
  --expiry "${EXPIRY_DATE}" \
  --auth-mode login \
  --as-user \
  --output tsv)

# Construct full private endpoint URL
SCRIPT_URL="https://${STORAGE_ACCOUNT}.blob.core.windows.net/scripts/install-github-runner.sh?${SAS_TOKEN}"

echo ""
echo "✅ Script URL generated (private endpoint):"
echo "${SCRIPT_URL}"
echo ""
echo "⚠️  IMPORTANT:"
echo "   - This URL uses private endpoint DNS resolution"
echo "   - Accessible ONLY from AI Landing Zone VNet"
echo "   - Public internet access is BLOCKED (security compliant)"
echo ""
echo "📋 Save this URL - you'll need it for Phase 3 deployment"
```

### Step 5: Verify Private Endpoint Connectivity

```bash
# Test DNS resolution (should resolve to private IP)
echo "🔍 Testing DNS resolution from Build VMSS subnet..."
echo ""

# Get private IP of storage account private endpoint
PRIVATE_IP=$(az network private-endpoint show \
  --name "${PRIVATE_ENDPOINT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "customDnsConfigs[?fqdn=='${STORAGE_ACCOUNT}.blob.core.windows.net'].ipAddresses | [0][0]" \
  --output tsv 2>/dev/null || echo "")

if [ -n "${PRIVATE_IP}" ]; then
  echo "✅ Storage account private IP: ${PRIVATE_IP}"
  echo "   DNS will resolve ${STORAGE_ACCOUNT}.blob.core.windows.net → ${PRIVATE_IP}"
else
  echo "⚠️  Unable to determine private IP - verify private endpoint configuration"
fi

# Verify Private DNS zone configuration
DNS_ZONE=$(az network private-dns zone list \
  --resource-group "${RESOURCE_GROUP}" \
  --query "[?name=='privatelink.blob.core.windows.net'].name | [0]" \
  --output tsv 2>/dev/null || echo "")

if [ -n "${DNS_ZONE}" ]; then
  echo "✅ Private DNS zone configured: ${DNS_ZONE}"
else
  echo "❌ Private DNS zone NOT found - Phase 1 may be incomplete"
  exit 1
fi
```

### Step 6: Deploy Phase 3 with Manual Script URL

Navigate to GitHub Actions: [deploy-ailz-bicep-phased.yml](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/actions/workflows/deploy-ailz-bicep-phased.yml)

**Workflow Inputs**:
```yaml
environment: dev
resource-group: <your-resource-group>
location: eastus2

# Phase selection
deploy-phase-1: false  # Already deployed
deploy-phase-2: false  # Already deployed
deploy-phase-3: true   # Deploy Build VMSS with GitHub Runner

# Build VM configuration
buildvm-os-version: Ubuntu2204LTS
buildvm-sku: Standard_D4s_v3
buildvm-instance-count: 2

# GitHub Runner configuration
buildvm-enable-github-runner: true
buildvm-github-owner: mcaps-microsoft  # Your GitHub org/user
buildvm-github-repo: ai-first-migrate-ailz  # Your repo name
```

**Automated Security Features**:
- Workflow automatically discovers Phase 1 storage account
- Creates scripts container with private access only
- Uploads script and generates SAS token (1-year expiry)
- Verifies private endpoint configuration
- DNS resolution automatically uses private endpoint
- CustomScript extension downloads script via private IP
- No public internet access required

---

## Post-Deployment Verification

### Verify Runner Registration

```bash
# Check GitHub for registered runners
# Navigate to: GitHub Repository → Settings → Actions → Runners

# Expected runner name pattern: azure-runner-<hostname>-<random>
# Status should be: Idle (available for jobs)
```

### Verify Extension Status

```bash
RESOURCE_GROUP="<your-resource-group>"

# Get Build VMSS name
VMSS_NAME=$(az vmss list \
  --resource-group "${RESOURCE_GROUP}" \
  --query "[?contains(name, 'build') || contains(name, 'bld')].name | [0]" \
  --output tsv)

echo "Build VMSS: ${VMSS_NAME}"

# Check CustomScript extension status
az vmss extension show \
  --resource-group "${RESOURCE_GROUP}" \
  --vmss-name "${VMSS_NAME}" \
  --name CustomScript \
  --query "{Name:name, State:provisioningState, Version:typeHandlerVersion}" \
  --output table

# Expected output:
# Name          State      Version
# CustomScript  Succeeded  2.1
```

### Test Runner with Validation Workflow

```bash
# Manually trigger test workflow
gh workflow run test-github-runner.yml \
  --repo mcaps-microsoft/ai-first-migrate-ailz \
  --ref feature/maestra/ai-lz

# Wait for workflow to complete
gh run watch

# Expected checks:
# ✅ Environment: RUNNER_NAME, RUNNER_OS=Linux
# ✅ Azure CLI available: az --version
# ✅ Build tools: docker, git, node, python3
# ✅ Runner service: systemctl status actions.runner
```

---

## Security Compliance Verification

### Confirm No Public Access

```bash
# Verify storage account public access is disabled
az storage account show \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "{PublicAccess:publicNetworkAccess, AllowBlobPublicAccess:allowBlobPublicAccess}" \
  --output table

# Expected:
# PublicAccess  AllowBlobPublicAccess
# Disabled      False
```

### Verify Private Endpoint Traffic

```bash
# Check Network Security Group rules (should NOT allow public internet)
NSG_NAME=$(az network nsg list \
  --resource-group "${RESOURCE_GROUP}" \
  --query "[?contains(name, 'devops') || contains(name, 'build')].name | [0]" \
  --output tsv)

echo "Build VM NSG: ${NSG_NAME}"

# Verify no outbound rules allow 0.0.0.0/0 (public internet)
az network nsg rule list \
  --resource-group "${RESOURCE_GROUP}" \
  --nsg-name "${NSG_NAME}" \
  --query "[?direction=='Outbound' && destinationAddressPrefix=='0.0.0.0/0'].{Name:name, Priority:priority, Access:access}" \
  --output table

# If any rules found, verify they are DENY rules for public internet
```

### Audit Private Endpoint Connections

```bash
# List all private endpoint connections to storage account
az storage account show \
  --name "${STORAGE_ACCOUNT}" \
  --resource-group "${RESOURCE_GROUP}" \
  --query "privateEndpointConnections[].{Name:privateEndpoint.id, State:privateLinkServiceConnectionState.status}" \
  --output table

# Expected:
# Name                                                          State
# /subscriptions/.../providers/.../privateEndpoints/pe-storage  Approved
```

---

## Troubleshooting

### Issue: CustomScript Extension Fails with 404

**Symptoms**: Extension status shows "Failed", error message: "failed to download file"

**Root Cause**: Script URL is using public GitHub raw URL instead of private Azure Storage

**Resolution**:
1. Verify `buildvm-github-runner-script-url` parameter is set to Azure Storage URL (not GitHub raw URL)
2. Confirm SAS token is valid (check expiry date)
3. Verify storage account private endpoint is deployed in Phase 1

```bash
# Check if URL is using Azure Storage (correct)
echo "${SCRIPT_URL}" | grep "blob.core.windows.net"

# If output is empty, you're using GitHub raw URL (incorrect for private repos)
```

### Issue: DNS Resolution Fails

**Symptoms**: CustomScript extension cannot resolve storage account FQDN

**Root Cause**: Private DNS zone not configured or not linked to VNet

**Resolution**:
```bash
# Verify Private DNS zone exists
az network private-dns zone show \
  --resource-group "${RESOURCE_GROUP}" \
  --name privatelink.blob.core.windows.net

# Verify VNet link exists
az network private-dns link vnet list \
  --resource-group "${RESOURCE_GROUP}" \
  --zone-name privatelink.blob.core.windows.net \
  --query "[].{Name:name, VNet:virtualNetwork.id, Status:registrationEnabled}" \
  --output table
```

### Issue: SAS Token Expired

**Symptoms**: Extension fails with "403 Forbidden" error

**Resolution**:
```bash
# Generate new SAS token (1-year expiry)
NEW_EXPIRY=$(date -u -d "1 year" '+%Y-%m-%dT%H:%MZ' 2>/dev/null || \
             date -u -v+1y '+%Y-%m-%dT%H:%MZ')

NEW_SAS_TOKEN=$(az storage blob generate-sas \
  --account-name "${STORAGE_ACCOUNT}" \
  --container-name scripts \
  --name install-github-runner.sh \
  --permissions r \
  --expiry "${NEW_EXPIRY}" \
  --auth-mode login \
  --as-user \
  --output tsv)

# Update deployment parameter with new URL
NEW_SCRIPT_URL="https://${STORAGE_ACCOUNT}.blob.core.windows.net/scripts/install-github-runner.sh?${NEW_SAS_TOKEN}"
echo "New script URL: ${NEW_SCRIPT_URL}"
```

### Issue: Runner Not Appearing in GitHub

**Symptoms**: Deployment succeeds but runner doesn't appear in GitHub repository settings

**Root Cause**: GitHub PAT token missing, expired, or insufficient permissions

**Resolution**:
```bash
# Verify GitHub Secret exists
gh secret list --repo mcaps-microsoft/ai-first-migrate-ailz | grep BUILD_VM_GITHUB_PAT

# If missing, create new PAT with required scope
# Navigate to: GitHub Settings → Developer settings → Personal access tokens → Fine-grained tokens
# Scopes required:
#   - Repository access: Select your repository
#   - Permissions: administration:write (for repository runners)
#   - OR: organization:write (for organization runners)

# Set GitHub Secret
gh secret set BUILD_VM_GITHUB_PAT --repo mcaps-microsoft/ai-first-migrate-ailz

# Redeploy Phase 3 after updating secret
```

---

## Cost Optimization

### SAS Token Expiry Management

**Recommendation**: Use 1-year SAS token expiry and set calendar reminder to regenerate

```bash
# Create calendar event 11 months from now
RENEWAL_DATE=$(date -d "11 months" '+%Y-%m-%d' 2>/dev/null || date -v+11m '+%Y-%m-%d')
echo "📅 Set reminder for ${RENEWAL_DATE} to regenerate SAS token"
```

### Managed Identity Alternative (Advanced)

For enhanced security, use Build VMSS managed identity instead of SAS token:

```bicep
// Grant Build VMSS managed identity access to storage account
resource blobReaderRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(buildVmVmss.id, 'StorageBlobDataReader', storageAccount.id)
  scope: storageAccount
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1') // Storage Blob Data Reader
    principalId: buildVmVmss.identity.principalId
    principalType: 'ServicePrincipal'
  }
}
```

Then update CustomScript extension to use managed identity:
```bicep
protectedSettings: {
  commandToExecute: 'curl -H "Authorization: Bearer $(curl -H Metadata:true \"http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/\" | jq -r .access_token)" "${scriptUrl}" -o install-github-runner.sh && bash install-github-runner.sh ...'
}
```

---

## Security Best Practices

1. **Rotate SAS Tokens Annually**: Set expiry to 1 year, regenerate before expiration
2. **Use Fine-Grained PATs**: GitHub fine-grained tokens have better security than classic PATs
3. **Enable Audit Logging**: Monitor blob access via Azure Storage logs
4. **Restrict Runner Labels**: Use specific labels (e.g., `azure,linux,x64,ai-landing-zone`) to control job targeting
5. **Implement Runner Groups**: Use GitHub runner groups to control which repositories can use runners
6. **Monitor Runner Activity**: Review GitHub Actions usage and runner logs regularly
7. **Automate PAT Rotation**: Store PAT in Azure Key Vault with expiry alerts

---

## References

- [Azure Storage Private Endpoints](https://learn.microsoft.com/en-us/azure/storage/common/storage-private-endpoints)
- [GitHub Actions Self-Hosted Runners](https://docs.github.com/en/actions/hosting-your-own-runners)
- [Azure VM CustomScript Extension](https://learn.microsoft.com/en-us/azure/virtual-machines/extensions/custom-script-linux)
- [Azure Private DNS Zones](https://learn.microsoft.com/en-us/azure/dns/private-dns-overview)

---

**Document Version**: 1.0  
**Last Updated**: January 21, 2026  
**Next Review**: February 21, 2026
