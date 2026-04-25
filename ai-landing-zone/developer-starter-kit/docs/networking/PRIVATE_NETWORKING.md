# Private Networking for Developer Starter Kit

**Version:** 1.0  
**Last Updated:** December 4, 2025  
**Estimated Setup Time:** 0 minutes (fully automated)  
**Difficulty Level:** ⭐ Beginner (zero configuration required)

---

## 📚 Glossary of Terms

- **Private Endpoint**: Azure resource that connects a virtual network privately to an Azure service using a private IP address (eliminates public internet exposure)
- **Virtual Network (VNet)**: Isolated network in Azure that enables private communication between resources
- **Subnet**: Logical subdivision of a virtual network with its own IP address range
- **Private DNS Zone**: Azure DNS zone that provides name resolution for private endpoints (e.g., `privatelink.blob.core.windows.net`)
- **Azure Data Lake Storage Gen2 (ADLS Gen2)**: Enterprise-grade storage for big data analytics with hierarchical namespace
- **AI Landing Zone**: Centralized Azure infrastructure providing shared services (AI Foundry, networking, security)
- **Network Security**: Controls that restrict or allow network traffic to resources (firewalls, private endpoints, network policies)

---

## What is Private Networking?

In Simple Terms: Private networking ensures your Azure Storage Account communicates **only within your organization's private network** instead of over the public internet. Think of it like having a **private dedicated tunnel** between your application and storage, versus sending data through public roads.

### Without Private Networking

```
Your Application → Public Internet → Azure Storage
                   ❌ Exposed to internet threats
                   ❌ Subject to public network latency
                   ❌ Requires firewall rules management
```

### With Private Networking

```
Your Application → AI Landing Zone VNet → Private Endpoint → Azure Storage
                   ✅ Traffic stays within Microsoft backbone
                   ✅ Lower latency, higher security
                   ✅ Automatic DNS resolution
                   ✅ Zero configuration needed
```

---

## Why Use Private Networking?

### Security Benefits

- **Zero Public Exposure**: Storage Account has no public endpoint, eliminating internet-based attack surface
- **Compliance**: Meets regulatory requirements for data isolation (HIPAA, GDPR, SOC 2)
- **Defense in Depth**: Network-level security in addition to identity-based access controls
- **Audit Trail**: All network traffic flows through monitored private endpoints

### Performance Benefits

- **Lower Latency**: Traffic stays within Azure backbone network (no public routing)
- **Higher Throughput**: Private connection optimized for Azure-to-Azure communication
- **Predictable Performance**: No dependency on public internet conditions

### Cost Implications

**Private Endpoint Costs**: Each private endpoint costs approximately **$6.70/month** ($0.01/hour × 730 hours)

| Resource                  | Quantity | Monthly Cost | Annual Cost |
| ------------------------- | -------- | ------------ | ----------- |
| Storage Blob Endpoint     | 1        | $6.70        | $80.40      |
| Storage DFS Endpoint      | 1        | $6.70        | $80.40      |
| Storage Table Endpoint    | 1        | $6.70        | $80.40      |
| Storage Queue Endpoint    | 1        | $6.70        | $80.40      |
| Storage File Endpoint     | 1        | $6.70        | $80.40      |
| **Total Private Network** | **5**    | **$33.50**   | **$402.00** |

**Data Transfer**: No additional charges for private endpoint traffic within same region

**Cost Optimization Tips**:

- ✅ Private endpoints provide security benefits that often outweigh costs for production workloads
- ⚠️ For development/testing, consider if public access with firewall rules is sufficient
- ✅ All 5 endpoints are required for full Storage Account functionality (cannot selectively disable)

---

## How Private Networking Works

### Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│ AI Landing Zone (Shared Infrastructure)                     │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌────────────────────────┐                                 │
│  │ Virtual Network (VNet) │                                 │
│  │                        │                                 │
│  │  ┌──────────────────┐  │                                 │
│  │  │ Private Endpoint │  │                                 │
│  │  │ Subnet (pe-snet) │  │                                 │
│  │  │                  │  │                                 │
│  │  │ 10.x.3.0/24      │  │                                 │
│  │  └────────┬─────────┘  │                                 │
│  └───────────┼─────────────┘                                 │
│              │                                               │
│              ├─ Private DNS Zones ─┐                         │
│              │                      │                        │
│              │  • privatelink.blob.core.windows.net          │
│              │  • privatelink.dfs.core.windows.net (ADLS)    │
│              │  • privatelink.table.core.windows.net         │
│              │  • privatelink.queue.core.windows.net         │
│              │  • privatelink.file.core.windows.net          │
└──────────────┼──────────────────────────────────────────────┘
               │
               │ Private Connection (10.x.3.x)
               ▼
┌──────────────────────────────────────────────────────────────┐
│ Your Project Resource Group                                  │
├──────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────┐                                 │
│  │ Storage Account         │                                 │
│  │                         │                                 │
│  │ • Blob Service          │ ◄── Private Endpoint (blob)     │
│  │ • DFS (ADLS Gen2)       │ ◄── Private Endpoint (dfs)      │
│  │ • Table Service         │ ◄── Private Endpoint (table)    │
│  │ • Queue Service         │ ◄── Private Endpoint (queue)    │
│  │ • File Service          │ ◄── Private Endpoint (file)     │
│  │                         │                                 │
│  │ Public Access: DISABLED │                                 │
│  │ Network Default: DENY   │                                 │
│  └─────────────────────────┘                                 │
└──────────────────────────────────────────────────────────────┘
```

### What Happens During Deployment

**Step 1: VNet Discovery (Automated)**

```bash
# Workflow discovers AI Landing Zone VNet with private endpoint subnet
az network vnet list --resource-group "rg-ai-landing-zone-prod" \
  --query "[?subnets[?contains(name, 'pe-subnet')]].{name:name, peSubnetId:subnets[0].id}"
