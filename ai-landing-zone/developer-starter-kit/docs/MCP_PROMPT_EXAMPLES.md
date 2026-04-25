# MCP Prompt Examples Guide

**Version:** 1.0.0  
**Last Updated:** December 1, 2025  
**Estimated Reading Time:** 20-30 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

| Term                             | Definition                                                                                     |
| -------------------------------- | ---------------------------------------------------------------------------------------------- |
| **MCP (Model Context Protocol)** | A protocol for AI agents to access external tools and data sources via HTTP APIs               |
| **Tool**                         | A specific function provided by an MCP server (e.g., `convert_to_markdown`, `take_screenshot`) |
| **Parameter**                    | Input value required or optional for a tool (e.g., `url`, `query`, `file_extension`)           |
| **Prompt**                       | Natural language instruction given to an AI agent to trigger an MCP tool call                  |
| **Tier 1 MCP Servers**           | High-priority servers (Azure, GitHub, Azure DevOps, Microsoft Learn Docs, Azure Pricing)       |
| **Tier 2 MCP Servers**           | Medium-priority servers (MarkItDown, Playwright, SQL Server, Terraform)                        |

---

## What is This Guide?

This guide provides real-world example prompts for AI agents using MCP servers deployed in the AI Landing Zone. Each example shows:

- ✨ **Agent Prompt**: What the user asks the AI agent
- 🔧 **MCP Tool**: Which MCP server and tool is called
- 📊 **Result**: What the agent returns to the user

**Purpose:** Help developers quickly understand how to leverage MCP servers for common AI agent scenarios.

---

## Table of Contents

