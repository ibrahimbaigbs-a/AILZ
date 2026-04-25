# Application Gateway WAF Policy Analysis

**Date**: January 26, 2026  
**Context**: Investigation into why WAF Policy is deployed without Application Gateway in current Azure environment

---

## Issue Summary

**Observation**: The current Azure deployment includes an Application Gateway WAF Policy resource, but the Application Gateway itself is **NOT** deployed.

**Root Cause**: The deployment toggles allow independent control of `wafPolicy` and `applicationGateway`, which can lead to orphaned WAF policies when Application Gateway is disabled.

---

## Current Configuration Analysis

### Deployment Toggle Independence

In [types.bicep](ai-landing-zone/bicep/infra/common/types.bicep) (lines 1767, 1794):

```bicep
@description('Required. Toggle to deploy Application Gateway (true) or not (false).')
applicationGateway: bool

@description('Required. Toggle to deploy an Application Gateway WAF policy (true) or not (false).')
wafPolicy: bool
```

**Problem**: These toggles are **independent**, allowing scenarios where:
- `wafPolicy: true` + `applicationGateway: false` = **Orphaned WAF Policy** ⚠️
- `wafPolicy: false` + `applicationGateway: true` = App Gateway without WAF (valid for non-WAF SKUs)

### Parameter File Configurations

| Parameter File | `applicationGateway` | `wafPolicy` | Result |
|---------------|---------------------|-------------|--------|
| `main.bicepparam` | `false` (Phase 5) | `false` (Phase 5) | ✅ Neither deployed |
| `dev-minimal.bicepparam` | `false` | `false` | ✅ Neither deployed |
| `dev-full-phased.bicepparam` | `true` (Phase 5) | `true` (Phase 5) | ✅ Both deployed |

**User's Likely Configuration**: `wafPolicy: true` + `applicationGateway: false` = Orphaned WAF Policy

### Code Logic in main.bicep

**WAF Policy Deployment** (line 4667):
```bicep
var varDeployWafPolicy = deployToggles.wafPolicy
```
- Deploys **unconditionally** when toggle is `true`
- **No dependency** on Application Gateway existence

**Application Gateway Deployment** (line 4702):
```bicep
var varDeployAppGateway = empty(resourceIds.?applicationGatewayResourceId!) && deployToggles.applicationGateway
```

**WAF Policy Consumption** (lines 4728-4730):
```bicep
var varAppGatewaySKU = appGatewayDefinition.?sku ?? 'WAF_v2'
var varAppGatewayNeedFirewallPolicy = (varAppGatewaySKU == 'WAF_v2')
var varAppGatewayFirewallPolicyId = (varAppGatewayNeedFirewallPolicy ? varWafPolicyResourceId : '')
```
- Only **consumed** when Application Gateway deploys with `WAF_v2` SKU
- If App Gateway not deployed, WAF policy sits unused in Azure

---

## When to Deploy Application Gateway with WAF

### Requirement Analysis (from Networking.md)

**N-R5**: App Gateway or Azure Front Door with WAF
> "The AI Landing Zone should provide guidance and implementation of an application gateway or front door with WAF for the **chat application** based on regional or global deployment."

**N-R6**: APIM as AI Gateway
> "A generative AI gateway sits between your **front-end** and the AI endpoints. Application Gateway, WAF policies, and APIM within the virtual network is an established architecture in generative AI solutions."

**N-R7**: HTTPS through Application Gateway
> "Implement HTTPS through Azure Application Gateway or Azure Front Door. Both services provide encrypted, secure tunnels for **internet-originating connections**."

### Deployment Scenarios

| Scenario | Deploy App Gateway + WAF? | Rationale |
|----------|---------------------------|-----------|
| **AI Backend Only** (no public-facing UI) | ❌ **NO** | - No internet-facing application to protect<br>- Direct agent-to-AI service communication<br>- Private endpoints provide network isolation |
| **Internal Chat App** (VNet-only access) | ⚠️ **OPTIONAL** | - Consider if defense-in-depth required<br>- Azure Firewall may be sufficient<br>- Private endpoints + NSGs provide baseline security |
| **Public Chat App** (internet-facing) | ✅ **YES - REQUIRED** | - Protects against OWASP Top 10 vulnerabilities<br>- SQL injection, XSS, CSRF protection<br>- TLS termination and encryption<br>- DDoS protection integration |
| **Multi-Region AI Platform** | ✅ **YES** | - Use Azure Front Door + WAF for global load balancing<br>- Geo-redundant AI endpoints<br>- Traffic routing and failover |
| **APIM Gateway Pattern** | ✅ **YES - BEST PRACTICE** | - **App Gateway → APIM → AI Services**<br>- WAF protects APIM frontend<br>- APIM provides AI gateway capabilities (token tracking, throttling)<br>- Established generative AI architecture |

### AI Landing Zone Use Case Assessment