# Output: { "name": "vnet-ailz-eastus", "peSubnetId": "/subscriptions/.../pe-snet" }
```

**Step 2: Private DNS Zone Discovery (Automated)**

```bash
# Workflow discovers Private DNS zones (subscription-wide search)
az network private-dns zone list \
  --query "[?name=='privatelink.blob.core.windows.net'].id"
# Output: /subscriptions/.../privateDnsZones/privatelink.blob.core.windows.net
```

**Step 3: Private Endpoint Deployment (Automated)**

```bicep
// Bicep deploys 5 private endpoints with DNS integration
module privateEndpoints 'storage-private-endpoints.bicep' = {
  params: {
    storageAccountName: 'stmyproject'
    subnetId: '/subscriptions/.../pe-snet'
    privateDnsZoneIds: {
      blob: '/subscriptions/.../privatelink.blob.core.windows.net'
      dfs: '/subscriptions/.../privatelink.dfs.core.windows.net'
      // ... (table, queue, file)
    }
  }
}
```

**Step 4: Network Security Configuration (Automated)**

```bicep
// Storage Account configured to deny public access
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  properties: {
    publicNetworkAccess: 'Disabled'  // No public endpoint
    networkAcls: {
      defaultAction: 'Deny'          // Block all by default
      bypass: 'AzureServices'        // Allow trusted services
    }
  }
}
```

**Step 5: DNS Resolution Test (Automatic Validation)**

```bash
# From within VNet, resolve storage account name
nslookup stmyproject.blob.core.windows.net
# Output: 10.x.3.4 (private IP, NOT public IP)
```

---

## 💡 Behind the Scenes

### How DNS Resolution Works

**Traditional Public Access:**

```
stmyproject.blob.core.windows.net
    ↓ (Azure Public DNS)
52.239.156.123 (Public IP)
```

**With Private Endpoints:**

```
stmyproject.blob.core.windows.net
    ↓ (Conditional DNS Forwarding)
stmyproject.privatelink.blob.core.windows.net
    ↓ (Private DNS Zone Resolution)
10.x.3.4 (Private IP within your VNet)
```

### Five Endpoints Explained

Each Storage Account service type requires its own private endpoint for private access:

1. **Blob Endpoint (`privatelink.blob.core.windows.net`)**

   - Blob containers (agent-data, uploads, logs)
   - Used by AI agents for file storage
   - Most commonly accessed endpoint

2. **DFS Endpoint (`privatelink.dfs.core.windows.net`)**

   - Azure Data Lake Storage Gen2 hierarchical namespace
   - Required for analytics workloads
   - Supports file/directory ACLs

3. **Table Endpoint (`privatelink.table.core.windows.net`)**

   - NoSQL key-value storage
   - Used for lightweight structured data
   - Alternative to Cosmos DB for simple scenarios

4. **Queue Endpoint (`privatelink.queue.core.windows.net`)**

   - Message queueing for asynchronous processing
   - Used for agent task orchestration
   - Decoupling communication pattern

5. **File Endpoint (`privatelink.file.core.windows.net`)**
   - SMB file shares for legacy applications
   - Used for file-based integrations
   - Accessible via standard file protocols

---

## Deployment Guide

### Prerequisites

✅ **Required**: AI Landing Zone deployed with VNet infrastructure  
✅ **Required**: Private endpoint subnet (`pe-subnet`) in AI Landing Zone VNet  
✅ **Required**: Private DNS zones for Storage endpoints (blob, dfs, table, queue, file)  
✅ **Required**: Azure CLI authenticated (`az login`)  
✅ **Required**: Security Group Object ID for RBAC assignments

### Deployment Steps

**Step 1: Verify AI Landing Zone VNet Exists**

```bash
# Check if AI Landing Zone has VNet with private endpoint subnet
az network vnet list \
  --resource-group "rg-ai-landing-zone-prod" \
  --query "[?subnets[?contains(name, 'pe-subnet')]].{name:name, location:location}"
```

Expected output:

```json
[
  {
    "name": "vnet-ailz-eastus",
    "location": "eastus"
  }
]
```

✅ **Success Check**: If you see a VNet name, private networking will be **automatically enabled**  
❌ **If empty**: Private networking will be **skipped** (deployment continues with public access)

**Step 2: Deploy Project via GitHub Actions**

No configuration needed! Private networking is **always enabled** when AI Landing Zone VNet is detected.

1. Go to GitHub repository → **Actions** → **Deploy New AI Foundry Project (Bicep)**
2. Click **Run workflow**
3. Fill in required parameters:
   - `project_name`: Your project identifier
   - `environment`: dev/staging/prod
   - `security_group_object_id`: Entra ID group for access control
   - `ai_landing_zone_resource_group`: AI Landing Zone resource group name
4. Click **Run workflow**

**Step 3: Monitor Deployment Progress**

The workflow will automatically:

1. 🔍 Discover AI Landing Zone VNet and subnet
2. 🔍 Discover Private DNS zones (subscription-wide)
3. 🚀 Deploy Storage Account with 5 private endpoints
4. 🔐 Configure network security (public access disabled)
5. ✅ Validate private endpoint connectivity

**Step 4: Verify Private Networking Deployment**

```bash
# List private endpoints in your project resource group
az network private-endpoint list \
  --resource-group "rg-myproject-dev" \
  --query "[].{name:name, subnet:subnet.id, connection:privateLinkServiceConnections[0].privateLinkServiceConnectionState.status}" \
  --output table
