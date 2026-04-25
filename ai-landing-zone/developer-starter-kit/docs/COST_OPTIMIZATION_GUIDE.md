# AI Landing Zone Cost Optimization Guide

**Version:** 1.0  
**Last Updated:** December 3, 2025  
**Difficulty Level:** ⭐⭐ Intermediate

## Overview

This guide provides comprehensive strategies for optimizing costs when deploying Azure AI agents using the AI Landing Zone Developer Starter Kit. Learn how to estimate costs before deployment, monitor spending, and implement cost-saving measures without sacrificing performance or reliability.

**What is Cost Optimization?**  
Cost optimization means getting the maximum value from your Azure investment by eliminating waste, choosing the right resources for your workload, and scaling efficiently. It's about being cost-effective, not just cheap.

**In Simple Terms:**  
Think of cost optimization like shopping smart - buying what you need, when you need it, at the best price, rather than overbuying or paying for things you don't use.

**📚 Glossary of Terms:**

- **SKU (Stock Keeping Unit)** - The specific configuration/tier of an Azure service (e.g., Standard, Premium)
- **RU/s (Request Units per second)** - Cosmos DB's measure of throughput capacity
- **PTU (Provisioned Throughput Units)** - Reserved capacity for Azure OpenAI with predictable costs
- **PAYG (Pay-As-You-Go)** - Usage-based pricing where you pay only for what you consume
- **Autoscale** - Automatic adjustment of resources based on demand
- **Reserved Capacity** - Committing to 1-3 year usage for discounted pricing (up to 65% savings)
- **Lifecycle Management** - Automated policies for data retention and deletion

---

## Cost Estimation Before Deployment

### Using the Cost Estimation Script

Before deploying any AI agent project, estimate your monthly costs:

```powershell
# Development environment estimate
.\scripts\estimate-deployment-cost.ps1 `
    -ProjectName "customer-support-agent" `
    -Environment "dev" `
    -Location "eastus" `
    -McpServers "azure-pricing,github,markitdown" `
    -OutputFormat "table"

# Production environment estimate with all MCP servers
.\scripts\estimate-deployment-cost.ps1 `
    -ProjectName "production-agent" `
    -Environment "prod" `
    -Location "westus2" `
    -McpServers "azure-pricing,github,azure-devops,microsoft-learn-docs,markitdown,playwright,sql-server,terraform" `
    -OutputFormat "markdown"
```

**Expected Cost Ranges by Environment:**

| Environment     | Monthly Cost    | Annual Cost       | Use Case                                       |
| --------------- | --------------- | ----------------- | ---------------------------------------------- |
| **Development** | $400 - $600     | $4,800 - $7,200   | Learning, experimentation, proof-of-concept    |
| **Staging**     | $2,000 - $3,000 | $24,000 - $36,000 | Testing, QA, pre-production validation         |
| **Production**  | $4,000 - $6,000 | $48,000 - $72,000 | 24/7 operations, high availability, full scale |

**💡 Tip:** Run cost estimates with different MCP server combinations to find the optimal balance between capabilities and budget.

---

## Cost Breakdown by Resource

### 1. Azure OpenAI Service

**Pricing Models:**

**Pay-As-You-Go (PAYG):**

- **GPT-4o-mini:** $0.15 per 1M input tokens, $0.60 per 1M output tokens
- **GPT-4o:** $5.00 per 1M input tokens, $15.00 per 1M output tokens
- **GPT-5.1:** $10.00 per 1M input tokens, $30.00 per 1M output tokens
- **text-embedding-3-large:** $0.13 per 1M tokens

**Best for:** Unpredictable workloads, development, low-volume production

**Provisioned Throughput Units (PTU):**

- **Fixed monthly cost:** $13,140/month per 100 PTU (~$157,680/year)
- **Includes:** ~2.5M tokens/day processing capacity
- **Best for:** High-volume predictable workloads, 24/7 production systems

**Cost Optimization Strategies:**

✅ **Use GPT-4o-mini for development and testing** (97% cheaper than GPT-5.1)  
✅ **Reserve PTUs for production primary endpoint** (predictable costs, guaranteed capacity)  
✅ **Configure PAYG as spillover/secondary endpoint** (handles traffic bursts)  
✅ **Implement prompt caching** (reduce redundant token processing by 50-70%)  
✅ **Use global deployments** (lower cost-per-token pricing in some regions)  
✅ **Monitor token usage** with Application Insights custom metrics

