# MCP Cost Analysis and Optimization Guide

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Reading Time:** 25-30 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

- **Azure Container Apps (ACA):** Serverless container hosting platform that automatically scales based on demand
- **Replica:** A running instance of your container app; more replicas = higher availability but higher cost
- **vCPU:** Virtual CPU unit; 1 vCPU = 1 physical CPU core or hyperthread
- **Consumption Plan:** Pay-per-use pricing model where you only pay for resources while containers are running
- **Dedicated Plan:** Reserved capacity pricing with predictable costs and guaranteed resources
- **Application Insights:** Azure monitoring service that collects telemetry, logs, and performance metrics
- **Ingress:** Incoming network traffic to your MCP servers; HTTP requests from agents

---

## Table of Contents

1. [Overview](#overview)
2. [Azure Container Apps Pricing Model](#azure-container-apps-pricing-model)
3. [Per-Server Cost Breakdown](#per-server-cost-breakdown)
4. [Cost Calculators by Usage Scenario](#cost-calculators-by-usage-scenario)
5. [Azure Services Cost Breakdown](#azure-services-cost-breakdown)
6. [Cost Optimization Strategies](#cost-optimization-strategies)
7. [Total Cost of Ownership (TCO)](#total-cost-of-ownership-tco)
8. [Cost Monitoring and Alerts](#cost-monitoring-and-alerts)
9. [Cost Comparison: Deployment Models](#cost-comparison-deployment-models)

---

## Overview

This guide provides comprehensive cost analysis for deploying and operating MCP (Model Context Protocol) servers on Azure Container Apps. Understanding costs is critical for:

- **Budget Planning:** Accurate monthly cost projections for dev/staging/prod environments
- **Resource Optimization:** Right-sizing CPU, memory, and replica configurations
- **Cost Control:** Implementing auto-scaling and idle shutdown strategies
- **TCO Analysis:** Comparing serverless vs dedicated hosting models

**In Simple Terms:** Think of MCP server costs like a utility bill - you pay for compute resources (CPU + memory), network traffic, storage, and monitoring. This guide helps you understand what drives costs and how to minimize them without sacrificing performance.

---

## Azure Container Apps Pricing Model

Azure Container Apps uses a **consumption-based pricing model** with three cost components:

### 1. **Compute Costs (CPU + Memory)**

**Pricing Structure:**

- **vCPU:** $0.000024 per vCPU-second ($62.21/vCPU/month)
- **Memory:** $0.000002667 per GB-second ($6.90/GB/month)

**Billing Granularity:**

- Charged per second while containers are running
- Minimum charge: 1 vCPU + 2 GB memory per replica
- Billed when container is starting, running, or stopping

**Example Calculation (1 vCPU, 2 GB, 24/7 operation):**

```
Monthly vCPU Cost:  $0.000024 × 1 vCPU × 2,592,000 seconds = $62.21
Monthly Memory Cost: $0.000002667 × 2 GB × 2,592,000 seconds = $13.81
Total per Replica:   $76.02/month
```

### 2. **Request Costs (Ingress)**

**Pricing Structure:**

- **First 2 million requests/month:** FREE
- **Additional requests:** $0.40 per million requests

**What Counts as a Request:**

- Each HTTP call to `/health`, `/mcp/tools/list`, `/mcp/tools/call`
- Health probe checks (every 10 seconds by default)
- Load balancer health checks

**Example Calculation (10,000 agent requests/day):**

```
Monthly Requests:    10,000 × 30 = 300,000 requests
Within Free Tier:    Yes (< 2 million)
Request Cost:        $0.00
```

### 3. **Data Transfer Costs**

**Pricing Structure:**

- **Inbound (Ingress):** FREE
- **Outbound (Egress):**
  - First 100 GB/month: FREE
  - Next 10 TB: $0.087/GB
  - Over 10 TB: Volume discounts available

**Example Calculation (5 GB outbound/day):**

```
Monthly Outbound:    5 GB × 30 = 150 GB
Within Free Tier:    100 GB
Billable:            50 GB × $0.087 = $4.35/month
```

---

## Per-Server Cost Breakdown

### MCP Tier 1 Servers (High Priority - 5 Servers)

#### 1. **Azure Pricing MCP**

**Resource Requirements:**

- CPU: 0.5 vCPU
- Memory: 1 GB
- Typical Replica Count: 1-2 (dev), 2-3 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
vCPU Cost:    $0.000024 × 0.5 × 2,592,000 = $31.10
Memory Cost:  $0.000002667 × 1 × 2,592,000 = $6.91
Total:        $38.01/month per replica

Dev Environment (1 replica):     $38.01
Prod Environment (2 replicas):   $76.02
```

**Usage Characteristics:**

- Low traffic (pricing lookups on demand)
- Minimal data transfer (<1 GB/month)
- Can scale to zero during idle periods

#### 2. **GitHub MCP**

**Resource Requirements:**

- CPU: 0.5 vCPU
- Memory: 1 GB
- Typical Replica Count: 1-2 (dev), 2-4 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
vCPU Cost:    $31.10
Memory Cost:  $6.91
Total:        $38.01/month per replica

Dev Environment (1 replica):     $38.01
Prod Environment (3 replicas):   $114.03
```

**Usage Characteristics:**

- Moderate traffic (PR reviews, code searches)
- Low data transfer (JSON responses, typically <10 KB)
- Bursty workload (spikes during deployment hours)

#### 3. **Azure DevOps MCP**

**Resource Requirements:**

- CPU: 0.5 vCPU
- Memory: 1 GB
- Typical Replica Count: 1 (dev), 2-3 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
Total: $38.01/month per replica

Dev Environment (1 replica):     $38.01
Prod Environment (2 replicas):   $76.02
```

**Usage Characteristics:**

- Low-moderate traffic (work item queries, pipeline status)
- Minimal data transfer
- Predictable load patterns

#### 4. **Microsoft Learn Docs MCP**

**Resource Requirements:**

- CPU: 0.5 vCPU
- Memory: 1 GB
- Typical Replica Count: 1 (dev), 2-3 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
Total: $38.01/month per replica

Dev Environment (1 replica):     $38.01
Prod Environment (2 replicas):   $76.02
```

**Usage Characteristics:**

- Moderate traffic (documentation searches)
- Low data transfer (text-heavy responses, <50 KB)
- Cache-friendly (documentation changes infrequently)

#### 5. **Azure MCP**

**Resource Requirements:**

- CPU: 1 vCPU
- Memory: 2 GB (higher due to Azure SDK overhead)
- Typical Replica Count: 1-2 (dev), 2-4 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
vCPU Cost:    $0.000024 × 1 × 2,592,000 = $62.21
Memory Cost:  $0.000002667 × 2 × 2,592,000 = $13.81
Total:        $76.02/month per replica

Dev Environment (1 replica):     $76.02
Prod Environment (3 replicas):   $228.06
```

**Usage Characteristics:**

- High traffic (resource management operations)
- Moderate data transfer (Azure resource listings, ~100-500 KB)
- Critical path (agent decisions depend on Azure state)

---

### MCP Tier 2 Servers (Medium Priority - 4 Servers)

#### 6. **MarkItDown MCP**

**Resource Requirements:**

- CPU: 1 vCPU
- Memory: 2 GB (document processing memory overhead)
- Typical Replica Count: 1 (dev), 2-3 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
Total: $76.02/month per replica

Dev Environment (1 replica):     $76.02
Prod Environment (2 replicas):   $152.04
```

**Usage Characteristics:**

- Low-moderate traffic (document conversions on demand)
- High data transfer potential (PDF/DOCX uploads, ~1-5 MB per request)
- CPU-intensive during conversion (2-5 seconds per document)

**Cost Optimization Notes:**

- Scale to zero when idle (document conversion is infrequent)
- Use Azure Blob Storage for large document input (cheaper than HTTP upload)
- Cache converted Markdown to avoid repeat conversions

#### 7. **Playwright MCP**

**Resource Requirements:**

- CPU: 2 vCPU (browser rendering requires significant CPU)
- Memory: 4 GB (Chromium/Firefox memory footprint)
- Typical Replica Count: 1-2 (dev), 2-4 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
vCPU Cost:    $0.000024 × 2 × 2,592,000 = $124.42
Memory Cost:  $0.000002667 × 4 × 2,592,000 = $27.62
Total:        $152.04/month per replica

Dev Environment (1 replica):     $152.04
Prod Environment (3 replicas):   $456.12
```

**Usage Characteristics:**

- Moderate traffic (web scraping, screenshot capture)
- High data transfer (screenshots can be 100-500 KB, HTML content 50-200 KB)
- Resource-intensive (browser instances consume CPU + memory)

**Cost Optimization Notes:**

- **Highest cost MCP server** - optimize aggressively
- Scale to zero when idle (web automation is typically on-demand)
- Limit concurrent browser instances (MAX_CONCURRENT_OPERATIONS=3)
- Use headless mode (default, saves ~20% memory vs headed mode)
- Implement aggressive rate limiting (MAX_REQUESTS_PER_MINUTE=100)

#### 8. **SQL Server MCP**

**Resource Requirements:**

- CPU: 0.5 vCPU
- Memory: 1 GB
- Typical Replica Count: 1 (dev), 2-3 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
Total: $38.01/month per replica

Dev Environment (1 replica):     $38.01
Prod Environment (2 replicas):   $76.02
```

**Usage Characteristics:**

- Low-moderate traffic (database queries for schema inspection)
- Low data transfer (query results limited to 1000 rows)
- Fast response times (200-500ms typical)

**Additional Azure SQL Database Costs (if used):**

- Basic Tier (5 DTUs): $4.99/month
- Standard S0 (10 DTUs): $15/month
- Standard S1 (20 DTUs): $30/month

**Cost Optimization Notes:**

- Read-only queries minimize database load
- Connection pooling reduces database resource usage
- Use Azure SQL serverless for dev/test (auto-pause when idle)

#### 9. **Terraform MCP**

**Resource Requirements:**

- CPU: 1 vCPU
- Memory: 2 GB (Terraform state processing)
- Typical Replica Count: 1 (dev), 2-3 (prod)

**Monthly Cost (Single Replica, 24/7):**

```
Total: $76.02/month per replica

Dev Environment (1 replica):     $76.02
Prod Environment (2 replicas):   $152.04
```

**Usage Characteristics:**

- Low traffic (IaC validation and planning on demand)
- Low data transfer (Terraform plan JSON, typically 10-100 KB)
- CPU-intensive during plan operations (30-120 seconds)

**Cost Optimization Notes:**

- Scale to zero when idle (IaC operations are infrequent)
- No cloud credentials needed (plan-only mode, no actual deployment)
- Temporary workspace cleanup prevents storage bloat

---

## Cost Calculators by Usage Scenario

### Scenario 1: Light Usage (Dev/Test Environment)

**Assumptions:**

- 100 agent requests per day across all MCP servers
- 8 hours/day operation (scale to zero overnight)
- Single replica per server
- Minimal data transfer (<10 GB/month total)

**Monthly Costs:**

| MCP Server           | vCPU | Memory | Hours/Month | Cost/Month |
| -------------------- | ---- | ------ | ----------- | ---------- |
| Azure Pricing MCP    | 0.5  | 1 GB   | 240         | $11.40     |
| GitHub MCP           | 0.5  | 1 GB   | 240         | $11.40     |
| Azure DevOps MCP     | 0.5  | 1 GB   | 240         | $11.40     |
| Microsoft Learn Docs | 0.5  | 1 GB   | 240         | $11.40     |
| Azure MCP            | 1.0  | 2 GB   | 240         | $22.81     |
| MarkItDown MCP       | 1.0  | 2 GB   | 240         | $22.81     |
| Playwright MCP       | 2.0  | 4 GB   | 240         | $45.61     |
| SQL Server MCP       | 0.5  | 1 GB   | 240         | $11.40     |
| Terraform MCP        | 1.0  | 2 GB   | 240         | $22.81     |

**Subtotal (Compute):** $171.04/month  
**Request Costs:** $0 (within 2M free tier)  
**Data Transfer:** $0 (within 100 GB free tier)  
**Application Insights:** $5/month (5 GB ingestion)  
**Key Vault:** $0.03/month (9 secrets)

**Total Monthly Cost (Light Usage):** **$176.07**

---

### Scenario 2: Medium Usage (Production Environment)

**Assumptions:**

- 1,000 agent requests per day across all MCP servers
- 16 hours/day operation (scale to zero overnight)
- 2 replicas per server (high availability)
- Moderate data transfer (50 GB/month total)

**Monthly Costs:**

| MCP Server           | vCPU | Memory | Hours/Month | Replicas | Cost/Month |
| -------------------- | ---- | ------ | ----------- | -------- | ---------- |
| Azure Pricing MCP    | 0.5  | 1 GB   | 480         | 2        | $45.61     |
| GitHub MCP           | 0.5  | 1 GB   | 480         | 2        | $45.61     |
| Azure DevOps MCP     | 0.5  | 1 GB   | 480         | 2        | $45.61     |
| Microsoft Learn Docs | 0.5  | 1 GB   | 480         | 2        | $45.61     |
| Azure MCP            | 1.0  | 2 GB   | 480         | 2        | $91.22     |
| MarkItDown MCP       | 1.0  | 2 GB   | 480         | 2        | $91.22     |
| Playwright MCP       | 2.0  | 4 GB   | 480         | 2        | $182.45    |
| SQL Server MCP       | 0.5  | 1 GB   | 480         | 2        | $45.61     |
| Terraform MCP        | 1.0  | 2 GB   | 480         | 2        | $91.22     |

**Subtotal (Compute):** $684.16/month  
**Request Costs:** $0 (30,000 monthly requests << 2M free tier)  
**Data Transfer:** $0 (50 GB within 100 GB free tier)  
**Application Insights:** $25/month (25 GB ingestion)  
**Key Vault:** $0.03/month (9 secrets)

**Total Monthly Cost (Medium Usage):** **$709.19**

---

### Scenario 3: Heavy Usage (Enterprise Production)

**Assumptions:**

- 10,000 agent requests per day across all MCP servers
- 24/7 operation (always-on for critical workloads)
- 3-4 replicas per server (high availability + performance)
- High data transfer (200 GB/month total)

**Monthly Costs:**

| MCP Server           | vCPU | Memory | Hours/Month | Replicas | Cost/Month |
| -------------------- | ---- | ------ | ----------- | -------- | ---------- |
| Azure Pricing MCP    | 0.5  | 1 GB   | 720         | 3        | $82.12     |
| GitHub MCP           | 0.5  | 1 GB   | 720         | 3        | $82.12     |
| Azure DevOps MCP     | 0.5  | 1 GB   | 720         | 2        | $54.75     |
| Microsoft Learn Docs | 0.5  | 1 GB   | 720         | 2        | $54.75     |
| Azure MCP            | 1.0  | 2 GB   | 720         | 4        | $273.66    |
| MarkItDown MCP       | 1.0  | 2 GB   | 720         | 3        | $205.25    |
| Playwright MCP       | 2.0  | 4 GB   | 720         | 4        | $547.32    |
| SQL Server MCP       | 0.5  | 1 GB   | 720         | 3        | $82.12     |
| Terraform MCP        | 1.0  | 2 GB   | 720         | 3        | $205.25    |

**Subtotal (Compute):** $1,587.34/month  
**Request Costs:** $0 (300,000 monthly requests << 2M free tier)  
**Data Transfer:** $8.70 (100 GB outbound over free tier)  
**Application Insights:** $150/month (150 GB ingestion)  
**Key Vault:** $0.03/month (9 secrets)  
**Azure SQL Database (S1):** $30/month (if using SQL Server MCP)

**Total Monthly Cost (Heavy Usage):** **$1,776.07**

---

## Azure Services Cost Breakdown

### Application Insights

**Pricing Model:**

- **First 5 GB/month:** FREE
- **Additional data:** $2.30/GB

**Data Ingestion Estimates:**

| Usage Scenario | Daily Ingestion | Monthly Ingestion | Monthly Cost |
| -------------- | --------------- | ----------------- | ------------ |
| Light (Dev)    | 150 MB          | 4.5 GB            | $0 (free)    |
| Medium (Prod)  | 800 MB          | 24 GB             | $43.70       |
| Heavy (Prod)   | 5 GB            | 150 GB            | $333.50      |

**What Generates Telemetry:**

- MCP tool invocations (structured events via `log_mcp_event()`)
- HTTP requests (automatic collection)
- Exceptions and errors
- Custom metrics (rate limiting, circuit breaker trips)

**Cost Optimization:**

- Use sampling (50% sampling = 50% cost reduction)
- Filter noisy telemetry (health check requests)
- Set daily cap (e.g., 10 GB/day = max $230/month)
- Archive old data to Azure Storage (much cheaper long-term retention)

---

### Azure Key Vault

**Pricing Model:**

- **Standard Tier:** $0.03 per 10,000 operations
- **Premium Tier (HSM-backed):** $1.00/month per key + $0.03 per 10,000 operations

**Cost Estimate (Standard Tier):**

| Operation Type    | Monthly Volume | Monthly Cost |
| ----------------- | -------------- | ------------ |
| Secret Operations | 10,000         | $0.03        |
| Key Operations    | 0              | $0           |
| Certificate Ops   | 0              | $0           |
| **Total**         | **10,000**     | **$0.03**    |

**Usage Pattern:**

- MCP servers read secrets at startup (once per container lifecycle)
- Managed identity authentication (no stored credentials)
- Minimal operations (9 secrets × 100 container starts/month = 900 operations)

**Cost Optimization:**

- Use Standard tier (Premium HSM not needed for PATs)
- Cache secrets in memory (avoid repeated Key Vault reads)
- Group related secrets (reduce number of operations)

---

### Azure Virtual Network

**Pricing Model:**

- **Virtual Network:** FREE
- **Private Endpoints:** $0.01/hour ($7.30/month each)
- **Private Link Service:** $0.01/hour + $0.01 per GB processed

**Cost Estimate (if using Private Endpoints):**

| Component                 | Quantity | Monthly Cost |
| ------------------------- | -------- | ------------ |
| Private Endpoints         | 2        | $14.60       |
| Data Processed (inbound)  | 100 GB   | $1.00        |
| Data Processed (outbound) | 50 GB    | $0.50        |
| **Total**                 |          | **$16.10**   |

**When to Use Private Endpoints:**

- Connecting to Azure SQL Database (security requirement)
- Connecting to Azure Storage (private data access)
- Connecting to Azure Key Vault (enhanced security)

**Cost Optimization:**

- Consolidate private endpoints (shared endpoint for multiple services)
- Evaluate necessity (public endpoints with authentication may suffice for MCP servers)

---

## Cost Optimization Strategies

### 1. **Auto-Scaling Configuration**

**Strategy:** Scale replicas based on demand to minimize idle resource costs.

**Implementation:**

```yaml
scale:
  minReplicas: 0 # Scale to zero when idle (saves 100% cost during idle periods)
  maxReplicas: 5 # Limit maximum cost exposure
  rules:
    - name: http-rule
      http:
        metadata:
          concurrentRequests: "10" # Scale out when >10 concurrent requests
```

**Cost Impact:**

- **Dev/Test:** Save 50-70% by scaling to zero overnight (8-hour idle = $12.67 saved per $38.01 server)
- **Production:** Save 20-30% by right-sizing replicas (reduce from 4 → 3 replicas during low-traffic hours)

**Best Practices:**

- Use `minReplicas: 0` for infrequent MCP servers (Terraform, MarkItDown)
- Use `minReplicas: 1` for critical MCP servers (Azure, GitHub)
- Set `maxReplicas` to prevent cost surprises (e.g., traffic spike = unexpected 20 replicas)

---

### 2. **Right-Sizing Resources**

**Strategy:** Match CPU and memory to actual workload requirements.

**Current Allocations vs Recommended:**

| MCP Server        | Current | Actual Usage | Recommended | Savings |
| ----------------- | ------- | ------------ | ----------- | ------- |
| Azure Pricing MCP | 0.5/1GB | 0.3/0.6GB    | 0.5/1GB     | $0      |
| GitHub MCP        | 0.5/1GB | 0.4/0.8GB    | 0.5/1GB     | $0      |
| Playwright MCP    | 2.0/4GB | 1.5/3GB      | 1.5/3GB     | $28.51  |
| SQL Server MCP    | 0.5/1GB | 0.2/0.5GB    | 0.25/0.5GB  | $15.55  |

**How to Right-Size:**

1. Monitor actual CPU/memory usage in Application Insights (7-day average)
2. Reduce allocation if usage consistently <50% of allocated
3. Test under peak load to ensure no performance degradation
4. Gradually reduce in 25% increments (e.g., 2.0 vCPU → 1.5 vCPU → 1.25 vCPU)

**Cost Impact:**

- Playwright MCP: 2.0 vCPU → 1.5 vCPU saves $28.51/month per replica
- SQL Server MCP: 0.5 vCPU → 0.25 vCPU saves $15.55/month per replica

---

### 3. **Idle Shutdown Automation**

**Strategy:** Automatically stop MCP servers during predictable idle periods.

**Implementation (Azure Logic App or Azure Automation):**

```powershell
# Stop all MCP servers at 6 PM (end of business day)
az containerapp update --name mcp-playwright-prod --resource-group rg-mcp-prod --min-replicas 0

# Start all MCP servers at 8 AM (start of business day)
az containerapp update --name mcp-playwright-prod --resource-group rg-mcp-prod --min-replicas 2
```

**Cost Impact:**

- **Dev/Test:** Save 66% by running 8 hours/day instead of 24/7 (16 idle hours = $25.34 saved per $38.01 server)
- **Production (Non-Critical):** Save 33% by running 16 hours/day (8 idle hours = $12.67 saved)

**Best Practices:**

- Apply to dev/test environments (predictable usage patterns)
- Use for non-critical Tier 2 servers (MarkItDown, Terraform)
- Avoid for critical Tier 1 servers (Azure, GitHub need 24/7 availability)

---

### 4. **Request Optimization**

**Strategy:** Reduce unnecessary HTTP requests to MCP servers.

**Optimization Techniques:**

**A. Agent-Side Caching:**

```python
# Cache MCP responses for 5 minutes
from functools import lru_cache
import time

@lru_cache(maxsize=128)
def cached_mcp_call(server, tool, params_hash):
    return mcp_client.call_tool(server, tool, params)

# Usage
response = cached_mcp_call("azure-pricing", "get_pricing", hash(params))
```

**B. Batch Operations:**

```python
# Bad: 10 separate MCP calls = 10 requests
for resource in resources:
    pricing = mcp_call("azure-pricing", "get_pricing", {"resource": resource})

# Good: 1 batched MCP call = 1 request
pricing = mcp_call("azure-pricing", "get_pricing_batch", {"resources": resources})
```

**C. Reduce Health Check Frequency:**

```yaml
# Increase health probe interval from 10s to 30s
probes:
  - type: liveness
    httpGet:
      path: /health
      port: 8080
    periodSeconds: 30 # Down from default 10
```

**Cost Impact:**

- Caching: Reduce request volume by 30-50% (saves on compute + network)
- Batching: Reduce request count by 80-90% for bulk operations
- Health check optimization: Reduce request volume by 66% (10s → 30s interval)

---

### 5. **Data Transfer Optimization**

**Strategy:** Minimize outbound data transfer costs.

**Optimization Techniques:**

**A. Response Compression:**

```python
from flask import Flask
from flask_compress import Compress

app = Flask(__name__)
Compress(app)  # Automatically compress responses >500 bytes

# Result: 70-90% size reduction for JSON/text responses
```

**B. Pagination for Large Datasets:**

```python
# Bad: Return entire dataset (500 KB response)
@app.route('/mcp/tools/call', methods=['POST'])
def call_tool():
    results = database.query("SELECT * FROM large_table")
    return jsonify(results)

# Good: Paginate results (50 KB response per page)
@app.route('/mcp/tools/call', methods=['POST'])
def call_tool():
    page = request.json.get('page', 1)
    page_size = request.json.get('page_size', 100)
    results = database.query(f"SELECT * FROM large_table LIMIT {page_size} OFFSET {(page-1)*page_size}")
    return jsonify(results)
```

**C. Optimize Screenshot Sizes (Playwright MCP):**

```python
# Bad: Full-quality screenshot (500 KB)
screenshot = page.screenshot(full_page=True)

# Good: Compressed screenshot (100 KB, 80% savings)
screenshot = page.screenshot(full_page=True, quality=60, type='jpeg')
```

**Cost Impact:**

- Compression: Save 70% on data transfer (150 GB → 45 GB = $9.14 saved)
- Pagination: Save 80% on data transfer for large queries
- Screenshot optimization: Save 80% on Playwright data transfer

---

### 6. **Application Insights Optimization**

**Strategy:** Reduce telemetry ingestion costs without losing critical insights.

**Optimization Techniques:**

**A. Telemetry Sampling:**

```python
from opencensus.ext.azure.trace_exporter import AzureExporter
from opencensus.trace.samplers import ProbabilitySampler

# Sample 50% of telemetry (50% cost reduction)
exporter = AzureExporter(
    connection_string=app_insights_conn_str,
    sampler=ProbabilitySampler(0.5)  # 50% sampling rate
)
```

**B. Filter Noisy Telemetry:**

```python
from opencensus.ext.azure.trace_exporter import AzureExporter
from opencensus.trace.span import SpanKind

# Exclude health check requests from telemetry
def should_sample(span):
    if span.attributes.get('http.url', '').endswith('/health'):
        return False  # Don't send health check telemetry
    return True

exporter = AzureExporter(
    connection_string=app_insights_conn_str,
    sampler=should_sample
)
```

**C. Set Daily Cap:**

```bash
# Set Application Insights daily cap to 10 GB (prevents cost surprises)
az monitor app-insights component update \
  --app mcp-appinsights \
  --resource-group rg-mcp-prod \
  --cap 10
```

**Cost Impact:**

- Sampling (50%): Save $166.75/month on heavy usage (150 GB → 75 GB ingestion)
- Filter health checks: Save 20-30% on request telemetry
- Daily cap: Prevent runaway costs (max $230/month with 10 GB daily cap)

---

## Total Cost of Ownership (TCO)

### 3-Year TCO Comparison: Consumption vs Dedicated

**Assumptions:**

- Medium usage scenario (1,000 requests/day)
- 9 MCP servers (5 Tier 1 + 4 Tier 2)
- Production environment (2-3 replicas per server)

**Option 1: Consumption Plan (Serverless)**

| Year | Compute | Monitoring | Network | Key Vault | Total/Year |
| ---- | ------- | ---------- | ------- | --------- | ---------- |
| 1    | $8,210  | $524       | $104    | $0.36     | $8,838     |
| 2    | $8,210  | $524       | $104    | $0.36     | $8,838     |
| 3    | $8,210  | $524       | $104    | $0.36     | $8,838     |

**3-Year TCO (Consumption):** **$26,514**

**Option 2: Dedicated Plan (Reserved Capacity)**

| Component           | Monthly Cost | Annual Cost | 3-Year Cost |
| ------------------- | ------------ | ----------- | ----------- |
| Dedicated vCPUs (8) | $497.68      | $5,972      | $17,916     |
| Dedicated Memory    | $110.40      | $1,325      | $3,975      |
| Monitoring          | $43.70       | $524        | $1,572      |
| Network             | $8.70        | $104        | $312        |
| Key Vault           | $0.03        | $0.36       | $1.08       |

**3-Year TCO (Dedicated):** **$23,776**

**TCO Analysis:**

| Metric               | Consumption | Dedicated | Difference |
| -------------------- | ----------- | --------- | ---------- |
| **Upfront Cost**     | $0          | $0        | $0         |
| **Monthly Cost**     | $736        | $660      | -$76       |
| **Annual Cost**      | $8,838      | $7,925    | -$913      |
| **3-Year Cost**      | $26,514     | $23,776   | -$2,738    |
| **Cost per Request** | $0.024      | $0.022    | -$0.002    |

**Recommendation:**

- **Consumption Plan:** Best for variable workloads (dev/test, infrequent usage)
- **Dedicated Plan:** Best for predictable workloads (production 24/7, consistent traffic)
- **Breakeven:** Dedicated becomes cheaper at ~70% sustained utilization (16.8 hours/day)

---

### TCO Optimization: Hybrid Approach

**Strategy:** Use consumption for Tier 2 (bursty) + dedicated for Tier 1 (steady).

**Hybrid Configuration:**

- **Tier 1 Servers (5 servers):** Dedicated plan (predictable load, always-on)
- **Tier 2 Servers (4 servers):** Consumption plan (bursty load, scale to zero)

**Monthly Cost Breakdown:**

| Component                    | Cost/Month  |
| ---------------------------- | ----------- |
| Dedicated Plan (Tier 1 only) | $380.10     |
| Consumption Plan (Tier 2)    | $228.06     |
| Monitoring                   | $43.70      |
| Network                      | $8.70       |
| Key Vault                    | $0.03       |
| **Total**                    | **$660.59** |

**Savings vs Full Consumption:** $75.41/month ($905/year)  
**Savings vs Full Dedicated:** $46.91/month ($563/year)

**Best of Both Worlds:**

- Cost savings from dedicated pricing on high-utilization servers
- Flexibility to scale Tier 2 servers to zero during idle periods
- Simplified billing (most costs on predictable dedicated plan)

---

## Cost Monitoring and Alerts

### 1. **Azure Cost Management Setup**

**Configure Budget Alerts:**

```bash
# Create monthly budget with alerts at 80% and 100%
az consumption budget create \
  --resource-group rg-mcp-prod \
  --budget-name mcp-monthly-budget \
  --amount 1000 \
  --time-grain Monthly \
  --start-date 2025-12-01 \
  --end-date 2026-12-01 \
  --notifications \
    alert1="actual:GreaterThan:80:someone@example.com" \
    alert2="actual:GreaterThan:100:someone@example.com"
```

**Cost Anomaly Detection:**

- Enable Azure Cost Management anomaly detection
- Receive alerts for unexpected cost increases (>20% daily variance)
- Investigate anomalies immediately (runaway auto-scaling, misconfiguration)

---

### 2. **Application Insights Cost Queries**

**Query 1: Telemetry Ingestion by MCP Server**

```kusto
requests
| where timestamp > ago(30d)
| summarize RequestCount = count(), DataVolumeMB = sum(itemCount) / 1024 / 1024 by cloud_RoleName
| extend EstimatedCost = iff(DataVolumeMB > 5120, (DataVolumeMB - 5120) * 2.30, 0.0)
| project cloud_RoleName, RequestCount, DataVolumeMB, EstimatedCost
| order by EstimatedCost desc
```

**Query 2: Identify Top Cost Contributors**

```kusto
dependencies
| where timestamp > ago(7d)
| where resultCode != "200"  # Failed requests still cost money
| summarize FailedCalls = count() by target
| order by FailedCalls desc
| take 10
```

---

### 3. **Container Apps Cost Tracking**

**Query Azure Resource Graph for Replica Hours:**

```kusto
resources
| where type == "microsoft.app/containerapps"
| extend replicaCount = properties.template.scale.maxReplicas
| extend vCPU = properties.template.containers[0].resources.cpu
| extend memory = properties.template.containers[0].resources.memory
| project name, replicaCount, vCPU, memory, resourceGroup
| extend monthlyCost = (vCPU * 62.21 + memory * 6.90) * replicaCount
| order by monthlyCost desc
```

---

### 4. **Automated Cost Optimization Recommendations**

**Azure Advisor Integration:**

- Review Azure Advisor cost recommendations weekly
- Focus on underutilized resources (avg CPU <20% = over-provisioned)
- Implement right-sizing recommendations immediately

**Custom Cost Alerts (Azure Logic App):**

```json
{
  "trigger": "When daily cost exceeds $50",
  "actions": [
    "Send email to DevOps team",
    "Create incident in Azure DevOps",
    "Trigger runbook to scale down non-critical servers"
  ]
}
```

---

## Cost Comparison: Deployment Models

### Model 1: Azure Container Apps (Current)

**Pros:**

- Serverless (no infrastructure management)
- Auto-scaling (cost follows demand)
- Integrated monitoring (Application Insights)
- Rapid deployment (minutes, not hours)

**Cons:**

- Higher per-request cost vs VMs
- Cold start latency (2-5 seconds when scaling from zero)
- Limited customization (managed platform)

**Best For:** Variable workloads, rapid iteration, minimal DevOps overhead

---

### Model 2: Azure Kubernetes Service (AKS)

**Cost Estimate (3-node cluster):**

- **Control Plane:** FREE (Azure-managed)
- **Worker Nodes (3x Standard_D2s_v3):** $140/month × 3 = $420/month
- **Load Balancer:** $22/month
- **Managed Disk Storage:** $10/month
- **Monitoring:** $43.70/month

**Total Monthly Cost (AKS):** **$495.70** (vs $736 for Container Apps)

**Pros:**

- Lower cost at high utilization (50% savings at 24/7 operation)
- Full Kubernetes control (custom networking, advanced scheduling)
- No cold start latency (always-on pods)

**Cons:**

- Complex setup and management (Kubernetes expertise required)
- Fixed cost regardless of usage (no scale to zero)
- DevOps overhead (patching, upgrades, monitoring)

**Best For:** High-utilization production workloads (24/7), Kubernetes expertise available

---

### Model 3: Azure Virtual Machines

**Cost Estimate (9 VMs for 9 MCP servers):**

- **Compute (9x B2s VMs):** $30/month × 9 = $270/month
- **Managed Disks (9x 32 GB SSD):** $5/month × 9 = $45/month
- **Load Balancer:** $22/month
- **Monitoring:** $43.70/month

**Total Monthly Cost (VMs):** **$380.70** (vs $736 for Container Apps)

**Pros:**

- Lowest cost option (48% savings vs Container Apps)
- Full OS control (install any software, custom configurations)
- Predictable performance (no noisy neighbor issues)

**Cons:**

- Manual scaling (no auto-scaling out of the box)
- Highest DevOps overhead (OS patching, security updates, backups)
- Fixed cost (no scale to zero)

**Best For:** Stable workloads, tight budget constraints, experienced DevOps team

---

### Deployment Model Recommendation Matrix

| Workload Type       | Recommended Model    | Rationale                               |
| ------------------- | -------------------- | --------------------------------------- |
| Dev/Test            | Container Apps       | Scale to zero saves 50-70% vs always-on |
| Variable Production | Container Apps       | Auto-scaling matches cost to demand     |
| Steady Production   | AKS or VMs           | 40-50% cost savings at high utilization |
| Enterprise Scale    | AKS + Dedicated Plan | Best performance + cost balance         |
| Budget-Constrained  | VMs                  | Lowest total cost (48% savings)         |

---

## Summary and Recommendations

### Key Takeaways

1. **Consumption Plan Costs:**

   - Light Usage (Dev/Test): $176/month
   - Medium Usage (Production): $709/month
   - Heavy Usage (Enterprise): $1,776/month

2. **Cost Drivers (by impact):**

   - Compute (CPU + Memory): 70-80% of total cost
   - Monitoring (Application Insights): 10-20% of total cost
   - Network (Data Transfer): 5-10% of total cost
   - Key Vault: <1% of total cost

3. **Biggest Cost Optimization Opportunities:**

   - Scale to zero during idle periods (50-70% savings on compute)
   - Right-size CPU/memory allocations (10-30% savings on compute)
   - Application Insights sampling (50% savings on monitoring)
   - Hybrid consumption + dedicated approach (10-15% total savings)

4. **High-Cost MCP Servers (prioritize optimization):**
   - Playwright MCP: $152/month per replica (highest resource requirements)
   - Azure MCP: $76/month per replica (high traffic volume)
   - MarkItDown MCP: $76/month per replica (document processing overhead)

### Action Plan

**Week 1: Baseline Measurement**

- ✅ Enable Application Insights cost tracking
- ✅ Set up Azure Cost Management budgets
- ✅ Monitor actual CPU/memory usage for 7 days

**Week 2: Quick Wins (Low Effort, High Impact)**

- ✅ Configure auto-scaling with `minReplicas: 0` for Tier 2 servers
- ✅ Enable Application Insights sampling (50%)
- ✅ Filter health check telemetry
- **Expected Savings:** 30-40% ($212-$283/month on medium usage)

**Week 3: Right-Sizing (Medium Effort, Medium Impact)**

- ✅ Reduce Playwright MCP from 2.0 → 1.5 vCPU
- ✅ Reduce SQL Server MCP from 0.5 → 0.25 vCPU
- ✅ Test under peak load to verify performance
- **Expected Savings:** 15-20% ($106-$142/month on medium usage)

**Week 4: Advanced Optimization (High Effort, Medium Impact)**

- ✅ Implement agent-side caching (5-minute TTL)
- ✅ Batch MCP operations where possible
- ✅ Enable response compression
- **Expected Savings:** 10-15% ($71-$106/month on medium usage)

**Total Potential Savings:** **50-70% ($355-$496/month on medium usage)**

---

## Next Steps

1. **Read Related Documentation:**

   - [MCP_SECURITY_HARDENING.md](./MCP_SECURITY_HARDENING.md) - Security best practices and cost-security tradeoffs
   - [MCP_UPGRADE_GUIDE.md](./MCP_UPGRADE_GUIDE.md) - Version management and zero-downtime upgrades
   - [MCP_PROMPT_EXAMPLES.md](./MCP_PROMPT_EXAMPLES.md) - Efficient prompt patterns that minimize MCP calls

2. **Implement Cost Monitoring:**

   - Set up Azure Cost Management budgets (5 minutes)
   - Configure Application Insights cost queries (10 minutes)
   - Enable cost anomaly detection (5 minutes)

3. **Start Optimizing:**
   - Begin with Week 1-2 quick wins (highest ROI)
   - Monitor impact for 7 days before next optimization
   - Document lessons learned and adjust strategy

---

**Questions or Need Help?**

- Review Azure Pricing Calculator: https://azure.microsoft.com/pricing/calculator/
- Azure Container Apps Pricing: https://azure.microsoft.com/pricing/details/container-apps/
- Azure Cost Management Documentation: https://learn.microsoft.com/azure/cost-management-billing/
