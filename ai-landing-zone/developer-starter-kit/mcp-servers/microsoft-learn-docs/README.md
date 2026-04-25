# Microsoft Learn Documentation MCP Server (Official Remote Endpoint)

Model Context Protocol (MCP) server for accessing official Microsoft Learn documentation using the **official Microsoft remote MCP endpoint**.

**Version**: 2.0  
**Last Updated**: November 28, 2025  
**Estimated Setup Time**: 2-5 minutes  
**Difficulty Level**: ⭐ Beginner

> **🎉 New in Version 2.0**: Migrated from custom local server to **official Microsoft Learn remote MCP endpoint** (`https://learn.microsoft.com/api/mcp`). **No local deployment required** - simply configure your agent to connect to the official Microsoft endpoint.

---

## 📚 Glossary of Terms

- **Microsoft Learn**: Microsoft's official documentation and training platform covering Azure, .NET, Microsoft 365, and more
- **MCP Tool**: Function exposed via Model Context Protocol that AI agents can call to perform actions
- **Remote MCP Endpoint**: MCP server hosted by Microsoft, accessible via HTTP without local deployment
- **HTTP Transport**: Communication method using HTTP requests instead of stdio or SSE
- **Product Filter**: Categorization system for Microsoft products (e.g., Azure, .NET, M365)
- **Locale**: Language and region code (e.g., "en-us" for US English, "es-es" for Spanish)
- **Code Sample**: Executable code snippet demonstrating how to use APIs or features

---

## 🎯 Features (Official Microsoft Endpoint)

The official Microsoft Learn MCP endpoint (`https://learn.microsoft.com/api/mcp`) provides:

### Available Tools

- **microsoft_docs_search**: Search across all Microsoft Learn content with product filtering
- **microsoft_docs_fetch**: Retrieve full article content in clean markdown format
- **microsoft_code_sample_search**: Find code samples in specific programming languages

### Key Capabilities

- **No Authentication Required**: Read-only access to public Microsoft documentation
- **No Local Deployment**: Hosted and maintained by Microsoft
- **Automatic Updates**: Microsoft maintains content and server infrastructure
- **High Availability**: Enterprise-grade reliability from Microsoft cloud
- **Multi-Locale Support**: Documentation in multiple languages
- **Comprehensive Coverage**: Azure, .NET, M365, Power Platform, Windows, SQL, Dynamics 365

---

## ✅ Prerequisites

- **Internet Connection**: Required to access the remote Microsoft endpoint
- **Agent Framework**: Microsoft Agent Framework or MCP-compatible client
- **No Server Deployment**: Local server NOT required (official endpoint is remote)
- **No Authentication**: No API keys or tokens needed for read-only access

---

## ⚙️ Configuration (Remote Endpoint)

### Option 1: Agent Configuration (Recommended)

Configure your agent to use the official remote endpoint:

**Python (Microsoft Agent Framework):**

```python
from agent_framework_azure_ai import MCPClient

# Configure remote Microsoft Learn MCP endpoint
mcp_client = MCPClient(
    endpoint="https://learn.microsoft.com/api/mcp",
    transport="http"  # HTTP transport for remote endpoint
)

# Use tools
result = await mcp_client.call_tool(
    "microsoft_docs_search",
    query="Azure Functions deployment best practices",
    limit=5
)
```

**MCP Configuration File (mcp_config.json):**

```json
{
  "mcpServers": {
    "microsoft-learn": {
      "type": "http",
      "url": "https://learn.microsoft.com/api/mcp",
      "description": "Official Microsoft Learn documentation MCP endpoint"
    }
  }
}
```

### Option 2: Claude Desktop Configuration

Add to Claude Desktop config (`~/Library/Application Support/Claude/claude_desktop_config.json` on macOS):

```json
{
  "mcpServers": {
    "microsoft-learn": {
      "command": "npx",
      "args": [
        "-y",
        "@modelcontextprotocol/mcp-client",
        "https://learn.microsoft.com/api/mcp"
      ]
    }
  }
}
```

---

## 🔧 Usage Examples

### Search Microsoft Documentation

**Tool**: `microsoft_docs_search`

**Parameters**:

- `query` (string, required): Search query
- `product` (string, optional): Filter by product (azure, dotnet, m365, power-platform)