**Example Multi-Endpoint Strategy:**

```python
# Primary endpoint: PTU (predictable workload)
primary_endpoint = "https://my-agent-ptu.openai.azure.com/"

# Secondary endpoint: PAYG (overflow/burst traffic)
secondary_endpoint = "https://my-agent-payg.openai.azure.com/"

# Use circuit breaker pattern
if primary_capacity_exceeded or primary_unavailable:
    use_endpoint(secondary_endpoint)
else:
    use_endpoint(primary_endpoint)
```

**Token Usage Estimation:**

```python
# Estimate tokens before API call
from tiktoken import encoding_for_model

encoder = encoding_for_model("gpt-4o")
prompt_tokens = len(encoder.encode(prompt_text))
estimated_cost = (prompt_tokens / 1_000_000) * 5.00  # $5 per 1M input tokens

print(f"Estimated cost: ${estimated_cost:.4f}")
```

---

### 2. Azure AI Search

**Pricing Tiers:**

| Tier            | Monthly Cost | Storage | Search Units | Best For                           |
| --------------- | ------------ | ------- | ------------ | ---------------------------------- |
| **Basic**       | ~$75         | 2GB     | 3            | Development, small datasets        |
| **Standard S1** | ~$250        | 25GB    | 36           | Production, moderate scale         |
| **Standard S2** | ~$1,000      | 100GB   | 72           | High-volume search, large datasets |
| **Standard S3** | ~$2,000      | 200GB   | 144          | Enterprise scale, high throughput  |

**Cost Optimization Strategies:**

✅ **Start with Basic tier for dev/test** ($75/month vs $250/month)  
✅ **Use Standard S1 for production** (best price/performance ratio)  
✅ **Enable semantic ranking only when needed** (adds ~20% to costs)  
✅ **Implement query result caching** (reduce redundant search operations)  
✅ **Schedule indexer runs during off-peak hours** (minimize resource contention)  
✅ **Delete unused indexes** (each index consumes storage and compute)

**Indexer Optimization:**

```json
{
  "schedule": {
    "interval": "PT24H",
    "startTime": "2025-12-03T02:00:00Z"
  },
  "parameters": {
    "maxFailedItems": 10,
    "batchSize": 100
  }
}
```

---

### 3. Cosmos DB

**Pricing Models:**

**Provisioned Throughput:**

- **Cost:** ~$0.008 per RU/s per hour
- **400 RU/s (minimum):** ~$233/month
- **1,000 RU/s:** ~$584/month
- **4,000 RU/s:** ~$2,336/month

**Serverless:**

- **Cost:** $0.25 per 1M RU consumed
- **Best for:** Unpredictable/sporadic workloads, development

**Autoscale:**

- **Cost:** Same as provisioned, scales between min/max
- **Best for:** Variable but predictable workloads

**Cost Optimization Strategies:**

✅ **Use serverless for dev/test** (pay only for actual usage)  
✅ **Configure autoscale for production** (scale down during off-peak, save 30-50%)  
✅ **Set appropriate partition key** (avoid hot partitions, reduce cross-partition queries)  
✅ **Implement TTL (Time to Live)** for ephemeral data (automatic cleanup, reduce storage)  
✅ **Enable analytical store only if needed** ($0.03/GB/month additional)  
✅ **Use query optimization** (reduce RU consumption by 40-70%)

**Example Autoscale Configuration:**

```bicep
resource cosmosContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-04-15' = {
  name: 'agent-conversations'
  properties: {
    options: {
      autoscaleSettings: {
        maxThroughput: 4000  // Scales 400-4000 RU/s based on load
      }
    }
    partitionKey: {
      paths: ['/conversationId']  // Choose based on access patterns
      kind: 'Hash'
    }
    defaultTtl: 2592000  // 30 days - auto-delete old conversations
  }
}
```

---

### 4. Azure Storage Account

**Pricing Tiers:**

| Tier        | Cost per GB/Month | Use Case                                                |
| ----------- | ----------------- | ------------------------------------------------------- |
| **Hot**     | ~$0.018           | Frequently accessed data (agent files, active datasets) |
| **Cool**    | ~$0.01            | Infrequently accessed (archives, backups)               |
| **Cold**    | ~$0.004           | Rarely accessed (long-term retention)                   |
| **Archive** | ~$0.002           | Cold storage (compliance, legal hold)                   |

