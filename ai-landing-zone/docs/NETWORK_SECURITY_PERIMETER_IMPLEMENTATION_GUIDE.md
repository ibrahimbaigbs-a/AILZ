# Network Security Perimeter (NSP) Implementation Guide

**Version:** 1.0  
**Last Updated:** January 26, 2026  
**Status:** ✅ Implemented in Terraform & Bicep

## 📋 Overview

This guide documents the implementation of Azure Network Security Perimeter (NSP) for Log Analytics Workspace following Microsoft best practices and Zero Trust principles. NSP provides granular public network access control to prevent data exfiltration while maintaining private endpoint connectivity through Azure Monitor Private Link Scope (AMPLS).

## 🎯 Purpose

### What is Network Security Perimeter?

Network Security Perimeter creates logical network boundaries around PaaS resources deployed outside virtual networks. It enables fine-grained control over public network access using IP addresses, subscriptions, and FQDNs.

### Why Implement NSP?

**Current State (Before NSP):**
- ✅ AMPLS provides private endpoint connectivity (VNet resources → Log Analytics)
- ⚠️ Public network access enabled for ingestion and queries
- ⚠️ All-or-nothing public access control (no granular rules)
- ⚠️ Limited data exfiltration prevention

**Future State (With NSP):**
- ✅ AMPLS provides private endpoint connectivity (unchanged)
- ✅ NSP provides granular public access control (IP/subscription-based)
- ✅ Default-deny posture with explicit allow rules
- ✅ Strong data exfiltration prevention
- ✅ Comprehensive audit trails for compliance

## 🏗️ Architecture

### NSP + AMPLS Design

```
┌────────────────────────────────────────────────────────────┐
│                  Azure Subscription                        │
│                                                            │
│  ┌──────────────────────────────────────────────────────┐ │
│  │           Virtual Network (VNet)                      │ │
│  │                                                       │ │
│  │  ┌───────────────────────────────────┐              │ │
│  │  │   Azure Monitor Agents (VMs)      │              │ │
│  │  └─────────────┬─────────────────────┘              │ │
│  │                │ Private Endpoint                     │ │
│  │                ▼                                      │ │
│  │  ┌────────────────────────────────┐                 │ │
│  │  │   AMPLS Private Endpoint       │                 │ │
│  │  └────────────┬───────────────────┘                 │ │
│  └───────────────┼────────────────────────────────────┘ │
│                  │ Azure Backbone                        │
│                  ▼                                       │
│  ┌──────────────────────────────────────────────────┐  │
│  │  Network Security Perimeter (NSP)                 │  │
│  │  ┌──────────────────────────────────────────┐    │  │
│  │  │  Inbound Rules (Public Access Control)   │    │  │
│  │  │  • IP: 10.0.0.0/8 (Corporate network)    │    │  │
│  │  │  • Subscription: xxxxx (Azure Monitor)   │    │  │
│  │  └──────────────────────────────────────────┘    │  │
│  │  ┌──────────────────────────────────────────┐    │  │
│  │  │  Outbound Rules (Destination Allow-list)  │    │  │
│  │  │  • FQDN: *.azure.com (Azure services)    │    │  │
│  │  └──────────────────────────────────────────┘    │  │
│  │                  ▼                                │  │
│  │  ┌────────────────────────────────┐              │  │
│  │  │  Log Analytics Workspace       │              │  │
│  │  │  • Private ingestion via AMPLS │              │  │
│  │  │  • Public access via NSP rules │              │  │
│  │  └────────────────────────────────┘              │  │
│  └──────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────┘

Legend:
→  Private endpoint traffic (always allowed)
⇢  Public traffic (controlled by NSP rules)
```

## 🚀 Implementation Details

### Terraform Implementation

#### 1. Variables (variables.monitoring.tf)

```terraform
variable "enable_network_security_perimeter" {
  type        = bool
  default     = false
  description = "Enable Network Security Perimeter for Log Analytics Workspace"
}

variable "network_security_perimeter_config" {
  type = object({
    accessMode              = optional(string, "Transition")
    inboundAccessRules     = optional(list(object({...})), [])
    outboundAccessRules    = optional(list(object({...})), [])
    enableDiagnosticLogs   = optional(bool, true)
    tags                   = optional(map(string), {})
  })
  # ... full schema in code
}
```

#### 2. Resources (main.monitoring.tf)

