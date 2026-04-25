# AI Landing Zone - Multi-RG Dependency Graph

## High-Level Resource Group Dependencies

```mermaid
graph TD
    subgraph "Deployment Order"
        RG1[1. Networking RG<br/>NSGs, VNets, DNS, PIPs]
        RG2[2. Platform RG<br/>Log Analytics, Key Vault,<br/>Storage, Containers]
        RG3A[3a. AI Services RG<br/>AI Foundry, Cognitive,<br/>Search, Cosmos]
        RG3B[3b. Gateway RG<br/>App Gateway, Firewall,<br/>WAF Policies]
        RG4[4. Compute RG<br/>VMs, APIM,<br/>Power Platform]
    end
    
    RG1 -->|VNet IDs,<br/>Subnet IDs,<br/>DNS Zone IDs,<br/>PIP IDs| RG2
    RG2 -->|Log Analytics ID,<br/>Key Vault ID,<br/>Storage ID,<br/>Container Env ID| RG3A
    RG2 -->|Log Analytics ID,<br/>Key Vault ID| RG3B
    RG1 -->|VNet IDs,<br/>Subnet IDs| RG3A
    RG1 -->|VNet IDs,<br/>Subnet IDs,<br/>PIP IDs| RG3B
    RG3A -->|AI Service IDs| RG4
    RG3B -->|Gateway IDs| RG4
    RG1 -->|VNet IDs,<br/>Subnet IDs| RG4
    RG2 -->|Log Analytics ID,<br/>Key Vault ID| RG4
    
    style RG1 fill:#e1f5ff,stroke:#01579b,stroke-width:2px
    style RG2 fill:#f3e5f5,stroke:#4a148c,stroke-width:2px
    style RG3A fill:#fff3e0,stroke:#e65100,stroke-width:2px
    style RG3B fill:#fff3e0,stroke:#e65100,stroke-width:2px
    style RG4 fill:#e8f5e9,stroke:#1b5e20,stroke-width:2px
```

## Detailed Inter-Resource Dependencies

```mermaid
graph LR
    subgraph Networking_RG ["🌐 Networking RG"]
        NSG[Network Security Groups]
        VNET[Virtual Networks]
        DNS[Private DNS Zones]
        PIP[Public IPs]
        PEER[VNet Peering]
        
        NSG --> VNET
        VNET --> PEER
    end
    
    subgraph Platform_RG ["🔧 Platform RG"]
        LOG[Log Analytics]
        KV[Key Vault]
        ST[Storage Account]
        ACR[Container Registry]
        ACE[Container Apps Env]
        APPI[App Insights]
        
        LOG --> APPI
    end
    
    subgraph AIServices_RG ["🤖 AI Services RG"]
        CFG[App Configuration]
        COSMOS[Cosmos DB]
        SRCH[AI Search]
        AIF[AI Foundry]
        FAB[Fabric Capacity]
        BOT[Bot Service]
    end
    
    subgraph Gateway_RG ["🛡️ Gateway RG"]
        WAF[WAF Policy]
        AGW[Application Gateway]
        FWP[Firewall Policy]
        FW[Azure Firewall]
        
        WAF --> AGW
        FWP --> FW
        PIP --> AGW
        PIP --> FW
    end
    
    subgraph Compute_RG ["💻 Compute RG"]
        BVM[Build VM]
        JVM[Jump VM]
        APIM[API Management]
        PPE[Power Platform Policy]
        LA[Logic Apps Plan]
    end
    
    %% Cross-RG Dependencies
    VNET -.->|Subnet IDs| KV
    VNET -.->|Subnet IDs| ST
    VNET -.->|Subnet IDs| ACE
    VNET -.->|Subnet IDs| ACR
    DNS -.->|DNS Zone IDs| KV
    DNS -.->|DNS Zone IDs| ST
    
    LOG -.->|Workspace ID| COSMOS
    LOG -.->|Workspace ID| SRCH
    LOG -.->|Workspace ID| AIF
    LOG -.->|Workspace ID| AGW
    LOG -.->|Workspace ID| FW
    
    KV -.->|Key Vault ID| COSMOS
    KV -.->|Key Vault ID| AIF
    KV -.->|Key Vault ID| AGW
    
    VNET -.->|Subnet IDs| COSMOS
    VNET -.->|Subnet IDs| SRCH
    DNS -.->|DNS Zone IDs| COSMOS
    
    VNET -.->|Subnet IDs| APIM
    VNET -.->|Subnet IDs| BVM
    VNET -.->|Subnet IDs| JVM
    VNET -.->|Subnet IDs| PPE
    
    ACR -.->|Registry ID| ACE
    ST -.->|Storage ID| AIF
    
    SRCH -.->|Search ID| APIM
    AIF -.->|AI Hub ID| APIM
    
    style Networking_RG fill:#e1f5ff,stroke:#01579b,stroke-width:3px
    style Platform_RG fill:#f3e5f5,stroke:#4a148c,stroke-width:3px
    style AIServices_RG fill:#fff3e0,stroke:#e65100,stroke-width:3px
    style Gateway_RG fill:#ffe0b2,stroke:#e65100,stroke-width:3px
    style Compute_RG fill:#e8f5e9,stroke:#1b5e20,stroke-width:3px
```