```

Expected output:

```
Name                                    Subnet                          Connection
--------------------------------------  ------------------------------  ------------
pe-stmyproject-blob                     /subscriptions/.../pe-snet      Approved
pe-stmyproject-dfs                      /subscriptions/.../pe-snet      Approved
pe-stmyproject-table                    /subscriptions/.../pe-snet      Approved
pe-stmyproject-queue                    /subscriptions/.../pe-snet      Approved
pe-stmyproject-file                     /subscriptions/.../pe-snet      Approved
```

✅ **All 5 endpoints should show "Approved" status**

---

## Validation and Testing

### Test Private Endpoint Connectivity

**Test 1: Verify DNS Resolution**

From a VM within the AI Landing Zone VNet:

```bash
# Resolve blob endpoint (should return private IP)
nslookup stmyproject.blob.core.windows.net

# Expected output:
# Non-authoritative answer:
# Name:    stmyproject.privatelink.blob.core.windows.net
# Address: 10.x.3.4  ← Private IP (10.x.x.x range)
```

**Test 2: Verify Public Access is Disabled**

From your local machine (outside VNet):

```bash
# Attempt to access blob storage publicly (should fail)
curl https://stmyproject.blob.core.windows.net/

# Expected output:
# <Error>
#   <Code>PublicAccessNotPermitted</Code>
#   <Message>Public access is not permitted on this storage account.</Message>
# </Error>
```

✅ **Success**: Public access blocked as expected

**Test 3: Verify Private Access Works**

From a VM within the AI Landing Zone VNet with appropriate RBAC:

```bash
# List containers via Azure CLI (uses private endpoint automatically)
az storage container list \
  --account-name stmyproject \
  --auth-mode login

# Expected output: List of containers (agent-data, uploads, logs)
```

✅ **Success**: Private access via managed identity works

**Test 4: Verify DNS Zone Integration**

```bash
# Check DNS zone virtual network link
az network private-dns link vnet list \
  --resource-group "rg-dns-zones" \
  --zone-name "privatelink.blob.core.windows.net" \
  --query "[?contains(virtualNetwork.id, 'vnet-ailz')].{name:name, vnetId:virtualNetwork.id, registrationEnabled:registrationEnabled}" \
  --output table
```

Expected output:

```
Name                    VnetId                                      RegistrationEnabled
----------------------  ------------------------------------------  ---------------------
vnet-ailz-link          /subscriptions/.../vnet-ailz-eastus         False
```

✅ **Success**: VNet is linked to DNS zone for name resolution

---

## Troubleshooting

### Common Issues

#### ❌ Issue 1: "No VNet with 'pe-subnet' found in AI Landing Zone"

**Symptoms:**

```
⚠️ WARNING: No VNet with 'pe-subnet' found in AI Landing Zone
⚠️ Private endpoints will be disabled for this deployment
```

**Cause**: AI Landing Zone VNet doesn't have a subnet named `pe-subnet` (or similar private endpoint subnet)

**Solution**:

```bash
# Option 1: Add private endpoint subnet to existing AI Landing Zone VNet
az network vnet subnet create \
  --name pe-snet \
  --resource-group rg-ai-landing-zone-prod \
  --vnet-name vnet-ailz-eastus \
  --address-prefix 10.0.3.0/24 \
  --disable-private-endpoint-network-policies true

# Option 2: Re-deploy AI Landing Zone with private endpoint subnet
# (See AI Landing Zone deployment guide)
```

#### ❌ Issue 2: "Private DNS Zone 'privatelink.blob.core.windows.net' not found"

**Symptoms:**

```
⚠️ WARNING: Private DNS Zone 'privatelink.blob.core.windows.net' not found
```

**Cause**: Private DNS zones not created in subscription

**Solution**:

```bash
# Create Private DNS zone for blob storage
az network private-dns zone create \
  --resource-group rg-dns-zones \
  --name privatelink.blob.core.windows.net

# Link DNS zone to AI Landing Zone VNet
az network private-dns link vnet create \
  --resource-group rg-dns-zones \
  --zone-name privatelink.blob.core.windows.net \
  --name vnet-ailz-link \
  --virtual-network /subscriptions/.../vnet-ailz-eastus \
  --registration-enabled false

# Repeat for other DNS zones (dfs, table, queue, file)
```

#### ❌ Issue 3: "Cannot access storage account from VNet"

**Symptoms**:

- DNS resolves to private IP
- Connection times out or access denied

**Diagnostics**:

```bash
# 1. Check private endpoint approval status
az network private-endpoint show \
  --name pe-stmyproject-blob \
  --resource-group rg-myproject-dev \
  --query "privateLinkServiceConnections[0].privateLinkServiceConnectionState.status"

# Expected: "Approved"
# If "Pending": Manually approve in Azure Portal

# 2. Check Network Security Group (NSG) rules on pe-subnet
az network nsg rule list \
  --nsg-name nsg-pe-snet \
  --resource-group rg-ai-landing-zone-prod \
  --query "[?direction=='Inbound'].{name:name, priority:priority, access:access, protocol:protocol, sourceAddressPrefix:sourceAddressPrefix}" \
  --output table