**Core Resources:**
1. `azurerm_network_security_perimeter.law` - NSP resource
2. `azurerm_network_security_perimeter_profile.law` - Profile with access rules
3. `azapi_resource.law_nsp_association` - Associates Log Analytics with NSP
4. `azurerm_monitor_diagnostic_setting.nsp` - NSP access logs

#### 3. Configuration (dev-full.tfvars)

```terraform
# Enable NSP (opt-in)
enable_network_security_perimeter = false # Set to true to enable

# NSP configuration
network_security_perimeter_config = {
  accessMode = "Transition" # Start with Transition mode
  
  inbound_access_rules = [
    # Example rules (uncomment after analyzing Transition logs)
    # {
    #   name             = "allow-azure-monitor-agents"
    #   subscriptions    = ["<subscription-id>"]
    #   description      = "Allow Azure Monitor Agents"
    # }
  ]
  
  outbound_access_rules = []
  enable_diagnostic_logs = true
}
```

### Bicep Implementation

#### 1. Type Definition (common/types.bicep)

```bicep
@export()
type networkSecurityPerimeterConfigType = {
  accessMode: 'Transition' | 'Enforced'?
  inboundAccessRules: { name: string, ... }[]?
  outboundAccessRules: { name: string, ... }[]?
  enableDiagnosticLogs: bool?
  tags: object?
}
```

**Note:** Full NSP resource deployment in Bicep will be added in a future update. Type definition is complete for configuration schema consistency with Terraform.

## 📊 Deployment Phases

### Phase 1: NSP Disabled (Current - Default)

**Status:** ✅ Default configuration  
**Configuration:** `enable_network_security_perimeter = false`

**Characteristics:**
- NSP not deployed
- Public access controlled via `internet_ingestion_enabled` / `internet_query_enabled`
- AMPLS provides private connectivity only
- Current security posture maintained

**Action Required:** None (default state)

---

### Phase 2: Transition Mode (Recommended First Step)

**Status:** 🟡 Ready for opt-in  
**Configuration:** `enable_network_security_perimeter = true` + `accessMode = "Transition"`

**Characteristics:**
- ✅ NSP deployed and associated with Log Analytics
- ✅ Logs all access patterns (inbound sources, outbound destinations)
- ✅ **Zero impact** - no traffic blocked
- ✅ Diagnostic logs sent to Log Analytics for analysis
- ✅ Private endpoint traffic unaffected

**Action Required:**
1. Set `enable_network_security_perimeter = true` in tfvars
2. Deploy infrastructure
3. Monitor NSP access logs for 2-4 weeks
4. Analyze log data to identify:
   - Which IPs/subscriptions access Log Analytics
   - Which services send telemetry (ingestion sources)
   - Which clients query logs
   - Any unexpected access patterns

**Log Analysis Query:**
```kusto
// NSP Access Logs Analysis
NspAccessLogs
| where TimeGenerated > ago(30d)
| where ResourceType == "Microsoft.OperationalInsights/workspaces"
| summarize 
    TotalRequests = count(),
    UniqueSourceIPs = dcount(SourceIP),
    UniqueSubscriptions = dcount(SubscriptionId)
  by Direction, Action, Protocol
| order by TotalRequests desc
```

---

### Phase 3: Analysis & Rule Design (2-4 Weeks After Phase 2)

**Status:** ⏳ Pending Transition data collection

**Objectives:**
1. Identify legitimate access patterns from Transition logs
2. Design inbound rules (IP prefixes or subscription IDs)
3. Design outbound rules (FQDNs for required destinations)
4. Document business justification for each rule
5. Plan remediation for any unauthorized access patterns

**Example Rule Design:**
```terraform
inbound_access_rules = [
  {
    name             = "allow-azure-monitor-agents"
    subscriptions    = ["<your-subscription-id>"]
    description      = "Azure Monitor Agents from subscription"
  },
  {
    name             = "allow-corporate-network"
    address_prefixes = ["10.0.0.0/8", "172.16.0.0/12"]
    description      = "Corporate network IP ranges"
  },
  {
    name             = "allow-azure-portal-users"
    subscriptions    = ["<your-subscription-id>"]
    description      = "Azure Portal access for authorized users"
  }
]

outbound_access_rules = [
  {
    name        = "allow-azure-services"
    fqdn        = "*.azure.com"
    description = "Azure service endpoints"
  }
]
```