- `url` (string, required): Full Microsoft Learn article URL
- `include_code_samples` (boolean, optional): Extract code samples separately (default: `true`)

**Example**:

````python
result = await agent.call_tool(
    "get_article_content",
    url="https://learn.microsoft.com/en-us/azure/azure-functions/functions-reference-python",
    include_code_samples=True
)

# Returns:
# {
#   "title": "Azure Functions Python developer guide",
#   "url": "https://learn.microsoft.com/...",
#   "content": "Azure Functions allows you to run small pieces of code...",
#   "code_samples": [
#     {
#       "language": "python",
#       "code": "import azure.functions as func\n\ndef main(req: func.HttpRequest):\n    return func.HttpResponse('Hello')"
#     }
- `locale` (string, optional): Language locale (default: `en-us`)
- `limit` (integer, optional): Maximum results (default: 10)

**Example (Python):**
```python
from agent_framework_azure_ai import MCPClient

mcp_client = MCPClient(endpoint="https://learn.microsoft.com/api/mcp", transport="http")

# Search Azure Functions documentation
result = await mcp_client.call_tool(
    "microsoft_docs_search",
    query="Azure Functions deployment best practices",
    product="azure",
    limit=5
)

# Returns up to 10 high-quality content chunks from Microsoft Learn
# Each chunk includes: title, URL, excerpt, and relevant metadata
````

### Fetch Full Article Content

**Tool**: `microsoft_docs_fetch`

**Parameters**:

- `url` (string, required): Microsoft Learn article URL

**Example (Python):**

```python
# Fetch full article in markdown format
result = await mcp_client.call_tool(
    "microsoft_docs_fetch",
    url="https://learn.microsoft.com/en-us/azure/azure-functions/functions-deployment-technologies"
)

# Returns complete article content in clean markdown
# Preserves headings, code blocks, tables, and links
```

### Search Code Samples

**Tool**: `microsoft_code_sample_search`

**Parameters**:

- `query` (string, required): Search query or SDK/method name
- `language` (string, optional): Filter by programming language (csharp, python, javascript, etc.)

**Example (Python):**

```python
# Find Python code samples for Azure OpenAI
result = await mcp_client.call_tool(
    "microsoft_code_sample_search",
    query="Azure OpenAI chat completion",
    language="python"
)

# Returns up to 20 relevant code samples with context
# Includes SDK usage, method calls, and complete examples
```

---

## 📦 What's Different (v1.0 vs v2.0)

This is a **configuration guide**, not a local server deployment:

```
Old v1.0 (Custom Local Server)          New v2.0 (Official Remote Endpoint)
├── Python 3.11 FastMCP server          ├── No local server required
├── Docker container deployment         ├── Remote Microsoft endpoint
├── Health checks, logging, CORS        ├── Microsoft manages infrastructure
├── Manual maintenance and updates      ├── Automatic Microsoft updates
├── Resource costs (compute, storage)   ├── Zero infrastructure cost
└── Limited to custom tools             └── Official Microsoft tools

v1.0: 389-line Python server            v2.0: Configure agent with URL
```

**Why the Change?**

- Microsoft provides **official remote MCP endpoint** - no need for custom servers
- **Zero infrastructure cost** - no containers, compute, or storage
- **Automatic updates** - Microsoft maintains content and server
- **High availability** - Enterprise-grade reliability
- **Official tools** - microsoft_docs_search, microsoft_docs_fetch, microsoft_code_sample_search

---

## 🔄 Migration Guide (v1.0 → v2.0)

If you're upgrading from the custom local server (v1.0) to the official remote endpoint (v2.0):

### Step 1: Remove Local Deployment

**v1.0 (Local Server):**

```bash
# OLD: Local Python server deployment
docker run -d -p 8080:8080 microsoft-learn-docs-mcp-server
```

**v2.0 (Remote Endpoint):**

```python
# NEW: Configure agent to use remote endpoint
mcp_client = MCPClient(
    endpoint="https://learn.microsoft.com/api/mcp",
    transport="http"
)
```

### Step 2: Update Tool Names

| Old Tool (v1.0)              | New Tool (v2.0)                | Notes                                         |
| ---------------------------- | ------------------------------ | --------------------------------------------- |
| `search_documentation`       | `microsoft_docs_search`        | Same functionality                            |
| `get_article_content`        | `microsoft_docs_fetch`         | Same functionality                            |
| `search_code_samples`        | `microsoft_code_sample_search` | Enhanced code search                          |
| `list_product_documentation` | _(removed)_                    | Use microsoft_docs_search with product filter |

### Step 3: Update Configuration Files

**Old mcp_config.json (v1.0):**

```json
{
  "mcpServers": {
    "microsoft-learn": {
      "type": "local",
      "endpoint": "http://localhost:8080"
    }
  }
}
```

**New mcp_config.json (v2.0):**

```json
{
  "mcpServers": {
    "microsoft-learn": {
      "type": "http",
      "url": "https://learn.microsoft.com/api/mcp"
    }
  }
}
```

### Step 4: Remove Local Server Resources

```bash
# Stop and remove old container
docker stop microsoft-learn-docs-mcp
docker rm microsoft-learn-docs-mcp

