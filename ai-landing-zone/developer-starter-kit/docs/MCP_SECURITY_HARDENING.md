# MCP Security Hardening Guide

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Reading Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

- **MCP (Model Context Protocol)**: Protocol enabling AI agents to interact with external tools and services
- **PAT (Personal Access Token)**: Authentication credential for GitHub/Azure DevOps APIs
- **Key Vault**: Azure service for securely storing secrets, keys, and certificates
- **Managed Identity**: Azure AD identity automatically managed by Azure platform
- **Rate Limiting**: Technique to control the number of requests a user can make in a timeframe
- **Circuit Breaker**: Design pattern that prevents cascading failures by stopping calls to failing services
- **TLS (Transport Layer Security)**: Cryptographic protocol ensuring secure communication over networks
- **RBAC (Role-Based Access Control)**: Azure security model for managing resource access

---

## What is MCP Security Hardening?

**In Simple Terms:** MCP Security Hardening is the process of making your deployed MCP servers secure, reliable, and compliant with security best practices. Think of it like adding locks, alarms, and safety measures to your house—you're protecting your AI infrastructure from unauthorized access, abuse, and failures.

**Why It Matters:**

- MCP servers handle sensitive data (API keys, tokens, user queries)
- Without proper security, your agents could be exploited or abused
- Compliance requirements (GDPR, HIPAA) mandate secure handling of data
- Production systems need resilience against attacks and failures

---

## Table of Contents

