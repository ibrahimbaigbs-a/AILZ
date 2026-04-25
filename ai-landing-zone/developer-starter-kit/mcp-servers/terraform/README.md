# Terraform MCP Server

**Version:** 1.0.0  
**Purpose:** Infrastructure as Code operations and state inspection  
**Port:** 8080  
**Terraform Version:** 1.6.6

---

## Overview

The Terraform MCP Server provides Infrastructure as Code (IaC) validation, planning, and state inspection capabilities for AI agents, enabling them to work with Terraform configurations safely and efficiently. This is useful for:

- Terraform configuration validation and syntax checking
- Execution plan generation and analysis
- State file inspection and resource discovery
- Configuration formatting and linting
- Infrastructure documentation and analysis

---

## Security Model

### Read-Only Operations

**This server only performs read-only Terraform operations:**

- ✅ `terraform validate` - Validate configuration syntax
- ✅ `terraform plan` - Generate execution plan (no apply)
- ✅ `terraform show` - Inspect state files
- ✅ `terraform fmt` - Format configuration
- ❌ NO `terraform apply` - No infrastructure changes allowed
- ❌ NO `terraform destroy` - No resource deletion allowed

**Purpose:** Prevent accidental or malicious infrastructure modifications by AI agents.

### Isolation

- Each operation runs in isolated temporary workspace
- No state persistence between operations
- Automatic workspace cleanup after execution
- No access to actual cloud credentials (plan only)

---

## Available Tools

### 1. `terraform_validate`

Validate Terraform configuration syntax and structure.

**Parameters:**

- `config_content` (string, required): Terraform configuration (.tf file content)

**Example Request:**

```json
{
  "tool": "terraform_validate",
  "parameters": {
    "config_content": "resource \"azurerm_resource_group\" \"example\" {\n  name     = \"rg-example\"\n  location = \"eastus\"\n}"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "valid": true,
  "diagnostics": [],
  "error_count": 0,
  "warning_count": 0
}
```

### 2. `terraform_plan`

Generate Terraform execution plan showing what would be created/modified/destroyed.

**Parameters:**

- `config_content` (string, required): Terraform configuration (.tf file content)
- `var_file_content` (string, optional): Terraform variables file (.tfvars content)

**Example Request:**

```json
{
  "tool": "terraform_plan",
  "parameters": {
    "config_content": "resource \"azurerm_resource_group\" \"example\" {\n  name     = \"rg-example\"\n  location = \"eastus\"\n}",
    "var_file_content": "resource_group_name = \"rg-custom-name\""
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "plan_output": "Terraform will perform the following actions:\n  # azurerm_resource_group.example will be created...",
  "plan_json": {...},
  "resource_changes": [
    {"address": "azurerm_resource_group.example", "change": {"actions": ["create"]}}
  ]
}
```

### 3. `terraform_show_state`

Inspect Terraform state file and list all managed resources.

**Parameters:**

- `state_content` (string, required): Terraform state file JSON content

**Example Request:**

```json
{
  "tool": "terraform_show_state",
  "parameters": {
    "state_content": "{\"version\": 4, \"terraform_version\": \"1.6.6\", ...}"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "state_json": {...},
  "resources": [
    {"address": "azurerm_resource_group.example", "type": "azurerm_resource_group", "values": {...}}
  ],
  "resource_count": 1
}
```

### 4. `terraform_format`

Format Terraform configuration to canonical style.

**Parameters:**

- `config_content` (string, required): Terraform configuration to format

**Example Request:**

```json
{
  "tool": "terraform_format",
  "parameters": {
    "config_content": "resource   \"azurerm_resource_group\"   \"example\"   {\nname=\"rg-example\"\nlocation=\"eastus\"\n}"
  }
}
```

**Example Response:**

```json
{
  "success": true,
  "formatted_content": "resource \"azurerm_resource_group\" \"example\" {\n  name     = \"rg-example\"\n  location = \"eastus\"\n}",
  "changed": true
}
```

---

## Endpoints

### Health Check

```
GET /health
```

**Response:**

```json
{
  "status": "healthy",
  "server": "terraform-mcp",
  "version": "1.0.0",
  "terraform_version": "Terraform v1.6.6",
  "timeout": 300
}
```

### List Tools

```
GET /mcp/tools/list
```

Returns all available tools with parameter specifications.

### Call Tool

```
POST /mcp/tools/call
```

Execute a specific tool with parameters.

---

## Environment Variables

