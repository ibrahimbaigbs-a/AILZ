# MCP Servers Reference Guide

**Version:** 1.1  
**Last Updated:** February 4, 2026  
**Difficulty Level:** ⭐ Beginner

## Overview

This guide provides a comprehensive reference for all MCP (Model Context Protocol) servers available in the AI Landing Zone Developer Starter Kit. MCP servers extend your Azure AI agents with powerful external capabilities.

**What are MCP Servers?**  
Think of MCP servers as "apps" that your AI agent can use. Just like you use different apps on your phone for different tasks (weather app, calculator, email), MCP servers give your agent specialized abilities like pricing lookups, document conversion, web automation, and more.

**📚 Glossary of Terms:**

- **MCP Server** - A standalone service that provides tools for AI agents to use
- **Container App** - Azure service that runs MCP servers in isolated containers
- **Managed Identity** - Azure security feature that lets services authenticate without passwords
- **Private Endpoint** - Secure network connection keeping traffic inside Azure's network
- **Health Check** - Automated test to verify the MCP server is running correctly
- **API Endpoint** - URL where the MCP server receives requests from agents
- **Key Vault** - Secure storage for secrets like API keys and passwords

---

## Priority Tier 1 Servers (High Priority - Production-Ready)

These servers are recommended for all agent deployments and provide core capabilities.

### 1. Azure Pricing MCP Server

**Purpose:** Azure service pricing lookups and monthly cost calculations  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- List all Azure service families (Compute, Networking, Storage, AI + Machine Learning)
- Get detailed pricing for specific Azure services
- Filter products by region, SKU, service name
- Calculate monthly costs for resource configurations
- Support for reserved capacity and spot pricing

**Environment Variables:**

```bash
APPLICATIONINSIGHTS_CONNECTION_STRING  # Telemetry
ENVIRONMENT                           # dev/staging/prod
MAX_REQUESTS_PER_MINUTE              # Rate limiting (default: 100)
```

**Authentication:** Uses Microsoft Azure Retail Prices API (public, no authentication required)

**Example Use Cases:**

- "What's the monthly cost of a Standard_D4s_v3 VM in East US?"
- "List all Azure AI services and their pricing tiers"
- "Calculate cost of 1TB storage in Azure Blob Storage Cool tier"

**Health Check:** `GET /health` returns service status and version

---

### 2. GitHub MCP Server

**Purpose:** Repository management, PR reviews, issue tracking, code search  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- Repository operations (list, create, clone, search)
- Pull request management (create, review, merge, comment)
- Issue tracking (create, update, assign, close)
- Code search across repositories
- Branch management and commit history
- GitHub Actions workflow inspection

**Environment Variables:**

```bash
GITHUB_PAT                           # Personal Access Token (from Key Vault)
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                          # dev/staging/prod
MAX_REQUESTS_PER_MINUTE             # Rate limiting (default: 100)
```

**Authentication:** GitHub Personal Access Token with repo scope

**Required Permissions:**

- `repo` - Full repository access
- `read:org` - Read organization data
- `workflow` - GitHub Actions workflow access

**Example Use Cases:**

- "List all open PRs in the azure-sdk-for-python repository"
- "Create a new issue titled 'Bug: Login fails on mobile'"
- "Search for code using 'async def authenticate' across all my repos"
- "Review and approve PR #42 in my-project repository"

**Health Check:** `GET /health` verifies GitHub API connectivity

---

### 3. Azure DevOps MCP Server

**Purpose:** Work item management, pipeline operations, board integration  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- Work item operations (create, update, query, assign)
- Pipeline management (list, trigger, monitor)
- Board operations (sprint planning, backlog management)
- Repository integration (commits, pull requests)
- Test plan management
- Release tracking

**Environment Variables:**

```bash
AZURE_DEVOPS_PAT                     # Personal Access Token (from Key Vault)
AZURE_DEVOPS_ORG                     # Organization name
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                          # dev/staging/prod
MAX_REQUESTS_PER_MINUTE             # Rate limiting (default: 100)
```

**Authentication:** Azure DevOps Personal Access Token

