# MCP Server Performance Optimization Guide

**Version:** 1.0  
**Last Updated:** December 15, 2025  
**Estimated Reading Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Table of Contents

1. [Overview](#overview)
2. [Performance Impact of Shared Resources](#performance-impact)
3. [Configuration Options](#configuration-options)
4. [Optimization Strategies](#optimization-strategies)
5. [Monitoring & Metrics](#monitoring--metrics)
6. [Troubleshooting Performance Issues](#troubleshooting)
7. [Advanced Patterns](#advanced-patterns)

---

## Overview

### What is MCP Server Sharing?

MCP (Model Context Protocol) servers are now **shared across multiple projects** to reduce costs and resource duplication. Instead of deploying separate Container Apps for each project, one MCP server instance serves multiple consumers.

**Example:**
- **Before:** 3 projects need "github" MCP = 3 Container Apps = $150/month
- **After:** 3 projects share 1 "github" MCP = 1 Container App = $50/month (**66% savings**)

### Performance Trade-offs

| Aspect | Single-Project | Shared (Default) | Shared (Optimized) |
|--------|----------------|------------------|-------------------|
| **Resource Contention** | None | Medium | Low |
| **Scaling** | Per-project | Aggregate | Aggregate + Higher Limits |
| **Failure Impact** | 1 project | All projects | All projects (HA mitigated) |
| **Cost** | High | Low | Medium |
| **Complexity** | Low | Medium | High |

---

## Performance Impact

### 🔴 Resource Contention (HIGH RISK)

**Problem:**
- Multiple projects competing for shared CPU/memory
- Default: 0.5 CPU cores, 1GB RAM (INSUFFICIENT for shared workload)
- Example: 5 projects × 10 requests/sec = 50 req/sec on 0.5 cores = **high latency**

**Impact:**
- Increased response times during peak load
- Request queuing when CPU maxed out
- Memory pressure causing container restarts

**Mitigation:**
```bash
# Increase CPU and memory for shared workload (2x-4x default)
export MCP_CPU_CORES="2.0"      # 4x higher
export MCP_MEMORY_GB="4.0Gi"    # 4x higher
```

---

### 🟡 Scaling Limitations (MEDIUM RISK)

**Problem:**
- Auto-scaling based on **aggregate demand** across all projects
- Default: 1-3 replicas (max 3 containers for ALL projects)
- Cannot differentiate high-priority vs low-priority projects

**Impact:**
- One project's surge affects others
- Insufficient capacity during multi-project peaks
- Scaling delays (60-90 seconds to provision new replica)

**Mitigation:**
```bash
# Increase replica limits for aggregate workload
export MCP_MIN_REPLICAS="2"     # Always 2 for HA
export MCP_MAX_REPLICAS="15"    # Scale to 15 for high demand
export MCP_CONCURRENT_REQUESTS="100"  # Higher concurrency per replica
```

---

### 🔴 Single Point of Failure (HIGH RISK)

**Problem:**
- One shared MCP server failure = ALL projects impacted
- No automatic failover or redundancy
- Health check failures affect multiple consumers

**Impact:**
- Higher blast radius for outages
- Multi-project downtime from single failure
- Recovery time affects all teams

**Mitigation:**
1. **High Availability:** Set `MCP_MIN_REPLICAS=2` (minimum)
2. **Health Monitoring:** Configure Application Insights alerts
3. **Circuit Breakers:** Implement client-side failover logic
4. **Hybrid Approach:** Keep critical MCP servers project-specific

---

### 🟡 Rate Limiting (MEDIUM RISK)

**Problem:**
- Shared external API rate limits (e.g., GitHub: 5000 req/hour)
- One project's heavy usage exhausts quota for others
- No per-project rate limiting enforcement

**Impact:**
- 429 errors affecting innocent projects
- Unpredictable API availability
- Difficult to identify offending consumer

**Mitigation:**
1. **Application-Level Rate Limiting:** Implement in MCP server code
2. **Quota Management:** Monitor per-project usage with custom telemetry
3. **Caching:** Reduce external API calls with intelligent caching
4. **Alerts:** Set up 429 error rate alerts in Application Insights

---

## Configuration Options

### Environment Variables

Override default resource allocations when deploying:

```bash
# CPU Allocation (Default: 1.0 cores)
export MCP_CPU_CORES="2.0"           # Recommended for 3-5 projects

# Memory Allocation (Default: 2.0Gi)
export MCP_MEMORY_GB="4.0Gi"         # Recommended for 3-5 projects

# Replica Configuration (Default: 2-10)
export MCP_MIN_REPLICAS="3"          # Start with 3 for better HA
export MCP_MAX_REPLICAS="20"         # Scale up to 20 for high demand

# Scaling Behavior (Default: 50 concurrent requests)
export MCP_CONCURRENT_REQUESTS="100" # Handle 100 concurrent per replica

# Example: Deploy with optimized settings
./scripts/deploy-mcp-servers.sh \
  --selected-servers "azure,github,azure-devops" \
  --resource-group "rg-ailz-dev" \
  --environment "dev"
```

### Sizing Guidelines

| Projects | CPU Cores | Memory | Min Replicas | Max Replicas | Concurrent Req |
|----------|-----------|--------|--------------|--------------|----------------|
| 1-2      | 1.0       | 2.0Gi  | 2            | 5            | 50             |
| 3-5      | 2.0       | 4.0Gi  | 2            | 10           | 100            |
| 6-10     | 4.0       | 8.0Gi  | 3            | 15           | 150            |
| 11-20    | 8.0       | 16.0Gi | 5            | 25           | 200            |
| 20+      | Consider dedicated MCP servers per project group |

---

## Optimization Strategies

### 1. Resource Allocation Tuning

**Before Optimization:**
```bash
# Default configuration (insufficient for 5+ projects)
CPU: 1.0 cores
Memory: 2.0Gi
Max Replicas: 10
Cost: ~$50/month
```

**After Optimization:**
```bash
# Optimized for 10 projects
export MCP_CPU_CORES="4.0"
export MCP_MEMORY_GB="8.0Gi"
export MCP_MIN_REPLICAS="3"
export MCP_MAX_REPLICAS="20"
Cost: ~$150/month (still 40% cheaper than 10 dedicated instances)
```

---

### 2. Caching Strategy

Implement intelligent caching to reduce backend API calls:

**Example: GitHub MCP Server with Redis Cache**

```python
import redis
from functools import wraps
import json
from datetime import timedelta

# Initialize Redis cache
cache = redis.Redis(
    host=os.environ.get("REDIS_HOST", "localhost"),
    port=6379,
    decode_responses=True
)

def cached(ttl: timedelta):
    """Cache decorator with TTL"""
    def decorator(func):
        @wraps(func)
        async def wrapper(*args, **kwargs):
            # Create cache key from function name + arguments
            cache_key = f"{func.__name__}:{json.dumps(args)}:{json.dumps(kwargs)}"
            
            # Check cache
            cached_result = cache.get(cache_key)
            if cached_result:
                return json.loads(cached_result)
            
            # Cache miss - call function
            result = await func(*args, **kwargs)
            
            # Store in cache with TTL
            cache.setex(cache_key, int(ttl.total_seconds()), json.dumps(result))
            return result
        return wrapper
    return decorator

# Apply caching to expensive operations
@cached(ttl=timedelta(hours=1))
async def get_repository_info(repo: str):
    """Get repository info with 1-hour cache"""
    # Expensive GitHub API call
    response = await github_client.get(f"/repos/{repo}")
    return response.json()
```

**Caching Impact:**
- Reduces GitHub API calls by 70-90%
- Improves response time from ~500ms to ~10ms
- Decreases rate limit pressure significantly

---

### 3. Circuit Breaker Pattern

Implement circuit breakers to prevent cascading failures:

```python
from circuitbreaker import circuit
import logging

@circuit(failure_threshold=5, recovery_timeout=60)
async def call_github_api(endpoint: str):
    """
    GitHub API call with circuit breaker
    
    - Opens circuit after 5 consecutive failures
    - Waits 60 seconds before retry
    - Prevents cascading failures across projects
    """
    try:
        response = await github_client.get(endpoint)
        response.raise_for_status()
        return response.json()
    except Exception as e:
        logging.error(f"GitHub API error: {e}")
        # Circuit opens after threshold failures
        raise
```

**Benefits:**
- Prevents thundering herd problem
- Graceful degradation under failure
- Faster recovery time (no wasted retries)

---

### 4. Load Testing

Before production, baseline performance:

```bash
# Install Artillery for load testing
npm install -g artillery

# Create load test config
cat > mcp-load-test.yml <<EOF
config:
  target: "https://mcp-github-shared-dev.azurecontainerapps.io"
  phases:
    - duration: 60
      arrivalRate: 10      # 10 requests/sec
      name: "Warm-up"
    - duration: 300
      arrivalRate: 50      # 50 requests/sec
      name: "Sustained load"
    - duration: 60
      arrivalRate: 100     # 100 requests/sec (spike)
      name: "Peak load"
  
scenarios:
  - name: "Get repository info"
    flow:
      - get:
          url: "/repos/microsoft/azure-sdk-for-python"
      - think: 2  # 2 second pause between requests
EOF

# Run load test
artillery run mcp-load-test.yml

# Analyze results
# - Target metrics:
#   * P95 latency < 500ms
#   * Error rate < 1%
#   * Successful auto-scaling to handle spike
```

---

### 5. Hybrid Deployment Strategy

**Strategy:** Keep critical MCP servers dedicated, share non-critical ones

```bash
# CRITICAL (dedicated per project): External APIs with strict rate limits
# - github (if heavy usage expected)
# - azure-devops (if real-time sync required)

# NON-CRITICAL (shared across projects): Internal/high-quota APIs
# - azure (Azure RM API has high rate limits)
# - microsoft-learn-docs (read-only, cacheable)
# - azure-pricing (static data, highly cacheable)

# Deploy dedicated MCP server for specific project
az containerapp create \
  --name "mcp-github-project-critical-dev" \  # Project-specific name
  --resource-group "rg-ailz-dev" \
  --environment "cae-ailz-dev" \
  --image "ghcr.io/github/github-mcp-server:latest" \
  --cpu 2.0 --memory 4.0Gi \
  --min-replicas 2 --max-replicas 5
```

---

## Monitoring & Metrics

### Application Insights Queries

**1. MCP Server Performance by Project**

```kql
requests
| where cloud_RoleName startswith "mcp-"
| extend ProjectId = tostring(customDimensions["project_id"])
| extend MCPServer = tostring(customDimensions["mcp_server_name"])
| summarize 
    RequestCount = count(),
    AvgDuration = avg(duration),
    P95Duration = percentile(duration, 95),
    ErrorRate = countif(success == false) * 100.0 / count()
    by ProjectId, MCPServer, bin(timestamp, 5m)
| order by timestamp desc
```

**2. Resource Contention Detection**

```kql
// High CPU usage indicates contention
customMetrics
| where name == "containerCpu"
| extend MCPServer = tostring(customDimensions["container_name"])
| where MCPServer startswith "mcp-"
| summarize AvgCPU = avg(value), MaxCPU = max(value) by MCPServer, bin(timestamp, 1m)
| where MaxCPU > 80  // Alert on >80% CPU
| order by timestamp desc
```

**3. Rate Limit Exhaustion**

```kql
traces
| where message contains "429" or message contains "rate limit"
| extend MCPServer = tostring(customDimensions["mcp_server_name"])
| extend ProjectId = tostring(customDimensions["project_id"])
| summarize RateLimitHits = count() by ProjectId, MCPServer, bin(timestamp, 1h)
| order by RateLimitHits desc
```

**4. Scaling Events**

```kql
// Track replica count changes
customMetrics
| where name == "ReplicaCount"
| extend MCPServer = tostring(customDimensions["mcp_server_name"])
| summarize ReplicaCount = max(value) by MCPServer, bin(timestamp, 1m)
| render timechart
```

---

### Alerting Rules

Configure Application Insights alerts:

```bash
# Create alert for high latency
az monitor metrics alert create \
  --name "mcp-high-latency" \
  --resource-group "rg-ailz-dev" \
  --scopes "/subscriptions/.../containerApps/mcp-github-shared-dev" \
  --condition "avg requests/duration > 1000" \  # 1 second P95
  --window-size 5m \
  --evaluation-frequency 1m \
  --action-group-ids "/subscriptions/.../actionGroups/ops-team"

# Create alert for high error rate
az monitor metrics alert create \
  --name "mcp-high-error-rate" \
  --resource-group "rg-ailz-dev" \
  --scopes "/subscriptions/.../containerApps/mcp-github-shared-dev" \
  --condition "avg requests/failed > 5" \  # 5% error rate
  --window-size 5m \
  --evaluation-frequency 1m

# Create alert for rate limit exhaustion
az monitor scheduled-query-rule create \
  --name "mcp-rate-limit-exhaustion" \
  --resource-group "rg-ailz-dev" \
  --scopes "/subscriptions/.../components/ai-ailz-dev" \
  --query "traces | where message contains '429'" \
  --condition "count > 10" \
  --window-size 5m \
  --evaluation-frequency 1m
```

---

## Troubleshooting

### High Latency

**Symptom:** P95 response time > 1 second

**Diagnosis:**
1. Check CPU utilization:
   ```bash
   az containerapp logs show \
     --name "mcp-github-shared-dev" \
     --resource-group "rg-ailz-dev" \
     --type system \
     --follow
   ```

2. Verify replica count:
   ```bash
   az containerapp revision list \
     --name "mcp-github-shared-dev" \
     --resource-group "rg-ailz-dev" \
     --query "[].{name:name, replicas:properties.replicas, status:properties.healthState}"
   ```

**Solutions:**
- ✅ Increase CPU cores: `MCP_CPU_CORES="2.0"`
- ✅ Increase max replicas: `MCP_MAX_REPLICAS="15"`
- ✅ Lower concurrency threshold: `MCP_CONCURRENT_REQUESTS="30"`

---

### Memory Pressure

**Symptom:** Container restarts, OOMKilled errors

**Diagnosis:**
```bash
# Check memory metrics
az monitor metrics list \
  --resource "/subscriptions/.../containerApps/mcp-github-shared-dev" \
  --metric "WorkingSetBytes" \
  --start-time 2025-12-15T00:00:00Z \
  --end-time 2025-12-15T23:59:59Z
```

**Solutions:**
- ✅ Increase memory: `MCP_MEMORY_GB="4.0Gi"`
- ✅ Implement caching to reduce memory footprint
- ✅ Optimize data structures in MCP server code

---

### Rate Limit Exhaustion

**Symptom:** 429 errors, quota exceeded messages

**Diagnosis:**
```bash
# Check rate limit hits in Application Insights
az monitor app-insights query \
  --app "ai-ailz-dev" \
  --resource-group "rg-ailz-dev" \
  --analytics-query "traces | where message contains '429' | summarize count() by bin(timestamp, 1h)"
```

**Solutions:**
1. **Identify offending project:**
   ```kql
   traces
   | where message contains "429"
   | extend ProjectId = tostring(customDimensions["project_id"])
   | summarize count() by ProjectId
   ```

2. **Implement per-project rate limiting:**
   ```python
   from slowapi import Limiter
   from slowapi.util import get_remote_address
   
   limiter = Limiter(key_func=lambda: request.headers.get("X-Project-ID"))
   
   @app.get("/repos/{repo}")
   @limiter.limit("100/hour")  # Per-project limit
   async def get_repo(repo: str):
       return await github_client.get(f"/repos/{repo}")
   ```

3. **Deploy dedicated MCP server for heavy user:**
   ```bash
   # Give high-volume project its own MCP server
   az containerapp create --name "mcp-github-project-high-volume-dev" ...
   ```

---

## Advanced Patterns

### 1. Geographic Distribution

Deploy shared MCP servers in multiple Azure regions for lower latency:

```bash
# Deploy in primary region (West US)
export LOCATION="westus"
./scripts/deploy-mcp-servers.sh --environment "prod-westus"

# Deploy in secondary region (East US)
export LOCATION="eastus"
./scripts/deploy-mcp-servers.sh --environment "prod-eastus"

# Route projects to nearest MCP server
# - West US projects → mcp-github-shared-prod-westus
# - East US projects → mcp-github-shared-prod-eastus
```

**Benefits:**
- 50-200ms latency reduction for distant projects
- Improved reliability (region failover)
- Better compliance with data residency

---

### 2. Blue-Green Deployments

Zero-downtime MCP server updates:

```bash
# Deploy new version with "green" suffix
az containerapp create \
  --name "mcp-github-shared-dev-green" \
  --image "ghcr.io/github/github-mcp-server:v2.0" \
  ...

# Gradually shift traffic (10% → 50% → 100%)
az containerapp ingress traffic set \
  --name "mcp-github-shared-dev" \
  --revision-weight "mcp-github-shared-dev-blue=90" "mcp-github-shared-dev-green=10"

# Monitor error rates, rollback if issues
# After validation, complete cutover
az containerapp ingress traffic set \
  --name "mcp-github-shared-dev" \
  --revision-weight "mcp-github-shared-dev-green=100"
```

---

### 3. Cost Optimization with Reserved Capacity

For predictable workloads, use Azure Reserved Instances:

```bash
# Purchase 1-year reservation for Container Apps Environment
# - Save 30-40% compared to pay-as-you-go
# - Best for stable shared MCP server workloads

az consumption reservation order calculate \
  --reservation-order-term P1Y \
  --sku "Standard_D2s_v3" \
  --reserved-resource-type "ContainerApps"
```

---

## Transitioning to Dedicated MCP Servers (20+ Projects)

### Seamless Transition Support ✅

The solution **now supports** seamless switching between shared and dedicated deployment modes using the `MCP_DEPLOYMENT_MODE` environment variable:

```bash
# SHARED MODE (Default - Cost Optimized)
# One MCP server per environment, shared across all projects
# Naming: mcp-{server-name}-shared-{environment}
export MCP_DEPLOYMENT_MODE="shared"
./scripts/deploy-mcp-servers.sh --selected-servers "azure,github"

# DEDICATED MODE (Performance Optimized)
# One MCP server per project for isolation
# Naming: mcp-{server-name}-{project-name}-{environment}
export MCP_DEPLOYMENT_MODE="dedicated"
./scripts/deploy-mcp-servers.sh --selected-servers "azure,github"
```

### When to Transition

| Criteria | Shared Mode | Dedicated Mode |
|----------|-------------|----------------|
| **Project Count** | 1-20 projects | 20+ projects |
| **Aggregate Traffic** | < 500 req/sec | > 500 req/sec |
| **Performance SLA** | Best-effort | Guaranteed (per-project) |
| **Cost** | $50-200/month (all projects) | $50-75/month per project |
| **Rate Limit Risk** | Medium (shared quotas) | Low (isolated quotas) |

### Migration Strategy

**Step 1: Identify High-Volume Projects (Week 1)**
```kql
// Find projects with >50 req/sec average
requests
| where cloud_RoleName startswith "mcp-"
| extend ProjectId = tostring(customDimensions["project_id"])
| summarize RequestRate = count() / (60 * 5) by ProjectId  // req/sec
| where RequestRate > 50
| order by RequestRate desc
```

**Step 2: Deploy Dedicated MCP Servers for Top Consumers (Week 2)**
```bash
# Deploy dedicated MCP server for high-volume project
export MCP_DEPLOYMENT_MODE="dedicated"
export PROJECT_NAME="project-high-volume"
export MCP_CPU_CORES="2.0"
export MCP_MEMORY_GB="4.0Gi"
./scripts/deploy-mcp-servers.sh --selected-servers "github"

# Update project configuration to use dedicated MCP URL
# Old: https://mcp-github-shared-dev.azurecontainerapps.io
# New: https://mcp-github-project-high-volume-dev.azurecontainerapps.io
```

**Step 3: Monitor Performance Improvement (Week 3)**
```kql
// Compare latency before/after migration
requests
| where cloud_RoleName startswith "mcp-github"
| extend DeploymentType = iff(cloud_RoleName contains "shared", "Shared", "Dedicated")
| summarize P95Latency = percentile(duration, 95) by DeploymentType, bin(timestamp, 1h)
| render timechart
```

**Step 4: Gradually Migrate Remaining Projects (Week 4+)**
- Move 3-5 projects per week to dedicated mode
- Monitor cost impact (expect 2-3x increase per project)
- Decommission shared MCP servers when no longer used

### Hybrid Deployment Pattern (Recommended)

**Best Practice:** Mix shared and dedicated based on workload characteristics:

```bash
# CRITICAL PROJECTS: Dedicated MCP servers
export MCP_DEPLOYMENT_MODE="dedicated"
export PROJECT_NAME="production-app"
./scripts/deploy-mcp-servers.sh --selected-servers "github,azure-devops"

# NON-CRITICAL PROJECTS: Shared MCP servers
export MCP_DEPLOYMENT_MODE="shared"
export PROJECT_NAME="dev-sandbox"
./scripts/deploy-mcp-servers.sh --selected-servers "github,azure-devops"
```

**Cost Optimization:**
- 5 critical projects (dedicated): 5 × $50 = **$250/month**
- 15 non-critical projects (shared): 1 × $75 = **$75/month**
- **Total: $325/month** (vs $1000/month all-dedicated = **67% savings**)

---

## Summary

### Performance Checklist

- [ ] **Resource Allocation:** Increase CPU (2-4x) and memory (2-4x) for shared workloads
- [ ] **High Availability:** Set `MCP_MIN_REPLICAS >= 2` for redundancy
- [ ] **Scaling Limits:** Configure `MCP_MAX_REPLICAS` based on project count (10-25)
- [ ] **Deployment Mode:** Choose shared (1-20 projects) or dedicated (20+ projects)
- [ ] **Caching:** Implement intelligent caching to reduce API calls
- [ ] **Monitoring:** Set up Application Insights alerts for latency and errors
- [ ] **Load Testing:** Baseline performance before production deployment
- [ ] **Circuit Breakers:** Add client-side failover logic
- [ ] **Hybrid Strategy:** Keep critical MCP servers dedicated, share non-critical

### When to Use Shared vs. Dedicated

**Use Shared MCP Servers When:**
- ✅ Cost optimization is priority
- ✅ Moderate usage patterns (< 50 req/sec per project)
- ✅ Non-critical workloads with tolerance for shared failures
- ✅ Internal APIs with high rate limits

**Use Dedicated MCP Servers When:**
- ✅ Performance is critical (low latency SLAs)
- ✅ High-volume workloads (> 100 req/sec)
- ✅ Strict rate limit requirements (e.g., GitHub heavy usage)
- ✅ Compliance/isolation requirements

---

## Resources

- [Azure Container Apps Scaling](https://learn.microsoft.com/azure/container-apps/scale-app)
- [Application Insights Performance Monitoring](https://learn.microsoft.com/azure/azure-monitor/app/performance-counters)
- [Circuit Breaker Pattern](https://learn.microsoft.com/azure/architecture/patterns/circuit-breaker)
- [Load Testing with Artillery](https://www.artillery.io/docs)