## Deployment Timeline (Parallel Execution)

```mermaid
gantt
    title Multi-RG Deployment Timeline
    dateFormat  mm:ss
    axisFormat  %M:%S
    
    section Foundation
    Networking RG           :active, net, 00:00, 15m
    
    section Platform
    Platform RG             :active, plat, after net, 12m
    
    section Applications (Parallel)
    AI Services RG          :active, ai, after plat, 18m
    Gateway RG              :active, gw, after plat, 15m
    
    section Integration
    Compute RG              :active, comp, after ai gw, 12m
```

## Critical Path Analysis

### Path 1: AI Services Dependencies
```
Networking RG (15m) → Platform RG (12m) → AI Services RG (18m)
Total: 45 minutes
```

### Path 2: Gateway Dependencies  
```
Networking RG (15m) → Platform RG (12m) → Gateway RG (15m)
Total: 42 minutes
```

### Path 3: Compute Dependencies (Critical Path)
```
Networking RG (15m) → Platform RG (12m) → [AI Services RG (18m) || Gateway RG (15m)] → Compute RG (12m)
Total: 57 minutes (18m for parallel, not 33m)
```

**Conclusion**: With parallelization, total deployment time = **57 minutes**

## Resource Group Size Analysis

| Resource Group | Estimated Bicep Lines | Estimated Resources | Deployment Time |
|----------------|----------------------|---------------------|-----------------|
| Networking | ~800 | 27 | 15 min |
| Platform | ~600 | 6-8 | 12 min |
| AI Services | ~1,200 | 7-10 | 18 min |
| Gateway | ~500 | 4-6 | 15 min |
| Compute | ~800 | 5-7 | 12 min |
| **Total** | **3,900** | **49-58** | **57 min (parallel)** |

*(Current single-RG: 4,513 lines, 50+ resources, fails with HTTP 413)*

## Private Endpoint Dependencies

```mermaid
graph TD
    subgraph "Networking RG Provides"
        SUBNET[PE Subnet ID]
        DNS_ZONES[14 Private DNS Zones]
    end
    
    subgraph "Platform RG Consumers"
        KV_PE[Key Vault PE]
        ST_PE[Storage Account PE]
        ACR_PE[Container Registry PE]
    end
    
    subgraph "AI Services RG Consumers"
        CFG_PE[App Config PE]
        COSMOS_PE[Cosmos DB PE]
        SRCH_PE[AI Search PE]
    end
    
    subgraph "Compute RG Consumers"
        APIM_PE[API Management PE]
    end
    
    SUBNET -.->|Subnet ID| KV_PE
    SUBNET -.->|Subnet ID| ST_PE
    SUBNET -.->|Subnet ID| ACR_PE
    SUBNET -.->|Subnet ID| CFG_PE
    SUBNET -.->|Subnet ID| COSMOS_PE
    SUBNET -.->|Subnet ID| SRCH_PE
    SUBNET -.->|Subnet ID| APIM_PE
    
    DNS_ZONES -.->|DNS Zone IDs| KV_PE
    DNS_ZONES -.->|DNS Zone IDs| ST_PE
    DNS_ZONES -.->|DNS Zone IDs| ACR_PE
    DNS_ZONES -.->|DNS Zone IDs| CFG_PE
    DNS_ZONES -.->|DNS Zone IDs| COSMOS_PE
    DNS_ZONES -.->|DNS Zone IDs| SRCH_PE
    DNS_ZONES -.->|DNS Zone IDs| APIM_PE
    
    style SUBNET fill:#90caf9,stroke:#01579b
    style DNS_ZONES fill:#90caf9,stroke:#01579b
```