# Ensure no Deny rules blocking private endpoint traffic
```

**Solutions**:

1. **Approve Private Endpoint** (if pending):

   ```bash
   # Manual approval via Azure CLI
   az network private-endpoint-connection approve \
     --id /subscriptions/.../privateLinkServiceConnections/...
   ```

2. **Check NSG Rules**:

   - Ensure NSG on `pe-subnet` allows inbound traffic from VNet
   - Default should be `AllowVnetInBound` with priority 65000

3. **Verify RBAC Permissions**:

   ```bash
   # Check your role assignment on storage account
   az role assignment list \
     --scope /subscriptions/.../storageAccounts/stmyproject \
     --assignee your-user-object-id \
     --query "[].roleDefinitionName"

   # Should include: Storage Blob Data Contributor (or Owner)
   ```

#### ❌ Issue 4: "DNS resolves to public IP instead of private IP"

**Symptoms**:

```bash
nslookup stmyproject.blob.core.windows.net
# Output: 52.239.156.123 (Public IP, NOT private)
```

**Cause**: DNS zone virtual network link missing or DNS forwarding not configured

**Solution**:

```bash
# 1. Verify DNS zone link exists
az network private-dns link vnet list \
  --resource-group rg-dns-zones \
  --zone-name privatelink.blob.core.windows.net

# 2. Create link if missing
az network private-dns link vnet create \
  --resource-group rg-dns-zones \
  --zone-name privatelink.blob.core.windows.net \
  --name vnet-ailz-link \
  --virtual-network /subscriptions/.../vnet-ailz-eastus \
  --registration-enabled false

# 3. Verify A record exists in DNS zone
az network private-dns record-set a list \
  --resource-group rg-dns-zones \
  --zone-name privatelink.blob.core.windows.net \
  --query "[?contains(name, 'stmyproject')].{name:name, ipv4Address:aRecords[0].ipv4Address}"
```

Expected A record:

```json
[
  {
    "name": "stmyproject",
    "ipv4Address": "10.x.3.4"
  }
]
```

#### ⚠️ Issue 5: "High costs from private endpoints"

**Symptoms**: Azure bill shows ~$33.50/month in private endpoint charges per project

**Expected Behavior**: This is correct - 5 endpoints × $6.70/month each

**Cost Optimization Strategies**:

1. **Consolidate Projects** (not recommended for security isolation):

   - Share single Storage Account across multiple projects
   - Reduces to 1 set of private endpoints
   - ⚠️ **Trade-off**: Loss of resource isolation and RBAC granularity

2. **Use Public Access for Dev/Test** (manual configuration):

   - Disable private endpoints in parameter file for non-production environments
   - Use firewall rules to restrict public access
   - ⚠️ **Trade-off**: Security reduction, compliance issues

3. **Accept the Cost** (recommended):
   - $33.50/month is standard for enterprise-grade private networking
   - Security benefits often outweigh costs for production workloads
   - Consider it part of baseline infrastructure cost

**Cost Breakdown Reminder**:
| Component | Monthly Cost | Why Required |
| -------------------- | ------------ | ------------------------------------- |
| Blob Endpoint | $6.70 | Agent file storage |
| DFS Endpoint (ADLS) | $6.70 | Analytics, hierarchical namespace |
| Table Endpoint | $6.70 | Structured data storage |
| Queue Endpoint | $6.70 | Asynchronous agent communication |
| File Endpoint | $6.70 | SMB file shares, legacy integrations |
| **Total** | **$33.50** | Full Storage Account private access |

---

## Best Practices

### Security

1. **Always Enable Private Endpoints for Production**

   - Private networking is **automatic** when AI Landing Zone VNet exists
   - No opt-out configuration needed (secure by default)

2. **Use Managed Identity for Authentication**

   ```python
   from azure.identity import DefaultAzureCredential
   from azure.storage.blob import BlobServiceClient

   # Automatically uses private endpoint via VNet
   credential = DefaultAzureCredential()
   blob_client = BlobServiceClient(
       account_url="https://stmyproject.blob.core.windows.net",
       credential=credential
   )
   ```

3. **Monitor Private Endpoint Health**

   ```bash
   # Check connection state regularly
   az network private-endpoint list \
     --resource-group rg-myproject-dev \
     --query "[].{name:name, state:privateLinkServiceConnections[0].privateLinkServiceConnectionState.status}"
   ```

4. **Review Network Security Group (NSG) Rules**
   - Ensure NSG on `pe-subnet` follows principle of least privilege
   - Regularly audit allowed traffic sources

### Performance

1. **Access Storage from Within VNet**

   - Deploy compute resources (VMs, Container Apps, Functions) in same VNet
   - Avoid cross-region traffic for best latency

2. **Use Connection Pooling**

   ```python
   # Reuse BlobServiceClient instance
   blob_client = BlobServiceClient(...)  # Create once

   # Reuse for multiple operations
   container_client = blob_client.get_container_client("agent-data")
   blob_data = container_client.download_blob("file.json").readall()
   ```

3. **Monitor Latency Metrics**
   ```bash
   # View storage account metrics via Azure CLI
   az monitor metrics list \
     --resource /subscriptions/.../storageAccounts/stmyproject \
     --metric SuccessE2ELatency \
     --aggregation Average \
     --interval PT1H
   ```

### Cost Optimization

1. **Understand Private Endpoint Costs**

   - Review monthly Azure bill for private endpoint line items
   - $33.50/month per project is expected baseline cost

2. **Consolidate When Appropriate**

   - For related projects with same team access, consider shared Storage Account
   - ⚠️ **Trade-off**: Reduced isolation, complex RBAC management

3. **Monitor Data Transfer Costs**
   - No charges for private endpoint traffic within same region
   - Cross-region private endpoint traffic has data transfer costs

---

## Architecture Patterns

### Pattern 1: Single Project, Private Networking

**Use Case**: Production AI agent with strict security requirements

```
┌──────────────────────────┐
│ AI Landing Zone VNet     │
│                          │
│  ┌────────────────────┐  │
│  │ Private Endpoint   │  │
│  │ Subnet (pe-snet)   │  │
│  │                    │  │
│  │ ┌────────────────┐ │  │
│  │ │ 5 PEs for      │ │  │
│  │ │ Project A      │ │  │
│  │ │ Storage        │ │  │
│  │ └────────────────┘ │  │
│  └────────────────────┘  │
└──────────────────────────┘
         ↓
