# Azure Pricing MCP Server

**Version**: 1.0  
**Last Updated**: November 28, 2025  
**Estimated Setup Time**: 5-10 minutes  
**Difficulty Level**: ⭐ Beginner

## 📚 Glossary of Terms

- **MCP (Model Context Protocol)**: A standard protocol for AI agents to communicate with external tools and data sources
- **SSE (Server-Sent Events)**: A web technology that allows servers to push real-time updates to clients over HTTP
- **Azure Retail Prices API**: Microsoft's public API for querying Azure service pricing information
- **Service Family**: A top-level category of Azure services (e.g., Compute, Storage, Networking)
- **Product Name**: The specific Azure resource SKU identifier (e.g., "Virtual Machines Dv5 Series")
- **ARM Region**: Azure Resource Manager region name (e.g., "westeurope", "eastus")
- **Consumption Pricing**: Pay-as-you-go pricing model (vs. Reserved Instances)

## What is Azure Pricing MCP Server?

**In Simple Terms:** This is a tool that lets AI agents automatically look up Azure service prices, compare costs, and calculate monthly expenses. Think of it like having a pricing assistant that knows every Azure service cost across all regions.

**Without Azure Pricing MCP:** Developers manually search Azure's pricing calculator website, copy prices, calculate costs in spreadsheets, and update estimates when prices change.

**With Azure Pricing MCP:** AI agents automatically query current pricing, filter by region/service, calculate monthly costs, and provide instant comparisons—all without leaving your development environment.

## Why Use Azure Pricing MCP Server?

✅ **Automated Cost Discovery**: Query pricing for any Azure service programmatically  
✅ **Multi-Region Comparison**: Compare costs across different Azure regions instantly  
✅ **Cost Calculation**: Automatic monthly cost computation from hourly rates  
✅ **No Authentication**: Uses Microsoft's public pricing API (no credentials required)  
✅ **Real-Time Data**: Always queries current pricing (no outdated cached data)  
✅ **Agent Integration**: Works seamlessly with Azure AI Foundry agents and Copilot Studio

## Table of Contents