## Output Chaining Pattern

```mermaid
sequenceDiagram
    participant Script as Deployment Script
    participant Net as Networking RG
    participant Plat as Platform RG
    participant AI as AI Services RG
    participant Comp as Compute RG
    
    Script->>Net: Deploy (no parameters needed)
    Net-->>Script: Return outputs: vnetId, subnetIds, dnsZones, pipIds
    
    Script->>Plat: Deploy (inputs: vnetId, subnetIds, dnsZones)
    Plat-->>Script: Return outputs: logAnalyticsId, keyVaultId, storageId, acrId
    
    par Parallel Deployment
        Script->>AI: Deploy (inputs from Net + Plat)
        AI-->>Script: Return outputs: aiFoundryId, searchId, cosmosId
    and
        Script->>Comp: Deploy (inputs from Net + Plat)
        Comp-->>Script: Return outputs: apimId, vmIds
    end
    
    Note over Script: Total time: ~57 minutes<br/>(vs. current: fails with HTTP 413)
```

## Failure Recovery Paths

```mermaid
graph TD
    START[Deployment Started]
    NET_OK{Networking<br/>RG Success?}
    PLAT_OK{Platform<br/>RG Success?}
    AI_OK{AI Services<br/>RG Success?}
    GW_OK{Gateway<br/>RG Success?}
    COMP_OK{Compute<br/>RG Success?}
    SUCCESS[All RGs Deployed]
    
    START --> NET_OK
    NET_OK -->|Yes| PLAT_OK
    NET_OK -->|No| FIX_NET[Fix Network Issues<br/>Delete Networking RG<br/>Retry from Step 1]
    
    PLAT_OK -->|Yes| AI_OK
    PLAT_OK -->|No| FIX_PLAT[Fix Platform Issues<br/>Delete Platform RG<br/>Retry from Step 2]
    
    AI_OK -->|Yes| GW_OK
    AI_OK -->|No| FIX_AI[Fix AI Issues<br/>Delete AI Services RG<br/>Retry from Step 3a]
    
    GW_OK -->|Yes| COMP_OK
    GW_OK -->|No| FIX_GW[Fix Gateway Issues<br/>Delete Gateway RG<br/>Retry from Step 3b]
    
    COMP_OK -->|Yes| SUCCESS
    COMP_OK -->|No| FIX_COMP[Fix Compute Issues<br/>Delete Compute RG<br/>Retry from Step 4]
    
    FIX_NET --> START
    FIX_PLAT --> PLAT_OK
    FIX_AI --> AI_OK
    FIX_GW --> GW_OK
    FIX_COMP --> COMP_OK
    
    style START fill:#4caf50,stroke:#1b5e20,color:#fff
    style SUCCESS fill:#4caf50,stroke:#1b5e20,color:#fff
    style NET_OK fill:#fff9c4,stroke:#f57f17
    style PLAT_OK fill:#fff9c4,stroke:#f57f17
    style AI_OK fill:#fff9c4,stroke:#f57f17
    style GW_OK fill:#fff9c4,stroke:#f57f17
    style COMP_OK fill:#fff9c4,stroke:#f57f17
    style FIX_NET fill:#ffcdd2,stroke:#b71c1c
    style FIX_PLAT fill:#ffcdd2,stroke:#b71c1c
    style FIX_AI fill:#ffcdd2,stroke:#b71c1c
    style FIX_GW fill:#ffcdd2,stroke:#b71c1c
    style FIX_COMP fill:#ffcdd2,stroke:#b71c1c
```

## Legend

- **Solid arrows** (→): Direct module dependencies within RG
- **Dashed arrows** (-.->): Cross-RG parameter passing
- **Block colors**:
  - 🌐 Blue: Networking (foundation)
  - 🔧 Purple: Platform services (shared infrastructure)
  - 🤖 Orange: AI/ML services (core workload)
  - 🛡️ Light Orange: Gateway/Security (ingress/egress)
  - 💻 Green: Compute/Integration (application tier)