┌──────────────────────────┐
│ Project A RG             │
│ • Storage Account        │
│   Public Access: Disabled│
└──────────────────────────┘

Cost: $33.50/month
Security: ✅ Maximum isolation
```

### Pattern 2: Multiple Projects, Shared VNet

**Use Case**: Dev/Test environments with cost constraints

```
┌──────────────────────────────────────┐
│ AI Landing Zone VNet                 │
│                                      │
│  ┌────────────────────────────────┐  │
│  │ Private Endpoint Subnet        │  │
│  │                                │  │
│  │ ┌──────────┐  ┌──────────┐    │  │
│  │ │ 5 PEs    │  │ 5 PEs    │    │  │
│  │ │ Project A│  │ Project B│    │  │
│  │ └──────────┘  └──────────┘    │  │
│  └────────────────────────────────┘  │
└──────────────────────────────────────┘
         ↓              ↓
┌─────────────┐  ┌─────────────┐
│ Project A   │  │ Project B   │
│ • Storage   │  │ • Storage   │
└─────────────┘  └─────────────┘

Cost: $67/month (2 projects)
Security: ✅ Network isolation maintained
```

### Pattern 3: Hybrid (Private + Public for Dev)

**Use Case**: Production with private networking, dev with public access (cost-conscious)

```
Production Environment:
┌──────────────────────────┐
│ AI Landing Zone VNet     │
│  ┌────────────────────┐  │
│  │ 5 Private          │  │
│  │ Endpoints          │  │
│  │ (Prod Storage)     │  │
│  └────────────────────┘  │
└──────────────────────────┘
Cost: $33.50/month

Development Environment:
┌──────────────────────────┐
│ Public Access Enabled    │
│ with Firewall Rules      │
│ (Dev Storage)            │
└──────────────────────────┘
Cost: $0/month (no private endpoints)

⚠️ Manual Configuration Required:
  - Must manually enable public access for dev Storage Account
  - Configure firewall rules to restrict access by IP
```

---

## Azure Key Vault Private Endpoint

Azure Key Vault stores MCP authentication secrets and is accessible via private endpoint for enhanced security.

**DNS Zone:** `privatelink.vaultcore.azure.net`

### What You Get

✅ **Automatic Private Endpoint** - Key Vault accessible only from AI Landing Zone VNet  
✅ **No Public Access** - Key Vault public access disabled (VNet-only mode)  
✅ **Managed Identity Authentication** - Agents retrieve secrets via DefaultAzureCredential  
✅ **Audit Logging** - All Key Vault operations logged to Application Insights

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│ AI Landing Zone (Shared Infrastructure)                     │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌────────────────────────┐                                 │
│  │ Virtual Network (VNet) │                                 │
│  │                        │                                 │
│  │  ┌──────────────────┐  │                                 │
│  │  │ Container Apps   │  │                                 │
│  │  │ Subnet (cae-snet)│  │                                 │
│  │  │ Agent →          │  │ ─────┐                          │
│  │  │   Key Vault SDK  │  │      │                          │
│  │  └──────────────────┘  │      │                          │
│  │                        │      │                          │
│  │  ┌──────────────────┐  │      │                          │
│  │  │ Private Endpoint │  │      │ Private Connection      │
│  │  │ Subnet (pe-snet) │  │      │ (10.x.3.x)              │
│  │  │                  │  │      │                          │
│  │  │ Key Vault PE ────┼──┼──────┘                          │
│  │  └──────────────────┘  │                                 │
│  └────────────────────────┘                                 │
│                                                              │
│  Private DNS Zone: privatelink.vaultcore.azure.net          │
│    Resolves: kv-myproject-dev.vault.azure.net → 10.x.3.y    │
└─────────────────────────────────────────────────────────────┘
               │
               ▼
┌──────────────────────────────────────────────────────────────┐
│ Your Project Resource Group                                  │
├──────────────────────────────────────────────────────────────┤
│  ┌─────────────────────────┐                                 │
│  │ Azure Key Vault         │                                 │
│  │ (kv-myproject-dev)      │                                 │
│  │                         │                                 │
│  │ Secrets:                │                                 │
│  │ • GITHUB-TOKEN          │                                 │
│  │ • AZURE-DEVOPS-PAT      │                                 │
│  │ • SQL-CONNECTION-STRING │                                 │
│  │                         │                                 │
│  │ Public Access: DISABLED │                                 │
│  │ Network Default: DENY   │                                 │
│  └─────────────────────────┘                                 │
└──────────────────────────────────────────────────────────────┘
```

### Configuration

**Key Vault Deployment Parameters:**