**Required Scopes:**

- `Work Items (Read & Write)` - Work item management
- `Build (Read & Execute)` - Pipeline operations
- `Code (Read)` - Repository access

**Example Use Cases:**

- "Create a user story: 'Implement authentication module'"
- "List all active sprint tasks assigned to me"
- "Trigger the CI/CD pipeline for project-x"
- "Show all bugs with priority 'Critical' in current sprint"

**Health Check:** `GET /health` verifies Azure DevOps API connectivity

---

### 4. Microsoft Learn Docs MCP Server

**Purpose:** Documentation search and retrieval from Microsoft Learn  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- Search Microsoft Learn documentation
- Retrieve complete articles in Markdown format
- Filter by product (Azure, .NET, M365, Power Platform)
- Code sample extraction
- Tutorial and quickstart discovery
- API reference lookup

**Environment Variables:**

```bash
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                          # dev/staging/prod
MAX_REQUESTS_PER_MINUTE             # Rate limiting (default: 100)
SEARCH_MAX_RESULTS                  # Default: 10
```

**Authentication:** Uses public Microsoft Learn API (no authentication required)

**Example Use Cases:**

- "Find documentation on Azure Functions triggers"
- "Show me the quickstart for deploying Azure Container Apps"
- "Search for Azure OpenAI API reference"
- "Get code samples for using Azure Blob Storage in Python"

**Health Check:** `GET /health` verifies Microsoft Learn API availability

---

### 5. Azure MCP Server

**Purpose:** Azure resource management and ARM operations  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- Resource group operations (list, create, delete)
- Resource management (list, inspect, update)
- Subscription operations (list, get details)
- ARM template validation
- Resource tagging and metadata
- Cost analysis and budgets

**Environment Variables:**

```bash
AZURE_SUBSCRIPTION_ID               # Target subscription
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                         # dev/staging/prod
MAX_REQUESTS_PER_MINUTE            # Rate limiting (default: 100)
```

**Authentication:** Managed Identity with Azure RBAC roles

**Required Azure Roles:**

- `Reader` - Minimum for read operations
- `Contributor` - For resource creation/updates
- `Owner` - For RBAC assignments

**Example Use Cases:**

- "List all storage accounts in my subscription"
- "Create a new resource group named 'dev-environment' in East US"
- "Show cost breakdown for last 30 days"
- "Tag all resources in resource group with 'environment=production'"

**Health Check:** `GET /health` verifies Azure SDK connectivity

---

## Priority Tier 2 Servers (Medium Priority - Advanced Capabilities)

These servers provide specialized capabilities for document processing, web automation, database access, and infrastructure management.

### 6. MarkItDown MCP Server

**Purpose:** Document conversion (PDF, DOCX, PPTX, HTML, Excel) to Markdown  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- Convert PDF documents to Markdown with text extraction
- Convert Microsoft Word (.docx, .doc) to Markdown
- Convert PowerPoint (.pptx, .ppt) presentations to Markdown
- Convert HTML/HTM files to clean Markdown
- Convert Excel spreadsheets (.xlsx, .xls) to Markdown tables
- Preserve document structure (headings, lists, tables)
- Extract images and diagrams (Base64-encoded)

**Environment Variables:**

```bash
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                          # dev/staging/prod
MAX_REQUESTS_PER_MINUTE             # Rate limiting (default: 100)
MAX_FILE_SIZE_MB                    # Default: 50MB
```

**Authentication:** None required (stateless conversion service)

**Supported File Formats:**

- `.pdf` - PDF documents
- `.docx`, `.doc` - Microsoft Word
- `.pptx`, `.ppt` - PowerPoint presentations
- `.html`, `.htm` - HTML web pages
- `.xlsx`, `.xls` - Excel spreadsheets

**Example Use Cases:**

- "Convert this PDF contract to Markdown for analysis"
- "Extract text from PowerPoint presentation slides"
- "Convert HTML documentation to Markdown for GitHub"
- "Transform Excel report to Markdown table"

**Health Check:** `GET /health` returns supported formats

**Rate Limits:** 100 conversions/minute (configurable)

---