---

### Phase 4: Enforced Mode (Post-Analysis)

**Status:** ⏸️ Not yet implemented (requires Phase 2-3 completion)  
**Configuration:** `accessMode = "Enforced"` + populated access rules

**Characteristics:**
- ✅ Default-deny posture (all public access blocked except rules)
- ✅ Granular allow rules based on Transition analysis
- ✅ Strong data exfiltration prevention
- ✅ Zero Trust security posture
- ⚠️ **Breaking change** - unauthorized access immediately blocked

**Pre-Deployment Checklist:**
- [ ] Transition mode logs reviewed (minimum 2 weeks)
- [ ] All legitimate access patterns identified
- [ ] Inbound rules cover all required sources
- [ ] Outbound rules cover all required destinations
- [ ] Business justification documented for each rule
- [ ] Stakeholders notified of enforcement timeline
- [ ] Rollback plan documented
- [ ] Testing completed in non-production environment

**Action Required:**
1. Update tfvars: `accessMode = "Enforced"`
2. Add inbound/outbound rules from Phase 3 analysis
3. Deploy to dev environment first
4. Validate all access patterns work as expected
5. Deploy to production with change management approval

## 📖 Access Mode Comparison

| Feature | Transition Mode | Enforced Mode |
|---------|----------------|---------------|
| **Traffic Blocking** | None | Default-deny (blocks unauthorized) |
| **Access Logging** | ✅ Complete | ✅ Complete |
| **Production Impact** | 🟢 Zero (safe) | 🔴 High (breaks unauthorized access) |
| **Use Case** | Initial deployment, analysis | Production security enforcement |
| **Private Endpoints** | ✅ Always allowed | ✅ Always allowed |
| **Public Access** | ✅ Allowed (logged) | ❌ Blocked (unless explicit rule) |
| **Compliance Readiness** | ⚠️ Partial | ✅ Full (Zero Trust) |

## 🔒 Security Best Practices

### 1. Start with Transition Mode
**Rationale:** Prevents production outages from blocking legitimate traffic  
**Action:** Always deploy NSP in Transition mode first (2-4 weeks minimum)

### 2. Comprehensive Log Analysis
**Rationale:** Ensures all legitimate access patterns are identified  
**Action:** Review NSP access logs daily during Transition phase

### 3. Principle of Least Privilege
**Rationale:** Minimizes attack surface  
**Action:** Create narrow rules (specific IPs/subscriptions, not broad ranges)

### 4. Document Rule Justifications
**Rationale:** Enables audit compliance and future reviews  
**Action:** Add detailed `description` fields to all rules

### 5. Test in Non-Production First
**Rationale:** Validates rules before production enforcement  
**Action:** Deploy Enforced mode to dev/test environments first

### 6. Continuous Monitoring
**Rationale:** Detects unauthorized access attempts  
**Action:** Create alerts for NSP access denials in Enforced mode

### 7. Periodic Rule Review
**Rationale:** Removes stale rules and adapts to infrastructure changes  
**Action:** Quarterly NSP rule audits

## 🔍 Monitoring & Compliance

### NSP Access Logs

**Log Categories:**
1. `NspAccessLogs` - All access attempts (allowed/denied)
2. `NspPublicInboundPerimeterRulesAllowed` - Public inbound traffic
3. `NspPublicOutboundPerimeterRulesAllowed` - Public outbound traffic

**Key Metrics:**
- Total access attempts (by source IP, subscription, direction)
- Access denials (Enforced mode only)
- Rule utilization (which rules are triggered most frequently)
- Anomaly detection (unusual source IPs/times)

### Compliance Alignment

**CIS Azure Foundations Benchmark 2.0.0:**
- ✅ Control 5.1.3: Ensure Network Security Perimeter is configured for PaaS resources

**Microsoft Cloud Security Benchmark:**
- ✅ NS-1: Implement network segmentation
- ✅ NS-2: Secure cloud services with network controls
- ✅ DP-4: Encrypt sensitive data in transit

**NIST Cybersecurity Framework:**
- ✅ PR.AC-5: Network integrity is protected
- ✅ PR.DS-2: Data-in-transit is protected
- ✅ DE.AE-1: Network anomalies are detected

### Audit Queries