**Cost Optimization Strategies:**

✅ **Use lifecycle management policies** (auto-transition Hot → Cool → Archive)  
✅ **Enable blob versioning sparingly** (each version consumes storage)  
✅ **Compress files before upload** (reduce storage and egress costs by 50-80%)  
✅ **Delete orphaned blobs** (agents may create temporary files)  
✅ **Use LRS for non-critical data** (GRS costs 2x more)

**Lifecycle Management Policy:**

```json
{
  "rules": [
    {
      "name": "move-to-cool-after-30-days",
      "type": "Lifecycle",
      "definition": {
        "filters": {
          "blobTypes": ["blockBlob"],
          "prefixMatch": ["agent-uploads/"]
        },
        "actions": {
          "baseBlob": {
            "tierToCool": {
              "daysAfterModificationGreaterThan": 30
            },
            "tierToArchive": {
              "daysAfterModificationGreaterThan": 90
            },
            "delete": {
              "daysAfterModificationGreaterThan": 365
            }
          }
        }
      }
    }
  ]
}
```

---

### 5. Application Insights

**Pricing:**

- **First 5GB/month:** Free
- **Beyond 5GB:** $2.30 per GB
- **Data retention:** 90 days included, $0.12/GB/month for extended retention

**Cost Optimization Strategies:**

✅ **Use sampling** (collect 10-20% of telemetry, save 80-90% on costs)  
✅ **Disable verbose logging in production** (INFO/ERROR only, not DEBUG/TRACE)  
✅ **Set daily cap** (prevent cost overruns from logging spikes)  
✅ **Archive logs to Storage Account** (Hot tier → Cool tier after 30 days)  
✅ **Use workspace-based pricing** (can be cheaper for high-volume scenarios)

**Sampling Configuration:**

```python
from opencensus.ext.azure.trace_exporter import AzureExporter
from opencensus.trace.samplers import ProbabilitySampler

# Sample 20% of traces in production
sampler = ProbabilitySampler(rate=0.2)

exporter = AzureExporter(
    connection_string=app_insights_conn_string,
    sampler=sampler
)
```

---

### 6. Container Apps (MCP Servers)

**Pricing Model (Consumption):**

- **vCPU:** $0.000012 per vCPU-second
- **Memory:** $0.000002 per GiB-second
- **Requests:** $0.40 per 1M requests

**Cost Optimization Strategies:**

✅ **Enable scale-to-zero for dev environments** (pay only when in use)  
✅ **Set min replicas to 0 for non-critical servers** (save 100% during idle periods)  
✅ **Right-size containers** (use 0.5 vCPU, 1GB RAM for most MCP servers)  
✅ **Deploy only needed MCP servers** (each server adds $10-20/month)  
✅ **Use shared Container Apps Environment** (split infrastructure costs)

**Example Scale-to-Zero Configuration:**

```bicep
resource mcpServer 'Microsoft.App/containerApps@2023-05-01' = {
  properties: {
    configuration: {
      activeRevisionsMode: 'Single'
    }
    template: {
      scale: {
        minReplicas: 0  // Scale to zero when idle
        maxReplicas: 10  // Scale out on demand
        rules: [
          {
            name: 'http-scaling'
            http: {
              metadata: {
                concurrentRequests: '100'
              }
            }
          }
        ]
      }
    }
  }
}
```

**MCP Server Cost by Tier:**

| Server Tier            | Monthly Cost (160h dev) | Monthly Cost (730h prod) | Recommendation   |
| ---------------------- | ----------------------- | ------------------------ | ---------------- |
| **Tier 1 (5 servers)** | $15-25                  | $60-100                  | Always deploy    |
| **Tier 2 (4 servers)** | $12-20                  | $48-80                   | Deploy as needed |
| **All 9 servers**      | $27-45                  | $108-180                 | Production only  |

---

## Budget Alerts and Monitoring

### Setting Up Budget Alerts

**Manual Setup via Azure Portal:**

1. Navigate to **Cost Management + Billing**
2. Select **Budgets** → **Add**
3. Configure budget:
   - **Name:** `ai-agent-monthly-budget`
   - **Amount:** Based on cost estimation ($500 for dev, $5000 for prod)
   - **Alert thresholds:** 50%, 80%, 100%, 120%
