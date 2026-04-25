# Windows 365 NSG Rules Analysis and Microsoft Best Practices

**Date**: November 19, 2025  
**Author**: AI Landing Zone Development Team  
**Status**: Technical Analysis for Administrator Review  
**Impact**: Current Deployment Review Required

---

## Executive Summary

This document analyzes the necessity of Network Security Group (NSG) rules for Windows 365 Cloud PC deployments within the AI Landing Zone, which includes Azure Firewall. Based on official Microsoft documentation, **NSG rules for Windows 365 are NOT required when Azure Firewall is deployed**. The current implementation includes 5 Windows 365-specific NSG rules that, while not harmful, are redundant and do not align with Microsoft's documented architecture patterns.

**Key Finding**: Microsoft's official guidance for Windows 365 with Azure Firewall uses **Firewall Application Rules (FQDN tags)** and **Firewall Network Rules**, NOT NSG rules on the Windows365Subnet.

---

## Official Microsoft Documentation References

### 1. Primary Source: Azure Firewall for Windows 365

**Document**: [Use Azure Firewall to manage and secure Windows 365 environments](https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365)  
**Last Updated**: April 23, 2025  
**Relevance**: This is the authoritative Microsoft guide for securing Windows 365 when using Azure Firewall

#### Key Quotes from Official Documentation:

> **"This article explains how to simplify and protect your Windows 365 environment using Azure Firewall."**

> **"Instead, you can use Azure Firewall with your ANC Windows 365 environments to provide optimized, secure, low maintenance, and automated access."**

#### Microsoft's Recommended Architecture:

From the official documentation diagram and explanation:

```
Traffic Flow with Azure Firewall:
1. Default traffic from Windows 365 subnet → Azure Firewall (via UDR 0.0.0.0/0)
2. RDP traffic (WindowsVirtualDesktop service tag) → Internet (via specific UDR)
3. On-premises traffic → ExpressRoute
4. Firewall rules → Allow compliant traffic, block everything else
```

**Critical Point**:

> **"A more specific UDR points to the 'WindowsVirtualDesktop' service tag which carries IP ranges for RDP connectivity, configured with next hop set to 'Internet'. This UDR prevents RDP traffic from traversing the firewall and is directly placed onto Microsoft's network."**

> **"It's recommended that this configuration is implemented to give the most performant and reliable path for RDP."**

---

### 2. Required Endpoints Documentation

**Document**: [Windows 365 Network Requirements](https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network)  
**Last Updated**: January 31, 2025  
**Relevance**: Defines all required endpoints but does NOT specify NSG rules

#### What Microsoft Documents:

The documentation lists required endpoints for:

- Windows 365 service (`*.infra.windows365.microsoft.com`)
- Registration endpoints (various Azure IoT Hub endpoints)
- Azure Virtual Desktop RDP broker endpoints

**Important Note**: The documentation specifies **FQDNs and ports** for firewall configuration, NOT NSG rules.

> **"To make it easier to configure network security controls, use Azure Virtual Desktop service tags to identify those endpoints for direct routing using an Azure Networking User Defined Route (UDR)."**

This confirms that service tags are used for **UDRs (routing)**, not NSG rules.

---

### 3. Azure Firewall Configuration Tables