1. [Tier 1 MCP Servers](#tier-1-mcp-servers)
   - [Azure MCP](#azure-mcp)
   - [GitHub MCP](#github-mcp)
   - [Azure DevOps MCP](#azure-devops-mcp)
   - [Microsoft Learn Docs MCP](#microsoft-learn-docs-mcp)
   - [Azure Pricing MCP](#azure-pricing-mcp)
2. [Tier 2 MCP Servers](#tier-2-mcp-servers)
   - [MarkItDown MCP](#markitdown-mcp)
   - [Playwright MCP](#playwright-mcp)
   - [SQL Server MCP](#sql-server-mcp)
   - [Terraform MCP](#terraform-mcp)
3. [Multi-Server Scenarios](#multi-server-scenarios)
4. [Advanced Patterns](#advanced-patterns)

---

## Tier 1 MCP Servers

### Azure MCP

**Purpose:** Manage Azure resources, subscriptions, and resource groups

#### Example 1: List Azure Subscriptions

**Agent Prompt:**

```
What Azure subscriptions do I have access to?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="azure",
    tool="list_subscriptions"
)

subscriptions = result['subscriptions']
# Returns: [{"id": "...", "name": "Production", "state": "Enabled"}, ...]
```

**Agent Response:**

```
You have access to 3 Azure subscriptions:
1. Production (Enabled)
2. Development (Enabled)
3. Testing (Enabled)
```

#### Example 2: List Resource Groups

**Agent Prompt:**

```
List all resource groups in my Development subscription
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="azure",
    tool="list_resource_groups",
    parameters={
        "subscription_id": "abc123...",
        "filter": "name contains 'dev'"
    }
)

resource_groups = result['resource_groups']
```

**Agent Response:**

```
Found 5 resource groups in Development:
- rg-webapp-dev (East US)
- rg-database-dev (East US)
- rg-storage-dev (East US 2)
- rg-network-dev (East US)
- rg-monitoring-dev (East US)
```

---

### GitHub MCP

**Purpose:** Repository management, PR reviews, issue tracking

#### Example 1: List Recent Pull Requests

**Agent Prompt:**

```
Show me the latest 5 pull requests in the ai-landing-zone repository
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="github",
    tool="list_pull_requests",
    parameters={
        "owner": "mcaps-microsoft",
        "repo": "ai-first-migrate-ailz",
        "state": "open",
        "limit": 5
    }
)

pull_requests = result['pull_requests']
```

**Agent Response:**

```
Latest 5 open pull requests:
1. #42: "feat: Add Terraform MCP server" by user123 (2 hours ago)
2. #41: "fix: Update deployment script error handling" by user456 (5 hours ago)
3. #40: "docs: Enhance MCP security documentation" by user789 (1 day ago)
4. #39: "feat: Implement Playwright MCP" by user123 (2 days ago)
5. #38: "chore: Update dependencies" by dependabot (3 days ago)
```

#### Example 2: Search Repository Code

**Agent Prompt:**

```
Find all Python files that use the KeyVaultClient class
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="github",
    tool="search_code",
    parameters={
        "query": "KeyVaultClient language:python",
        "repo": "mcaps-microsoft/ai-first-migrate-ailz"
    }
)

code_results = result['items']
```

**Agent Response:**

```
Found 3 files using KeyVaultClient:
1. mcp-servers/common/keyvault_client.py (definition)
2. mcp-servers/azure-pricing/main.py (import)
3. mcp-servers/markitdown/main.py (import)
```

---

### Azure DevOps MCP

**Purpose:** Work items, pipelines, boards integration

#### Example 1: List Work Items

**Agent Prompt:**

```
Show me all active bugs assigned to me
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="azure-devops",
    tool="list_work_items",
    parameters={
        "project": "AILandingZone",
        "query": "[Work Item Type] = 'Bug' AND [State] = 'Active' AND [Assigned To] = @Me",
        "top": 10
    }
)

work_items = result['work_items']
```

**Agent Response:**

```
You have 3 active bugs assigned:
1. Bug #1234: "Deployment script fails with timeout error" (Priority 1)
2. Bug #1235: "Key Vault access denied for MCP servers" (Priority 2)
3. Bug #1236: "Application Insights logs not appearing" (Priority 3)
```

#### Example 2: Get Pipeline Status

**Agent Prompt:**

```
What's the status of the latest build for the main branch?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="azure-devops",
    tool="get_pipeline_runs",
    parameters={
        "project": "AILandingZone",
        "pipeline_id": "42",
        "branch": "refs/heads/main",
        "top": 1
    }
)

pipeline_run = result['runs'][0]
```

**Agent Response:**

```
Latest build for main branch:
- Build #156
- Status: Succeeded ✅
- Started: 2 hours ago
- Duration: 8 minutes 32 seconds
- Triggered by: user123 (manual)
```

---

### Microsoft Learn Docs MCP

**Purpose:** Search and retrieve official Microsoft documentation

#### Example 1: Search Azure Documentation

**Agent Prompt:**

```
How do I configure Azure Key Vault with managed identity?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="microsoft-learn-docs",
    tool="search_docs",
    parameters={
        "query": "Azure Key Vault managed identity configuration",
        "top": 3
    }
)

docs = result['documents']
```

**Agent Response:**

```
Found 3 relevant Microsoft Learn articles:

1. **Assign a Key Vault access policy**
   URL: https://learn.microsoft.com/azure/key-vault/...
   Summary: Learn how to assign managed identity access to Azure Key Vault using RBAC or access policies.

2. **Use Azure managed identities with Azure Key Vault**
   URL: https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/...
   Summary: Tutorial on configuring system-assigned and user-assigned managed identities for Key Vault access.

3. **Azure Key Vault best practices**
   URL: https://learn.microsoft.com/azure/key-vault/general/best-practices
   Summary: Security best practices including managed identity authentication.
```

#### Example 2: Fetch Full Documentation

**Agent Prompt:**

```
Get the complete guide for Azure Container Apps networking
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="microsoft-learn-docs",
    tool="fetch_document",
    parameters={
        "url": "https://learn.microsoft.com/azure/container-apps/networking"
    }
)

full_content = result['markdown']
```

**Agent Response:**

```
Retrieved full documentation (5,234 words):
[Complete markdown content with all sections, code examples, and diagrams]
```

---

### Azure Pricing MCP

**Purpose:** Azure service pricing analysis and cost estimation

#### Example 1: List Service Families

**Agent Prompt:**

```
What Azure service families are available?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="azure-pricing",
    tool="list_service_families"
)

service_families = result['service_families']
```

**Agent Response:**

```
Found 15 Azure service families:
- Compute (Virtual Machines, App Services, Container Apps)
- Databases (SQL Database, Cosmos DB, PostgreSQL)
- Storage (Blob, Files, Queue, Table)
- Networking (Virtual Network, Load Balancer, VPN Gateway)
- AI + Machine Learning (Cognitive Services, Azure OpenAI)
- Analytics (Synapse, Data Factory, Event Hubs)
- ... and 9 more
```

#### Example 2: Calculate Monthly Cost

**Agent Prompt:**

```
How much would it cost to run 10 Standard_D4s_v3 VMs for a month in East US?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="azure-pricing",
    tool="calculate_monthly_cost",
    parameters={
        "service_family": "Compute",
        "product_name": "Virtual Machines Dv3 Series Windows",
        "sku_name": "Standard_D4s_v3",
        "region": "eastus",
        "quantity": 10,
        "hours_per_month": 730  # Standard full month
    }
)

monthly_cost = result['monthly_cost']
```

**Agent Response:**

```
Monthly cost estimate:
- Service: Virtual Machines Dv3 Series Windows
- SKU: Standard_D4s_v3 (4 vCPUs, 16 GB RAM)
- Region: East US
- Quantity: 10 VMs
- Hours: 730/month (24x7)
- Price per hour: $0.192
- **Total monthly cost: $1,401.60**
```

---

## Tier 2 MCP Servers

### MarkItDown MCP

**Purpose:** Convert documents (PDF, DOCX, PPTX) to Markdown

#### Example 1: Convert PDF to Markdown

**Agent Prompt:**

```
Convert this PDF report to Markdown: https://example.com/report.pdf
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="markitdown",
    tool="convert_to_markdown",
    parameters={
        "file_url": "https://example.com/report.pdf",
        "file_extension": ".pdf"
    }
)

markdown_content = result['markdown']
```

**Agent Response:**

```
Converted PDF to Markdown (3,245 characters):

# Quarterly Business Review - Q4 2024

## Executive Summary
Revenue increased 23% year-over-year...

## Key Metrics
- Revenue: $4.2M (+23%)
- Customers: 1,234 (+15%)
- MRR: $350K (+18%)

[... rest of markdown content ...]
```

#### Example 2: List Supported Formats

**Agent Prompt:**

```
What document types can you convert to Markdown?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="markitdown",
    tool="list_supported_formats"
)

formats = result['formats']
```

**Agent Response:**

```
I can convert these document formats to Markdown:
✅ PDF (.pdf)
✅ Microsoft Word (.docx, .doc)
✅ PowerPoint (.pptx, .ppt)
✅ HTML (.html, .htm)
✅ Excel (.xlsx, .xls)
```

---

### Playwright MCP

**Purpose:** Web automation, screenshots, scraping

#### Example 1: Capture Screenshot

**Agent Prompt:**

```
Take a full-page screenshot of https://microsoft.com
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="playwright",
    tool="take_screenshot",
    parameters={
        "url": "https://microsoft.com",
        "full_page": True,
        "browser": "chromium"
    }
)

screenshot_base64 = result['screenshot']
```

**Agent Response:**

```
Screenshot captured successfully! 📸
- URL: https://microsoft.com
- Format: PNG
- Size: 1.2 MB
- Full page: Yes
- Browser: Chromium

[Base64-encoded image data ready for download/display]
```

#### Example 2: Scrape Page Content

**Agent Prompt:**

```
Extract the main article text from https://techblog.example.com/article
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="playwright",
    tool="get_page_content",
    parameters={
        "url": "https://techblog.example.com/article",
        "wait_for_selector": "article.main-content",
        "extract_text_only": True
    }
)

article_text = result['text']
```

**Agent Response:**

```
Extracted article content (2,456 words):

"10 Best Practices for Building AI Agents"

Building effective AI agents requires careful planning...

[... full article text ...]
```

#### Example 3: Execute JavaScript

**Agent Prompt:**

```
Count how many links are on https://example.com
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="playwright",
    tool="execute_javascript",
    parameters={
        "url": "https://example.com",
        "script": "document.querySelectorAll('a').length"
    }
)

link_count = result['result']
```

**Agent Response:**

```
The page has 42 links.
```

---

### SQL Server MCP

**Purpose:** Database queries and schema inspection

#### Example 1: Query Customer Data

**Agent Prompt:**

```
Show me the top 10 customers from the USA
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="sql-server",
    tool="execute_query",
    parameters={
        "query": "SELECT TOP 10 CustomerID, Name, Email, Revenue FROM Customers WHERE Country = 'USA' ORDER BY Revenue DESC",
        "max_rows": 10
    }
)

customers = result['rows']
```

**Agent Response:**

```
Top 10 US customers by revenue:

1. Contoso Corp - john@contoso.com - $1.2M
2. Fabrikam Inc - jane@fabrikam.com - $980K
3. Adventure Works - bob@adventureworks.com - $850K
4. Northwind Traders - alice@northwind.com - $720K
5. Tailspin Toys - charlie@tailspin.com - $650K
... (5 more)
```

#### Example 2: Discover Tables

**Agent Prompt:**

```
What tables are in this database?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="sql-server",
    tool="list_tables"
)

tables = result['tables']
```

**Agent Response:**

```
Found 8 tables in the database:
📊 Customers
📊 Orders
📊 Products
📊 OrderDetails
📊 Categories
📊 Suppliers
📊 Employees
📊 Regions
```

#### Example 3: Inspect Table Schema

**Agent Prompt:**

```
What columns does the Orders table have?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="sql-server",
    tool="describe_table",
    parameters={
        "table_name": "Orders"
    }
)

columns = result['columns']
primary_keys = result['primary_keys']
```

**Agent Response:**

```
Orders table schema:

Columns (7):
🔑 OrderID (INTEGER, not null) - Primary Key
   CustomerID (INTEGER, not null)
   OrderDate (DATETIME, not null)
   ShipDate (DATETIME, nullable)
   Status (VARCHAR(50), not null)
   TotalAmount (DECIMAL(18,2), not null)
   Notes (TEXT, nullable)

Primary Key: OrderID
Foreign Keys: CustomerID → Customers.CustomerID
Indexes: idx_customer, idx_order_date
```

---

### Terraform MCP

**Purpose:** Infrastructure as Code validation and planning

#### Example 1: Validate Terraform Configuration

**Agent Prompt:**

```
Validate this Terraform config for an Azure resource group
```

**User Provides:**

```hcl
resource "azurerm_resource_group" "example" {
  name     = "rg-example"
  location = "eastus"
}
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
```

**Agent Response:**

```
✅ Terraform configuration is valid!

No errors or warnings found.
```

#### Example 2: Generate Execution Plan

**Agent Prompt:**

```
What changes would this Terraform config make?
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="terraform",
    tool="terraform_plan",
    parameters={
        "config_content": config
    }
)

plan_output = result['plan_output']
resource_changes = result['resource_changes']
```

**Agent Response:**

```
Terraform Execution Plan:

📝 Changes Summary:
  + 1 to create
  ~ 0 to modify
  - 0 to destroy

Resources to create:
✨ azurerm_resource_group.example
   - Name: rg-example
   - Location: East US
   - Tags: (none)

No existing resources will be modified or destroyed.
```

#### Example 3: Format Terraform Code

**Agent Prompt:**

```
Format this Terraform code to standard style
```

**User Provides (unformatted):**

```hcl
resource   "azurerm_resource_group"   "example"   {
name="rg-example"
location="eastus"
}
```

**MCP Tool Call:**

```python
result = mcp_client.call_tool(
    server="terraform",
    tool="terraform_format",
    parameters={
        "config_content": unformatted_config
    }
)

formatted_config = result['formatted_content']
```

**Agent Response:**

````
✅ Terraform code formatted to standard style:

```hcl
resource "azurerm_resource_group" "example" {
  name     = "rg-example"
  location = "eastus"
}
````

```

---

## Multi-Server Scenarios

### Scenario 1: Complete GitHub PR Analysis

**Agent Prompt:**
```

Analyze PR #42 in our repository and check if the Terraform changes are valid

````

**Multi-Tool Workflow:**

1. **GitHub MCP**: Fetch PR details and file changes
```python
pr = mcp_client.call_tool("github", "get_pull_request", {"owner": "...", "repo": "...", "pr_number": 42})
````

2. **GitHub MCP**: Get Terraform file content

```python
file = mcp_client.call_tool("github", "get_file_content", {"path": "main.tf", "ref": pr['head']['sha']})
```

3. **Terraform MCP**: Validate configuration

```python
validation = mcp_client.call_tool("terraform", "terraform_validate", {"config_content": file['content']})
```

4. **Terraform MCP**: Generate plan

```python
plan = mcp_client.call_tool("terraform", "terraform_plan", {"config_content": file['content']})
```

**Agent Response:**

```
PR #42 Analysis:

📋 PR Details:
- Title: "feat: Add Terraform MCP server"
- Author: user123
- Status: Open
- Files changed: 4

🔍 Terraform Validation:
✅ Configuration is valid
✅ No syntax errors

📊 Execution Plan:
Will create 1 new resource:
- azurerm_container_app.mcp_terraform

Recommendation: ✅ Safe to merge
```

### Scenario 2: Azure Cost Estimation for Deployment

**Agent Prompt:**

```
Estimate the monthly cost for deploying resources defined in this Terraform plan to East US
```

**Multi-Tool Workflow:**

1. **Terraform MCP**: Parse Terraform plan

```python
plan = mcp_client.call_tool("terraform", "terraform_plan", {"config_content": config})
resources = plan['resource_changes']
```

2. **Azure Pricing MCP**: Calculate cost for each resource

```python
costs = []
for resource in resources:
    cost = mcp_client.call_tool("azure-pricing", "calculate_monthly_cost", {...})
    costs.append(cost)
```

**Agent Response:**

```
Monthly Cost Estimate for Terraform Deployment:

1. Azure Container Apps (3 instances): $45.00
2. Azure Key Vault: $0.03
3. Azure Container Registry (Basic): $5.00
4. Application Insights: $2.30

💰 **Total Monthly Cost: $52.33**
```

### Scenario 3: Database Documentation Generation

**Agent Prompt:**

```
Generate complete documentation for our SQL database schema
```

**Multi-Tool Workflow:**

1. **SQL Server MCP**: List all tables
2. **SQL Server MCP**: Describe each table
3. **MarkItDown MCP**: Convert results to Markdown document

**Agent Response:**

```
Generated database documentation (saved as database-schema.md):

# Database Schema Documentation

## Overview
8 tables, 42 columns, 5 foreign key relationships

## Tables

### Customers
[Complete schema with columns, types, keys...]

### Orders
[Complete schema...]

[... all tables documented ...]
```

---

## Advanced Patterns

### Pattern 1: Automated PR Review Workflow

```python
def review_pull_request(pr_number):
    # 1. Get PR details (GitHub MCP)
    pr = get_pr_details(pr_number)

    # 2. Get changed files (GitHub MCP)
    files = get_pr_files(pr_number)

    # 3. Validate each file type
    for file in files:
        if file.endswith('.tf'):
            # Terraform validation
            validate_terraform(file)
        elif file.endswith('.py'):
            # Code analysis
            analyze_python(file)

    # 4. Post review comment (GitHub MCP)
    post_pr_comment(pr_number, review_summary)
```

### Pattern 2: Infrastructure Deployment with Cost Gates

```python
def deploy_with_cost_check(terraform_config):
    # 1. Validate Terraform (Terraform MCP)
    validation = validate_terraform(terraform_config)

    if not validation['valid']:
        return "❌ Invalid configuration"

    # 2. Generate plan (Terraform MCP)
    plan = generate_terraform_plan(terraform_config)

    # 3. Estimate costs (Azure Pricing MCP)
    monthly_cost = estimate_deployment_cost(plan['resources'])

    # 4. Check cost threshold
    if monthly_cost > MAX_MONTHLY_COST:
        return f"⚠️ Cost ${monthly_cost} exceeds threshold ${MAX_MONTHLY_COST}"

    # 5. Proceed with deployment approval
    return f"✅ Safe to deploy (${monthly_cost}/month)"
```

### Pattern 3: Automated Documentation Pipeline

```python
def generate_documentation():
    # 1. Scrape latest docs (Playwright MCP)
    docs_html = scrape_documentation_site()

    # 2. Convert to Markdown (MarkItDown MCP)
    docs_markdown = convert_html_to_markdown(docs_html)

    # 3. Generate API schema (SQL Server MCP)
    db_schema = generate_database_schema()

    # 4. Combine and publish (GitHub MCP)
    combined_docs = merge_documentation(docs_markdown, db_schema)
    create_github_pr_with_docs(combined_docs)
```

---

## Next Steps

- **Explore Individual MCP READMEs**: Each MCP server has detailed documentation in `mcp-servers/<server-name>/README.md`
- **Review Cost Analysis**: See [MCP_COST_ANALYSIS.md](MCP_COST_ANALYSIS.md) for cost optimization strategies
- **Upgrade Guide**: Check [MCP_UPGRADE_GUIDE.md](MCP_UPGRADE_GUIDE.md) for version management

---

## Resources

- [MCP Security Hardening Guide](MCP_SECURITY_HARDENING.md)
- [AI Foundry Developer Starter Kit](../README.md)
- [Azure Container Apps Documentation](https://learn.microsoft.com/azure/container-apps/)
- [Model Context Protocol Specification](https://github.com/modelcontextprotocol/specification)

---

**Last Updated:** December 1, 2025  
**Maintainer:** AI Landing Zone Team