4. Add notification emails

**Automated Setup via PowerShell:**

```powershell
# Create budget alert for project resource group
$budgetParams = @{
    Name = "ai-agent-monthly-budget"
    Amount = 1000  # $1000/month
    TimeGrain = "Monthly"
    StartDate = (Get-Date).ToString("yyyy-MM-01")
    EndDate = (Get-Date).AddYears(1).ToString("yyyy-MM-01")
    ResourceGroupName = "rg-my-agent-dev"
}

New-AzConsumptionBudget @budgetParams

# Add alert at 80% threshold
$notificationParams = @{
    BudgetName = "ai-agent-monthly-budget"
    NotificationKey = "ActualCost_80Percent"
    NotificationEnabled = $true
    NotificationThreshold = 80
    ContactEmails = @("team@example.com")
}

New-AzConsumptionBudgetNotification @notificationParams
```

**Recommended Alert Thresholds:**

| Threshold | Action          | Purpose                                     |
| --------- | --------------- | ------------------------------------------- |
| **50%**   | **Monitor**     | Early warning - review spending trends      |
| **80%**   | **Investigate** | Identify cost drivers, optimize if needed   |
| **100%**  | **Alert**       | Budget exceeded - immediate review required |
| **120%**  | **Escalate**    | Cost overrun - stakeholder notification     |

---

## Resource Lifecycle Management

### Auto-Shutdown Schedules (Development Environments)

**Virtual Machines / JumpBox:**

```powershell
# Configure auto-shutdown for development JumpBox
$vmName = "jumpbox-dev"
$rgName = "rg-ai-landing-zone-dev"

# Shutdown at 7 PM EST daily
$shutdownTime = "19:00"
$timeZone = "Eastern Standard Time"

Set-AzVMAutoShutdown `
    -ResourceGroupName $rgName `
    -VMName $vmName `
    -Time $shutdownTime `
    -TimeZone $timeZone `
    -NotificationWebhookUrl "https://hooks.slack.com/services/..." `
    -NotificationEmail "admin@example.com"
```

**Container Apps (MCP Servers):**

```bicep
// Scale to zero during off-hours (11 PM - 6 AM)
resource mcpServerDev 'Microsoft.App/containerApps@2023-05-01' = {
  properties: {
    template: {
      scale: {
        minReplicas: 0  // Allow scale-to-zero
        maxReplicas: 5
        rules: [
          {
            name: 'business-hours-scaling'
            custom: {
              type: 'cron'
              metadata: {
                timezone: 'America/New_York'
                start: '0 6 * * 1-5'  // 6 AM Mon-Fri
                end: '0 23 * * 1-5'   // 11 PM Mon-Fri
                desiredReplicas: '1'
              }
            }
          }
        ]
      }
    }
  }
}
```

---

## Reserved Capacity and Savings Plans

### When to Use Reserved Capacity

**Cosmos DB Reserved Capacity:**

- **Commitment:** 1 or 3 years
- **Discount:** Up to 65% savings
- **Best for:** Production workloads with predictable RU/s requirements
- **Minimum:** 100 RU/s reservation

**Example Savings:**

| Scenario       | Pay-As-You-Go | 1-Year Reserved | 3-Year Reserved | Annual Savings     |
| -------------- | ------------- | --------------- | --------------- | ------------------ |
| **1,000 RU/s** | $7,008/year   | $4,555/year     | $3,504/year     | $3,504/year (50%)  |
| **4,000 RU/s** | $28,032/year  | $18,221/year    | $14,016/year    | $14,016/year (50%) |

**Azure Savings Plans:**

- **Compute Savings Plan:** Up to 20% discount on Container Apps, VMs
- **Commitment:** $1/hour, $5/hour, $10/hour (adjust based on usage)
- **Flexibility:** Applies across regions and resource types

---

## Cost Monitoring and Optimization Tools

### 1. Azure Cost Management + Billing

**Key Features:**

- Real-time cost tracking and forecasting
- Cost analysis by resource, tag, or service
- Anomaly detection for unexpected spending
- Custom dashboards and reports

**Access:** Azure Portal → Cost Management + Billing → Cost Analysis

**Example Queries:**