| Variable                                | Description                 | Required | Default     |
| --------------------------------------- | --------------------------- | -------- | ----------- |
| `MCP_SERVER_NAME`                       | Server identifier           | No       | `terraform` |
| `MCP_HOST`                              | Bind address                | No       | `0.0.0.0`   |
| `MCP_PORT`                              | Port number                 | No       | `8080`      |
| `ENVIRONMENT`                           | Deployment environment      | No       | `dev`       |
| `TERRAFORM_TIMEOUT`                     | Operation timeout (seconds) | No       | `300`       |
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | Application Insights        | No       | None        |
| `TF_IN_AUTOMATION`                      | Terraform automation flag   | No       | `1`         |
| `TF_CLI_ARGS`                           | Terraform CLI arguments     | No       | `-no-color` |

---

## Local Development

### Build Docker Image

```bash
docker build -t mcp-terraform:latest .
```

### Run Locally

```bash
docker run -p 8080:8080 \
  -e MCP_SERVER_NAME=terraform \
  -e ENVIRONMENT=dev \
  mcp-terraform:latest
```

### Test Health Endpoint

```bash
curl http://localhost:8080/health
```

### Test Validate Tool

```bash
curl -X POST http://localhost:8080/mcp/tools/call \
  -H "Content-Type: application/json" \
  -d '{
    "tool": "terraform_validate",
    "parameters": {
      "config_content": "resource \"azurerm_resource_group\" \"example\" {\n  name     = \"rg-example\"\n  location = \"eastus\"\n}"
    }
  }'
```

---

## Usage Examples

### Example 1: Validate Terraform Configuration

**Agent Prompt:**

```
Validate this Terraform config: [terraform code]
```

**MCP Tool Call:**

```python
config = """
resource "azurerm_resource_group" "example" {
  name     = "rg-example"
  location = "eastus"
}
"""

result = mcp_client.call_tool(
    server="terraform",
    tool="terraform_validate",
    parameters={
        "config_content": config
    }
)

is_valid = result['valid']
errors = result['diagnostics']
```

### Example 2: Generate Execution Plan

**Agent Prompt:**

```
What changes would this Terraform config make?
```

**MCP Tool Call:**

```python
config = """
resource "azurerm_resource_group" "example" {
  name     = "rg-example"
  location = "eastus"
}
"""

result = mcp_client.call_tool(
    server="terraform",
    tool="terraform_plan",
    parameters={
        "config_content": config
    }
)

plan_output = result['plan_output']
resource_changes = result['resource_changes']
# Analyze: creates 1 resource group
```

### Example 3: Inspect State File

**Agent Prompt:**

```
What resources are managed in this Terraform state?
```

**MCP Tool Call:**

```python
import json

# Read state file
with open('terraform.tfstate', 'r') as f:
    state_content = f.read()

result = mcp_client.call_tool(
    server="terraform",
    tool="terraform_show_state",
    parameters={
        "state_content": state_content
    }
)

resources = result['resources']
resource_count = result['resource_count']
# Returns: List of managed resources with details
```

### Example 4: Format Configuration

**Agent Prompt:**

```
Format this Terraform code to standard style
```

**MCP Tool Call:**

```python
unformatted_config = """
resource   "azurerm_resource_group"   "example"   {
name="rg-example"
location="eastus"
}
"""

result = mcp_client.call_tool(
    server="terraform",
    tool="terraform_format",
    parameters={
        "config_content": unformatted_config
    }
)

formatted_config = result['formatted_content']
# Returns: Properly formatted Terraform code
```

---

## Monitoring & Logging

### Application Insights Integration

All tool calls are logged to Application Insights with:

- Tool name
- Execution duration
- Success/failure status
- Error details (if failed)

**Example Query (KQL):**

```kusto
traces
| where customDimensions.mcp_server == "terraform"
| where customDimensions.event_type == "tool_call"
| summarize
    TotalOperations = count(),
    AvgDuration = avg(toreal(customDimensions.duration_ms))
    by tostring(customDimensions.tool_name)
```

---

## Error Handling

### Common Errors

**1. Invalid Terraform Syntax**

```json
{
  "success": false,
  "valid": false,
  "diagnostics": [
    {
      "severity": "error",
      "summary": "Missing required argument",
      "detail": "The argument \"location\" is required, but no definition was found."
    }
  ],
  "error_count": 1
}
```

**Solution:** Fix syntax errors in Terraform configuration.

**2. Terraform Init Failed**

```json
{
  "success": false,
  "error": "Terraform init failed",
  "details": "Error: Failed to query available provider packages..."
}
```