1. [Quick Start](#quick-start)
2. [4-Step Pricing Workflow](#4-step-pricing-workflow)
3. [MCP Tools Reference](#mcp-tools-reference)
4. [Configuration Guide](#configuration-guide)
5. [Deployment Options](#deployment-options)
6. [Usage Examples](#usage-examples)
7. [Troubleshooting](#troubleshooting)
8. [Next Steps](#next-steps)

## Quick Start

### Prerequisites

- Python 3.8+ installed
- Basic understanding of Azure services
- (Optional) Docker for containerized deployment

### 📥 Install Dependencies

```bash
cd ai-landing-zone/developer-starter-kit/mcp-servers/azure-pricing
pip install -r requirements.txt
```

**Dependencies:**

- `fastmcp>=0.2.0` - MCP server framework
- `starlette>=0.27.0` - Web framework
- `uvicorn[standard]>=0.23.0` - ASGI server
- `requests>=2.31.0` - HTTP client
- `pydantic>=2.0.0` - Settings validation

### 🔧 Configure Server

```bash
# Copy environment template
cp .env.example .env

# Edit configuration (optional - defaults work for most cases)
# Default: Host=0.0.0.0, Port=8080, Debug=false
```

### 🚀 Run Server

```bash
python azure_pricing_mcp_server.py
```

**Expected Output:**

```
INFO:azure_pricing_mcp:Starting Azure Pricing MCP Server at http://0.0.0.0:8080
INFO:azure_pricing_mcp:SSE Endpoint: http://0.0.0.0:8080/sse
INFO:azure_pricing_mcp:Tools Endpoint: http://0.0.0.0:8080/tools
INFO:uvicorn:Started server process [12345]
INFO:uvicorn:Waiting for application startup.
INFO:uvicorn:Application startup complete.
```

### ✅ Verify Installation

```bash
# Check available tools
curl http://localhost:8080/tools
```

**Expected Response:**

```json
{
  "tools": [
    {
      "name": "list_service_families",
      "description": "[STEP 1] List all available service families..."
    },
    {
      "name": "get_service_names",
      "description": "[STEP 2] Get unique service names..."
    },
    { "name": "get_products", "description": "[STEP 3] Get product names..." },
    {
      "name": "get_monthly_cost",
      "description": "[STEP 4] Calculate monthly cost..."
    }
  ]
}
```

✅ **Success!** Your Azure Pricing MCP server is running and ready for agent integration.

## 4-Step Pricing Workflow

This server implements a **structured 4-step workflow** for discovering Azure pricing information. Follow these steps in order for best results.

### 💡 Behind the Scenes

The workflow mirrors how you'd manually research pricing:

1. First, identify which Azure service category (e.g., Compute)
2. Then, narrow down to specific services (e.g., Virtual Machines)
3. Next, find exact products (e.g., "Virtual Machines Dv5 Series")
4. Finally, calculate costs based on usage (e.g., 730 hours/month)

### Step 1: List Service Families

**Purpose:** Get all 26 official Azure service categories.

**Example:**

```python
from mcp_client import MCPClient

client = MCPClient("http://localhost:8080")
families = client.call_tool("list_service_families")

print(families["service_families"])
# Output: ["Analytics", "Compute", "Databases", "Networking", "Storage", ...]
```

**When to use:** Starting point for all pricing queries.

### Step 2: Get Service Names

**Purpose:** Get specific services within a family (e.g., "Virtual Machines" within "Compute").

**Example:**

```python
services = client.call_tool("get_service_names", {
    "service_family": "Compute",
    "region": "westeurope",
    "max_results": 500
})

print(services["service_names"])
# Output: ["Virtual Machines", "Azure Kubernetes Service", "Container Instances", ...]
```

**When to use:** After identifying the service family, before searching products.

### Step 3: Get Products

**Purpose:** Find exact product SKUs with filtering options.

**Example:**

```python
products = client.call_tool("get_products", {
    "service_family": "Compute",
    "region": "westeurope",
    "service_name": "Virtual Machines",
    "product_name_contains": "Dv5",
    "limit": 10
})

print(products["product_names"])
# Output: ["Virtual Machines Dv5 Series", "Virtual Machines Dv5 Series Windows", ...]
```

**Filters:**

- `service_family` (required): Azure service family
- `region` (default: westeurope): ARM region name
- `type` (optional): Consumption, Reservation, DevTest
- `service_name` (optional): Specific service within family
- `product_name_contains` (optional): Filter by text in product name
- `limit` (optional): Limit results (0 = no limit)

**When to use:** Finding exact product SKUs for cost calculation.

### Step 4: Get Monthly Cost

**Purpose:** Calculate total monthly cost for a specific product.

**Example:**

```python
cost = client.call_tool("get_monthly_cost", {
    "product_name": "Virtual Machines Dv5 Series",
    "region": "westeurope",
    "monthly_hours": 730,
    "type": "Consumption"
})

print(f"Total monthly cost: ${cost['total_monthly_cost']:.2f} {cost['currency']}")
# Output: Total monthly cost: $123.45 USD

# Detailed SKU breakdown
for product in cost["products"]:
    print(f"{product['sku_name']}: ${product['monthly_cost']:.2f}")
```

**When to use:** Final step to calculate actual costs for budgeting and comparisons.

## MCP Tools Reference

### list_service_families

Returns all 26 official Azure service families.

**Parameters:** None

**Response:**

```json
{
  "service_families": ["Analytics", "Azure Arc", "Compute", ...],
  "count": 26,
  "source": "official_documentation",
  "reference": "https://learn.microsoft.com/azure/..."
}
```

**Use Cases:**

- Discover available Azure service categories
- Build dropdown menus for service selection
- Validate service family names before queries

---

### get_service_names

Get unique service names within a service family.

**Parameters:**

- `service_family` (string, required): Azure service family
- `region` (string, default: "westeurope"): ARM region name
- `max_results` (integer, default: 500): Maximum products to query

**Response:**

```json
{
  "service_family": "Compute",
  "service_names": ["Virtual Machines", "Azure Kubernetes Service", ...],
  "count": 15,
  "is_complete": true,
  "note": "Optimized results for Compute, limited to 1000 products"
}
```

**Special Handling:**

- **Compute family**: Optimized query (uses `$top 1000`) due to thousands of products
- **Other families**: Complete service name list

**Use Cases:**

- Narrow down to specific Azure services
- Understand service offerings within a family
- Filter product queries by service name

---

### get_products

Get product names with advanced filtering.

**Parameters:**

- `service_family` (string, required): Azure service family
- `region` (string, default: "westeurope"): ARM region name
- `type` (string, optional): Consumption, Reservation, DevTestConsumption, DevTestReservation
- `service_name` (string, optional): Specific service within family
- `product_name_contains` (string, optional): Case-insensitive text filter
- `limit` (integer, default: 0): Limit results (0 = no limit)

**Response:**

```json
{
  "product_names": ["Virtual Machines Dv5 Series", "Virtual Machines Dv5 Series Windows", ...],
  "count": 10,
  "total_products": 1523,
  "total_products_processed": 3000,
  "was_limited": true,
  "status": "success"
}
```

**Pagination:**

- Automatically fetches up to **3 pages** from Azure API
- Each page can contain 100-1000 products
- `total_products_processed` shows how many products were analyzed

**Use Cases:**

- Find exact product SKUs for cost queries
- Compare similar products (e.g., all "Dv5" series VMs)
- Filter by region availability

---

### get_monthly_cost

Calculate monthly cost for a specific product.

**Parameters:**

- `product_name` (string, required): Exact product name from get_products
- `region` (string, default: "westeurope"): ARM region name
- `monthly_hours` (integer, default: 730): Hours of usage per month
- `type` (string, default: "Consumption"): Pricing type

**Response:**

```json
{
  "product_name": "Virtual Machines Dv5 Series",
  "region": "westeurope",
  "monthly_hours": 730,
  "products": [
    {
      "sku_name": "D4 v5",
      "meter_name": "D4 v5",
      "retail_price": 0.169,
      "unit_of_measure": "1 Hour",
      "monthly_cost": 123.37,
      "currency": "USD"
    }
  ],
  "total_monthly_cost": 123.37,
  "currency": "USD",
  "count": 1,
  "status": "success"
}
```

**Cost Calculation:**

- If `unit_of_measure` contains "Hour": `monthly_cost = retail_price * monthly_hours`
- Otherwise: `monthly_cost = retail_price` (flat rate)
- Products sorted by `monthly_cost` descending (most expensive first)

**Use Cases:**

- Calculate monthly budgets for Azure resources
- Compare costs across regions
- Estimate total infrastructure costs

## Configuration Guide

### Environment Variables

All configuration is done via environment variables (see `.env.example`).

**Server Configuration:**

| Variable     | Default | Description                                    |
| ------------ | ------- | ---------------------------------------------- |
| `MCP_HOST`   | 0.0.0.0 | Server host (0.0.0.0 = all interfaces)         |
| `MCP_PORT`   | 8080    | Server port                                    |
| `MCP_DEBUG`  | false   | Enable debug logging (true/false)              |
| `MCP_RELOAD` | false   | Auto-reload on code changes (development only) |

**Logging Configuration:**

| Variable    | Default | Description                           |
| ----------- | ------- | ------------------------------------- |
| `LOG_LEVEL` | INFO    | DEBUG, INFO, WARNING, ERROR, CRITICAL |

**CORS Configuration:**

| Variable       | Default | Description                           |
| -------------- | ------- | ------------------------------------- |
| `CORS_ORIGINS` | \*      | Comma-separated origins or \* for all |

**Azure API Configuration:**

| Variable                  | Default                                    | Description                |
| ------------------------- | ------------------------------------------ | -------------------------- |
| `AZURE_RETAIL_PRICES_URL` | https://prices.azure.com/api/retail/prices | Azure pricing API endpoint |
| `AZURE_API_VERSION`       | 2023-01-01-preview                         | API version                |

**Pricing Calculation:**

| Variable                   | Default     | Description                          |
| -------------------------- | ----------- | ------------------------------------ |
| `HOURS_IN_MONTH`           | 730         | Hours per month for cost calculation |
| `MAX_ALTERNATIVES_TO_SHOW` | 3           | Max alternatives in results          |
| `PRICE_TYPE`               | Consumption | Default pricing type filter          |

### Production Configuration Example

```bash
# Production environment
MCP_HOST=0.0.0.0
MCP_PORT=8080
MCP_DEBUG=false
LOG_LEVEL=WARNING
CORS_ORIGINS=https://portal.azure.com,https://app.contoso.com
HOURS_IN_MONTH=730
PRICE_TYPE=Consumption
```

### Development Configuration Example

```bash
# Development environment
MCP_HOST=127.0.0.1
MCP_PORT=8080
MCP_DEBUG=true
MCP_RELOAD=true
LOG_LEVEL=DEBUG
CORS_ORIGINS=*
```

## Deployment Options

### Option 1: Local Python Server (Recommended for Development)

```bash
# Install dependencies
pip install -r requirements.txt

# Run server
python azure_pricing_mcp_server.py
```

**Advantages:**

- ✅ Fastest setup (5 minutes)
- ✅ Easy debugging with logs
- ✅ Auto-reload during development

**When to use:** Local development, testing, debugging

---

### Option 2: Docker Container (Recommended for Production)

```bash
# Build Docker image
docker build -t azure-pricing-mcp:1.0 .

# Run container
docker run -d \
  --name azure-pricing-mcp \
  -p 8080:8080 \
  -e MCP_DEBUG=false \
  -e LOG_LEVEL=INFO \
  azure-pricing-mcp:1.0
```

**Advantages:**

- ✅ Consistent environment
- ✅ Easy deployment to Azure Container Apps
- ✅ Health checks included

**When to use:** Production deployments, cloud hosting

---

### Option 3: Azure Container Apps (Recommended for Production + AI Agents)

**Prerequisites:**

- Azure subscription
- Azure CLI installed

**Deployment:**

```bash
# Create resource group
az group create --name rg-mcp-servers --location westeurope

# Create container app environment
az containerapp env create \
  --name mcp-env \
  --resource-group rg-mcp-servers \
  --location westeurope

# Deploy Azure Pricing MCP
az containerapp create \
  --name azure-pricing-mcp \
  --resource-group rg-mcp-servers \
  --environment mcp-env \
  --image <your-registry>/azure-pricing-mcp:1.0 \
  --target-port 8080 \
  --ingress external \
  --env-vars \
    MCP_HOST=0.0.0.0 \
    MCP_PORT=8080 \
    MCP_DEBUG=false \
    LOG_LEVEL=INFO
```

**Advantages:**

- ✅ Fully managed infrastructure
- ✅ Auto-scaling based on load
- ✅ Private endpoint support for AI Landing Zone integration
- ✅ Built-in health monitoring

**When to use:** Production AI agent deployments, enterprise scenarios

## Usage Examples

### Example 1: Compare VM Costs Across Regions

**Scenario:** You want to compare the cost of a D4 v5 VM in West Europe vs East US.

```python
from mcp_client import MCPClient

client = MCPClient("http://localhost:8080")

# Get cost in West Europe
west_cost = client.call_tool("get_monthly_cost", {
    "product_name": "Virtual Machines Dv5 Series",
    "region": "westeurope",
    "monthly_hours": 730
})

# Get cost in East US
east_cost = client.call_tool("get_monthly_cost", {
    "product_name": "Virtual Machines Dv5 Series",
    "region": "eastus",
    "monthly_hours": 730
})

print(f"West Europe: ${west_cost['total_monthly_cost']:.2f}")
print(f"East US: ${east_cost['total_monthly_cost']:.2f}")

savings = abs(west_cost['total_monthly_cost'] - east_cost['total_monthly_cost'])
print(f"Potential savings: ${savings:.2f}/month")
```

---

### Example 2: Find Cheapest Storage Option

**Scenario:** You need blob storage and want to find the cheapest tier.

```python
# Step 1: Get storage products
products = client.call_tool("get_products", {
    "service_family": "Storage",
    "region": "westeurope",
    "service_name": "Storage",
    "product_name_contains": "blob"
})

# Step 2: Calculate cost for each product
costs = []
for product in products["product_names"][:5]:  # Check top 5
    cost = client.call_tool("get_monthly_cost", {
        "product_name": product,
        "region": "westeurope"
    })
    costs.append({
        "product": product,
        "cost": cost["total_monthly_cost"]
    })

# Sort by cost
costs.sort(key=lambda x: x["cost"])

print("Cheapest storage options:")
for i, item in enumerate(costs[:3], 1):
    print(f"{i}. {item['product']}: ${item['cost']:.2f}/month")
```

---

### Example 3: Budget Validation

**Scenario:** You have a $500/month budget and want to see if your planned infrastructure fits.

```python
# Define planned infrastructure
infrastructure = [
    {"product": "Virtual Machines Dv5 Series", "hours": 730},
    {"product": "Azure SQL Database Single Database", "hours": 730},
    {"product": "Storage Accounts", "hours": 730}
]

total_cost = 0
details = []

for item in infrastructure:
    cost = client.call_tool("get_monthly_cost", {
        "product_name": item["product"],
        "region": "westeurope",
        "monthly_hours": item["hours"]
    })

    total_cost += cost["total_monthly_cost"]
    details.append({
        "product": item["product"],
        "cost": cost["total_monthly_cost"]
    })

print(f"Total monthly cost: ${total_cost:.2f}")
print(f"Budget: $500.00")
print(f"Status: {'✅ Within budget' if total_cost <= 500 else '❌ Over budget'}")

if total_cost > 500:
    print(f"Overage: ${total_cost - 500:.2f}")
```

---

### Example 4: AI Agent Integration

**Scenario:** Azure AI Foundry agent uses MCP to answer pricing questions.

**Agent Code:**

```python
from microsoft.agents.ai.azure_ai import AzureAIAgent
from mcp_client import MCPClient

agent = AzureAIAgent(
    name="Azure Pricing Assistant",
    instructions="You help users find Azure pricing information."
)

# Register MCP tools
mcp_client = MCPClient("http://azure-pricing-mcp:8080")
agent.register_tool("list_service_families", mcp_client.list_service_families)
agent.register_tool("get_products", mcp_client.get_products)
agent.register_tool("get_monthly_cost", mcp_client.get_monthly_cost)

# User query
response = agent.run("How much does a D4 v5 VM cost per month in West Europe?")
print(response.output)
```

**Expected Output:**

```
A D4 v5 Virtual Machine in West Europe costs approximately $123.37 per month
(based on 730 hours of consumption pricing). This assumes continuous operation.
```

## Troubleshooting

### Common Issues

#### ❌ Issue: "Connection refused" when accessing http://localhost:8080

**Symptom:** `curl: (7) Failed to connect to localhost port 8080: Connection refused`

**Cause:** Server not running or running on different port.

**Solution:**

```bash
# Check if server is running
ps aux | grep azure_pricing_mcp_server

# If not running, start it
python azure_pricing_mcp_server.py

# Check configured port in .env
cat .env | grep MCP_PORT
```

---

#### ❌ Issue: "Product not found" error from get_monthly_cost

**Symptom:** `{"status": "error", "message": "Product 'XYZ' not found in region 'westeurope'."}`

**Causes:**

1. Product name misspelled (must be EXACT match)
2. Product not available in selected region
3. Wrong pricing type (e.g., using Reservation instead of Consumption)

**Solution:**

```python
# Step 1: Verify exact product name
products = client.call_tool("get_products", {
    "service_family": "Compute",
    "region": "westeurope",
    "product_name_contains": "Dv5"
})
print(products["product_names"])  # Copy EXACT name

# Step 2: Use exact name from results
cost = client.call_tool("get_monthly_cost", {
    "product_name": "Virtual Machines Dv5 Series",  # EXACT match
    "region": "westeurope",
    "type": "Consumption"  # Match type
})
```

---

#### ❌ Issue: Empty results from get_products

**Symptom:** `{"product_names": [], "count": 0, "status": "success"}`

**Causes:**

1. No products match filters
2. Service family misspelled
3. Region not available for service

**Solution:**

```python
# Remove filters one by one to isolate issue

# Test 1: No filters (should always return results)
result1 = client.call_tool("get_products", {
    "service_family": "Compute",
    "region": "westeurope"
})
print(f"No filters: {result1['count']} products")

# Test 2: Add service_name filter
result2 = client.call_tool("get_products", {
    "service_family": "Compute",
    "region": "westeurope",
    "service_name": "Virtual Machines"
})
print(f"With service: {result2['count']} products")

# Test 3: Add product_name_contains filter
result3 = client.call_tool("get_products", {
    "service_family": "Compute",
    "region": "westeurope",
    "service_name": "Virtual Machines",
    "product_name_contains": "Dv5"
})
print(f"With contains: {result3['count']} products")
```

---

#### ❌ Issue: ImportError: No module named 'fastmcp'

**Symptom:** `ModuleNotFoundError: No module named 'fastmcp'`

**Cause:** Dependencies not installed.

**Solution:**

```bash
# Install all dependencies
pip install -r requirements.txt

# Verify installation
python -c "import fastmcp; print(fastmcp.__version__)"
```

---

#### ❌ Issue: Azure API rate limiting

**Symptom:** Server becomes slow or returns errors after many requests.

**Cause:** Azure Retail Prices API has rate limits (undocumented, but observed ~100 req/min).

**Solution:**

```python
# Add rate limiting to your client code
import time
from functools import wraps

def rate_limit(max_calls=10, period=60):
    """Limit function calls to max_calls per period seconds."""
    def decorator(func):
        calls = []
        @wraps(func)
        def wrapper(*args, **kwargs):
            now = time.time()
            calls[:] = [c for c in calls if c > now - period]
            if len(calls) >= max_calls:
                sleep_time = period - (now - calls[0])
                time.sleep(sleep_time)
            calls.append(time.time())
            return func(*args, **kwargs)
        return wrapper
    return decorator

@rate_limit(max_calls=50, period=60)
def get_cost_with_rate_limit(product, region):
    return client.call_tool("get_monthly_cost", {
        "product_name": product,
        "region": region
    })
```

---

### Debug Mode

Enable debug logging for detailed troubleshooting:

```bash
# Set in .env
MCP_DEBUG=true
LOG_LEVEL=DEBUG

# Restart server
python azure_pricing_mcp_server.py
```

**Debug output includes:**

- Azure API request URLs
- Filter parameters
- Response parsing details
- Pagination status

### Health Check

Verify server health:

```bash
# Check tools endpoint
curl http://localhost:8080/tools

# Expected: JSON response with 4 tools

# Check SSE endpoint (requires SSE client)
curl http://localhost:8080/sse
```

## Next Steps

**Related Guides:**

- [Azure DevOps MCP Integration](../azure-devops/README.md) - Integrate Azure DevOps pipelines
- [GitHub MCP Integration](../github/README.md) - Connect GitHub repositories
- [Microsoft Learn Docs MCP](../microsoft-learn-docs/README.md) - Query Azure documentation
- [MCP Configuration Guide](../../docs/MCP_CONFIGURATION.md) - Configure all MCP servers
- [Agent Scaffolding Guide](../../docs/AGENT_SCAFFOLDING.md) - Create new AI agents

**Resources:**

- [Azure Retail Prices API Documentation](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices)
- [FastMCP Documentation](https://github.com/jlowin/fastmcp)
- [Model Context Protocol Specification](https://spec.modelcontextprotocol.io/)
- [Azure AI Foundry Documentation](https://learn.microsoft.com/azure/ai-foundry/)

**Advanced Topics:**

- Caching pricing data for improved performance
- Building custom pricing calculators
- Multi-region cost optimization strategies
- Reserved Instance vs Consumption cost analysis

---

**Questions or Issues?** Open an issue in the repository or check the [Troubleshooting](#troubleshooting) section.

**Version History:**

- **1.0** (November 28, 2025) - Initial release with 4-step pricing workflow