```kql
// Daily cost breakdown by resource type
AzureConsumption
| where TimeGenerated >= ago(30d)
| summarize TotalCost = sum(Cost) by ResourceType, bin(TimeGenerated, 1d)
| order by TimeGenerated desc, TotalCost desc

// Top 10 most expensive resources
AzureConsumption
| where TimeGenerated >= ago(7d)
| summarize TotalCost = sum(Cost) by ResourceId
| top 10 by TotalCost desc
```

### 2. Application Insights Cost Analysis

**Query Token Usage Costs:**

```kql
// OpenAI token usage and cost tracking
customMetrics
| where name == "openai_tokens"
| extend model = tostring(customDimensions.model)
| extend tokenType = tostring(customDimensions.token_type)  // input/output
| summarize TotalTokens = sum(value) by model, tokenType, bin(timestamp, 1h)
| extend EstimatedCost = case(
    model == "gpt-4o" and tokenType == "input", TotalTokens * 0.000005,
    model == "gpt-4o" and tokenType == "output", TotalTokens * 0.000015,
    model == "gpt-4o-mini" and tokenType == "input", TotalTokens * 0.00000015,
    model == "gpt-4o-mini" and tokenType == "output", TotalTokens * 0.0000006,
    0.0
  )
| summarize TotalCost = sum(EstimatedCost) by model, bin(timestamp, 1d)
```

### 3. Azure Advisor Cost Recommendations

**Access:** Azure Portal → Advisor → Cost

**Common Recommendations:**

- Right-size underutilized resources
- Delete unattached disks
- Reserve capacity for predictable workloads
- Enable autoscale for variable workloads
- Remove idle resources

---

## Quick Wins - Immediate Cost Savings

### ✅ 1. Development Environments: $300-500/month savings

- Use GPT-4o-mini instead of GPT-4o (97% cheaper)
- Enable Container Apps scale-to-zero ($20-40/month saved)
- Use Cosmos DB serverless ($150-200/month saved)
- Configure auto-shutdown for JumpBox ($50-100/month saved)

### ✅ 2. Storage Optimization: $100-200/month savings

- Implement lifecycle policies (Hot → Cool after 30 days)
- Enable compression for uploaded files
- Delete orphaned blobs and old versions
- Use LRS instead of GRS for non-critical data

### ✅ 3. Logging and Monitoring: $50-100/month savings

- Enable Application Insights sampling (20%)
- Set daily cap at 10GB ($23/day maximum)
- Disable verbose logging in production
- Archive logs to Cool storage after 30 days

### ✅ 4. MCP Server Optimization: $30-60/month savings

- Deploy only needed MCP servers (5 instead of 9)
- Enable scale-to-zero for all dev/staging servers
- Right-size containers (0.5 vCPU vs 1 vCPU)

**Total Quick Wins: $480-860/month (~$5,760-$10,320/year)**

---

## Cost Optimization Checklist

### Pre-Deployment

- [ ] Run `estimate-deployment-cost.ps1` to forecast monthly costs
- [ ] Choose appropriate environment tier (dev/staging/prod)
- [ ] Select only required MCP servers
- [ ] Verify region pricing (some regions cost 10-20% more)
- [ ] Configure budget alerts with email notifications

### Post-Deployment (Week 1)

- [ ] Review actual vs estimated costs in Cost Management
- [ ] Enable Application Insights sampling if data ingestion > 5GB
- [ ] Configure lifecycle policies for Storage Account
- [ ] Set Cosmos DB autoscale max based on actual usage
- [ ] Enable scale-to-zero for dev Container Apps

### Monthly Maintenance

- [ ] Review Azure Advisor cost recommendations
- [ ] Analyze token usage patterns and optimize prompts
- [ ] Identify and delete unused resources (orphaned disks, snapshots)
- [ ] Review budget alert thresholds and adjust if needed
- [ ] Check for reserved capacity opportunities (3-month trend)

### Quarterly Review

- [ ] Evaluate environment tier appropriateness (dev → staging → prod)
- [ ] Review MCP server usage and disable unused servers
- [ ] Analyze reserved capacity vs PAYG cost comparison
- [ ] Optimize Cosmos DB partition keys and indexes
- [ ] Archive old logs and data to Cold/Archive storage

---

## Cost Scenario Examples

### Scenario 1: Small Development Team (2-5 developers)

**Requirements:**

- Development environment only
- 8 hours/day, 5 days/week (~160 hours/month)
- Low token usage (~100K tokens/month)
- 3 MCP servers (azure-pricing, github, markitdown)