- **SKU:** Standard (Premium for HSM-backed keys if compliance required)
- **Subnet:** Uses same private endpoint subnet as Storage Account (`pe-snet`)
- **DNS Integration:** Automatic via Private DNS zone link to VNet
- **Public Access:** Disabled when private endpoint enabled (default in production)
- **Network ACLs:** Default action = Deny (only VNet traffic allowed)
- **Soft Delete:** Enabled with 90-day retention
- **Purge Protection:** Enabled (cannot permanently delete secrets)

### Local Development Access

Since Key Vault has private endpoint (VNet-only), local development requires:

**Option 1: Azure Bastion (Recommended)**

```bash
# Connect to JumpBox VM via Azure Bastion
az network bastion rdp \
  --name "bastion-ai-landing-zone" \
  --resource-group "rg-ai-landing-zone-prod" \
  --target-resource-id "/subscriptions/.../jumpbox-vm"

# From JumpBox, test Key Vault connectivity
az keyvault secret list --vault-name "kv-myproject-dev"
```

**Option 2: VPN Connection**

```bash
# Set up Point-to-Site VPN to AI Landing Zone VNet
# Download VPN client from Azure Portal
# Connect to VPN

# Test Key Vault access from local machine (via VPN tunnel)
az keyvault secret show --vault-name "kv-myproject-dev" --name "GITHUB-TOKEN"
```

**Option 3: Dev Key Vault with Public Access (Not Recommended for Production)**

```bash
# Deploy separate Key Vault for development with public access
# Use only for non-production secrets (local testing)
```

### Validation

**Test 1: DNS Resolution**

From VM in VNet or via VPN:

```bash
# Should resolve to private IP (10.x.3.x)
nslookup kv-myproject-dev.vault.azure.net

# Expected output:
# Name: kv-myproject-dev.privatelink.vaultcore.azure.net
# Address: 10.x.3.5  ← Private IP
```

**Test 2: Private Endpoint Verification**

```bash
# Verify private endpoint exists
az network private-endpoint list \
  --resource-group "rg-myproject-dev" \
  --query "[?contains(name, 'kv-')].{Name:name, PrivateIP:customDnsConfigs[0].ipAddresses[0]}"

# Expected output:
# [
#   {
#     "Name": "pe-kv-myproject-dev",
#     "PrivateIP": "10.x.3.5"
#   }
# ]
```

**Test 3: Secret Retrieval via Managed Identity**

From Container App (agent):

```bash
# Test secret retrieval via Azure CLI (uses managed identity)
az containerapp exec \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev" \
  --command "az keyvault secret show --vault-name kv-myproject-dev --name GITHUB-TOKEN"

# Expected: Secret value returned (if RBAC permissions correct)
```

### Troubleshooting

**Issue 1: DNS Resolution Failure**

**Error:** `gaierror: [Errno -2] Name or service not known: kv-myproject-dev.vault.azure.net`

**Solution:**

```bash
# Verify Private DNS zone exists
az network private-dns zone show \
  --resource-group "rg-ai-landing-zone-prod" \
  --name "privatelink.vaultcore.azure.net"

# Verify VNet link
az network private-dns link vnet list \
  --resource-group "rg-ai-landing-zone-prod" \
  --zone-name "privatelink.vaultcore.azure.net"

# Expected: Link status = Completed
```

**Issue 2: Access Denied (RBAC)**

**Error:** `The user, group or application does not have secrets get permission`

**Solution:**

```bash
# Verify managed identity has Key Vault Secrets User role
PRINCIPAL_ID=$(az containerapp show --name "mcp-github-myproject-dev" --resource-group "rg-myproject-dev" --query "identity.principalId" -o tsv)

az role assignment list \
  --assignee "$PRINCIPAL_ID" \
  --scope "/subscriptions/.../resourceGroups/rg-myproject-dev/providers/Microsoft.KeyVault/vaults/kv-myproject-dev"

# Expected: Role = "Key Vault Secrets User"

# If missing, assign role:
az role assignment create \
  --role "Key Vault Secrets User" \
  --assignee "$PRINCIPAL_ID" \
  --scope "/subscriptions/.../resourceGroups/rg-myproject-dev/providers/Microsoft.KeyVault/vaults/kv-myproject-dev"
```

**Issue 3: Public Access Blocked (Expected)**

**Error:** `Public network access is disabled and request is not from a trusted service`

**Solution:** This is EXPECTED behavior with private endpoints!

```bash
# From local machine (NOT via VPN): Should fail
az keyvault secret list --vault-name "kv-myproject-dev"
# Error: Public network access is disabled

# From VM in VNet or via VPN: Should succeed
az keyvault secret list --vault-name "kv-myproject-dev"
# Success: Secret list returned
```

### Cost Impact

| Component                  | Monthly Cost | Annual Cost |
| -------------------------- | ------------ | ----------- |
| Key Vault (Standard SKU)   | $0.03        | $0.36       |
| Key Vault Private Endpoint | $7.30        | $87.60      |
| **Total**                  | **$7.33**    | **$87.96**  |

**Note:** Secret operations cost $0.03 per 10,000 operations (negligible for most workloads).

### Learn More