### 7. Playwright MCP Server

**Purpose:** Web automation, screenshots, scraping, and testing  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/playwright/python:v1.40.0-jammy`

**Capabilities:**

- Capture screenshots (full page or specific elements)
- Extract page content (HTML, text, structured data)
- Web scraping with CSS selectors and XPath
- Browser automation (click, type, navigate)
- Multi-browser support (Chromium, Firefox, WebKit)
- JavaScript execution in browser context
- Form submission and interaction testing

**Environment Variables:**

```bash
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                          # dev/staging/prod
MAX_REQUESTS_PER_MINUTE             # Rate limiting (default: 100)
BROWSER_HEADLESS                    # Default: true
NAVIGATION_TIMEOUT                  # Default: 30000ms
```

**Authentication:** None required (browser automation service)

**Installed Browsers:**

- Chromium (latest stable)
- Firefox (latest stable)
- WebKit (Safari engine)

**Example Use Cases:**

- "Take a screenshot of https://example.com homepage"
- "Extract all product names from e-commerce product page"
- "Fill out contact form and submit"
- "Monitor website for changes every hour"
- "Test login flow across different browsers"

**Health Check:** `GET /health` verifies browser installations

**Security Considerations:**

- Executes in isolated container environment
- No persistent browser state between requests
- Respects robots.txt and rate limiting
- Sanitizes user inputs to prevent injection attacks

---

### 8. SQL Server MCP Server

**Purpose:** Database queries and schema inspection for SQL Server and Azure SQL  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- Execute SELECT queries with parameterization
- Inspect database schemas (tables, views, columns)
- Retrieve table metadata and constraints
- Execute stored procedures
- Query database statistics and indexes
- Support for Azure SQL Database and SQL Server
- Connection pooling and timeout management

**Environment Variables:**

```bash
SQL_CONNECTION_STRING               # Connection string (from Key Vault)
SQL_SERVER                          # Hostname (alternative to connection string)
SQL_DATABASE                        # Database name
SQL_USERNAME                        # Username (alternative)
SQL_PASSWORD                        # Password (from Key Vault)
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                         # dev/staging/prod
DEFAULT_QUERY_TIMEOUT              # Default: 30 seconds
MAX_ROWS                           # Default: 1000 rows
```

**Authentication:**

- **Option 1:** Connection string (from Key Vault)
- **Option 2:** SQL authentication (username/password)
- **Option 3:** Azure AD Managed Identity (recommended)

**Security Features:**

- Parameterized queries only (prevents SQL injection)
- Read-only queries by default (configurable)
- Row limit enforcement (prevents large data dumps)
- Query timeout protection
- TLS 1.2+ encryption required

**Example Use Cases:**

- "Show schema for Customers table"
- "Query top 10 orders from last 30 days"
- "List all tables in database with row counts"
- "Execute stored procedure GetSalesSummary with @Year=2024"
- "Inspect indexes on Products table for optimization"

**Health Check:** `GET /health` tests database connectivity

**Supported Databases:**

- Azure SQL Database
- Azure SQL Managed Instance
- SQL Server 2019+
- SQL Server on Azure VMs

---

### 9. Terraform MCP Server

**Purpose:** Infrastructure as Code operations and Terraform state inspection  
**Status:** ✅ Production-Ready  
**Base Image:** `mcr.microsoft.com/azurelinux/base/python:3.11`

**Capabilities:**

- Initialize Terraform workspaces
- Validate Terraform configurations
- Execute `terraform plan` and show changes
- Inspect Terraform state files
- List resources in state
- Show resource attributes and metadata
- Format and validate `.tf` files
- Module dependency analysis

**Environment Variables:**

```bash
APPLICATIONINSIGHTS_CONNECTION_STRING # Telemetry
ENVIRONMENT                          # dev/staging/prod
TERRAFORM_TIMEOUT                   # Default: 300 seconds
AZURE_SUBSCRIPTION_ID               # For Azure provider
AZURE_TENANT_ID                     # For Azure authentication
```

**Authentication:**

- Uses Managed Identity for Azure provider authentication
- Supports other providers via environment variables
- No local state storage (uses remote backends)

**Terraform Version:** Latest stable (1.6+)

**Supported Operations:**

- `terraform init` - Initialize working directory
- `terraform validate` - Validate configuration syntax
- `terraform plan` - Show execution plan
- `terraform show` - Inspect state
- `terraform fmt` - Format `.tf` files
- `terraform state list` - List resources
- `terraform state show` - Show resource details

**Example Use Cases:**

- "Initialize Terraform workspace for Azure deployment"
- "Validate this Bicep-to-Terraform conversion"
- "Show planned changes for infrastructure update"
- "List all resources in Terraform state"
- "Inspect attributes of Azure storage account resource"
- "Format all .tf files in directory"

**Health Check:** `GET /health` verifies Terraform CLI availability

**Security Considerations:**

- Executes in isolated container with temporary workspace
- No persistent state between requests
- Secrets managed via Azure Key Vault
- Output sanitization (masks sensitive values)

---

## Deployment Architecture

All MCP servers are deployed as **Azure Container Apps** with the following architecture:

```
┌────────────────────────────────────────────────────────┐
│             AI Landing Zone Virtual Network            │
│                                                         │
│  ┌──────────────────────────────────────────────────┐ │
│  │     Container Apps Environment                    │ │
│  │                                                    │ │
│  │  ┌─────────────┐  ┌─────────────┐  ┌──────────┐ │ │
│  │  │ MCP Server  │  │ MCP Server  │  │   ...    │ │ │
│  │  │  (Tier 1)   │  │  (Tier 2)   │  │          │ │ │
│  │  └─────────────┘  └─────────────┘  └──────────┘ │ │
│  │          │                 │                      │ │
│  └──────────┼─────────────────┼──────────────────────┘ │
│             │                 │                         │
│             ▼                 ▼                         │
│  ┌─────────────────────────────────────────────────┐  │
│  │   Private Endpoint (Key Vault, App Insights)    │  │
│  └─────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────┘
```

**Key Features:**

- **Private Endpoints:** All MCP servers communicate via private endpoints (no public internet exposure)
- **Managed Identity:** Authentication to Azure services without credentials
- **Auto-scaling:** Container Apps scale based on HTTP traffic (0 to N instances)
- **Health Monitoring:** Integrated Application Insights telemetry
- **Secret Management:** API keys and tokens stored in Azure Key Vault
- **Network Isolation:** Virtual network integration for secure communication

---

## Selecting MCP Servers for Deployment

### Via GitHub Actions Workflow

When deploying a new agent project via GitHub Actions, specify MCP servers as comma-separated input:

**Deploy all Tier 1 servers:**

```yaml
mcp-servers: "azure-pricing,github,azure-devops,microsoft-learn-docs,azure"
```

**Deploy Tier 1 + Tier 2 servers:**

```yaml
mcp-servers: "azure-pricing,github,azure-devops,microsoft-learn-docs,markitdown,playwright,sql-server,terraform"
```

**Deploy selective servers:**

```yaml
mcp-servers: "azure-pricing,markitdown,playwright"
```

### Via PowerShell Script

```powershell
# Deploy specific MCP servers
.\deploy-mcp-servers.sh `
    -MCP_SERVERS "azure-pricing,github,markitdown" `
    -PROJECT_NAME "my-agent" `
    -ENVIRONMENT "dev" `
    -RESOURCE_GROUP "rg-my-agent-dev" `
    -LOCATION "eastus"
```