**Identify Top Access Sources:**
```kusto
NspAccessLogs
| where TimeGenerated > ago(7d)
| summarize Requests = count() by SourceIP, SubscriptionId
| top 20 by Requests desc
```

**Detect Access Denials (Enforced Mode):**
```kusto
NspAccessLogs
| where TimeGenerated > ago(1d)
| where Action == "Denied"
| project TimeGenerated, SourceIP, SubscriptionId, Direction, Protocol, _ResourceId
| order by TimeGenerated desc
```

**Rule Effectiveness Analysis:**
```kusto
NspPublicInboundPerimeterRulesAllowed
| where TimeGenerated > ago(30d)
| summarize Hits = count() by RuleName
| order by Hits desc
```

## 🚨 Troubleshooting

### Issue: Terraform Plan Fails with "NSP Not Supported in Region"

**Symptom:** Error: `Network Security Perimeter is not available in region 'eastus'`

**Root Cause:** NSP is generally available but may have regional limitations

**Solution:**
1. Verify NSP availability: [NSP Supported Regions](https://learn.microsoft.com/en-us/azure/private-link/network-security-perimeter-concepts#onboarded-private-link-resources)
2. If unavailable, set `enable_network_security_perimeter = false`

---

### Issue: Access Denied After Enabling Enforced Mode

**Symptom:** Clients cannot query Log Analytics after switching to Enforced mode

**Root Cause:** Missing inbound access rule for client IP/subscription

**Solution:**
1. Check NSP access logs for denied requests:
   ```kusto
   NspAccessLogs | where Action == "Denied" | top 50 by TimeGenerated desc
   ```
2. Add rule for legitimate source:
   ```terraform
   {
     name             = "allow-missing-source"
     address_prefixes = ["<client-ip>/32"]
     description      = "Legitimate client identified post-enforcement"
   }
   ```
3. Re-deploy infrastructure
4. Validate access restored

---

### Issue: Private Endpoint Traffic Blocked

**Symptom:** Azure Monitor Agents in VNet cannot send telemetry after NSP deployment

**Root Cause:** This should NOT happen - private endpoint traffic is always allowed by NSP

**Solution:**
1. Verify AMPLS is deployed: `az monitor private-link-scope list`
2. Verify private endpoint exists: `az network private-endpoint list`
3. Check private endpoint connection: `az network private-endpoint show --name <pe-name>`
4. If issue persists, this is a platform bug - contact Azure Support

---

### Issue: NSP Diagnostic Logs Not Appearing

**Symptom:** No NSP access logs in Log Analytics after 24 hours

**Root Cause:** Diagnostic settings not enabled or misconfigured

**Solution:**
1. Verify diagnostic setting exists:
   ```bash
   az monitor diagnostic-settings show --name diag-nsp-* --resource <nsp-id>
   ```
2. Check `enable_diagnostic_logs = true` in tfvars
3. Verify Log Analytics workspace ID is correct
4. Wait up to 15 minutes for first logs to appear

## 📚 References

**Microsoft Documentation:**
- [Network Security Perimeter Concepts](https://learn.microsoft.com/en-us/azure/private-link/network-security-perimeter-concepts)
- [AMPLS Design Guidance](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/private-link-design)
- [AMPLS Configuration](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/private-link-configure)
- [NSP Onboarded Services](https://learn.microsoft.com/en-us/azure/private-link/network-security-perimeter-concepts#onboarded-private-link-resources)

**Azure Architecture Center:**
- [Zero Trust Security](https://learn.microsoft.com/en-us/azure/architecture/guide/security/zero-trust-overview)
- [Data Exfiltration Prevention](https://learn.microsoft.com/en-us/azure/architecture/patterns/data-exfiltration-prevention)

**Compliance Frameworks:**
- [CIS Azure Foundations Benchmark](https://www.cisecurity.org/benchmark/azure)
- [Microsoft Cloud Security Benchmark](https://learn.microsoft.com/en-us/security/benchmark/azure/)
- [NIST Cybersecurity Framework](https://www.nist.gov/cyberframework)

## 🤝 Contributing

For questions, issues, or enhancement requests related to NSP implementation:
1. Open an issue in the AI Landing Zone repository
2. Tag with `network-security` and `monitoring` labels
3. Include relevant NSP access logs or error messages

## 📝 Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | January 26, 2026 | Initial NSP implementation for Log Analytics Workspace |