**Current AI Landing Zone Purpose**:
- AI/ML infrastructure platform (backend services)
- Azure AI Foundry, AI Search, Storage, Cosmos DB
- Private endpoint-based connectivity
- **No public-facing web application deployed by default**

**Recommendation**: 
- **Phase 1-4 Deployments**: ❌ **Do NOT deploy Application Gateway + WAF**
  - Unnecessary cost (~$200-300/month)
  - No public-facing application to protect
  - Private endpoints + NSGs provide sufficient security
  
- **Phase 5 Deployments** (when deploying public-facing AI applications): ✅ **Deploy Application Gateway + WAF**
  - Required for internet-exposed chat apps
  - Integrates with APIM for generative AI gateway pattern
  - Provides HTTPS termination and OWASP protection

---

## Security Implications

### With Application Gateway + WAF

**Benefits**:
- ✅ **OWASP Top 10 Protection**: SQL injection, XSS, CSRF, file inclusion
- ✅ **DDoS Mitigation**: Layer 7 attack protection (when integrated with Azure DDoS Protection Plan)
- ✅ **TLS Termination**: Centralized certificate management, enforce TLS 1.2+
- ✅ **IP Allowlisting**: Source IP restrictions at L7
- ✅ **Bot Protection**: Challenge-response mechanisms for bot detection
- ✅ **Rate Limiting**: Prevent API abuse and credential stuffing

**Cost**: 
- Application Gateway v2: ~$180-250/month (WAF_v2 SKU, 2 instances)
- WAF Policy: Included with WAF_v2 SKU
- Data Processing: ~$0.008/GB

### Without Application Gateway + WAF (Current AI LZ Default)

**Alternative Security Layers**:
- ✅ **Private Endpoints**: Network-level isolation (no public internet exposure)
- ✅ **NSGs**: Subnet-level traffic filtering
- ✅ **Azure Firewall**: Outbound traffic inspection and control
- ✅ **Azure DDoS Protection**: Network-level DDoS mitigation (if enabled at VNet)
- ✅ **Managed Identity Authentication**: No API keys, Entra ID-based access
- ✅ **Azure Policy**: Configuration compliance and security posture management

**Gap**: 
- ❌ **No Layer 7 (Application Layer) Protection**: OWASP vulnerabilities require application-level WAF
- ⚠️ **Acceptable for Backend-Only Scenarios**: When all access is internal (VNet-to-VNet, ExpressRoute, VPN)

---

## Cost Analysis

### Monthly Cost Breakdown

| Component | Disabled | Enabled | Notes |
|-----------|----------|---------|-------|
| **Application Gateway** | $0 | ~$180-250 | WAF_v2 SKU, 2 instances (zone-redundant) |
| **WAF Policy (standalone)** | $0 | $0 | **No standalone cost** - included with WAF_v2 SKU |
| **Public IP** | $0 | ~$3-5 | Standard SKU required for App Gateway v2 |
| **Data Processing** | $0 | ~$0.008/GB | Ingress/egress traffic through App Gateway |
| **Total** | **$0** | **~$183-255/month** | + data processing charges |

### Orphaned WAF Policy Cost

**Current Issue**: WAF Policy deployed **without** Application Gateway

**Cost Impact**: **$0/month** (WAF policies have no standalone cost when not attached to App Gateway)

**Problem**: Resource clutter, not cost. The WAF policy exists but serves no purpose without an Application Gateway to attach to.

---

## Recommended Actions

### Immediate Action: Fix Parameter Files

**If NOT deploying public-facing applications:**

```bicep
deployToggles: {
  applicationGateway: false  // No App Gateway
  applicationGatewayNsg: false  // No NSG needed
  applicationGatewayPublicIp: false  // No Public IP needed
  wafPolicy: false  // ✅ DISABLE WAF Policy (no consumer)
}
```

**If deploying public-facing applications (Phase 5+):**

```bicep
deployToggles: {
  applicationGateway: true  // Deploy App Gateway
  applicationGatewayNsg: true  // Deploy App Gateway NSG (required)
  applicationGatewayPublicIp: true  // Deploy Public IP (required)
  wafPolicy: true  // ✅ ENABLE WAF Policy (App Gateway will consume)
}
```

### Long-Term Fix: Add Validation Logic

**Option 1: Parameter Validation (Bicep)**

Add to [main.bicep](ai-landing-zone/bicep/infra/main.bicep):

```bicep
// Validate WAF Policy deployment requires Application Gateway
@description('Validates that WAF Policy is only deployed when Application Gateway is enabled')
var wafPolicyValidation = deployToggles.wafPolicy && !deployToggles.applicationGateway
  ? error('WAF Policy deployment requires Application Gateway to be enabled (deployToggles.applicationGateway must be true)')
  : true
```

**Option 2: Automatic Dependency**

Change WAF deployment logic:

```bicep
// Deploy WAF Policy ONLY if Application Gateway is also being deployed
var varDeployWafPolicy = deployToggles.wafPolicy && deployToggles.applicationGateway
```