---

## Cost Implications

**Tier 1 Servers (5 servers):**

- Azure Container Apps: ~$0.000012/vCPU-second + $0.000002/GiB-second
- Estimated monthly cost: **$15-30/month** (with auto-scaling to zero)

**Tier 2 Servers (4 servers):**

- Additional Container Apps: ~$12-24/month
- Storage for Playwright browser images: ~$2/month

**Total Estimated Cost (All 9 servers):**

- **Development:** $20-40/month (low usage with scale-to-zero)
- **Production:** $60-120/month (moderate usage with minimum replicas)

**Cost Optimization Tips:**

- Enable scale-to-zero for development environments
- Use consumption-based pricing (pay only for actual usage)
- Disable unused MCP servers to reduce costs
- Monitor usage with Application Insights cost analysis

---

## Security Best Practices

**Authentication:**

- ✅ Use Managed Identity for Azure service authentication
- ✅ Store API tokens in Azure Key Vault (never in code or environment files)
- ✅ Rotate credentials regularly (GitHub PAT, Azure DevOps PAT)

**Network Security:**

- ✅ Deploy MCP servers in virtual network with private endpoints
- ✅ Disable public access to Container Apps (internal ingress only)
- ✅ Use Network Security Groups (NSGs) to restrict traffic

**Monitoring:**