1. [Security Architecture Overview](#security-architecture-overview)
2. [Key Vault Integration](#key-vault-integration)
3. [Rate Limiting Configuration](#rate-limiting-configuration)
4. [Circuit Breaker Patterns](#circuit-breaker-patterns)
5. [Audit Logging](#audit-logging)
6. [TLS/HTTPS Enforcement](#tlshttps-enforcement)
7. [RBAC and Least Privilege](#rbac-and-least-privilege)
8. [Security Monitoring](#security-monitoring)
9. [Best Practices](#best-practices)
10. [Troubleshooting](#troubleshooting)

---

## Security Architecture Overview

### Security Layers

```
┌─────────────────────────────────────────────────────────────┐
│                   AI Agent Application                       │
│              (Client with Circuit Breaker)                   │
└────────────────────────┬────────────────────────────────────┘
                         │ HTTPS/TLS 1.2+
                         ↓
┌─────────────────────────────────────────────────────────────┐
│              Azure Container Apps Ingress                    │
│         (Rate Limiting, CORS, TLS Termination)              │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ↓
┌─────────────────────────────────────────────────────────────┐
│                    MCP Server Container                      │
│  • Managed Identity Authentication                          │
│  • Audit Logging to Application Insights                   │
│  • Secret Retrieval from Key Vault                         │
└────────────────────────┬────────────────────────────────────┘
                         │
                         ↓
┌─────────────────────────────────────────────────────────────┐
│                    Azure Key Vault                           │
│         (PATs, API Keys, Connection Strings)                │
└─────────────────────────────────────────────────────────────┘
```

### Security Principles

1. **Zero Trust**: Never trust, always verify every request
2. **Defense in Depth**: Multiple security layers (not just one)
3. **Least Privilege**: Grant minimum necessary permissions
4. **Fail Secure**: Default to denying access on errors
5. **Audit Everything**: Log all security-relevant events

---

## Key Vault Integration

### Overview

Azure Key Vault securely stores sensitive credentials (GitHub PATs, Azure DevOps PATs, API keys) instead of environment variables or configuration files.

### Implementation

#### 1. Create Key Vault Secrets

```bash
# Create Key Vault (if not exists)
az keyvault create \
  --name "kv-mcp-${PROJECT_NAME}-${ENVIRONMENT}" \
  --resource-group "$RESOURCE_GROUP" \
  --location "$LOCATION" \
  --enable-rbac-authorization true

# Store GitHub PAT
az keyvault secret set \
  --vault-name "kv-mcp-${PROJECT_NAME}-${ENVIRONMENT}" \
  --name "github-pat" \
  --value "$GITHUB_PAT"

# Store Azure DevOps PAT
az keyvault secret set \
  --vault-name "kv-mcp-${PROJECT_NAME}-${ENVIRONMENT}" \
  --name "azure-devops-pat" \
  --value "$AZURE_DEVOPS_PAT"
```

#### 2. Grant Managed Identity Access

```bash
# Get MCP server managed identity (SHARED naming)
# Note: MCP servers are now shared across projects for cost optimization
IDENTITY_ID=$(az containerapp show \
  --name "mcp-github-shared-${ENVIRONMENT}" \
  --resource-group "$RESOURCE_GROUP" \
  --query "identity.principalId" \
  --output tsv)

# Grant "Key Vault Secrets User" role
az role assignment create \
  --assignee "$IDENTITY_ID" \
  --role "Key Vault Secrets User" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.KeyVault/vaults/kv-mcp-${PROJECT_NAME}-${ENVIRONMENT}"
```

#### 3. Retrieve Secrets in MCP Server (Python Example)

```python
from azure.identity import ManagedIdentityCredential
from azure.keyvault.secrets import SecretClient
import os

# Initialize Key Vault client with managed identity
credential = ManagedIdentityCredential()
vault_url = f"https://kv-mcp-{os.getenv('PROJECT_NAME')}-{os.getenv('ENVIRONMENT')}.vault.azure.net"
client = SecretClient(vault_url=vault_url, credential=credential)

# Retrieve GitHub PAT securely
github_pat = client.get_secret("github-pat").value

# Use PAT for GitHub API authentication
headers = {
    "Authorization": f"Bearer {github_pat}",
    "Accept": "application/vnd.github+json"
}
```

#### 4. Environment Variables Configuration

```bash
# In Container App configuration
--env-vars \
  "KEY_VAULT_NAME=kv-mcp-${PROJECT_NAME}-${ENVIRONMENT}" \
  "GITHUB_PAT_SECRET_NAME=github-pat" \
  "AZURE_DEVOPS_PAT_SECRET_NAME=azure-devops-pat"
```

### Security Benefits

✅ **No secrets in code or configuration files**  
✅ **Centralized secret management and rotation**  
✅ **Audit trail of secret access via Key Vault logs**  
✅ **Automatic secret rotation support**  
✅ **Managed identity eliminates password management**

---

## Rate Limiting Configuration

### Overview

Rate limiting prevents abuse by restricting the number of requests a client can make within a time window (e.g., 100 requests per minute).

### Implementation

#### 1. Container Apps Rate Limiting (Ingress Level)

```bash
# Configure rate limiting at ingress level
az containerapp ingress update \
  --name "mcp-github-${PROJECT_NAME}-${ENVIRONMENT}" \
  --resource-group "$RESOURCE_GROUP" \
  --set-rate-limit requests=100 period=60
```

#### 2. Application-Level Rate Limiting (Python Example)

```python
from functools import wraps
from datetime import datetime, timedelta
from collections import defaultdict
import time

# Simple in-memory rate limiter
class RateLimiter:
    def __init__(self, max_calls: int, period: int):
        self.max_calls = max_calls  # Maximum requests
        self.period = period  # Time window in seconds
        self.calls = defaultdict(list)

    def is_allowed(self, client_id: str) -> bool:
        now = datetime.now()
        cutoff = now - timedelta(seconds=self.period)

        # Remove old entries
        self.calls[client_id] = [
            timestamp for timestamp in self.calls[client_id]
            if timestamp > cutoff
        ]

        # Check if under limit
        if len(self.calls[client_id]) < self.max_calls:
            self.calls[client_id].append(now)
            return True

        return False

# Decorator for rate-limited endpoints
rate_limiter = RateLimiter(max_calls=100, period=60)

def rate_limit(func):
    @wraps(func)
    def wrapper(*args, **kwargs):
        # Extract client identifier (IP, API key, etc.)
        client_id = kwargs.get('client_id', 'default')

        if not rate_limiter.is_allowed(client_id):
            return {
                "error": "Rate limit exceeded",
                "retry_after": 60,
                "limit": 100,
                "period": "60 seconds"
            }, 429

        return func(*args, **kwargs)
    return wrapper

# Apply to MCP endpoints
@app.route('/mcp/tools/call', methods=['POST'])
@rate_limit
def handle_mcp_tool_call(client_id=None):
    # Process MCP tool call
    pass
```

#### 3. Rate Limit Response Headers

```python
from flask import make_response

def add_rate_limit_headers(response, client_id: str):
    """Add rate limit information to response headers"""
    remaining = rate_limiter.max_calls - len(rate_limiter.calls.get(client_id, []))

    response.headers['X-RateLimit-Limit'] = str(rate_limiter.max_calls)
    response.headers['X-RateLimit-Remaining'] = str(remaining)
    response.headers['X-RateLimit-Reset'] = str(int(time.time()) + rate_limiter.period)

    return response
```

### Rate Limiting Strategy

| MCP Server Type      | Requests/Minute | Reasoning                                   |
| -------------------- | --------------- | ------------------------------------------- |
| GitHub MCP           | 100             | GitHub API has 5000/hour limit (83/min)     |
| Azure DevOps MCP     | 100             | Azure DevOps has burst limits               |
| Azure Pricing MCP    | 200             | Read-only, higher throughput safe           |
| Microsoft Learn Docs | 150             | Documentation queries, moderate limit       |
| SQL Server MCP       | 50              | Database queries, lower to prevent overload |

---

## Circuit Breaker Patterns

### Overview

Circuit breakers prevent cascading failures by automatically stopping calls to failing MCP servers and allowing time for recovery.

**Think of it like:** An electrical circuit breaker in your house—when there's a fault, it "trips" to prevent damage, then can be reset after the problem is fixed.

### Circuit Breaker States

```
        Closed (Normal)
             │
             │ Failures ≥ Threshold
             ↓
         Open (Blocking)
             │
             │ After Timeout Period
             ↓
        Half-Open (Testing)
             │
             ├─ Success → Closed
             └─ Failure → Open
```

### Implementation (Python Example)

```python
from enum import Enum
from datetime import datetime, timedelta
from typing import Callable, Any
import logging

class CircuitState(Enum):
    CLOSED = "closed"      # Normal operation
    OPEN = "open"          # Blocking calls
    HALF_OPEN = "half_open"  # Testing recovery

class CircuitBreaker:
    """Circuit breaker for MCP server calls"""

    def __init__(
        self,
        failure_threshold: int = 5,
        recovery_timeout: int = 60,
        expected_exception: type = Exception
    ):
        self.failure_threshold = failure_threshold
        self.recovery_timeout = recovery_timeout
        self.expected_exception = expected_exception

        self.failure_count = 0
        self.last_failure_time = None
        self.state = CircuitState.CLOSED

        self.logger = logging.getLogger(__name__)

    def call(self, func: Callable, *args, **kwargs) -> Any:
        """Execute function with circuit breaker protection"""

        if self.state == CircuitState.OPEN:
            # Check if enough time has passed to try again
            if self._should_attempt_reset():
                self.state = CircuitState.HALF_OPEN
                self.logger.info("Circuit breaker entering HALF_OPEN state")
            else:
                raise Exception(
                    f"Circuit breaker is OPEN. "
                    f"Retry after {self._time_until_retry()} seconds"
                )

        try:
            result = func(*args, **kwargs)
            self._on_success()
            return result

        except self.expected_exception as e:
            self._on_failure()
            raise

    def _on_success(self):
        """Handle successful call"""
        self.failure_count = 0
        if self.state == CircuitState.HALF_OPEN:
            self.state = CircuitState.CLOSED
            self.logger.info("Circuit breaker reset to CLOSED state")

    def _on_failure(self):
        """Handle failed call"""
        self.failure_count += 1
        self.last_failure_time = datetime.now()

        if self.failure_count >= self.failure_threshold:
            self.state = CircuitState.OPEN
            self.logger.warning(
                f"Circuit breaker tripped to OPEN state after "
                f"{self.failure_count} failures"
            )

    def _should_attempt_reset(self) -> bool:
        """Check if enough time has passed to try recovery"""
        if self.last_failure_time is None:
            return False

        return datetime.now() >= (
            self.last_failure_time + timedelta(seconds=self.recovery_timeout)
        )

    def _time_until_retry(self) -> int:
        """Calculate seconds until retry is allowed"""
        if self.last_failure_time is None:
            return 0

        retry_time = self.last_failure_time + timedelta(seconds=self.recovery_timeout)
        delta = retry_time - datetime.now()

        return max(0, int(delta.total_seconds()))

# Usage in MCP client
github_circuit = CircuitBreaker(failure_threshold=5, recovery_timeout=60)

def call_github_mcp(tool_name: str, parameters: dict):
    """Call GitHub MCP with circuit breaker protection"""

    def _make_call():
        response = requests.post(
            f"{GITHUB_MCP_URL}/mcp/tools/call",
            json={"tool": tool_name, "parameters": parameters},
            timeout=30
        )
        response.raise_for_status()
        return response.json()

    try:
        return github_circuit.call(_make_call)
    except Exception as e:
        logging.error(f"GitHub MCP call failed: {e}")
        # Fallback logic or return cached data
        return {"error": "Service temporarily unavailable", "retry": True}
```

### Circuit Breaker Configuration

| Parameter                     | Value                  | Reasoning                                       |
| ----------------------------- | ---------------------- | ----------------------------------------------- |
| Failure Threshold             | 5 consecutive failures | Balance between sensitivity and false positives |
| Recovery Timeout              | 60 seconds             | Allow time for transient issues to resolve      |
| Success Threshold (Half-Open) | 1 success              | Quick recovery on first successful call         |

### Monitoring Circuit Breaker State

```python
@app.route('/health/circuit-breakers', methods=['GET'])
def get_circuit_breaker_status():
    """Endpoint to monitor circuit breaker states"""
    return {
        "github_mcp": {
            "state": github_circuit.state.value,
            "failure_count": github_circuit.failure_count,
            "time_until_retry": github_circuit._time_until_retry()
        },
        "azure_devops_mcp": {
            "state": azure_devops_circuit.state.value,
            "failure_count": azure_devops_circuit.failure_count,
            "time_until_retry": azure_devops_circuit._time_until_retry()
        }
    }
```

---

## Audit Logging

### Overview

Comprehensive audit logging captures all MCP tool invocations, enabling compliance monitoring, security analysis, and troubleshooting.

### What to Log

✅ **Security Events:**

- Authentication attempts (success/failure)
- Authorization decisions (allowed/denied)
- Secret access from Key Vault
- Rate limit violations
- Circuit breaker state changes

✅ **Operational Events:**

- MCP tool invocations (tool name, parameters metadata)
- Request/response timing and status codes
- Error conditions and exceptions
- Health check results

❌ **What NOT to Log:**

- Sensitive user data (PII, credentials, API keys)
- Full request/response bodies with sensitive content
- Decrypted secrets or passwords

### Implementation (Application Insights)

#### 1. Configure Application Insights

```python
from opencensus.ext.azure.log_exporter import AzureLogHandler
from opencensus.ext.azure import metrics_exporter
import logging
import os

# Initialize Application Insights
app_insights_conn = os.getenv('APPLICATIONINSIGHTS_CONNECTION_STRING')

logger = logging.getLogger(__name__)
logger.addHandler(AzureLogHandler(connection_string=app_insights_conn))
logger.setLevel(logging.INFO)

# Custom dimensions for structured logging
def log_mcp_invocation(tool_name: str, client_id: str, duration_ms: int, success: bool):
    """Log MCP tool invocation with structured data"""
    properties = {
        'custom_dimensions': {
            'mcp_server': os.getenv('MCP_SERVER_NAME'),
            'tool_name': tool_name,
            'client_id': client_id,
            'duration_ms': duration_ms,
            'success': success,
            'environment': os.getenv('ENVIRONMENT')
        }
    }

    if success:
        logger.info(f"MCP tool invoked: {tool_name}", extra=properties)
    else:
        logger.error(f"MCP tool failed: {tool_name}", extra=properties)
```

#### 2. Audit Logging Middleware

```python
from functools import wraps
import time
import uuid

def audit_log(func):
    """Decorator to audit log all MCP tool calls"""
    @wraps(func)
    def wrapper(*args, **kwargs):
        request_id = str(uuid.uuid4())
        start_time = time.time()

        # Log request start
        logger.info(
            f"MCP request started: {func.__name__}",
            extra={
                'custom_dimensions': {
                    'request_id': request_id,
                    'function': func.__name__,
                    'event_type': 'request_start'
                }
            }
        )

        try:
            result = func(*args, **kwargs)
            duration_ms = int((time.time() - start_time) * 1000)

            # Log successful completion
            log_mcp_invocation(
                tool_name=func.__name__,
                client_id=kwargs.get('client_id', 'unknown'),
                duration_ms=duration_ms,
                success=True
            )

            return result

        except Exception as e:
            duration_ms = int((time.time() - start_time) * 1000)

            # Log failure with error details
            logger.error(
                f"MCP request failed: {func.__name__} - {str(e)}",
                extra={
                    'custom_dimensions': {
                        'request_id': request_id,
                        'function': func.__name__,
                        'error_type': type(e).__name__,
                        'duration_ms': duration_ms,
                        'event_type': 'request_error'
                    }
                }
            )
            raise

    return wrapper

# Apply to MCP endpoints
@app.route('/mcp/tools/call', methods=['POST'])
@audit_log
def handle_mcp_tool_call():
    # Process MCP tool call
    pass
```

#### 3. Key Vault Access Logging

```python
def log_secret_access(secret_name: str, success: bool):
    """Log Key Vault secret access for audit compliance"""
    logger.info(
        f"Key Vault secret accessed: {secret_name}",
        extra={
            'custom_dimensions': {
                'secret_name': secret_name,
                'success': success,
                'event_type': 'secret_access',
                'timestamp': datetime.utcnow().isoformat()
            }
        }
    )

# Usage
try:
    github_pat = client.get_secret("github-pat").value
    log_secret_access("github-pat", success=True)
except Exception as e:
    log_secret_access("github-pat", success=False)
    raise
```

### Application Insights Queries

```kusto
// MCP tool invocation summary (last 24 hours)
traces
| where timestamp > ago(24h)
| where customDimensions.mcp_server != ""
| summarize
    TotalCalls = count(),
    SuccessfulCalls = countif(customDimensions.success == "True"),
    FailedCalls = countif(customDimensions.success == "False"),
    AvgDuration = avg(toreal(customDimensions.duration_ms))
    by tostring(customDimensions.tool_name)
| project
    ToolName = customDimensions_tool_name,
    TotalCalls,
    SuccessRate = round((SuccessfulCalls * 100.0 / TotalCalls), 2),
    AvgDurationMs = round(AvgDuration, 0)
| order by TotalCalls desc

// Rate limit violations
traces
| where timestamp > ago(1h)
| where message contains "Rate limit exceeded"
| summarize Count = count() by tostring(customDimensions.client_id)
| order by Count desc

// Circuit breaker events
traces
| where timestamp > ago(6h)
| where message contains "Circuit breaker"
| project
    timestamp,
    Message = message,
    MCPServer = tostring(customDimensions.mcp_server),
    State = tostring(customDimensions.circuit_state)
| order by timestamp desc
```

---

## TLS/HTTPS Enforcement

### Overview

All MCP communication must use HTTPS with TLS 1.2 or higher to prevent eavesdropping and man-in-the-middle attacks.

### Container Apps TLS Configuration

```bash
# Verify TLS settings (automatically enforced by Azure Container Apps)
az containerapp ingress show \
  --name "mcp-github-${PROJECT_NAME}-${ENVIRONMENT}" \
  --resource-group "$RESOURCE_GROUP" \
  --query "{transport: transport, allowInsecure: allowInsecure}"

# Expected output:
# {
#   "transport": "http2",
#   "allowInsecure": false
# }
```

### Client-Side TLS Verification (Python)

```python
import requests
from requests.adapters import HTTPAdapter
from urllib3.util.ssl_ import create_urllib3_context

class TLSAdapter(HTTPAdapter):
    """Enforce TLS 1.2+ for all HTTPS requests"""

    def init_poolmanager(self, *args, **kwargs):
        ctx = create_urllib3_context()
        ctx.minimum_version = ssl.TLSVersion.TLSv1_2
        ctx.maximum_version = ssl.TLSVersion.TLSv1_3
        kwargs['ssl_context'] = ctx
        return super().init_poolmanager(*args, **kwargs)

# Use in MCP client
session = requests.Session()
session.mount('https://', TLSAdapter())

# All requests will enforce TLS 1.2+
response = session.get(f"{MCP_URL}/health")
```

### Certificate Expiration Monitoring

```bash
# Query certificate expiration date
echo | openssl s_client -servername mcp-github-myproject-dev.azurecontainerapps.io \
  -connect mcp-github-myproject-dev.azurecontainerapps.io:443 2>/dev/null \
  | openssl x509 -noout -dates

# Expected output:
# notBefore=Nov 15 00:00:00 2025 GMT
# notAfter=Nov 15 23:59:59 2026 GMT
```

### Security Headers

```python
from flask import Flask, make_response

app = Flask(__name__)

@app.after_request
def add_security_headers(response):
    """Add security headers to all responses"""
    response.headers['Strict-Transport-Security'] = 'max-age=31536000; includeSubDomains'
    response.headers['X-Content-Type-Options'] = 'nosniff'
    response.headers['X-Frame-Options'] = 'DENY'
    response.headers['X-XSS-Protection'] = '1; mode=block'
    response.headers['Content-Security-Policy'] = "default-src 'self'"

    return response
```

---

## RBAC and Least Privilege

### Overview

Grant MCP servers only the minimum permissions required to perform their functions using Azure RBAC and managed identities.

### Permission Matrix

| MCP Server           | Azure Resource | Required Role          | Justification              |
| -------------------- | -------------- | ---------------------- | -------------------------- |
| GitHub MCP           | Key Vault      | Key Vault Secrets User | Retrieve GitHub PAT        |
| Azure DevOps MCP     | Key Vault      | Key Vault Secrets User | Retrieve Azure DevOps PAT  |
| Azure MCP            | Subscription   | Reader                 | List resources (read-only) |
| Azure Pricing MCP    | None           | N/A                    | Uses public API            |
| Microsoft Learn Docs | None           | N/A                    | Uses public API            |

### RBAC Assignment Best Practices

```bash
# ✅ GOOD: Scope to specific Key Vault
az role assignment create \
  --assignee "$IDENTITY_ID" \
  --role "Key Vault Secrets User" \
  --scope "/subscriptions/$SUB_ID/resourceGroups/$RG/providers/Microsoft.KeyVault/vaults/$KV_NAME"

# ❌ BAD: Scope to entire resource group (too broad)
az role assignment create \
  --assignee "$IDENTITY_ID" \
  --role "Contributor" \
  --scope "/subscriptions/$SUB_ID/resourceGroups/$RG"
```

### Validate Least Privilege

```bash
# List all role assignments for MCP server identity
az role assignment list \
  --assignee "$IDENTITY_ID" \
  --output table

# Expected output: Only specific, scoped permissions
# Principal                             Role                      Scope
# ====================================  ========================  ===================
# mcp-github-myproject-dev              Key Vault Secrets User    /subscriptions/.../vaults/kv-...
```

---

## Security Monitoring

### Real-Time Alerts

#### 1. Rate Limit Violations Alert

```kusto
// Alert when rate limit exceeded > 10 times in 5 minutes
traces
| where timestamp > ago(5m)
| where message contains "Rate limit exceeded"
| summarize Count = count()
| where Count > 10
```

#### 2. Authentication Failures Alert

```kusto
// Alert on multiple authentication failures
traces
| where timestamp > ago(10m)
| where severityLevel == 3  // Error
| where message contains "authentication failed"
| summarize Count = count() by tostring(customDimensions.client_id)
| where Count > 5
```

#### 3. Circuit Breaker Open Alert

```kusto
// Alert when circuit breakers trip
traces
| where timestamp > ago(5m)
| where message contains "Circuit breaker tripped to OPEN"
| project timestamp, MCPServer = tostring(customDimensions.mcp_server)
```

### Security Dashboards

Create Azure Monitor workbook with:

- MCP request volume by server
- Error rate trending (last 24 hours)
- Rate limit violations by client
- Circuit breaker state timeline
- Secret access audit log
- TLS handshake failures

---

## Best Practices

### ✅ DO

1. **Always use managed identities** for authentication (never use passwords)
2. **Store all secrets in Key Vault** (GitHub PATs, Azure DevOps PATs, API keys)
3. **Enable audit logging** on all MCP endpoints
4. **Implement rate limiting** at both ingress and application levels
5. **Use circuit breakers** for all external MCP calls
6. **Enforce TLS 1.2+** for all HTTPS communication
7. **Monitor security metrics** continuously (alerts, dashboards)
8. **Rotate secrets regularly** (every 90 days minimum)
9. **Apply least privilege RBAC** to all managed identities
10. **Test security controls** regularly (penetration testing, red teaming)

### ❌ DON'T

1. **Never log sensitive data** (passwords, API keys, PII)
2. **Never store secrets in environment variables** (use Key Vault)
3. **Never disable TLS verification** (even in development)
4. **Never use overly broad RBAC roles** (e.g., Contributor on subscription)
5. **Never ignore rate limit violations** (indicates potential abuse)
6. **Never skip authentication** for "internal" endpoints
7. **Never use HTTP** (always HTTPS for all MCP communication)
8. **Never share API keys between environments** (dev/staging/prod)

---

## Troubleshooting

### Common Issues and Solutions

#### ❌ **Issue:** MCP server returns "403 Forbidden" when accessing Key Vault

**Cause:** Managed identity doesn't have "Key Vault Secrets User" role

**Solution:**

```bash
# Grant role to managed identity
az role assignment create \
  --assignee "$IDENTITY_ID" \
  --role "Key Vault Secrets User" \
  --scope "/subscriptions/$SUB_ID/resourceGroups/$RG/providers/Microsoft.KeyVault/vaults/$KV_NAME"

# Verify assignment
az role assignment list --assignee "$IDENTITY_ID" --output table
```

---

#### ❌ **Issue:** Rate limit errors even with low request volume

**Cause:** Multiple clients sharing the same identifier

**Solution:**

```python
# Use unique client identifiers (IP + User ID)
def get_client_id(request):
    user_id = request.headers.get('X-User-ID', 'anonymous')
    client_ip = request.remote_addr
    return f"{client_ip}:{user_id}"
```

---

#### ❌ **Issue:** Circuit breaker stuck in OPEN state

**Cause:** Underlying service still failing, recovery timeout too short

**Solution:**

```python
# Increase recovery timeout for persistent issues
circuit_breaker = CircuitBreaker(
    failure_threshold=5,
    recovery_timeout=300  # 5 minutes instead of 60 seconds
)

# Manually reset circuit breaker if needed
circuit_breaker.state = CircuitState.CLOSED
circuit_breaker.failure_count = 0
```

---

#### ❌ **Issue:** Audit logs not appearing in Application Insights

**Cause:** Connection string not configured or invalid

**Solution:**

```bash
# Verify Application Insights connection string
az containerapp show \
  --name "mcp-github-${PROJECT_NAME}-${ENVIRONMENT}" \
  --resource-group "$RESOURCE_GROUP" \
  --query "properties.configuration.secrets" \
  | grep -i "app-insights"

# Update connection string if missing
az containerapp update \
  --name "mcp-github-${PROJECT_NAME}-${ENVIRONMENT}" \
  --resource-group "$RESOURCE_GROUP" \
  --set-env-vars "APPLICATIONINSIGHTS_CONNECTION_STRING=secretref:app-insights-connection-string"
```

---

#### ❌ **Issue:** TLS handshake failures

**Cause:** Client enforcing TLS 1.3 only, server supports TLS 1.2+

**Solution:**

```python
# Allow TLS 1.2 and 1.3
ctx = create_urllib3_context()
ctx.minimum_version = ssl.TLSVersion.TLSv1_2  # Accept 1.2 or higher
ctx.maximum_version = ssl.TLSVersion.TLSv1_3
```

---

## Next Steps

After implementing MCP security hardening:

1. **Test Security Controls** - Run penetration tests and red team exercises
2. **Configure Monitoring Alerts** - Set up Azure Monitor alerts for security events
3. **Document Incident Response** - Create runbooks for security incidents
4. **Schedule Security Audits** - Quarterly reviews of RBAC, secrets, and logs
5. **Implement Tier 2 MCP Servers** - Apply security patterns to new servers

---

## Resources

- [Azure Key Vault Best Practices](https://learn.microsoft.com/azure/key-vault/general/best-practices)
- [Azure Container Apps Security](https://learn.microsoft.com/azure/container-apps/security)
- [Application Insights Security](https://learn.microsoft.com/azure/azure-monitor/app/data-retention-privacy)
- [OWASP API Security Top 10](https://owasp.org/www-project-api-security/)
- [Azure RBAC Best Practices](https://learn.microsoft.com/azure/role-based-access-control/best-practices)
- [Circuit Breaker Pattern](https://learn.microsoft.com/azure/architecture/patterns/circuit-breaker)

---

**Document Version:** 1.0  
**Last Review:** December 1, 2025  
**Next Review:** March 1, 2026
