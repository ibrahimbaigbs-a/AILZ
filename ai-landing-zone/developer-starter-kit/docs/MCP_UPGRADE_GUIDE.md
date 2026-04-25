# MCP Server Upgrade and Version Management Guide

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Reading Time:** 25-30 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

- **Semantic Versioning (SemVer):** Version numbering scheme (MAJOR.MINOR.PATCH) that conveys meaning about changes
- **Rolling Update:** Deployment strategy that gradually replaces old versions with new versions without downtime
- **Blue-Green Deployment:** Strategy with two identical environments (blue=current, green=new) for zero-downtime upgrades
- **Rollback:** Reverting to a previous version after discovering issues with a new deployment
- **Container Image Tag:** Label identifying a specific version of a container image (e.g., `v1.2.3`, `latest`, `sha-abc123`)
- **Breaking Change:** Modification that requires users to update their code or configuration to maintain compatibility
- **Backward Compatibility:** New version works with old configurations/clients without requiring changes

---

## Table of Contents

1. [Overview](#overview)
2. [Semantic Versioning Strategy](#semantic-versioning-strategy)
3. [Container Image Tagging Best Practices](#container-image-tagging-best-practices)
4. [Upgrade Procedures](#upgrade-procedures)
5. [Testing Strategies](#testing-strategies)
6. [Rollback Procedures](#rollback-procedures)
7. [Breaking Changes Management](#breaking-changes-management)
8. [Dependency Management](#dependency-management)
9. [Monitoring Upgrade Health](#monitoring-upgrade-health)
10. [Common Upgrade Issues](#common-upgrade-issues)

---

## Overview

This guide provides comprehensive procedures for upgrading and managing MCP server versions in production environments. Proper upgrade management ensures:

- **Zero Downtime:** Users experience no service interruption during upgrades
- **Safety:** Ability to quickly rollback if issues are discovered
- **Predictability:** Clear understanding of what changed between versions
- **Compatibility:** Old and new versions can coexist during migration

**In Simple Terms:** Think of upgrading MCP servers like updating your phone's apps - you want the new features without breaking existing functionality, and you want to be able to revert if something goes wrong. This guide shows you how to do that safely and efficiently.

---

## Semantic Versioning Strategy

### Version Number Format: MAJOR.MINOR.PATCH

**Format:** `v1.2.3`

- **MAJOR (1):** Incompatible API changes (breaking changes)
- **MINOR (2):** New features, backward-compatible additions
- **PATCH (3):** Bug fixes, security patches, backward-compatible improvements

### When to Increment Each Component

#### MAJOR Version (v1.x.x → v2.0.0)

**Increment when making breaking changes:**

- Removing or renaming MCP tools
- Changing tool parameter names or types
- Changing response structure in incompatible ways
- Removing support for old configuration formats

**Example Breaking Changes:**

```python
# v1.x.x - Old tool name
@app.route('/mcp/tools/call', methods=['POST'])
def call_tool():
    if tool_name == "convert_document":  # OLD NAME
        return convert_to_markdown(params)

# v2.0.0 - Breaking change (tool renamed)
@app.route('/mcp/tools/call', methods=['POST'])
def call_tool():
    if tool_name == "convert_to_markdown":  # NEW NAME
        return convert_to_markdown(params)
```

**Migration Requirements:**

- Provide migration guide for users
- Maintain v1.x.x for 6-12 months (parallel support)
- Announce deprecation 3 months before v1.x.x end-of-life

---

#### MINOR Version (v1.2.x → v1.3.0)

**Increment when adding new features (backward-compatible):**

- Adding new MCP tools
- Adding optional parameters to existing tools
- Improving performance without API changes
- Adding new response fields (without removing old ones)

**Example Minor Changes:**

```python
# v1.2.x - Original tool
def convert_to_markdown(url, format="auto"):
    return markitdown.convert(url, format)

# v1.3.0 - New optional parameter (backward-compatible)
def convert_to_markdown(url, format="auto", quality="high"):
    # Old calls without 'quality' parameter still work
    return markitdown.convert(url, format, quality or "high")
```

**Migration Requirements:**

- No user changes required (backward-compatible)
- Update documentation to describe new features
- Announce new features in release notes

---

#### PATCH Version (v1.2.3 → v1.2.4)

**Increment for bug fixes and security patches:**

- Fixing bugs without changing API
- Security vulnerability patches
- Performance improvements without API changes
- Documentation corrections

**Example Patch Changes:**

```python
# v1.2.3 - Bug: doesn't handle None values
def convert_to_markdown(url):
    return markitdown.convert(url)  # Crashes if url is None

# v1.2.4 - Bug fix (no API change)
def convert_to_markdown(url):
    if url is None:
        raise ValueError("URL cannot be None")
    return markitdown.convert(url)
```

**Migration Requirements:**

- No user changes required
- Deploy immediately (especially for security patches)
- Minimal release notes (list fixed bugs/CVEs)

---

### Pre-Release Versions

**Format:** `v1.3.0-alpha.1`, `v1.3.0-beta.2`, `v1.3.0-rc.1`

- **Alpha (α):** Early development, unstable, many bugs expected
- **Beta (β):** Feature-complete, stabilizing, fewer bugs
- **Release Candidate (RC):** Production-ready candidate, final testing

**Usage:**

- Use for testing new features before production release
- Deploy to dev/staging only (never production)
- Clearly mark in documentation: "⚠️ Pre-release version, not for production use"

---

## Container Image Tagging Best Practices

### Tag Strategies

#### 1. **Immutable Tags (Recommended for Production)**

**Format:** `v1.2.3` or `sha-abc123def`

**Characteristics:**

- Never overwritten (immutable)
- Reproducible deployments
- Easy rollback (tag always points to same image)

**Example:**

```bash
# Tag with specific version
docker tag mcp-playwright:latest mcr.azurecr.io/mcp-playwright:v1.2.3

# Tag with Git commit SHA
docker tag mcp-playwright:latest mcr.azurecr.io/mcp-playwright:sha-abc123def

# Push both tags
docker push mcr.azurecr.io/mcp-playwright:v1.2.3
docker push mcr.azurecr.io/mcp-playwright:sha-abc123def
```

**Pros:**

- ✅ Deterministic (same tag = same image)
- ✅ Safe rollback (previous tags remain available)
- ✅ Audit trail (know exactly what version is deployed)

**Cons:**

- ❌ Must update deployment config for each upgrade
- ❌ More tags to manage (storage overhead)

---

#### 2. **Mutable Tags (Use with Caution)**

**Format:** `latest`, `stable`, `v1.2`

**Characteristics:**

- Overwritten with each new build
- Automatic upgrades (pulls latest version)
- Convenience for dev/test environments

**Example:**

```bash
# Tag as latest (overwritten with each build)
docker tag mcp-playwright:build-123 mcr.azurecr.io/mcp-playwright:latest

# Tag as stable (overwritten when new stable release)
docker tag mcp-playwright:v1.2.3 mcr.azurecr.io/mcp-playwright:stable
```

**Pros:**

- ✅ Automatic updates (no config changes needed)
- ✅ Simple management (fewer tags)

**Cons:**

- ❌ Non-deterministic (same tag = different images over time)
- ❌ Risky rollback (previous image may be lost)
- ❌ Unexpected upgrades (can break production)

**⚠️ Warning:** Never use `latest` tag in production - it creates unpredictable deployments and makes rollback difficult.

---

#### 3. **Multi-Tag Strategy (Recommended)**

**Use multiple tags for different purposes:**

```bash
# Specific version (immutable)
mcr.azurecr.io/mcp-playwright:v1.2.3

# Major.Minor version (updated for patches)
mcr.azurecr.io/mcp-playwright:v1.2

# Major version (updated for minor releases)
mcr.azurecr.io/mcp-playwright:v1

# Git commit SHA (immutable)
mcr.azurecr.io/mcp-playwright:sha-abc123def

# Mutable tag for dev/test
mcr.azurecr.io/mcp-playwright:latest
```

**Deployment Strategy by Environment:**

- **Dev:** Use `latest` (automatic updates, fast iteration)
- **Staging:** Use `v1.2` (automatic patches, manual minor upgrades)
- **Production:** Use `v1.2.3` (explicit version, controlled upgrades)

---

### Tagging Automation (GitHub Actions)

**Workflow: Automatic Tagging on Release**

```yaml
name: Build and Tag MCP Server

on:
  push:
    tags:
      - "v*.*.*" # Triggered on version tags (e.g., v1.2.3)

jobs:
  build-and-push:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Extract version from tag
        id: version
        run: |
          VERSION=${GITHUB_REF#refs/tags/}
          echo "version=${VERSION}" >> $GITHUB_OUTPUT
          echo "major_minor=${VERSION%.*}" >> $GITHUB_OUTPUT
          echo "major=${VERSION%%.*}" >> $GITHUB_OUTPUT

      - name: Build Docker image
        run: |
          docker build -t mcp-playwright:${{ steps.version.outputs.version }} .

      - name: Login to Azure Container Registry
        run: |
          az acr login --name ${{ secrets.ACR_NAME }}

      - name: Tag and push multiple versions
        run: |
          # Full version (v1.2.3)
          docker tag mcp-playwright:${{ steps.version.outputs.version }} \
            ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:${{ steps.version.outputs.version }}
          docker push ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:${{ steps.version.outputs.version }}

          # Major.Minor version (v1.2)
          docker tag mcp-playwright:${{ steps.version.outputs.version }} \
            ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:${{ steps.version.outputs.major_minor }}
          docker push ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:${{ steps.version.outputs.major_minor }}

          # Major version (v1)
          docker tag mcp-playwright:${{ steps.version.outputs.version }} \
            ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:${{ steps.version.outputs.major }}
          docker push ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:${{ steps.version.outputs.major }}

          # Git commit SHA
          docker tag mcp-playwright:${{ steps.version.outputs.version }} \
            ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:sha-${{ github.sha }}
          docker push ${{ secrets.ACR_NAME }}.azurecr.io/mcp-playwright:sha-${{ github.sha }}
```

**Benefits:**

- Automatic multi-tag generation on Git tag push
- Consistent tagging across all MCP servers
- No manual tagging errors

---

## Upgrade Procedures

### Strategy 1: Rolling Update (Zero-Downtime)

**Best For:** Production environments with high availability requirements

**How It Works:**

1. Deploy new version alongside old version (both running)
2. Gradually shift traffic from old → new (e.g., 25% → 50% → 100%)
3. Monitor new version for errors/performance issues
4. Complete traffic shift once validation passes
5. Remove old version

**Implementation (Azure Container Apps):**

```bash
#!/bin/bash
# Rolling update script for MCP servers

MCP_SERVER="mcp-playwright"
NEW_VERSION="v1.3.0"
OLD_VERSION="v1.2.3"
RESOURCE_GROUP="rg-mcp-prod"
CONTAINER_APP="$MCP_SERVER-prod"

echo "Step 1: Deploy new version as revision"
az containerapp revision copy \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --image mcr.azurecr.io/$MCP_SERVER:$NEW_VERSION \
  --revision-suffix $NEW_VERSION

echo "Step 2: Set traffic split (80% old, 20% new for canary testing)"
az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$OLD_VERSION=80 \
    $CONTAINER_APP--$NEW_VERSION=20

echo "Step 3: Monitor for 10 minutes (check Application Insights for errors)"
echo "Validation URL: https://$CONTAINER_APP.azurecontainerapps.io/health"
sleep 600  # Wait 10 minutes

echo "Step 4: Gradually increase new version traffic"
az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$OLD_VERSION=50 \
    $CONTAINER_APP--$NEW_VERSION=50

sleep 600  # Monitor for another 10 minutes

echo "Step 5: Complete traffic shift to new version"
az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$NEW_VERSION=100

echo "Step 6: Deactivate old revision (keep for rollback)"
az containerapp revision deactivate \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision $CONTAINER_APP--$OLD_VERSION

echo "✅ Rolling update complete. Old revision available for rollback if needed."
```

**Validation Checks (During Traffic Shift):**

```kusto
// Application Insights query: Error rate by revision
requests
| where timestamp > ago(10m)
| where cloud_RoleName == "mcp-playwright-prod"
| summarize
    RequestCount = count(),
    ErrorCount = countif(success == false),
    ErrorRate = 100.0 * countif(success == false) / count()
  by cloud_RoleInstance
| order by ErrorRate desc
```

**Rollback Criteria:**

- Error rate >5% on new revision
- Response time >2x baseline
- Memory/CPU >90% sustained for 5+ minutes
- Critical exceptions in logs

---

### Strategy 2: Blue-Green Deployment

**Best For:** Major version upgrades with significant changes

**How It Works:**

1. Deploy new version to separate environment (green)
2. Test green environment thoroughly
3. Switch traffic from blue → green instantly
4. Keep blue environment running for quick rollback
5. Decommission blue after validation period (e.g., 24 hours)

**Implementation (Azure Container Apps):**

```bash
#!/bin/bash
# Blue-green deployment for MCP servers

MCP_SERVER="mcp-playwright"
NEW_VERSION="v2.0.0"  # Major version upgrade
RESOURCE_GROUP="rg-mcp-prod"
BLUE_APP="$MCP_SERVER-prod-blue"
GREEN_APP="$MCP_SERVER-prod-green"

echo "Step 1: Deploy green environment (new version)"
az containerapp create \
  --name $GREEN_APP \
  --resource-group $RESOURCE_GROUP \
  --image mcr.azurecr.io/$MCP_SERVER:$NEW_VERSION \
  --environment mcp-prod-env \
  --ingress external \
  --target-port 8080 \
  --cpu 2 --memory 4Gi \
  --min-replicas 2 --max-replicas 5

echo "Step 2: Test green environment (internal validation)"
GREEN_URL=$(az containerapp show --name $GREEN_APP --resource-group $RESOURCE_GROUP --query "properties.configuration.ingress.fqdn" -o tsv)
echo "Green URL: https://$GREEN_URL"
echo "Run integration tests against green environment..."

# Example: Health check validation
curl -f https://$GREEN_URL/health || { echo "❌ Health check failed"; exit 1; }

# Example: MCP tool validation
curl -X POST https://$GREEN_URL/mcp/tools/list || { echo "❌ Tool list failed"; exit 1; }

echo "Step 3: Switch DNS/traffic to green (instant cutover)"
# Update Azure Front Door or Application Gateway to point to green
az network application-gateway rule update \
  --gateway-name mcp-appgw \
  --resource-group $RESOURCE_GROUP \
  --name mcp-playwright-rule \
  --backend-http-settings mcp-http-settings \
  --address-pool $GREEN_APP

echo "Step 4: Monitor green environment for 24 hours"
echo "Blue environment remains available for rollback at: https://$BLUE_URL"
echo "If issues detected, run rollback script immediately."

echo "Step 5: Decommission blue after validation (24+ hours)"
# Manual step after confirming green stability
# az containerapp delete --name $BLUE_APP --resource-group $RESOURCE_GROUP
```

**Validation Period:**

- **First 1 hour:** Monitor for immediate issues (crashes, high error rates)
- **First 24 hours:** Monitor for subtle issues (memory leaks, slow degradation)
- **After 24 hours:** Decommission blue if no issues detected

---

### Strategy 3: Canary Deployment

**Best For:** High-risk changes with gradual validation

**How It Works:**

1. Deploy new version to small subset of users (e.g., 5%)
2. Monitor canary group for issues
3. Gradually increase percentage (5% → 10% → 25% → 50% → 100%)
4. Rollback immediately if canary shows issues

**Implementation (Azure Container Apps):**

```bash
#!/bin/bash
# Canary deployment with gradual traffic increase

MCP_SERVER="mcp-playwright"
NEW_VERSION="v1.3.0"
OLD_VERSION="v1.2.3"
RESOURCE_GROUP="rg-mcp-prod"
CONTAINER_APP="$MCP_SERVER-prod"

echo "Stage 1: Deploy canary (5% traffic)"
az containerapp revision copy \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --image mcr.azurecr.io/$MCP_SERVER:$NEW_VERSION \
  --revision-suffix $NEW_VERSION

az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$OLD_VERSION=95 \
    $CONTAINER_APP--$NEW_VERSION=5

echo "Monitor for 30 minutes (check error rate, latency, resource usage)"
sleep 1800

echo "Stage 2: Increase to 25% traffic"
az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$OLD_VERSION=75 \
    $CONTAINER_APP--$NEW_VERSION=25

sleep 1800

echo "Stage 3: Increase to 50% traffic"
az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$OLD_VERSION=50 \
    $CONTAINER_APP--$NEW_VERSION=50

sleep 1800

echo "Stage 4: Complete rollout (100% traffic)"
az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$NEW_VERSION=100

echo "✅ Canary deployment complete"
```

**Automated Canary Analysis:**

```python
# Python script: Automated canary validation
import requests
from azure.monitor.query import LogsQueryClient

def validate_canary(old_revision, new_revision):
    """
    Compare error rates between old and new revisions.
    Fail if new revision has >10% higher error rate.
    """
    query = f"""
    requests
    | where timestamp > ago(30m)
    | where cloud_RoleInstance contains "{old_revision}" or cloud_RoleInstance contains "{new_revision}"
    | summarize ErrorRate = 100.0 * countif(success == false) / count() by cloud_RoleInstance
    """

    client = LogsQueryClient(credential=DefaultAzureCredential())
    result = client.query_workspace(workspace_id, query, timespan="PT30M")

    old_error_rate = [r for r in result.tables[0].rows if old_revision in r[0]][0][1]
    new_error_rate = [r for r in result.tables[0].rows if new_revision in r[0]][0][1]

    if new_error_rate > old_error_rate * 1.10:  # >10% increase
        print(f"❌ Canary failed: {new_error_rate}% error rate vs {old_error_rate}% baseline")
        return False

    print(f"✅ Canary passed: {new_error_rate}% error rate vs {old_error_rate}% baseline")
    return True
```

---

## Testing Strategies

### 1. **Dev Environment Testing**

**Purpose:** Catch obvious bugs before staging

**Test Cases:**

- ✅ Health endpoint returns 200 OK
- ✅ MCP tools list returns expected tools
- ✅ Each tool executes without errors (happy path)
- ✅ Invalid input returns proper error messages
- ✅ Application Insights logs are generated

**Automation (Pytest):**

```python
import pytest
import requests

@pytest.fixture
def mcp_server_url():
    return "https://mcp-playwright-dev.azurecontainerapps.io"

def test_health_endpoint(mcp_server_url):
    response = requests.get(f"{mcp_server_url}/health")
    assert response.status_code == 200
    assert response.json()["status"] == "healthy"

def test_mcp_tools_list(mcp_server_url):
    response = requests.post(f"{mcp_server_url}/mcp/tools/list")
    assert response.status_code == 200
    tools = response.json()["tools"]
    assert len(tools) == 4  # Expected 4 tools for Playwright MCP
    assert "take_screenshot" in [t["name"] for t in tools]

def test_screenshot_tool_execution(mcp_server_url):
    payload = {
        "tool": "take_screenshot",
        "parameters": {
            "url": "https://example.com",
            "full_page": False
        }
    }
    response = requests.post(f"{mcp_server_url}/mcp/tools/call", json=payload)
    assert response.status_code == 200
    assert "screenshot" in response.json()
```

---

### 2. **Staging Environment Testing**

**Purpose:** Validate production-like workload before production deployment

**Test Cases:**

- ✅ Load testing (simulate production traffic levels)
- ✅ Integration testing (test with real agent applications)
- ✅ Security testing (authentication, authorization, input validation)
- ✅ Performance testing (response time, throughput, resource usage)
- ✅ Compatibility testing (old agent versions work with new MCP server)

**Load Testing (Locust):**

```python
from locust import HttpUser, task, between

class MCPServerUser(HttpUser):
    wait_time = between(1, 3)
    host = "https://mcp-playwright-staging.azurecontainerapps.io"

    @task(3)  # 60% of requests
    def take_screenshot(self):
        self.client.post("/mcp/tools/call", json={
            "tool": "take_screenshot",
            "parameters": {"url": "https://example.com", "full_page": False}
        })

    @task(2)  # 40% of requests
    def get_page_content(self):
        self.client.post("/mcp/tools/call", json={
            "tool": "get_page_content",
            "parameters": {"url": "https://example.com"}
        })

# Run load test: locust -f mcp_load_test.py --users 100 --spawn-rate 10
```

**Expected Results:**

- 95th percentile response time <3 seconds
- Error rate <1%
- CPU usage <70% sustained
- Memory usage <80% sustained

---

### 3. **Production Validation (Post-Deployment)**

**Purpose:** Confirm upgrade succeeded in production

**Validation Checklist:**

- ✅ Health endpoint returns 200 OK from all replicas
- ✅ Error rate <1% in first hour
- ✅ Response time within baseline +20%
- ✅ No critical exceptions in logs
- ✅ Resource usage (CPU/memory) within expected range
- ✅ Application Insights receiving telemetry
- ✅ Agent applications successfully calling new version

**Automated Smoke Tests:**

```bash
#!/bin/bash
# Production smoke test script

MCP_SERVER_URL="https://mcp-playwright-prod.azurecontainerapps.io"

echo "Test 1: Health endpoint"
curl -f $MCP_SERVER_URL/health || { echo "❌ Health check failed"; exit 1; }

echo "Test 2: MCP tools list"
curl -f -X POST $MCP_SERVER_URL/mcp/tools/list || { echo "❌ Tools list failed"; exit 1; }

echo "Test 3: Sample tool execution"
curl -f -X POST $MCP_SERVER_URL/mcp/tools/call \
  -H "Content-Type: application/json" \
  -d '{"tool":"take_screenshot","parameters":{"url":"https://example.com"}}' \
  || { echo "❌ Tool execution failed"; exit 1; }

echo "✅ All smoke tests passed"
```

---

## Rollback Procedures

### When to Rollback

**Immediate Rollback Triggers (Do Not Wait):**

- ❌ Error rate >10% sustained for 5+ minutes
- ❌ Critical functionality broken (MCP tools failing)
- ❌ Security vulnerability introduced
- ❌ Service unavailable (health checks failing)
- ❌ Data loss or corruption detected

**Consider Rollback (Evaluate Impact):**

- ⚠️ Error rate 5-10% (may be transient, monitor closely)
- ⚠️ Response time >2x baseline (performance regression)
- ⚠️ Memory leak detected (gradual increase over hours)
- ⚠️ Non-critical bugs reported by users

---

### Rollback Procedure (Container Apps)

**Option 1: Instant Rollback (Revert Traffic)**

```bash
#!/bin/bash
# Instant rollback by reverting traffic to old revision

MCP_SERVER="mcp-playwright"
RESOURCE_GROUP="rg-mcp-prod"
CONTAINER_APP="$MCP_SERVER-prod"
PREVIOUS_VERSION="v1.2.3"  # Known-good version

echo "🔄 Initiating rollback to $PREVIOUS_VERSION"

# Step 1: Revert traffic to previous revision
az containerapp ingress traffic set \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision-weight \
    $CONTAINER_APP--$PREVIOUS_VERSION=100

echo "Step 2: Verify rollback successful"
sleep 30  # Allow DNS propagation
curl -f https://$CONTAINER_APP.azurecontainerapps.io/health || { echo "❌ Rollback verification failed"; exit 1; }

echo "✅ Rollback complete. Traffic reverted to $PREVIOUS_VERSION"
echo "Investigate failure cause before attempting upgrade again."
```

**Rollback Time:** 30-60 seconds

---

**Option 2: Full Rollback (Redeploy Previous Version)**

```bash
#!/bin/bash
# Full rollback by redeploying previous container image

MCP_SERVER="mcp-playwright"
NEW_VERSION="v1.3.0"  # Failed version
PREVIOUS_VERSION="v1.2.3"  # Known-good version
RESOURCE_GROUP="rg-mcp-prod"
CONTAINER_APP="$MCP_SERVER-prod"

echo "🔄 Full rollback to $PREVIOUS_VERSION (redeploying image)"

# Step 1: Update container app to previous image
az containerapp update \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --image mcr.azurecr.io/$MCP_SERVER:$PREVIOUS_VERSION

echo "Step 2: Deactivate failed revision"
az containerapp revision deactivate \
  --name $CONTAINER_APP \
  --resource-group $RESOURCE_GROUP \
  --revision $CONTAINER_APP--$NEW_VERSION

echo "Step 3: Verify rollback"
sleep 60
curl -f https://$CONTAINER_APP.azurecontainerapps.io/health || { echo "❌ Rollback failed"; exit 1; }

echo "✅ Full rollback complete"
```

**Rollback Time:** 2-5 minutes

---

### Post-Rollback Actions

**Immediate (First Hour):**

1. ✅ Verify old version is stable (check error rates, response times)
2. ✅ Send incident notification to stakeholders
3. ✅ Preserve failed deployment logs (Application Insights, Container logs)
4. ✅ Document what went wrong (error messages, symptoms, timeline)

**Short-Term (First Day):**

1. ✅ Root cause analysis (investigate why upgrade failed)
2. ✅ Fix identified issues in development
3. ✅ Add regression tests to prevent recurrence
4. ✅ Update upgrade runbook with lessons learned

**Long-Term (First Week):**

1. ✅ Re-test fixed version in dev/staging thoroughly
2. ✅ Plan next upgrade attempt (use canary deployment for safety)
3. ✅ Share post-mortem with team (what happened, what we learned)

---

## Breaking Changes Management

### How to Identify Breaking Changes

**Breaking Changes Checklist:**

- ❌ Removing MCP tools
- ❌ Renaming MCP tools
- ❌ Changing tool parameter names
- ❌ Changing tool parameter types (string → int)
- ❌ Removing tool parameters (even optional ones)
- ❌ Changing response structure (removing fields, changing types)
- ❌ Changing authentication requirements
- ❌ Changing API endpoints

**Non-Breaking Changes:**

- ✅ Adding new MCP tools
- ✅ Adding optional parameters (with defaults)
- ✅ Adding new response fields (without removing old ones)
- ✅ Improving error messages
- ✅ Performance improvements
- ✅ Bug fixes

---

### Deprecation Strategy

**Timeline for Breaking Changes:**

**Month 0: Announce Deprecation**

- Update documentation with deprecation notice
- Add deprecation warnings to API responses
- Notify users via email/Slack/Teams

**Month 1-3: Parallel Support**

- Support both old and new APIs simultaneously
- Log usage of deprecated APIs (identify who needs to migrate)
- Provide migration guide with examples

**Month 4: Final Warning**

- Send final migration reminder to remaining users
- Increase deprecation warning visibility (error-level logs)

**Month 6: Remove Deprecated API**

- Remove old API from codebase
- Increment MAJOR version number
- Update documentation to reflect removal

---

### Backward Compatibility Patterns

**Pattern 1: Parameter Aliasing**

```python
# Support both old and new parameter names
def convert_to_markdown(url=None, source_url=None, format="auto"):
    # 'url' is deprecated, 'source_url' is new name
    actual_url = source_url or url

    if url and not source_url:
        # Log deprecation warning
        logger.warning("Parameter 'url' is deprecated, use 'source_url' instead")

    return markitdown.convert(actual_url, format)
```

**Pattern 2: Response Versioning**

```python
# Support multiple response formats based on client version
def call_tool(tool_name, parameters, api_version="v1"):
    result = execute_tool(tool_name, parameters)

    if api_version == "v1":
        # Old response format (backward-compatible)
        return {"success": True, "data": result}
    elif api_version == "v2":
        # New response format (more details)
        return {"success": True, "data": result, "metadata": {"tool": tool_name, "duration_ms": 150}}
```

---

## Dependency Management

### Python Package Updates

**Strategy:** Update dependencies regularly, but cautiously

**Package Update Workflow:**

**Step 1: Check for Security Vulnerabilities**

```bash
# Scan for known vulnerabilities
pip-audit

# Example output:
# Found 2 vulnerabilities:
# - pillow (8.0.0) - CVE-2021-XXXXX (High severity)
# - urllib3 (1.26.0) - CVE-2021-YYYYY (Medium severity)
```

**Step 2: Review Changelogs**

```bash
# Check what changed in new versions
pip show pillow  # Shows current version
pip index versions pillow  # Shows available versions

# Read changelog before upgrading:
# https://pillow.readthedocs.io/en/stable/releasenotes/
```

**Step 3: Update in Dev Environment**

```bash
# Update specific package
pip install --upgrade pillow==9.0.0

# Update requirements.txt
pip freeze > requirements.txt

# Test thoroughly in dev before staging
pytest tests/
```

**Step 4: Security-Only vs Feature Updates**

| Package Type          | Update Frequency | Strategy                     |
| --------------------- | ---------------- | ---------------------------- |
| Security patches      | Immediately      | Deploy as PATCH version      |
| Bug fixes             | Weekly           | Deploy as PATCH version      |
| Minor version updates | Monthly          | Test in staging, then deploy |
| Major version updates | Quarterly        | Test extensively, plan MAJOR |

---

### Base Image Updates

**Docker Base Image Strategy:**

**Current Images:**

- Playwright MCP: `mcr.microsoft.com/playwright/python:v1.40.0-jammy`
- Other MCP Servers: `python:3.11-slim`

**Update Workflow:**

**Option 1: Pin Specific Version (Recommended for Production)**

```dockerfile
# Pin exact version for reproducibility
FROM python:3.11.6-slim

# Pros: Reproducible builds, controlled updates
# Cons: Manual update process
```

**Option 2: Pin Major.Minor (Auto-Patch Updates)**

```dockerfile
# Auto-update patch versions only
FROM python:3.11-slim

# Pros: Automatic security patches
# Cons: Potential unexpected changes
```

**Option 3: Use Latest (Not Recommended for Production)**

```dockerfile
# Always use latest Python 3
FROM python:3-slim

# Pros: Always up-to-date
# Cons: Unpredictable, may break builds
```

**Recommended Approach:**

```dockerfile
# Dockerfile with explicit version + update comment
FROM python:3.11.6-slim
# Last updated: 2025-12-01
# Update schedule: Monthly (check for security patches)
# Changelog: https://www.python.org/downloads/
```

---

### Terraform Version Management (Terraform MCP)

**Challenge:** Terraform MCP must support multiple Terraform versions

**Solution: Multi-Version Support**

```dockerfile
# Install multiple Terraform versions
FROM hashicorp/terraform:1.6.6 AS tf-1.6
FROM hashicorp/terraform:1.7.0 AS tf-1.7
FROM hashicorp/terraform:1.8.0 AS tf-1.8

# Final image with version switcher
FROM python:3.11-slim
COPY --from=tf-1.6 /bin/terraform /opt/terraform/1.6/terraform
COPY --from=tf-1.7 /bin/terraform /opt/terraform/1.7/terraform
COPY --from=tf-1.8 /bin/terraform /opt/terraform/1.8/terraform

# Symlink to default version
RUN ln -s /opt/terraform/1.6/terraform /usr/local/bin/terraform

# Allow clients to specify version via environment variable
ENV TERRAFORM_VERSION=1.6.6
```

**Client Usage:**

```python
# Agent specifies Terraform version in MCP call
response = mcp_client.call_tool("terraform-mcp", "terraform_plan", {
    "directory": "/path/to/terraform",
    "terraform_version": "1.7.0"  # Optional, defaults to 1.6.6
})
```

---

## Monitoring Upgrade Health

### Key Metrics to Monitor

**Metric 1: Error Rate**

```kusto
// Application Insights query: Error rate by revision
requests
| where timestamp > ago(1h)
| where cloud_RoleName == "mcp-playwright-prod"
| summarize
    TotalRequests = count(),
    FailedRequests = countif(success == false),
    ErrorRate = 100.0 * countif(success == false) / count()
  by bin(timestamp, 5m), cloud_RoleInstance
| render timechart
```

**Healthy:** <1% error rate  
**Warning:** 1-5% error rate  
**Critical:** >5% error rate (rollback immediately)

---

**Metric 2: Response Time**

```kusto
// Application Insights query: Response time percentiles
requests
| where timestamp > ago(1h)
| where cloud_RoleName == "mcp-playwright-prod"
| summarize
    P50 = percentile(duration, 50),
    P95 = percentile(duration, 95),
    P99 = percentile(duration, 99)
  by bin(timestamp, 5m), cloud_RoleInstance
| render timechart
```

**Healthy:** P95 within baseline ±20%  
**Warning:** P95 baseline +20% to +50%  
**Critical:** P95 >2x baseline (rollback immediately)

---

**Metric 3: Resource Usage**

```kusto
// Container Apps metrics: CPU and memory usage
performanceCounters
| where timestamp > ago(1h)
| where name == "% Processor Time" or name == "Available Bytes"
| summarize
    AvgCPU = avg(value),
    AvgMemoryMB = avg(value) / 1024 / 1024
  by bin(timestamp, 5m), cloud_RoleInstance
| render timechart
```

**Healthy:** CPU <70%, Memory <80%  
**Warning:** CPU 70-90%, Memory 80-90%  
**Critical:** CPU >90% sustained 5+ min, Memory >90% (potential OOM)

---

### Automated Health Checks

**Health Check Script (Run Every 5 Minutes During Upgrade):**

```python
import requests
import time
from azure.monitor.query import LogsQueryClient

def check_mcp_server_health(server_url, workspace_id):
    """
    Comprehensive health check for MCP server after upgrade.
    Returns True if healthy, False if rollback needed.
    """

    # Check 1: Health endpoint
    try:
        response = requests.get(f"{server_url}/health", timeout=10)
        if response.status_code != 200:
            print(f"❌ Health check failed: {response.status_code}")
            return False
    except Exception as e:
        print(f"❌ Health endpoint unreachable: {e}")
        return False

    # Check 2: Error rate (Application Insights)
    client = LogsQueryClient(credential=DefaultAzureCredential())
    query = """
    requests
    | where timestamp > ago(10m)
    | summarize ErrorRate = 100.0 * countif(success == false) / count()
    """
    result = client.query_workspace(workspace_id, query, timespan="PT10M")
    error_rate = result.tables[0].rows[0][0]

    if error_rate > 5.0:
        print(f"❌ Error rate too high: {error_rate}% (threshold: 5%)")
        return False

    # Check 3: Response time
    query = """
    requests
    | where timestamp > ago(10m)
    | summarize P95 = percentile(duration, 95)
    """
    result = client.query_workspace(workspace_id, query, timespan="PT10M")
    p95_duration = result.tables[0].rows[0][0]

    baseline_p95 = 2000  # 2 seconds baseline
    if p95_duration > baseline_p95 * 2:
        print(f"❌ Response time too slow: {p95_duration}ms (threshold: {baseline_p95*2}ms)")
        return False

    print(f"✅ Health check passed (error rate: {error_rate}%, P95: {p95_duration}ms)")
    return True

# Usage during upgrade
if not check_mcp_server_health("https://mcp-playwright-prod.azurecontainerapps.io", workspace_id):
    print("🔄 Initiating automatic rollback...")
    rollback_to_previous_version()
```

---

## Common Upgrade Issues

### Issue 1: Cold Start Latency After Upgrade

**Symptoms:**

- First request takes 5-10 seconds (normal: <1 second)
- Subsequent requests fast (normal latency)
- Affects new replicas after scaling events

**Root Cause:**

- Container startup time (installing packages, initializing libraries)
- No connection pooling (reconnects to databases/services on each request)

**Solution:**

```python
# Warm up critical connections at startup (before handling requests)
from flask import Flask

app = Flask(__name__)

@app.before_first_request
def warmup():
    """Initialize connections and caches before handling traffic."""
    # Warm up Playwright browser
    from playwright.sync_api import sync_playwright
    with sync_playwright() as p:
        browser = p.chromium.launch()
        browser.close()

    # Pre-connect to Azure services
    from azure.identity import DefaultAzureCredential
    credential = DefaultAzureCredential()
    credential.get_token("https://management.azure.com/.default")

    print("✅ Warmup complete, ready to handle requests")
```

---

### Issue 2: Memory Leak in New Version

**Symptoms:**

- Memory usage gradually increases over hours/days
- Eventually triggers OOM (Out of Memory) crash
- Restarts temporarily fix the issue

**Root Cause:**

- Unreleased resources (browser instances, file handles, network connections)
- Large objects not garbage collected
- Circular references preventing cleanup

**Diagnosis:**

```python
# Add memory profiling to identify leaks
import tracemalloc
import gc

tracemalloc.start()

# Take snapshot before handling request
snapshot_before = tracemalloc.take_snapshot()

# Handle request
result = handle_mcp_request(tool, params)

# Take snapshot after handling request
snapshot_after = tracemalloc.take_snapshot()

# Compare snapshots to find leaks
top_stats = snapshot_after.compare_to(snapshot_before, 'lineno')
for stat in top_stats[:10]:
    print(stat)  # Shows top 10 memory allocations
```

**Solution:**

```python
# Example fix: Ensure browser cleanup (Playwright MCP)
from playwright.sync_api import sync_playwright

def take_screenshot(url):
    with sync_playwright() as p:
        browser = p.chromium.launch()
        try:
            page = browser.new_page()
            page.goto(url)
            screenshot = page.screenshot()
            return screenshot
        finally:
            browser.close()  # ALWAYS close browser (even on exception)
```

---

### Issue 3: Dependency Conflict After Upgrade

**Symptoms:**

- Container fails to start after upgrade
- Import errors in logs: `ModuleNotFoundError` or `ImportError`
- Version conflicts: `package-a requires package-b<2.0, but 2.1 is installed`

**Root Cause:**

- Incompatible package versions in requirements.txt
- Transitive dependency conflicts (package A and B both depend on package C, different versions)

**Diagnosis:**

```bash
# Check for dependency conflicts
pip install -r requirements.txt --dry-run

# Example output:
# ERROR: package-a 1.0 requires package-c<2.0, but you have package-c 2.1
```

**Solution:**

```bash
# Pin specific versions to avoid conflicts
# requirements.txt
package-a==1.0.0
package-b==2.3.0
package-c==1.9.0  # Pin to version compatible with package-a

# Use pip-tools to generate locked requirements
pip-compile requirements.in --output-file requirements.txt
```

---

### Issue 4: Configuration Mismatch Between Environments

**Symptoms:**

- Works in dev/staging, fails in production
- Different behavior across environments (same code, different results)
- Environment variable not set or has wrong value

**Root Cause:**

- Production environment missing configuration
- Environment variables not updated after code change
- Secrets not synchronized across environments

**Solution:**

```bash
# Validate environment configuration before deployment
#!/bin/bash
# pre-deploy-check.sh

REQUIRED_VARS=("APPLICATION_INSIGHTS_CONNECTION_STRING" "KEY_VAULT_NAME" "GITHUB_PAT")

echo "Validating environment configuration..."
for var in "${REQUIRED_VARS[@]}"; do
    if [ -z "${!var}" ]; then
        echo "❌ Required environment variable '$var' not set"
        exit 1
    fi
done

echo "✅ All required environment variables present"
```

---

## Summary and Recommendations

### Upgrade Strategy by Risk Level

| Change Type              | Risk | Recommended Strategy     | Testing Required       |
| ------------------------ | ---- | ------------------------ | ---------------------- |
| Patch (bug fixes)        | Low  | Rolling update           | Dev + smoke tests      |
| Minor (new features)     | Low  | Rolling update           | Dev + staging          |
| Major (breaking changes) | High | Blue-green + canary      | Dev + staging + canary |
| Security patches         | Low  | Immediate rolling update | Dev only (expedited)   |
| Dependency updates       | Med  | Canary deployment        | Dev + staging + canary |

---

### Upgrade Checklist (Use for Every Upgrade)

**Pre-Deployment:**

- [ ] Version number updated (MAJOR.MINOR.PATCH)
- [ ] Changelog updated with changes
- [ ] Breaking changes documented (if any)
- [ ] Container image built and tagged
- [ ] Pushed to Azure Container Registry
- [ ] Tests passing in dev environment
- [ ] Tests passing in staging environment
- [ ] Stakeholders notified (maintenance window if needed)

**During Deployment:**

- [ ] Rollback plan ready (know how to revert)
- [ ] Monitoring dashboard open (Application Insights)
- [ ] Health checks passing (all replicas healthy)
- [ ] Error rate within threshold (<1%)
- [ ] Response time within baseline (+20%)
- [ ] Resource usage normal (CPU <70%, Memory <80%)

**Post-Deployment:**

- [ ] Smoke tests passed in production
- [ ] Agent applications validated (can call new version)
- [ ] No critical errors in logs (first 1 hour)
- [ ] Metrics stable (error rate, latency, resource usage)
- [ ] Old revision deactivated (but kept for rollback)
- [ ] Documentation updated (deployment notes, version history)

---

### Next Steps

1. **Implement Automated Testing:**

   - Set up CI/CD pipeline with automated tests
   - Add integration tests for each MCP server
   - Configure load testing in staging environment

2. **Set Up Monitoring:**

   - Create Application Insights dashboards for each MCP server
   - Configure alert rules for error rate, latency, resource usage
   - Set up automated health checks during deployments

3. **Document Your Process:**

   - Create runbook for your specific environment
   - Document lessons learned from past upgrades
   - Maintain changelog for all MCP server versions

4. **Practice Rollbacks:**
   - Test rollback procedure in staging (quarterly)
   - Ensure team knows how to rollback quickly
   - Keep rollback scripts up-to-date

---

**Questions or Need Help?**

- Review Azure Container Apps documentation: https://learn.microsoft.com/azure/container-apps/
- Review Docker best practices: https://docs.docker.com/develop/dev-best-practices/
- Review semantic versioning spec: https://semver.org/