- ✅ Enable Application Insights for all MCP servers
- ✅ Configure alerts for failed requests and high error rates
- ✅ Review audit logs weekly for unauthorized access attempts

**Rate Limiting:**

- ✅ Configure `MAX_REQUESTS_PER_MINUTE` to prevent abuse
- ✅ Implement circuit breakers for failing MCP servers
- ✅ Use exponential backoff for retry logic

---

## Troubleshooting Common Issues

### Issue: MCP Server Health Check Fails

**Symptoms:** Deployment succeeds but `/health` endpoint returns 503 or timeout

**Remediation:**

1. Check Container Apps logs: `az containerapp logs show --name <mcp-server-name> --resource-group <rg-name>`
2. Verify environment variables are set correctly (especially connection strings)
3. Ensure Key Vault secrets are accessible via managed identity
4. Check network connectivity to private endpoints

### Issue: GitHub/Azure DevOps MCP Authentication Fails

**Symptoms:** MCP server returns 401 Unauthorized when calling GitHub/ADO APIs

**Remediation:**

1. Verify Personal Access Token (PAT) is stored in Key Vault
2. Check PAT has not expired (PATs expire after 90 days by default)
3. Confirm PAT has required scopes (repo, workflow for GitHub)
4. Regenerate PAT if necessary and update Key Vault secret

### Issue: SQL Server MCP Cannot Connect to Database

**Symptoms:** Health check fails with connection timeout or authentication error

**Remediation:**

1. Verify firewall rules allow Container Apps subnet
2. Check connection string format in Key Vault secret
3. Ensure SQL authentication is enabled (if using username/password)
4. For Azure SQL, verify managed identity has `db_datareader` role
5. Test connectivity: `az sql server firewall-rule list --resource-group <rg> --server <server-name>`

### Issue: Terraform MCP Plan Fails with State Lock Error

**Symptoms:** `terraform plan` returns "state locked by another operation"

**Remediation:**

1. Check if another Terraform operation is running
2. Force unlock state: `terraform force-unlock <lock-id>`
3. Verify remote backend configuration (Azure Storage Account)
4. Ensure backend storage account is accessible via managed identity

### Issue: Playwright MCP Screenshot Fails

**Symptoms:** Screenshot returns blank image or timeout error

**Remediation:**

1. Increase `NAVIGATION_TIMEOUT` environment variable (default: 30s)
2. Check if target website requires authentication
3. Verify website is accessible from Container Apps subnet
4. Test with simpler URL (e.g., `https://example.com`)
5. Review Container Apps logs for browser crash messages

---

## Next Steps

- **[MCP Integration Guide](MCP_INTEGRATION.md)** - Learn how to use MCP servers in your agent code
- **[Microsoft Agent Framework Guide](MICROSOFT_AGENT_FRAMEWORK.md)** - Understand agent development patterns
- **[Security Best Practices](../SECURITY_RED_TEAMING.md)** - Harden your agent deployments
- **[Cost Optimization Guide](../../docs/Cost-Optimization.md)** - Reduce MCP server costs

---

## Resources

- **MCP Specification:** https://spec.modelcontextprotocol.io/
- **Azure Container Apps:** https://learn.microsoft.com/azure/container-apps/
- **Managed Identity:** https://learn.microsoft.com/azure/active-directory/managed-identities-azure-resources/
- **Application Insights:** https://learn.microsoft.com/azure/azure-monitor/app/app-insights-overview
