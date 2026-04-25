# Common Issues and Solutions

**Version:** 1.0  
**Last Updated:** December 4, 2025  
**Difficulty Level:** ⭐ Beginner

---

## 📚 Table of Contents

- [Deployment Issues](#deployment-issues)
- [Private Networking Issues](#private-networking-issues)
- [Authentication Issues](#authentication-issues)
- [Agent Runtime Issues](#agent-runtime-issues)
- [Performance Issues](#performance-issues)

---

## Deployment Issues

### ❌ Issue: "No AI Landing Zone resource group found"

**Symptoms:**

```
ERROR: Must provide either ai_landing_zone_resource_group for auto-discovery
or .github/ai-landing-zone-config.yml file
```

**Cause**: Workflow missing required AI Landing Zone configuration

**Solution**:

```bash
# Option 1: Provide ai_landing_zone_resource_group workflow input
# In GitHub Actions UI:
# ai_landing_zone_resource_group: rg-ai-landing-zone-prod

# Option 2: Create configuration file
cat > .github/ai-landing-zone-config.yml << EOF
ai_foundry_instance_name: cog-ai-foundry-prod
cosmos_db_account_name: cosmos-ai-agents-prod
cosmos_db_resource_group: rg-ai-landing-zone-prod
ai_search_service_name: srch-ai-agents-prod
application_insights_connection_string: InstrumentationKey=...
EOF
```

---

### ❌ Issue: "Resource already exists in resource group"

**Symptoms:**

```
ERROR: The resource 'stmyproject' already exists in resource group 'rg-myproject-dev'
```

**Cause**: Resource name collision from previous deployment

**Solution**:

```bash
# Option 1: Delete existing resource group
az group delete --name rg-myproject-dev --yes --no-wait

# Option 2: Use different project name
# Change project_name workflow input to unique value
```

---

### ❌ Issue: "Security group object ID not found"

**Symptoms:**

```
ERROR: Invalid security_group_object_id. Group not found in Microsoft Entra ID.
```

**Cause**: Incorrect Object ID or group doesn't exist

**Solution**:

```bash
# Find security group Object ID
az ad group show \
  --group "AI-Agents-Developers" \
  --query id \
  --output tsv

# Output: 12345678-1234-1234-1234-123456789abc ← Use this value
```

---

## Private Networking Issues

### ❌ Issue: "No VNet with 'pe-subnet' found in AI Landing Zone"

**Symptoms:**

```
⚠️ WARNING: No VNet with 'pe-subnet' found in AI Landing Zone
⚠️ Private endpoints will be disabled for this deployment
```

**Cause**: AI Landing Zone VNet doesn't have private endpoint subnet

**Impact**: Deployment continues with **public access enabled** (less secure)

**Solution**:

```bash
# Add private endpoint subnet to AI Landing Zone VNet
az network vnet subnet create \
  --name pe-snet \
  --resource-group rg-ai-landing-zone-prod \
  --vnet-name vnet-ailz-eastus \
  --address-prefix 10.0.3.0/24 \
  --disable-private-endpoint-network-policies true

# Re-run deployment to enable private endpoints
```

---

### ❌ Issue: "Private DNS Zone not found"

**Symptoms:**

```
⚠️ WARNING: Private DNS Zone 'privatelink.blob.core.windows.net' not found
```

**Cause**: Private DNS zones not created in subscription

**Impact**: Private endpoints deployed but DNS resolution fails (cannot access storage)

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
  --virtual-network /subscriptions/YOUR_SUBSCRIPTION/resourceGroups/rg-ai-landing-zone-prod/providers/Microsoft.Network/virtualNetworks/vnet-ailz-eastus \
  --registration-enabled false

# Repeat for other DNS zones: dfs, table, queue, file
```

---

### ❌ Issue: "Cannot access storage account from VNet"

**Symptoms:**

- DNS resolves to private IP
- Connection times out or access denied
- `curl https://stmyproject.blob.core.windows.net/` hangs

**Diagnostics**:

```bash
# Check private endpoint connection status
az network private-endpoint show \
  --name pe-stmyproject-blob \
  --resource-group rg-myproject-dev \
  --query "privateLinkServiceConnections[0].privateLinkServiceConnectionState.status" \
  --output tsv

# Expected: "Approved"
# If "Pending": Manually approve in Azure Portal
```

**Solution**:

```bash
# 1. Approve private endpoint if pending
az network private-endpoint-connection approve \
  --id /subscriptions/.../privateLinkServiceConnections/...

# 2. Check NSG rules on pe-subnet
az network nsg rule list \
  --nsg-name nsg-pe-snet \
  --resource-group rg-ai-landing-zone-prod \
  --query "[?direction=='Inbound' && access=='Deny'].{name:name, priority:priority}" \
  --output table

# Ensure no Deny rules blocking VNet traffic

# 3. Verify RBAC permissions
az role assignment list \
  --scope /subscriptions/.../storageAccounts/stmyproject \
  --assignee YOUR_USER_OBJECT_ID \
  --query "[].roleDefinitionName"

# Should include: Storage Blob Data Contributor (or Owner)
```

---

### ❌ Issue: "DNS resolves to public IP instead of private IP"

**Symptoms:**

```bash
nslookup stmyproject.blob.core.windows.net
# Output: 52.239.156.123 (Public IP, NOT private)
```

**Cause**: DNS zone virtual network link missing

**Solution**:

```bash
# 1. Verify DNS zone link exists
az network private-dns link vnet list \
  --resource-group rg-dns-zones \
  --zone-name privatelink.blob.core.windows.net \
  --query "[?contains(virtualNetwork.id, 'vnet-ailz')].name"

# 2. Create link if missing
az network private-dns link vnet create \
  --resource-group rg-dns-zones \
  --zone-name privatelink.blob.core.windows.net \
  --name vnet-ailz-link \
  --virtual-network /subscriptions/.../vnet-ailz-eastus \
  --registration-enabled false

# 3. Verify A record exists
az network private-dns record-set a list \
  --resource-group rg-dns-zones \
  --zone-name privatelink.blob.core.windows.net \
  --query "[?contains(name, 'stmyproject')].{name:name, ip:aRecords[0].ipv4Address}"
```

---

## Authentication Issues

### ❌ Issue: "DefaultAzureCredential authentication failed"

**Symptoms:**

```python
azure.core.exceptions.ClientAuthenticationError:
DefaultAzureCredential failed to retrieve a token
```

**Cause**: Not authenticated to Azure or missing permissions

**Solution**:

```bash
# 1. Login to Azure CLI
az login

# 2. Set default subscription
az account set --subscription YOUR_SUBSCRIPTION_ID

# 3. Verify authentication
az account show

# 4. Verify RBAC permissions on storage account
az role assignment list \
  --scope /subscriptions/.../storageAccounts/stmyproject \
  --assignee $(az ad signed-in-user show --query id --output tsv)
```

---

### ❌ Issue: "Managed identity cannot access storage"

**Symptoms:**

```
azure.core.exceptions.HttpResponseError:
This request is not authorized to perform this operation using this permission.
```

**Cause**: Managed identity missing RBAC role assignment

**Solution**:

```bash
# Assign Storage Blob Data Contributor to managed identity
IDENTITY_ID=$(az identity show \
  --name id-myapp \
  --resource-group rg-myproject-dev \
  --query principalId \
  --output tsv)

az role assignment create \
  --role "Storage Blob Data Contributor" \
  --assignee $IDENTITY_ID \
  --scope /subscriptions/.../storageAccounts/stmyproject
```

---

## Agent Runtime Issues

### ❌ Issue: "Agent not responding to user input"

**Symptoms:**

- Agent starts but doesn't respond
- No error messages
- Logs show no activity

**Diagnostics**:

```python
# Enable debug logging
import logging
logging.basicConfig(level=logging.DEBUG)
```

**Solution**:

```python
# Check agent initialization
from azure.ai.projects import AIProjectClient

client = AIProjectClient.from_connection_string(
    connection_string="YOUR_CONNECTION_STRING",
    credential=DefaultAzureCredential()
)

# Verify agent configuration
agent = client.agents.get_agent(agent_id="YOUR_AGENT_ID")
print(f"Agent model: {agent.model}")
print(f"Agent instructions: {agent.instructions}")
```

---

### ❌ Issue: "Function calling not working"

**Symptoms:**

- Agent doesn't invoke registered functions
- Responds with text instead of calling tools

**Cause**: Function schema not registered correctly

**Solution**:

```python
# Ensure function is properly decorated
from agents import register_function

@register_function
def get_weather(location: str) -> dict:
    """Get current weather for a location.

    Args:
        location: City name (e.g., "Seattle")

    Returns:
        Weather data including temperature and conditions
    """
    # Implementation
    pass

# Verify function schema
print(get_weather.schema)
```

---

## Performance Issues

### ❌ Issue: "Slow agent response times"

**Symptoms:**

- Agent takes >10 seconds to respond
- High latency in Application Insights

**Diagnostics**:

```bash
# Check Application Insights latency metrics
az monitor metrics list \
  --resource /subscriptions/.../components/appi-myproject \
  --metric requests/duration \
  --aggregation Average \
  --interval PT1H
```

**Solutions**:

1. **Use smaller model for simple tasks**:

   ```python
   # Instead of gpt-5.1 (expensive, high latency)
   # Use gpt-4o-mini (cheaper, lower latency)
   ```

2. **Implement caching**:

   ```python
   from functools import lru_cache

   @lru_cache(maxsize=100)
   def expensive_function(input: str) -> str:
       # Cached results for 100 unique inputs
       pass
   ```

3. **Enable parallel tool calls**:
   ```python
   agent = Agent(
       model="gpt-4o",
       parallel_tool_calls=True  # Execute multiple tools concurrently
   )
   ```

---

### ❌ Issue: "High Azure costs"

**Symptoms:**

- Monthly bill higher than expected
- Token usage exceeds budget

**Diagnostics**:

```bash
# Check cost analysis for resource group
az consumption usage list \
  --start-date 2025-12-01 \
  --end-date 2025-12-31 \
  --query "[?contains(instanceName, 'myproject')].{resource:instanceName, cost:pretaxCost}"
```

**Solutions**:

1. **Use cheaper models for non-critical tasks**:
   | Model | Cost per 1M tokens | Use Case |
   |-------|-------------------|----------|
   | gpt-5.1 | $5.00 | Production reasoning |
   | gpt-4o | $2.50 | Production conversations |
   | gpt-4o-mini | $0.15 | Dev/test, simple tasks |

2. **Implement token budgets**:

   ```python
   from agents import Agent

   agent = Agent(
       model="gpt-4o-mini",
       max_tokens=500,  # Limit response length
       temperature=0.3   # More deterministic = fewer retries
   )
   ```

3. **Monitor private endpoint costs**:
   - 5 endpoints × $6.70/month = $33.50/month baseline
   - Consider consolidating projects if cost-sensitive

---

## Getting Help

Still stuck? Here are your options:

1. **📖 Documentation**: Check [PRIVATE_NETWORKING.md](../networking/PRIVATE_NETWORKING.md) for detailed guides
2. **🔍 Search GitHub Issues**: [Search existing issues](https://github.com/contoso/ai-landing-zone/issues)
3. **💬 Community Support**: Ask in Microsoft Teams AI Landing Zone channel
4. **📧 Email Support**: ai-landing-zone-support@contoso.com
5. **🐛 Report Bug**: [Create new GitHub issue](https://github.com/contoso/ai-landing-zone/issues/new)

---

**Document Status**: ✅ Complete  
**Review Date**: December 4, 2025  
**Next Review**: March 4, 2026