- 🔐 [Key Vault Integration Guide](../security/KEY_VAULT_INTEGRATION.md)
- 📖 [Secret Retrieval Examples](../security/KEY_VAULT_INTEGRATION.md#retrieving-secrets-in-your-agent)
- 🛠️ [Troubleshooting Guide](../security/KEY_VAULT_INTEGRATION.md#troubleshooting)

---

## MCP Server VNet-Only Mode (Phase 2: Active)

**Version:** 2.0 (Updated December 4, 2025)  
**Status:** ✅ Implemented and Active

### What Changed in Phase 2

Starting with **Phase 2 (December 2025)**, MCP servers now deploy with **internal-only ingress** for enhanced security:

**Before Phase 2 (Public HTTPS):**

```
MCP Servers → Public HTTPS → Internet Accessible
❌ Exposed to public internet
✅ Easy local development (no VPN needed)
```

**After Phase 2 (VNet-Only Mode):**

```
MCP Servers → Internal Ingress → VNet-Only Access
✅ No public exposure (internal traffic only)
❌ Requires VPN/Bastion for local development
✅ Enhanced security posture
```

### Architecture with VNet-Only MCP Servers

```
┌─────────────────────────────────────────────────────────────┐
│ AI Landing Zone (Shared Infrastructure)                     │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌────────────────────────┐                                 │
│  │ Virtual Network (VNet) │                                 │
│  │                        │                                 │
│  │  ┌──────────────────┐  │                                 │
│  │  │ Container Apps   │  │                                 │
│  │  │ Subnet (cae-snet)│  │                                 │
│  │  │                  │  │                                 │
│  │  │ 10.x.4.0/23      │  │ ◄── MCP Servers (Internal)      │
│  │  └──────────────────┘  │                                 │
│  │                        │                                 │
│  │  ┌──────────────────┐  │                                 │
│  │  │ Private Endpoint │  │                                 │
│  │  │ Subnet (pe-snet) │  │                                 │
│  │  │                  │  │                                 │
│  │  │ 10.x.3.0/24      │  │ ◄── Storage Private Endpoints   │
│  │  └──────────────────┘  │                                 │
│  └────────────────────────┘                                 │
│                                                              │
│  ┌────────────────────────┐                                 │
│  │ Container Apps Env     │                                 │
│  │ (VNet Integrated)      │                                 │
│  │                        │                                 │
│  │  MCP Servers:          │                                 │
│  │  • azure-pricing.internal.xxx.azurecontainerapps.io     │
│  │  • github.internal.xxx.azurecontainerapps.io            │
│  │  • azure-devops.internal.xxx.azurecontainerapps.io      │
│  │                        │                                 │
│  │  Ingress: INTERNAL     │                                 │
│  │  External: FALSE       │                                 │
│  └────────────────────────┘                                 │
└─────────────────────────────────────────────────────────────┘
```

### DNS Resolution for Internal MCP Servers

**Internal MCP Server FQDNs:**

```bash
# MCP servers use .internal. subdomain for VNet-only access
mcp-azure-pricing-myproject-dev.internal.gentleforest-12345678.eastus.azurecontainerapps.io
mcp-github-myproject-dev.internal.gentleforest-12345678.eastus.azurecontainerapps.io
mcp-azure-devops-myproject-dev.internal.gentleforest-12345678.eastus.azurecontainerapps.io

# Resolution only works within VNet (10.x.x.x private IPs)
nslookup mcp-github-myproject-dev.internal.gentleforest-12345678.eastus.azurecontainerapps.io
# Output: 10.x.4.5 (Container Apps Environment internal IP)
```

### Local Development with VNet-Only MCP Servers

**Option 1: Azure Bastion (Recommended)**

```bash
# Connect to JumpBox VM via Azure Bastion
az network bastion rdp \
  --name "bastion-ai-landing-zone" \
  --resource-group "rg-ai-landing-zone-prod" \
  --target-resource-id "/subscriptions/.../jumpbox-vm"

# From JumpBox, test MCP connectivity
curl https://mcp-github-myproject-dev.internal.xxx.azurecontainerapps.io/health
# ✅ HTTP 200 (works from within VNet)
```

**Option 2: VPN Gateway (For Remote Teams)**

```bash
# Configure Point-to-Site VPN connection to AI Landing Zone VNet
# Download VPN client configuration from Azure Portal
# Connect to VPN, then access internal MCP servers

curl https://mcp-azure-pricing-myproject-dev.internal.xxx.azurecontainerapps.io/health
# ✅ HTTP 200 (works over VPN tunnel)
```

**Option 3: Local Development Container (Localhost MCP)**

```typescript
// For local development, run MCP servers locally instead of using internal endpoints
import { buildMcpTools } from "./mcp/utils.js";

// Use local MCP servers for development
const mcpConfig = {
  "azure-pricing": { url: "http://localhost:8081" },
  github: { url: "http://localhost:8082" },
  "azure-devops": { url: "http://localhost:8083" },
};

// Start local MCP servers in Docker Compose
// docker-compose -f mcp-servers/docker-compose.yml up
```

### Verification and Testing

**Step 1: Verify Internal Ingress Configuration**

```bash
# Check Container App ingress settings
az containerapp show \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev" \
  --query "properties.configuration.ingress" \
  --output json

# Expected Output:
{
  "external": false,  # ✅ Internal-only ingress
  "targetPort": 8080,
  "transport": "auto",
  "fqdn": "mcp-github-myproject-dev.internal.xxx.azurecontainerapps.io"
}
```

**Step 2: Test Connectivity from VNet**

```bash
# From JumpBox or VPN-connected machine
curl -v https://mcp-github-myproject-dev.internal.xxx.azurecontainerapps.io/health

# Expected: HTTP 200 OK (healthy MCP server)
# If fails: Check VNet connectivity, DNS resolution, Container App status
```

**Step 3: Verify Public Access is Blocked**

```bash
# From outside VNet (e.g., local machine without VPN)
curl https://mcp-github-myproject-dev.internal.xxx.azurecontainerapps.io/health

# Expected: Connection timeout or DNS resolution failure
# ✅ Confirms public access is blocked
```

### Cost Impact of VNet-Only Mode

**Container Apps Environment (Shared Across Projects):**

- Consumption Plan: $0.000008/vCPU-second + $0.000002/GiB-second
- Estimated Cost: ~$10-30/month (shared across all projects)
- **No additional cost per project** (shared infrastructure)

**Total Private Networking Cost per Project:**

| Component                 | Quantity | Monthly Cost | Annual Cost |
| ------------------------- | -------- | ------------ | ----------- |
| Storage Private Endpoints | 5        | $33.50       | $402.00     |
| Container Apps Env        | Shared   | $0.00\*      | $0.00\*     |
| **Total**                 | -        | **$33.50**   | **$402.00** |

\*Shared across all projects - cost amortized across AI Landing Zone

### Troubleshooting VNet-Only Mode

**Issue 1: Cannot Access MCP Servers from Local Machine**

```bash
# Symptom: curl timeout or DNS failure
curl https://mcp-github-myproject-dev.internal.xxx.azurecontainerapps.io/health
# Error: Could not resolve host

# ✅ Solution: Use VPN, Bastion, or local MCP servers
# VNet-only mode requires network connectivity to AI Landing Zone VNet
```

**Issue 2: Agents Cannot Reach MCP Servers**

```bash
# Symptom: Agent fails with "MCP server unreachable" error

# ✅ Solution 1: Verify agent runs inside VNet (Container Apps, Functions)
az containerapp show --name "agent-myproject" --query "properties.configuration.ingress.external"
# Should be: false (agent must be in same VNet)

# ✅ Solution 2: Check Container Apps Environment VNet integration
az containerapp env show \
  --name "cae-ai-landing-zone-eastus" \
  --resource-group "rg-ai-landing-zone-prod" \
  --query "properties.vnetConfiguration"
# Verify infrastructureSubnetId matches AI Landing Zone VNet
```

**Issue 3: DNS Resolution Fails for .internal. Domains**

```bash
# Symptom: nslookup returns NXDOMAIN

# ✅ Solution: Verify Private DNS configuration
az network private-dns zone list \
  --query "[?contains(name, 'azurecontainerapps.io')]"

# If missing, Container Apps Environment may not have DNS integration enabled
# Contact AI Landing Zone administrators to verify VNet configuration
```

### Migration from Phase 1 (Public) to Phase 2 (VNet-Only)

**For Existing Deployments:**

If you deployed MCP servers **before December 4, 2025** (Phase 1), they use **external ingress (public HTTPS)**. To migrate:

**Option 1: Redeploy with Updated Code (Recommended)**

```bash
# Pull latest code with Phase 2 changes
git pull origin main

# Re-run deployment workflow (will update to internal ingress)
# MCP servers automatically updated to enableExternalIngress: false
```

**Option 2: Manual Update via Azure CLI**

```bash
# Update existing Container App to internal ingress
az containerapp ingress update \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev" \
  --type "internal" \
  --target-port 8080

# Verify change
az containerapp show \
  --name "mcp-github-myproject-dev" \
  --resource-group "rg-myproject-dev" \
  --query "properties.configuration.ingress.external"
# Expected: false
```

**Option 3: Keep Public Access (Override Default)**

If you need to keep public HTTPS for backward compatibility:

```bash
# Override enableExternalIngress in deploy-mcp-servers.sh
# Change line 501:
#   --ingress internal \
# To:
#   --ingress external \

# Then redeploy MCP servers
```

---

## Next Steps

Now that you understand private networking, explore these related topics:

1. **[Security Configuration](../security/SECURITY.md)** - RBAC, managed identities, Key Vault integration
2. **[Cost Optimization](../cost-management/COST_OPTIMIZATION.md)** - Strategies for reducing Azure costs
3. **[Monitoring and Diagnostics](../monitoring/MONITORING.md)** - Application Insights, metrics, alerts
4. **[Troubleshooting Guide](../troubleshooting/COMMON_ISSUES.md)** - Solutions for deployment and runtime issues

---

## Resources

### Official Microsoft Documentation

- [Azure Private Endpoint Overview](https://learn.microsoft.com/azure/private-link/private-endpoint-overview)
- [Azure Storage Private Endpoints](https://learn.microsoft.com/azure/storage/common/storage-private-endpoints)
- [Private DNS Zones for Storage](https://learn.microsoft.com/azure/private-link/private-endpoint-dns-storage)
- [Azure Data Lake Storage Gen2 Networking](https://learn.microsoft.com/azure/storage/blobs/data-lake-storage-network-security)

### AI Landing Zone Documentation

- [AI Landing Zone Architecture](../../../docs/ARCHITECTURE.md)
- [Networking Design](../../../docs/Networking.md)
- [Security Best Practices](../../../docs/SECURITY.md)

### Pricing Information

- [Private Link Pricing](https://azure.microsoft.com/pricing/details/private-link/)
- [Storage Account Pricing](https://azure.microsoft.com/pricing/details/storage/)
- [Azure Pricing Calculator](https://azure.microsoft.com/pricing/calculator/)

---

## Feedback and Support

Have questions or feedback about private networking?

- 📧 Email: ai-landing-zone-support@contoso.com
- 💬 Teams: AI Landing Zone Support Channel
- 🐛 GitHub Issues: [Report a Bug](https://github.com/contoso/ai-landing-zone/issues)

---

**Document Status**: ✅ Complete and validated  
**Review Date**: December 4, 2025  
**Next Review**: March 4, 2026