**Estimated Monthly Cost: $400-500**

**Optimization Strategy:**

- Use GPT-4o-mini ($0.09/month for tokens)
- Cosmos DB serverless ($10-20/month)
- Container Apps scale-to-zero ($15-25/month)
- Storage Hot tier with lifecycle policies ($10-15/month)

**ROI:** Enables rapid prototyping and testing at minimal cost

---

### Scenario 2: Staging Environment for QA

**Requirements:**

- Near-production configuration
- 12 hours/day, 7 days/week (~500 hours/month)
- Moderate token usage (~1M tokens/month)
- 6 MCP servers (Tier 1 + MarkItDown, Playwright)

**Estimated Monthly Cost: $2,000-3,000**

**Optimization Strategy:**

- Mix GPT-4o-mini (80%) and GPT-4o (20%) for testing
- Cosmos DB autoscale (400-2000 RU/s)
- Container Apps min replicas = 0, max = 3
- AI Search Basic tier ($75/month)

**ROI:** Catch production issues early, prevent costly production failures

---

### Scenario 3: Production 24/7 Agent

**Requirements:**

- High availability, 24/7 operations
- 1000 concurrent users
- High token usage (~10M tokens/month)
- All 9 MCP servers deployed

**Estimated Monthly Cost: $4,000-6,000**

**Optimization Strategy:**

- PTU primary endpoint + PAYG secondary ($3,000/month)
- Cosmos DB autoscale (2000-8000 RU/s) ($1,500/month)
- AI Search Standard S1 ($250/month)
- Container Apps min replicas = 1 per server ($180/month)
- Reserved capacity for Cosmos DB (save $750/month)

**ROI:** Predictable costs, guaranteed capacity, high reliability

---

## Troubleshooting Cost Overruns

### Problem: Unexpectedly High Azure OpenAI Costs

**Symptoms:** Token usage 10x higher than expected

**Root Causes:**

- Inefficient prompts (too verbose, repetitive)
- Missing conversation history limits (unbounded context)
- Retry loops without exponential backoff
- Debug logging including full responses

**Solutions:**

1. Implement prompt templates with token budgets
2. Truncate conversation history (keep last 10 messages)
3. Add circuit breakers and retry limits
4. Use Application Insights to identify high-cost operations

---

### Problem: Cosmos DB Costs Exceeding Budget

**Symptoms:** RU/s usage consistently at maximum, high costs

**Root Causes:**

- Inefficient queries (cross-partition, no indexing)
- Hot partition key (all data in one partition)
- Unnecessary indexing of all properties
- No TTL configured (data never deleted)

**Solutions:**

1. Optimize queries with `EXPLAIN` plan analysis
2. Choose partition key based on access patterns
3. Customize indexing policy (exclude unused properties)
4. Implement TTL for ephemeral data (30-90 days)

---

### Problem: Storage Costs Growing Unexpectedly

**Symptoms:** Storage costs increasing by 20-30% monthly

**Root Causes:**

- No lifecycle management (data stays in Hot tier)
- Blob versioning enabled (every change = new version)
- Orphaned blobs from failed operations
- Uncompressed files

**Solutions:**

1. Enable lifecycle policies (Hot → Cool → Archive)
2. Disable blob versioning unless required for compliance
3. Schedule cleanup jobs to delete orphaned blobs
4. Compress files before upload (gzip, deflate)

---

## Next Steps

- **[Cost Estimation Script](../scripts/estimate-deployment-cost.ps1)** - Run pre-deployment cost estimates
- **[Deployment Workflows](../../.github/workflows/)** - Automated deployments with cost validation
- **[Architecture Guide](../../docs/EXECUTIVE_SUMMARY.md)** - Understand resource dependencies
- **[MCP Servers Reference](MCP_SERVERS_REFERENCE.md)** - Optimize MCP server selection

---

## Resources

- **Azure Pricing Calculator:** https://azure.microsoft.com/pricing/calculator/
- **Azure Cost Management:** https://learn.microsoft.com/azure/cost-management-billing/
- **Azure OpenAI Pricing:** https://azure.microsoft.com/pricing/details/cognitive-services/openai-service/
- **Cosmos DB Reserved Capacity:** https://learn.microsoft.com/azure/cosmos-db/reserved-capacity
- **Azure Advisor:** https://learn.microsoft.com/azure/advisor/