**Solution:** Check provider configuration and network connectivity.

**3. Operation Timeout**

```json
{
  "success": false,
  "error": "Command timed out after 300 seconds"
}
```

**Solution:** Simplify configuration or increase `TERRAFORM_TIMEOUT`.

**4. Invalid State File**

```json
{
  "success": false,
  "error": "Invalid state file format"
}
```

**Solution:** Ensure state file is valid JSON from `terraform state pull`.

---

## Security Considerations

### No Destructive Operations

- Only `validate`, `plan`, `show`, `fmt` allowed
- No `apply` or `destroy` operations
- No cloud provider credentials required
- Plans generated in isolation

### Workspace Isolation

- Each operation runs in temporary directory
- Automatic cleanup after execution
- No state file persistence
- No cross-operation contamination

### Input Validation

- Configuration syntax validated by Terraform
- No arbitrary command execution
- Timeout limits prevent resource exhaustion

---

## Performance

### Typical Operation Times

- `terraform validate`: ~2-5 seconds
- `terraform plan` (simple): ~5-10 seconds
- `terraform plan` (complex): ~30-60 seconds
- `terraform show`: ~1-2 seconds
- `terraform fmt`: ~1 second

### Resource Usage

- CPU: 0.5-1 cores per operation
- Memory: 512MB - 1GB
- Storage: 100MB (temporary workspaces)
- Timeout: 300 seconds (configurable)

---

## Deployment

### Azure Container Apps

The Terraform MCP server is automatically deployed via `deploy-mcp-servers.sh`:

```bash
./scripts/deploy-mcp-servers.sh \
  "terraform" \
  "myproject" \
  "dev" \
  "rg-myproject-dev" \
  "eastus" \
  "$CONTAINER_APPS_ENV_ID" \
  "$ACR_LOGIN_SERVER" \
  "$APP_INSIGHTS_CONN_STRING"
```

### Scaling Configuration

- Min replicas: 1
- Max replicas: 2
- CPU: 1.0 cores
- Memory: 1.0Gi

---

## Troubleshooting

### Terraform Version Mismatch

**Check Terraform version:**

```bash
az containerapp exec \
  --name mcp-terraform-myproject-dev \
  --resource-group rg-myproject-dev \
  --command terraform version
```

### Operation Timeout

**Increase timeout:**

```bash
az containerapp update \
  --name mcp-terraform-myproject-dev \
  --resource-group rg-myproject-dev \
  --set-env-vars TERRAFORM_TIMEOUT=600
```

### Workspace Cleanup Issues

**Verify workspace directory:**

```bash
docker run -it mcp-terraform:latest /bin/sh

# Inside container
ls -la /tmp/terraform-workspaces
```

---

## Best Practices

### Configuration Validation

- Always validate before generating plan
- Use `terraform fmt` before validation
- Check diagnostics for warnings

### Plan Analysis

- Review resource changes carefully
- Check for unintended deletions
- Verify resource counts

### State Inspection

- Use for documentation and discovery
- Identify managed vs unmanaged resources
- Track resource drift

### Error Handling

- Parse diagnostics for actionable feedback
- Provide remediation suggestions to users
- Log failures for debugging

---

## Limitations

- No `terraform apply` or `terraform destroy` operations
- No cloud provider authentication (plan only, no actual deployment)
- Plans generated without state (shows what would be created, not changes)
- No remote backend support (state must be provided manually)
- Timeout limit: 300 seconds (configurable)
- Single configuration file per operation (no modules)

---

## Use Cases

### 1. Configuration Review

AI agents can validate Terraform configurations before submitting PRs:

```
Agent: "This config is valid. It will create 1 resource group in East US."
```

### 2. Infrastructure Documentation

Generate documentation from state files:

```
Agent: "Your infrastructure has 25 resources: 5 VMs, 3 storage accounts, 2 databases..."
```

### 3. Plan Analysis

Help users understand infrastructure changes:

```
Agent: "This change will modify 3 resources and create 2 new ones. No deletions."
```

### 4. Code Formatting

Automatically format Terraform code:

```
Agent: "I've formatted your Terraform code to match best practices."
```

---

## References

- [Terraform Documentation](https://developer.hashicorp.com/terraform/docs)
- [Terraform CLI Commands](https://developer.hashicorp.com/terraform/cli/commands)
- [Azure Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [MCP Security Hardening Guide](../docs/MCP_SECURITY_HARDENING.md)

---

**Last Updated:** December 1, 2025  
**Maintainer:** AI Landing Zone Team