# Remove old image (optional)
docker rmi microsoft-learn-docs-mcp-server

# Remove old environment files (no longer needed)
rm .env
```

---

## 📊 Benefits of Official Remote Endpoint

**Cost Savings:**

- ❌ No Container Apps compute costs
- ❌ No storage costs
- ❌ No network egress costs
- ✅ Zero infrastructure cost

**Maintenance:**

- ❌ No manual updates or patching
- ❌ No health monitoring required
- ❌ No security scanning needed
- ✅ Microsoft manages everything

**Performance:**

- ✅ Enterprise-grade availability (Microsoft SLA)
- ✅ Global CDN for low latency
- ✅ Automatic scaling for high traffic
- ✅ Optimized content delivery

**Features:**

- ✅ Latest documentation always available
- ✅ Official Microsoft tools and APIs
- ✅ Multi-language support
- ✅ Comprehensive code sample coverage

---

## 🔒 Security Considerations

**No Authentication Required:**

- The official endpoint provides **read-only access** to public Microsoft documentation
- No API keys, tokens, or credentials needed
- No sensitive data exposed (all content is public)

**HTTPS Communication:**

- All requests use HTTPS with TLS 1.2+
- Microsoft-managed certificates and security

**Privacy:**

- Microsoft Learn endpoint does not require user authentication
- Query logs may be collected by Microsoft for service improvement (standard web analytics)

**Best Practices:**

- Use the endpoint URL exactly as specified: `https://learn.microsoft.com/api/mcp`
- Verify HTTPS certificate when making requests
- Implement client-side rate limiting to be respectful of Microsoft's infrastructure (recommended: 100 requests/minute)

---

## 🐛 Troubleshooting

### Error: "Cannot connect to endpoint"

**Cause**: Network connectivity issue or Microsoft endpoint temporarily unavailable

**Solution**:

```bash
# Verify endpoint is accessible
curl https://learn.microsoft.com/api/mcp

# Check firewall/proxy settings
# Ensure outbound HTTPS (port 443) is allowed

# Test from agent
python -c "import requests; print(requests.get('https://learn.microsoft.com/api/mcp').status_code)"
```

### Error: "Tool not found" or "Unknown tool name"

**Cause**: Using old tool names from v1.0 instead of official v2.0 tool names

**Solution**:

```python
# ❌ Old (v1.0): search_documentation
result = await mcp_client.call_tool("search_documentation", ...)

# ✅ New (v2.0): microsoft_docs_search
result = await mcp_client.call_tool("microsoft_docs_search", ...)
```

### Error: "Rate limit exceeded" or "429 Too Many Requests"

**Cause**: Too many requests to Microsoft endpoint in short time

**Solution**:

```python
# Implement client-side rate limiting
import time
from functools import wraps

def rate_limit(max_per_minute=100):
    min_interval = 60.0 / max_per_minute
    last_called = [0.0]

    def decorator(func):
        @wraps(func)
        async def wrapper(*args, **kwargs):
            elapsed = time.time() - last_called[0]
            left_to_wait = min_interval - elapsed
            if left_to_wait > 0:
                await asyncio.sleep(left_to_wait)
            result = await func(*args, **kwargs)
            last_called[0] = time.time()
            return result
        return wrapper
    return decorator

@rate_limit(max_per_minute=100)
async def search_docs(query):
    return await mcp_client.call_tool("microsoft_docs_search", query=query)
```