**Option 3: Documentation Update**

Add guidance to parameter file comments:

```bicep
@description('Required. Toggle to deploy an Application Gateway WAF policy (true) or not (false).')
@description('NOTE: WAF Policy requires Application Gateway with WAF_v2 SKU. Set applicationGateway: true when enabling this.')
wafPolicy: bool
```

### Clean Up Existing Orphaned WAF Policy

If you have an orphaned WAF Policy in your current Azure environment:

```powershell
# Identify orphaned WAF policies
az network application-gateway waf-policy list --query "[?properties.applicationGateways == null]"

# Delete orphaned WAF policy (if confirmed unused)
az network application-gateway waf-policy delete \
  --resource-group <your-rg-name> \
  --name <waf-policy-name>
```

---

## Architecture Patterns

### Pattern 1: AI Backend Only (No App Gateway)

```
User/Agent → Private Endpoint → AI Foundry/APIM → AI Services
                ↓
           NSGs + Azure Firewall (outbound control)
```

**Use When**:
- Internal-only AI platform
- No internet-facing applications
- Access via VPN/ExpressRoute/VNet peering

**Deploy**: ❌ Application Gateway, ❌ WAF Policy

---

### Pattern 2: Public Chat App with APIM (Recommended)

```
Internet → App Gateway (WAF) → APIM → AI Foundry → AI Services
              ↓                  ↓
         TLS + OWASP         Token Tracking
         Protection          Rate Limiting
                            Circuit Breaker
```

**Use When**:
- Public-facing chat applications
- Need generative AI gateway capabilities (APIM)
- Production workloads with compliance requirements

**Deploy**: ✅ Application Gateway, ✅ WAF Policy, ✅ APIM

**Configuration**:
- App Gateway: `WAF_v2` SKU, 2 instances (zone-redundant)
- WAF Policy: OWASP 3.2 ruleset, detection/prevention mode
- APIM: `Premium` SKU (VNet integration support)

---

### Pattern 3: Multi-Region AI Platform (Global)

```
Internet → Azure Front Door (WAF) → Regional App Gateways → APIM → AI Services
                ↓                            ↓
           Global Load Balancing      Regional Failover
           Traffic Routing            Local AI Endpoints
```

**Use When**:
- Multi-region AI deployments
- Global user base requiring low latency
- High availability and disaster recovery requirements

**Deploy**: ✅ Azure Front Door (instead of App Gateway), ✅ WAF Policy (Front Door WAF)

---

## Decision Matrix

| Factor | Deploy App Gateway + WAF | Skip App Gateway + WAF |
|--------|--------------------------|------------------------|
| **Public-facing application** | ✅ Required | ❌ Not applicable |
| **Internal-only platform** | ⚠️ Optional (defense-in-depth) | ✅ Recommended (cost savings) |
| **APIM generative AI gateway** | ✅ Best practice | ⚠️ APIM exposed without L7 protection |
| **Compliance requirements (PCI-DSS, HIPAA)** | ✅ Often required | ❌ May not meet compliance |
| **Budget constraints** | ❌ ~$200-300/month | ✅ $0 (use private endpoints) |
| **Development/Test environment** | ❌ Unnecessary | ✅ Recommended |
| **Production AI platform (backend)** | ⚠️ Optional | ✅ Acceptable if no public exposure |
| **Production chat app (frontend)** | ✅ Required | ❌ Security risk |

---

## Conclusion

**Why WAF Policy Exists Without Application Gateway:**
- Independent deployment toggles (`wafPolicy` and `applicationGateway`) allow orphaned configurations
- User likely enabled `wafPolicy: true` without realizing it requires `applicationGateway: true`
- No validation logic prevents this misconfiguration

**Is Application Gateway + WAF Required for AI Landing Zone?**
- ❌ **NO** for backend-only AI platforms (default use case)
- ✅ **YES** for public-facing AI applications (chat apps, APIs)
- ✅ **BEST PRACTICE** when using APIM as generative AI gateway

**Recommended Action:**
1. ✅ **Disable `wafPolicy: false`** in your current parameter files (fixes orphaned policy)
2. ⚠️ **Enable both together in Phase 5** when deploying public-facing applications
3. ✅ **Add validation logic** to prevent future misconfigurations (see Long-Term Fix above)

**Cost Impact:**
- Orphaned WAF Policy: $0/month (no standalone cost)
- Enabling App Gateway + WAF: ~$200-300/month (only enable if needed)

---

**References:**
- [Azure WAF Overview](https://learn.microsoft.com/en-us/azure/web-application-firewall/overview)
- [Application Gateway WAF](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/ag-overview)
- [APIM GenAI Gateway Architecture](https://github.com/Azure/apim-landing-zone-accelerator/blob/main/scenarios/workload-genai/README.md)
- [AI Landing Zone Networking Requirements](ai-landing-zone/docs/Networking.md)