**Source**: [Use Azure Firewall to manage and secure Windows 365 environments - Application Rules](https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365#azure-firewall-application-rules)

#### Microsoft's Documented Firewall Application Rules:

| Rule Name         | Type     | Tag/Target          | Ports                | Bypass Firewall | Required                  |
| ----------------- | -------- | ------------------- | -------------------- | --------------- | ------------------------- |
| Windows 365 FQDNs | FQDN Tag | **Windows365**      | HTTP: 80, HTTPS: 443 | Not recommended | **Required**              |
| Intune FQDNs      | FQDN Tag | **MicrosoftIntune** | HTTP: 80, HTTPS: 443 | Not recommended | **Required**              |
| Office 365 FQDNs  | FQDN Tag | Office365           | HTTP: 80, HTTPS: 443 | Not recommended | Optional, but recommended |

**Key Insight**: Microsoft uses **FQDN Tags** in Azure Firewall, not NSG rules.

#### Microsoft's Documented Firewall Network Rules:

| Description             | Type | Target                                | Protocol | Ports         | Required |
| ----------------------- | ---- | ------------------------------------- | -------- | ------------- | -------- |
| Windows Activation      | FQDN | azkms.core.windows.net                | TCP      | **1688**      | Required |
| Registration            | FQDN | global.azure-devices-provisioning.net | TCP      | 443, **5671** | Required |
| Registration            | FQDN | hm-iot-in-\*.azure-devices.net        | TCP      | 443, **5671** | Required |
| UDP connectivity (TURN) | IP   | 51.5.0.0/16                           | UDP      | **3478**      | Required |

**Critical Finding**: Non-standard ports (1688, 5671, 3478) are handled by **Azure Firewall Network Rules**, not NSG rules.

---

## Current AI Landing Zone Implementation Analysis

### Windows365Subnet Configuration (CORRECT per Microsoft):

```terraform
Windows365Subnet = {
  enabled          = true
  name             = "snet-w365-ailz-dev-v2-eus2-001"
  address_prefixes = ["10.200.112.0/20"]
  route_table      = null  # ✅ CORRECT - No forced tunneling through firewall
  network_security_group = {
    id = local.nsg_resource_id  # Associated with shared NSG
  }
  service_endpoints = [
    "Microsoft.Storage",   # ✅ CORRECT - For FSLogix profiles
    "Microsoft.KeyVault"   # ✅ CORRECT - For credential management
  ]
}
```

**Analysis**:

- ✅ `route_table = null` is **CORRECT** per Microsoft guidance (no forced tunneling)
- ✅ Service endpoints are **CORRECT** per Microsoft requirements
- ⚠️ NSG association exists but NSG rules are **redundant** when Azure Firewall is deployed

### Recently Added NSG Rules (REDUNDANT):

The following 5 NSG rules were added based on general Azure service requirements, NOT from Windows 365 official documentation:

```terraform
"w365_rule01" = {
  name                    = "Allow-W365-WindowsVirtualDesktop"
  destination_service_tag = "WindowsVirtualDesktop"
  destination_port_ranges = ["443", "1688"]
  direction               = "Outbound"
  priority                = 200
}

"w365_rule02" = {
  name                    = "Allow-W365-AzureAD"
  destination_service_tag = "AzureActiveDirectory"
  destination_port_range  = "443"
  direction               = "Outbound"
  priority                = 210
}

"w365_rule03" = {
  name                    = "Allow-W365-AzureFrontDoor"
  destination_service_tag = "AzureFrontDoor.Frontend"
  destination_port_range  = "443"
  direction               = "Outbound"
  priority                = 220
}

"w365_rule04" = {
  name                    = "Allow-W365-AzureMonitor"
  destination_service_tag = "AzureMonitor"
  destination_port_range  = "443"
  direction               = "Outbound"
  priority                = 230
}

"w365_rule05" = {
  name                    = "Allow-W365-Internet"
  destination_address_prefix = "Internet"
  destination_port_ranges    = ["80", "443"]
  direction                  = "Outbound"
  priority                   = 240
}
```

---

## Why NSG Rules Are NOT Needed: Detailed Technical Analysis

### 1. **Traffic Flow with Azure Firewall**

When Azure Firewall is deployed (as it is in AI Landing Zone):

```
Windows 365 Cloud PC → Outbound Traffic Decision:
│
├─→ RDP Traffic (WindowsVirtualDesktop service tag)
│   └─→ UDR with Next Hop = Internet
│       └─→ BYPASSES Azure Firewall (performance optimization)
│           └─→ NSG rules have NO effect (traffic doesn't reach NSG evaluation)
│
├─→ Service Endpoint Traffic (Storage, KeyVault)
│   └─→ Service Endpoint route
│       └─→ BYPASSES Azure Firewall (Azure backbone network)
│           └─→ NSG rules have NO effect (service endpoints override NSG)
│
└─→ All Other Traffic (HTTPS, management, etc.)
    └─→ Default Route (0.0.0.0/0)
        └─→ Sent to Azure Firewall
            └─→ Firewall Application Rules (FQDN Tags) evaluate traffic
                └─→ Firewall Network Rules evaluate non-standard ports
                    └─→ NSG rules have NO effect (traffic blocked/allowed at firewall)
```

**Conclusion**: NSG rules on Windows365Subnet are evaluated **AFTER** more specific routes (UDRs, service endpoints) and **BEFORE** Azure Firewall in the traffic path, making them ineffective for their intended purpose.

### 2. **Service Endpoints Behavior**

From the configuration:

```terraform
service_endpoints = [
  "Microsoft.Storage",
  "Microsoft.KeyVault"
]
```

**How Service Endpoints Work**:

- Create optimal route to Azure Storage and Key Vault on Azure backbone network
- Traffic **never** traverses the public internet
- Traffic **bypasses** Azure Firewall entirely
- Service endpoint routes take precedence over NSG rules

**Microsoft Documentation**: [Virtual Network Service Endpoints](https://learn.microsoft.com/en-us/azure/virtual-network/virtual-network-service-endpoints-overview)

> **"Service endpoints provide optimal routing and security by keeping traffic on the Azure backbone network."**

**Impact on NSG Rules**:

- `w365_rule02` (AzureActiveDirectory) - Redundant, handled by service endpoint or firewall
- Storage access - Handled by service endpoint, NOT NSG

### 3. **UDR Takes Precedence Over NSG for Routing Decisions**

Microsoft routing priority order:

1. **User-defined routes (UDR)** - Highest priority
2. **BGP routes** (ExpressRoute, VPN)
3. **System routes** (VNet local, service endpoints)
4. **Default route** (0.0.0.0/0)

**NSGs control traffic filtering**, NOT routing. When a UDR sends WindowsVirtualDesktop traffic directly to Internet:

- NSG rules are evaluated but **irrelevant** because routing decision is already made
- Traffic bypasses Azure Firewall
- NSG `w365_rule01` is redundant

**Reference**: [Azure Virtual Network Traffic Routing](https://learn.microsoft.com/en-us/azure/virtual-network/virtual-networks-udr-overview)

### 4. **Azure Firewall FQDN Tags vs NSG Service Tags**

| Feature                   | Azure Firewall FQDN Tags                            | NSG Service Tags                    |
| ------------------------- | --------------------------------------------------- | ----------------------------------- |
| **Layer**                 | Application Layer (Layer 7)                         | Network Layer (Layer 3/4)           |
| **Granularity**           | Specific FQDNs (e.g., `*.windows365.microsoft.com`) | IP ranges for entire service        |
| **Automatic Updates**     | Microsoft maintains FQDN lists                      | Microsoft maintains IP ranges       |
| **Windows 365 Support**   | **Windows365** FQDN tag (official)                  | No official Windows 365 service tag |
| **Port Awareness**        | Yes (HTTP, HTTPS, custom ports)                     | Yes (but less granular)             |
| **Microsoft Recommended** | **YES for Windows 365**                             | NO for Windows 365 with Firewall    |

**From Microsoft Documentation**:

> **"The Windows365 tag includes the required Azure Virtual Desktop (AVD) endpoints, except those endpoints with nonstandard ports that need to be entered manually."**

> **"The Windows365 FQDN tag includes all required endpoints except those endpoints listed as Required in separate rows of this document, which must be configured separately."**

**Conclusion**: Azure Firewall's `Windows365` FQDN tag provides **more accurate and maintained** filtering than NSG service tags.

---

## What Should Be Done Instead: Microsoft's Recommended Approach

### ✅ **Recommended Configuration for AI Landing Zone**

#### 1. **Keep Windows365Subnet Configuration As-Is (Pre-NSG Rules)**

```terraform
Windows365Subnet = {
  route_table      = null                    # ✅ No forced tunneling
  service_endpoints = [                      # ✅ Optimal Azure service access
    "Microsoft.Storage",
    "Microsoft.KeyVault"
  ]
  network_security_group = {                 # ✅ Basic NSG for logging
    id = local.nsg_resource_id
  }
}
```

**Rationale**: This configuration already aligns with Microsoft best practices.

#### 2. **Configure Azure Firewall Application Rules**

**Required in Azure Firewall** (not currently visible in Terraform code):

```hcl
# Azure Firewall Application Rule Collection
resource "azurerm_firewall_application_rule_collection" "windows365" {
  name                = "windows365-allow"
  azure_firewall_name = azurerm_firewall.main.name
  resource_group_name = azurerm_resource_group.main.name
  priority            = 100
  action              = "Allow"

  rule {
    name = "Windows365-FQDN-Tag"
    source_addresses = [
      "10.200.112.0/20"  # Windows365Subnet CIDR
    ]
    fqdn_tags = [
      "Windows365"        # Microsoft-maintained FQDN list
    ]
  }

  rule {
    name = "Intune-FQDN-Tag"
    source_addresses = [
      "10.200.112.0/20"
    ]
    fqdn_tags = [
      "MicrosoftIntune"
    ]
  }
}
```

#### 3. **Configure Azure Firewall Network Rules for Non-Standard Ports**

```hcl
# Azure Firewall Network Rule Collection
resource "azurerm_firewall_network_rule_collection" "windows365" {
  name                = "windows365-network-rules"
  azure_firewall_name = azurerm_firewall.main.name
  resource_group_name = azurerm_resource_group.main.name
  priority            = 100
  action              = "Allow"

  rule {
    name = "Windows-Activation"
    source_addresses = ["10.200.112.0/20"]
    destination_fqdns = ["azkms.core.windows.net"]
    destination_ports = ["1688"]
    protocols = ["TCP"]
  }

  rule {
    name = "Azure-IoT-Hub-Registration"
    source_addresses = ["10.200.112.0/20"]
    destination_fqdns = [
      "global.azure-devices-provisioning.net",
      "hm-iot-in-prod-preu01.azure-devices.net",
      "hm-iot-in-prod-prap01.azure-devices.net",
      "hm-iot-in-prod-prna01.azure-devices.net",
      "hm-iot-in-prod-prau01.azure-devices.net",
      "hm-iot-in-prod-prna02.azure-devices.net",
      # Add all IoT Hub endpoints from Microsoft documentation
    ]
    destination_ports = ["443", "5671"]
    protocols = ["TCP"]
  }

  rule {
    name = "TURN-UDP-Connectivity"
    source_addresses = ["10.200.112.0/20"]
    destination_addresses = ["51.5.0.0/16"]
    destination_ports = ["3478"]
    protocols = ["UDP"]
  }
}
```

#### 4. **Configure UDR for RDP Optimization** (Recommended)

```hcl
# Route Table for Windows 365 RDP Optimization
resource "azurerm_route_table" "windows365_optimized" {
  name                = "rt-windows365-rdp-optimized"
  location            = var.location
  resource_group_name = var.resource_group_name

  route {
    name                   = "WindowsVirtualDesktop-Direct"
    address_prefix         = "WindowsVirtualDesktop"  # Service tag
    next_hop_type          = "Internet"
  }

  route {
    name                   = "Default-Via-Firewall"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.main.ip_configuration[0].private_ip_address
  }
}

# Associate with Windows365Subnet
resource "azurerm_subnet_route_table_association" "windows365" {
  subnet_id      = azurerm_subnet.windows365.id
  route_table_id = azurerm_route_table.windows365_optimized.id
}
```

**Note**: This creates a **specific route table** for Windows365Subnet that:

- Sends RDP traffic (WindowsVirtualDesktop service tag) directly to Internet for optimal performance
- Sends all other traffic (0.0.0.0/0) to Azure Firewall for security filtering

**Current AI LZ Configuration**: `route_table = null` means NO UDR optimization is configured, which is **acceptable** but **not optimal** per Microsoft guidance.

---

## Impact Analysis on Current Deployment

### Current State:

```yaml
Windows365Subnet:
  - route_table: null (no UDR, no firewall routing)
  - service_endpoints: Storage, KeyVault (correct)
  - NSG: Shared NSG with 5 Windows 365-specific rules (added)
  - Azure Firewall: Deployed (but W365 rules unknown)
```

### Impact of Current NSG Rules:

| NSG Rule                            | Traffic Type  | Actual Effect | Why Ineffective                                                                                              |
| ----------------------------------- | ------------- | ------------- | ------------------------------------------------------------------------------------------------------------ |
| w365_rule01 (WindowsVirtualDesktop) | RDP traffic   | **None**      | Service tag traffic routes direct to Internet via implicit system route; bypasses NSG evaluation for routing |
| w365_rule02 (AzureActiveDirectory)  | Auth traffic  | **Minimal**   | Likely already allowed by base NSG rules or handled by firewall                                              |
| w365_rule03 (AzureFrontDoor)        | CDN traffic   | **Minimal**   | Should be controlled by Azure Firewall FQDN tags                                                             |
| w365_rule04 (AzureMonitor)          | Telemetry     | **Minimal**   | Should be controlled by Azure Firewall FQDN tags                                                             |
| w365_rule05 (Internet)              | General HTTPS | **None**      | Default outbound allow; redundant                                                                            |

**Conclusion**: The 5 NSG rules are **functionally redundant** but **not harmful**. They do not break anything but also do not provide the security or optimization benefits intended.

### What's Actually Controlling Traffic:

1. **RDP Traffic**: System routes (no UDR currently configured, traffic goes direct to Internet)
2. **Storage/KeyVault**: Service endpoints (Azure backbone network)
3. **HTTPS Management Traffic**:
   - If Azure Firewall rules are configured → Firewall controls
   - If Azure Firewall rules NOT configured → **POTENTIAL SECURITY GAP**
4. **Non-Standard Ports (1688, 5671, 3478)**:
   - If Azure Firewall rules are configured → Firewall controls
   - If Azure Firewall rules NOT configured → **BLOCKED** (traffic won't work)

### **CRITICAL QUESTION FOR ADMINISTRATOR**:

**Are Azure Firewall Application Rules and Network Rules configured for Windows 365?**

If **NO**, then:

- ❌ Windows 365 Cloud PCs **CANNOT** provision successfully
- ❌ Windows 365 Cloud PCs **CANNOT** register with Azure
- ❌ Windows 365 Cloud PCs **CANNOT** activate Windows (KMS on port 1688)
- ❌ NSG rules don't help because they don't allow FQDN-based filtering

If **YES**, then:

- ✅ Windows 365 works via Azure Firewall rules
- ⚠️ NSG rules are completely redundant

---

## Comparison: Microsoft's Architecture vs Current Implementation

### Microsoft's Documented Architecture:

```
┌─────────────────────────────────────────────────────────────────┐
│ Windows 365 Cloud PC (10.200.112.0/20)                         │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ├─→ RDP Traffic (WindowsVirtualDesktop)
                       │   └─→ UDR: Next Hop = Internet ✅
                       │       └─→ Direct to Microsoft backbone
                       │
                       ├─→ Storage/KeyVault
                       │   └─→ Service Endpoint ✅
                       │       └─→ Azure backbone network
                       │
                       └─→ All Other Traffic
                           └─→ UDR: 0.0.0.0/0 → Azure Firewall ✅
                               ├─→ Application Rules: Windows365 FQDN tag ✅
                               ├─→ Application Rules: MicrosoftIntune FQDN tag ✅
                               ├─→ Network Rules: Port 1688 (KMS) ✅
                               ├─→ Network Rules: Port 5671 (IoT Hub) ✅
                               └─→ Network Rules: UDP 3478 (TURN) ✅
```

**NSG Role**: None specified in Microsoft architecture

### Current AI Landing Zone Implementation:

```
┌─────────────────────────────────────────────────────────────────┐
│ Windows 365 Cloud PC (10.200.112.0/20)                         │
└──────────────────────┬──────────────────────────────────────────┘
                       │
                       ├─→ RDP Traffic (WindowsVirtualDesktop)
                       │   └─→ No UDR ⚠️
                       │       └─→ System route to Internet (works but not optimized)
                       │           └─→ NSG w365_rule01: Allow ❌ Redundant
                       │
                       ├─→ Storage/KeyVault
                       │   └─→ Service Endpoint ✅
                       │       └─→ Azure backbone network
                       │
                       └─→ All Other Traffic
                           └─→ No UDR (route_table = null) ⚠️
                               └─→ System default route
                                   └─→ NSG w365_rule02-05: Allow ❌ Redundant
                                       └─→ Azure Firewall: ❓ Unknown if configured
```

**Gaps**:

1. ⚠️ No UDR for RDP optimization (acceptable but not optimal)
2. ⚠️ No UDR to force non-RDP traffic through Azure Firewall
3. ❓ Unknown if Azure Firewall has Windows365 FQDN tags configured
4. ❌ NSG rules redundant and not aligned with Microsoft architecture

---

## Recommendations for Administrator

### Option 1: **Follow Microsoft Best Practices (Recommended)**

**Action Items**:

1. ✅ **Keep current Windows365Subnet configuration**:

   - `route_table = null` is acceptable (though not optimal)
   - Service endpoints are correct
   - NSG association can remain (for logging purposes)

2. ✅ **Remove the 5 Windows 365-specific NSG rules** (`w365_rule01` through `w365_rule05`):

   - They are redundant and not documented by Microsoft
   - They provide no security benefit when Azure Firewall is deployed
   - Keep base NSG rules for general traffic management

3. ✅ **Verify Azure Firewall has Windows 365 rules configured**:

   ```
   Required Application Rules:
   - FQDN Tag: Windows365
   - FQDN Tag: MicrosoftIntune

   Required Network Rules:
   - azkms.core.windows.net:1688 (TCP)
   - *.azure-devices.net:5671 (TCP)
   - 51.5.0.0/16:3478 (UDP)
   ```

4. ⚠️ **OPTIONAL: Add UDR for RDP optimization** (for best performance):
   - Create route table with WindowsVirtualDesktop → Internet
   - Create route 0.0.0.0/0 → Azure Firewall
   - Associate with Windows365Subnet

**Benefits**:

- ✅ Aligns with Microsoft official documentation
- ✅ Simpler configuration (fewer rules to maintain)
- ✅ Better performance (FQDN tags auto-updated by Microsoft)
- ✅ Proper security (application-layer filtering at firewall)

### Option 2: **Keep NSG Rules (Not Recommended)**

**If administrator insists on keeping NSG rules**:

1. ⚠️ Understand they are redundant and don't provide intended security
2. ⚠️ Document that they conflict with Microsoft's architecture guidance
3. ⚠️ Ensure Azure Firewall rules are ALSO configured (NSG alone insufficient)
4. ⚠️ Risk of confusion for future administrators who expect NSG to control W365 traffic

**Risks**:

- ❌ False sense of security (NSG rules don't actually control traffic as intended)
- ❌ Configuration drift from Microsoft best practices
- ❌ Increased complexity with no security benefit
- ❌ Potential troubleshooting confusion

---

## Supporting Evidence: Microsoft Documentation Links

### Primary References:

1. **Azure Firewall for Windows 365** (Main guidance):  
   https://learn.microsoft.com/en-us/windows-365/enterprise/azure-firewall-windows-365

2. **Windows 365 Network Requirements**:  
   https://learn.microsoft.com/en-us/windows-365/enterprise/requirements-network

3. **Azure Network Connections Overview**:  
   https://learn.microsoft.com/en-us/windows-365/enterprise/azure-network-connections

4. **Azure Virtual Desktop Safe URL List** (Referenced by Windows 365):  
   https://learn.microsoft.com/en-us/azure/virtual-desktop/safe-url-list

5. **Azure Firewall FQDN Tags**:  
   https://learn.microsoft.com/en-us/azure/firewall/fqdn-tags

6. **Virtual Network Service Endpoints**:  
   https://learn.microsoft.com/en-us/azure/virtual-network/virtual-network-service-endpoints-overview

7. **Azure Virtual Network Traffic Routing (UDR)**:  
   https://learn.microsoft.com/en-us/azure/virtual-network/virtual-networks-udr-overview

8. **Azure Virtual Desktop Service Tags**:  
   https://learn.microsoft.com/en-us/azure/virtual-desktop/network-connectivity

### Search Terms Used:

- "Windows 365 Azure Firewall"
- "Windows 365 network security group rules"
- "Windows 365 service tags"
- "WindowsVirtualDesktop service tag"
- "Windows 365 FQDN tags"

### What Microsoft Does NOT Document:

- ❌ NSG rules for Windows 365 Cloud PCs
- ❌ Service tags specifically named "Windows365"
- ❌ NSG-based security for Windows 365 when Azure Firewall is present

---

## Conclusion and Final Recommendation

### Technical Verdict:

**The 5 Windows 365-specific NSG rules (`w365_rule01` through `w365_rule05`) are NOT documented by Microsoft and are NOT required when Azure Firewall is deployed.**

### Evidence-Based Position:

1. ✅ **Microsoft's official documentation** uses Azure Firewall FQDN tags and Network Rules
2. ✅ **Microsoft's architecture diagram** shows UDRs and Firewall, NOT NSG rules
3. ✅ **Microsoft's guidance explicitly states** to use the `Windows365` FQDN tag in Azure Firewall
4. ✅ **Service endpoints** handle Storage/KeyVault without NSG rules
5. ✅ **UDRs control routing**, NSGs control filtering (separate concerns)

### Recommendation for Administrator:

**If the goal is to follow Microsoft best practices and maintain a supported configuration:**

1. **Remove the 5 Windows 365-specific NSG rules** from `locals.networking.nsgs.tf`
2. **Verify Azure Firewall has proper Application Rules** (Windows365, MicrosoftIntune FQDN tags)
3. **Verify Azure Firewall has proper Network Rules** (ports 1688, 5671, 3478)
4. **(Optional) Add UDR** for RDP optimization if maximum performance is required

**If the administrator insists on keeping NSG rules despite Microsoft guidance:**

1. Document this as a **deviation from Microsoft best practices**
2. Ensure **Azure Firewall rules are also configured** (NSG alone is insufficient)
3. Accept that the NSG rules provide **no actual security benefit** in this architecture
4. Plan for **removal in future** when aligning with Microsoft architecture

---

## Appendix A: NSG vs Firewall Rule Comparison

| Aspect                  | NSG Rules (Current)   | Azure Firewall Rules (Microsoft)      |
| ----------------------- | --------------------- | ------------------------------------- |
| **Layer**               | Network (L3/L4)       | Application (L7) + Network (L3/L4)    |
| **FQDN Support**        | No                    | **Yes** (critical for Windows 365)    |
| **Service Tags**        | Yes (generic)         | **Yes + FQDN Tags** (W365-specific)   |
| **Auto-Update**         | Microsoft updates IPs | **Microsoft updates FQDNs + IPs**     |
| **Port Granularity**    | Basic                 | **Advanced** (non-standard ports)     |
| **Logging**             | NSG Flow Logs         | **Firewall Logs + Analytics**         |
| **Microsoft W365 Docs** | ❌ Not mentioned      | ✅ **Explicitly documented**          |
| **Maintenance**         | Manual updates        | **Automatic via FQDN tags**           |
| **Performance Impact**  | Low                   | **Optimized with UDR bypass for RDP** |

---

## Appendix B: Traffic Flow Decision Tree

```
Packet from Windows 365 Cloud PC (10.200.112.0/20)
│
├─→ Is destination in service endpoint list (Storage/KeyVault)?
│   ├─→ YES: Service endpoint route → Azure backbone → Allow
│   │         NSG rules: NOT evaluated (service endpoint takes precedence)
│   │
│   └─→ NO: Continue to next decision
│
├─→ Is there a User-Defined Route (UDR) matching destination?
│   ├─→ YES: Follow UDR
│   │   ├─→ Next Hop = Internet (e.g., WindowsVirtualDesktop)
│   │   │   └─→ Direct to Internet → NSG outbound rules evaluated (allow/deny)
│   │   │       └─→ Bypass Azure Firewall
│   │   │
│   │   └─→ Next Hop = Azure Firewall IP
│   │       └─→ Route to Firewall → NSG outbound rules evaluated (allow/deny)
│   │           └─→ Firewall Application Rules evaluated (FQDN tags)
│   │               └─→ Firewall Network Rules evaluated (ports)
│   │                   └─→ Allow or Deny
│   │
│   └─→ NO: System default route (0.0.0.0/0)
│       └─→ Default outbound to Internet
│           └─→ NSG outbound rules evaluated (allow/deny)
│               └─→ Azure Firewall NOT in path (no UDR forcing traffic)
│
└─→ CONCLUSION: NSG rules on Windows365Subnet are largely bypassed or redundant
```

---

## Document Control

| Version | Date       | Author               | Changes                   |
| ------- | ---------- | -------------------- | ------------------------- |
| 1.0     | 2025-11-19 | AI Landing Zone Team | Initial analysis document |

**Reviewed Against**:

- Microsoft Learn documentation (last updated 2025-04-23)
- Azure Firewall best practices (2025)
- Windows 365 networking requirements (2025-01-31)

**Next Review Date**: When Microsoft updates Windows 365 networking documentation

---

**END OF ANALYSIS**