### Slow Response Times

**Cause**: Microsoft endpoint may be under heavy load or network latency

**Solution**:

- Implement client-side caching for frequently accessed documentation
- Use asynchronous requests to avoid blocking
- Consider caching full article content locally for offline access
- Retry with exponential backoff for transient failures

---

## 📚 Official Documentation

- **Official MCP Endpoint**: [https://learn.microsoft.com/api/mcp](https://learn.microsoft.com/api/mcp)
- **Microsoft Docs MCP Documentation**: [Microsoft Learn MCP Integration](https://learn.microsoft.com/en-us/ai/mcp)
- **Model Context Protocol Specification**: [https://spec.modelcontextprotocol.io/](https://spec.modelcontextprotocol.io/)
- **Microsoft Learn Platform**: [https://learn.microsoft.com](https://learn.microsoft.com)

---

## 🚀 Next Steps

After configuring the Microsoft Learn MCP endpoint, explore these related guides:

1. **[Azure DevOps MCP Server](../azure-devops/README.md)** - Official Microsoft Azure DevOps MCP ⭐⭐ Intermediate
2. **[GitHub MCP Server](../github/README.md)** - Integrate GitHub repositories and PRs ⭐⭐ Intermediate
3. **[Multi-Agent Development Guide](../../docs/MULTI_AGENT.md)** - Build agents with multiple MCP servers ⭐⭐⭐ Advanced
4. **[Function Calling Patterns](../../docs/FUNCTION_CALLING.md)** - Use MCP tools in agent code ⭐⭐ Intermediate

---

## 📝 License

The official Microsoft Learn MCP endpoint is provided by Microsoft under their terms of service. This configuration guide is part of the AI Landing Zone Developer Starter Kit.

---

## 🤝 Contributing

Found an issue with this configuration guide? Have suggestions for improvements?

- **Report Issues**: [AI Landing Zone Issues](https://github.com/your-org/ai-landing-zone/issues)
- **Official Endpoint Issues**: Report to Microsoft via [Microsoft Learn Feedback](https://learn.microsoft.com/en-us/answers/)
- **Contribution Guide**: See [CONTRIBUTING.md](../../CONTRIBUTING.md)

---

## 📋 Version History

### Version 2.0 (November 28, 2025)

- ✨ **Breaking Change**: Migrated from custom local server to official Microsoft remote MCP endpoint
- 🌐 **Zero Deployment**: No local server required - use `https://learn.microsoft.com/api/mcp`
- 🔄 Updated tool names: `search_documentation` → `microsoft_docs_search`, `get_article_content` → `microsoft_docs_fetch`
- 💰 **Cost Reduction**: Zero infrastructure cost (no containers, compute, or storage)
- ⚡ **Performance**: Microsoft-managed enterprise-grade availability and global CDN
- 🔒 **Security**: HTTPS with TLS 1.2+, no authentication required for read-only access
- 📖 Comprehensive migration guide for v1.0 users

### Version 1.0 (December 22, 2024)

- 🎉 Initial custom Python FastMCP local server implementation
- 🔧 Documentation search, article retrieval, code sample extraction
- 🐳 Docker deployment support
- 🏥 HTTP health check endpoint

- `product` (string, required): Product name - `azure`, `dotnet`, `m365`, `power-platform`, `windows`, `sql`, `dynamics-365`
- `category` (string, optional): Category filter - `get-started`, `reference`, `tutorial`, `concepts`
- `limit` (integer, optional): Maximum results (default: 20)

**Example**:

```python
# List Azure getting started guides
result = await agent.call_tool(
    "list_product_documentation",
    product="azure",
    category="get-started",
    limit=10
)

# Returns:
# {
#   "results": [
#     {
#       "title": "Azure Quickstart Center",
#       "url": "https://learn.microsoft.com/...",
#       "description": "Get started with Azure services...",
#       "product": "azure"
#     }
#   ],
#   "count": 10,
#   "product": "azure",
#   "category_filter": "get-started"
# }
```

---

## 🏥 Health Check

**Endpoint**: `GET /health`

**Response**:

```json
{
  "status": "healthy",
  "service": "Microsoft Learn Docs MCP Server",
  "microsoft_learn_api_available": true,
  "timestamp": "2024-12-22T10:30:00.000000"
}
```

---

## 📊 API Rate Limits

Microsoft Learn public API has generous rate limits for read-only access:

- **No Authentication Required**: Public documentation access
- **Rate Limits**: Typically 100+ requests per minute
- **Best Practices**:
  - Implement caching for frequently accessed articles
  - Use reasonable `limit` values (10-20) to avoid unnecessary data transfer
  - Add delays between batch requests

---

## 🔒 Security Considerations

1. **No Sensitive Data**: Server accesses only public documentation
2. **Input Validation**: URLs validated to ensure they point to Microsoft Learn
3. **Request Timeout**: 30-second timeout prevents hanging connections
4. **CORS Configuration**: Restrict `CORS_ORIGINS` in production environments
5. **Content Sanitization**: HTML content cleaned before returning to prevent XSS

---

## 🐛 Troubleshooting

### Error: "Could not locate article content"

**Cause**: Article structure changed or URL is invalid

**Solution**:

- Verify URL is a valid Microsoft Learn article (starts with `https://learn.microsoft.com`)
- Check if article exists by opening in browser
- Some pages (landing pages, indexes) may not have extractable content

### Error: "Failed to fetch article: Connection timeout"

**Cause**: Network issues or Microsoft Learn is slow to respond

**Solution**:

```bash
# Increase timeout in .env
REQUEST_TIMEOUT=60  # Increase to 60 seconds
```

### No Code Samples Returned

**Cause**: Article doesn't contain code or language filter too restrictive

**Solution**:

- Try without `language` filter first
- Some articles use custom code block formats that may not be detected
- Check article manually to verify code samples exist

### Search Returns Unexpected Results

**Cause**: Search algorithm optimizes for relevance, not exact matches

**Solution**:

- Use more specific queries with product/technology names
- Add product filter to narrow results
- Use quotes for exact phrase matching: `"Azure Functions deployment"`

---

## 💡 Use Cases

### 1. AI Agent Documentation Assistant

Help users find relevant Microsoft documentation:

```python
# User asks: "How do I deploy an Azure Function?"
result = await agent.call_tool(
    "search_documentation",
    query="Azure Functions deployment",
    product="azure",
    limit=3
)
# Agent can then summarize top results or fetch full article content
```

### 2. Code Sample Discovery

Find working code examples for developers:

```python
# User asks: "Show me Python code for Azure OpenAI"
result = await agent.call_tool(
    "search_code_samples",
    query="Azure OpenAI chat completion streaming",
    language="python",
    limit=5
)
# Agent extracts code samples and provides working examples
```

### 3. Learning Path Generation

Create structured learning paths from documentation:

```python
# Get getting started articles for a product
basics = await agent.call_tool(
    "list_product_documentation",
    product="dotnet",
    category="get-started"
)

# Get advanced tutorials
advanced = await agent.call_tool(
    "search_documentation",
    query="dotnet advanced patterns",
    product="dotnet"
)
# Agent can organize into beginner → advanced learning path
```

### 4. Technical Research

Research specific technologies or features:

```python
# Deep dive into a topic
articles = await agent.call_tool(
    "search_documentation",
    query="Azure AI Foundry agents multi-modal",
    product="azure"
)

# Fetch full content for comprehensive analysis
for article in articles["results"]:
    content = await agent.call_tool(
        "get_article_content",
        url=article["url"]
    )
    # Agent can analyze and synthesize information
```

---

## 📚 Learn More

- [Microsoft Learn Documentation](https://learn.microsoft.com/)
- [Microsoft Learn API (unofficial)](https://learn.microsoft.com/api/search)
- [Model Context Protocol Specification](https://spec.modelcontextprotocol.io/)
- [FastMCP Documentation](https://github.com/jlowin/fastmcp)
- [BeautifulSoup Documentation](https://www.crummy.com/software/BeautifulSoup/bs4/doc/)

---

## 📝 License

This MCP server is part of the AI Landing Zone project and follows the same license terms.
