# Azure DevOps MCP Server (Official Microsoft Implementation)

Model Context Protocol (MCP) server for Azure DevOps integration, using the **official Microsoft @azure-devops/mcp npm package**.

**Version**: 2.0  
**Last Updated**: November 28, 2025  
**Estimated Setup Time**: 10-15 minutes  
**Difficulty Level**: ⭐⭐ Intermediate

> **🎉 New in Version 2.0**: Migrated from custom Python implementation to **official Microsoft Azure DevOps MCP package** (`@azure-devops/mcp` on npm). This provides better stability, automatic updates, and comprehensive Azure DevOps API coverage maintained by Microsoft.

---

## 📚 Glossary of Terms

- **Azure DevOps**: Microsoft's DevOps platform providing version control, build pipelines, work tracking, and collaboration tools
- **Personal Access Token (PAT)**: Secure authentication credential for programmatic access to Azure DevOps APIs
- **Work Item**: Unit of work tracked in Azure DevOps (e.g., user story, bug, task, feature)
- **WIQL**: Work Item Query Language - SQL-like syntax for querying Azure DevOps work items
- **Build Pipeline**: Automated workflow for building, testing, and deploying code
- **Pull Request (PR)**: Code review request in Git where developers propose changes to merge into another branch
- **Repository**: Git version control storage location for code and files
- **MCP Tool**: Function exposed via Model Context Protocol that AI agents can call to perform actions
- **Official MCP Package**: Microsoft-maintained npm package providing Azure DevOps MCP server capabilities
- **Container Wrapper**: Node.js application that runs the official MCP server with HTTP health checks for Azure Container Apps

---

## 🎯 Features (Official Microsoft Implementation)

This MCP server uses the official `@azure-devops/mcp` package, providing comprehensive capabilities:

### Core Domains

- **Core Operations**: Organization settings, projects, teams management
- **Work Item Management**: Query, create, update work items using WIQL and REST API
- **Build & Release Pipelines**: List pipelines, view build history, trigger builds, check build status
- **Repository Access**: List Git repositories, view repository metadata, branch management
- **Pull Request Management**: List PRs, check review status, view PR details, create/update PRs
- **Test Plans**: Test case management, test run execution, test result analysis
- **Wiki**: Wiki page management and content operations
- **Search**: Code search, work item search across projects
- **Advanced Security**: Security alerts and vulnerability scanning

### Authentication Options

- **Environment Variable** (recommended for Container Apps): Uses `ADO_MCP_AUTH_TOKEN`
- **Azure CLI**: Uses `az` CLI credentials (`az devops login`)
- **Interactive**: Browser-based OAuth flow (not recommended for containers)

---

## ✅ Prerequisites

- **Node.js**: Version 20 or higher (official package requirement)
- **Docker** (for container deployment): Version 20.10+ with BuildKit enabled
- **Azure DevOps**: Organization name (e.g., `contoso` from `https://dev.azure.com/contoso`)
- **Personal Access Token (PAT)**: Required scopes:
  - `Code (Read)` - For repository and PR access
  - `Build (Read)` - For pipeline and build access
  - `Work Items (Read)` - For work item queries
  - For write operations, enable: `Code (Read & Write)`, `Build (Read & Execute)`, `Work Items (Read & Write)`

---

## ⚙️ Environment Variables

| Variable              | Required  | Default  | Description                                                     |
| --------------------- | --------- | -------- | --------------------------------------------------------------- |
| `ADO_ORG`             | **Yes**   | -        | Azure DevOps organization name (not full URL)                   |
| `ADO_MCP_AUTH_TOKEN`  | **Yes\*** | -        | Azure DevOps Personal Access Token (\*required for envvar auth) |
| `AUTHENTICATION_TYPE` | No        | `envvar` | Authentication method: `interactive`, `azcli`, or `envvar`      |
| `LOG_LEVEL`           | No        | `info`   | Logging level: `debug`, `info`, `warn`, `error`                 |
| `HEALTH_CHECK_PORT`   | No        | `8080`   | HTTP health check port (Container Apps requirement)             |

**Note**: The official package uses different environment variable names than the previous custom implementation. See migration guide below.

---

## 🔧 Setup (Container Deployment)

### 1. Create Azure DevOps Personal Access Token

1. Navigate to Azure DevOps: `https://dev.azure.com/{your-organization}`
2. Click your profile icon → **Personal access tokens**
3. Click **+ New Token**
4. Configure:
   - **Name**: "MCP Server Access"
   - **Organization**: Select your organization
   - **Expiration**: 90 days (or custom)
   - **Scopes**: Select:
     - ✅ Code (Read)
     - ✅ Build (Read)
     - ✅ Work Items (Read)
5. Click **Create** and copy the token immediately (won't be shown again)

### 2. Configure Environment

Create `.env` file with your credentials:

```bash
cp .env.example .env
# Edit .env and set:
ADO_ORG=your-organization-name
ADO_MCP_AUTH_TOKEN=your_pat_token_here
AUTHENTICATION_TYPE=envvar
```

### 3. Build Container Image

```bash
docker build -t azure-devops-mcp:latest .
```

### 4. Run Container

```bash
docker run -d \
  --name azure-devops-mcp \
  -p 8080:8080 \
  --env-file .env \
  azure-devops-mcp:latest
```

### 5. Verify Health

```bash
curl http://localhost:8080/health
# Expected: {"status":"healthy","service":"Azure DevOps MCP Server (Official)"}
```

Server will start on `http://localhost:8080`

---

## 🐳 Docker Deployment

### Build Image

```bash
docker build -t azure-devops-mcp-server .
```

### Run Container

```bash
docker run -d \
  -p 8080:8080 \
  -e AZURE_DEVOPS_PAT="your_pat_token" \
  -e AZURE_DEVOPS_ORG_URL="https://dev.azure.com/your-org" \
  --name azure-devops-mcp \
  azure-devops-mcp-server
```

---

## 🛠️ MCP Tools

### 1. query_work_items

Query work items using WIQL (Work Item Query Language).

**Parameters**:

- `query` (string, required): WIQL query string
- `project` (string, optional): Project name to scope the query
- `limit` (integer, optional): Maximum results (default: 50)

**Example**:

```python
# Query active bugs in a project
result = await agent.call_tool(
    "query_work_items",
    query="SELECT [System.Id], [System.Title] FROM WorkItems WHERE [System.WorkItemType] = 'Bug' AND [System.State] = 'Active'",
    project="MyProject",
    limit=20
)

# Returns:
# {
#   "work_items": [
#     {
#       "id": 12345,
#       "title": "Fix login issue",
#       "type": "Bug",
#       "state": "Active",
#       "assigned_to": "John Doe",
#       "created_date": "2024-12-01T10:00:00Z",
#       "priority": 1,
#       "url": "https://dev.azure.com/org/project/_workitems/edit/12345"
#     }
#   ],
#   "count": 1,
#   "query": "SELECT [System.Id]..."
# }
```

### 2. list_pipelines

List build pipelines for a project.

**Parameters**:

- `project` (string, required): Azure DevOps project name
- `limit` (integer, optional): Maximum results (default: 30)

**Example**:

```python
result = await agent.call_tool(
    "list_pipelines",
    project="MyProject",
    limit=10
)

# Returns:
# {
#   "pipelines": [
#     {
#       "id": 42,
#       "name": "CI-Build",
#       "path": "\\",
#       "type": "build",
#       "revision": 5,
#       "queue_status": "enabled",
#       "url": "https://dev.azure.com/org/project/_build/definition?definitionId=42"
#     }
#   ],
#   "count": 1,
#   "project": "MyProject"
# }
```

### 3. list_builds

List recent builds for a project or pipeline.

**Parameters**:

- `project` (string, required): Azure DevOps project name
- `pipeline_id` (integer, optional): Filter by specific pipeline ID
- `status` (string, optional): Filter by status: `completed`, `inProgress`, `notStarted`, `all` (default: `all`)
- `limit` (integer, optional): Maximum results (default: 20)

**Example**:

```python
result = await agent.call_tool(
    "list_builds",
    project="MyProject",
    pipeline_id=42,
    status="completed",
    limit=5
)

# Returns:
# {
#   "builds": [
#     {
#       "id": 98765,
#       "build_number": "20241222.1",
#       "status": "completed",
#       "result": "succeeded",
#       "source_branch": "refs/heads/main",
#       "queue_time": "2024-12-22T09:00:00Z",
#       "start_time": "2024-12-22T09:01:00Z",
#       "finish_time": "2024-12-22T09:15:00Z",
#       "requested_for": "Jane Smith",
#       "definition_name": "CI-Build",
#       "url": "https://dev.azure.com/org/project/_build/results?buildId=98765"
#     }
#   ],
#   "count": 1,
#   "project": "MyProject"
# }
```

### 4. list_repositories

List Git repositories in a project.

**Parameters**:

- `project` (string, required): Azure DevOps project name
- `limit` (integer, optional): Maximum results (default: 30)

**Example**:

```python
result = await agent.call_tool(
    "list_repositories",
    project="MyProject"
)

# Returns:
# {
#   "repositories": [
#     {
#       "id": "abc123-def456-ghi789",
#       "name": "my-app",
#       "url": "https://dev.azure.com/org/project/_apis/git/repositories/abc123",
#       "web_url": "https://dev.azure.com/org/project/_git/my-app",
#       "default_branch": "refs/heads/main",
#       "size": 12345678,
#       "is_disabled": false
#     }
#   ],
#   "count": 1,
#   "project": "MyProject"
# }
```

### 5. list_pull_requests

List pull requests for a repository.

**Parameters**:

- `project` (string, required): Azure DevOps project name
- `repository_id` (string, required): Repository ID or name
- `status` (string, optional): Filter by status: `active`, `completed`, `abandoned`, `all` (default: `active`)
- `limit` (integer, optional): Maximum results (default: 30)

**Example**:

```python
result = await agent.call_tool(
    "list_pull_requests",
    project="MyProject",
    repository_id="my-app",
    status="active"
)

# Returns:
# {
#   "pull_requests": [
#     {
#       "pull_request_id": 123,
#       "title": "Add new feature",
#       "description": "Implements feature XYZ",
#       "status": "active",
#       "created_by": "Alice Johnson",
#       "creation_date": "2024-12-20T14:00:00Z",
#       "source_ref_name": "refs/heads/feature/xyz",
#       "target_ref_name": "refs/heads/main",
#       "merge_status": "succeeded",
#       "url": "https://dev.azure.com/org/project/_git/my-app/pullrequest/123"
#     }
#   ],
#   "count": 1,
---

## 📦 What's Inside (Technical Architecture)

This implementation is a **Container Wrapper** that runs the official Microsoft Azure DevOps MCP server:

```

Container (Node.js 20)
├── index.js (Wrapper Script)
│ ├── Spawns: npx -y @azure-devops/mcp <organization>
│ ├── Manages: stdio transport for MCP communication
│ └── Provides: HTTP health check server (port 8080)
│
└── Official @azure-devops/mcp Package (npm)
├── Transport: stdio (StdioServerTransport)
├── Authentication: envvar, azcli, or interactive
└── Domains: core, work, repositories, pipelines, test-plans, wiki, search, advanced-security

````

**Why the Wrapper?**
- The official package uses **stdio transport** for MCP communication
- Azure Container Apps requires **HTTP health checks** for container health monitoring
- The wrapper (`index.js`) bridges these requirements by:
  - Running the official package as a child process (stdio transport preserved)
  - Providing a parallel HTTP server on port 8080 for health checks
  - Zero modification to the official Microsoft package

---

## 🔄 Migration Guide (v1.0 → v2.0)

If you're upgrading from the custom Python implementation (v1.0) to the official Microsoft implementation (v2.0):

### Environment Variable Changes

| Old (v1.0)             | New (v2.0)             | Notes                                       |
| ---------------------- | ---------------------- | ------------------------------------------- |
| `AZURE_DEVOPS_PAT`     | `ADO_MCP_AUTH_TOKEN`   | Same value (PAT), different name            |
| `AZURE_DEVOPS_ORG_URL` | `ADO_ORG`              | **Organization name only** (e.g., `contoso` not `https://dev.azure.com/contoso`) |
| `MCP_HOST`             | *(removed)*            | Health check always on 0.0.0.0              |
| `MCP_PORT`             | `HEALTH_CHECK_PORT`    | Default 8080, only affects health endpoint  |
| `MCP_DEBUG`            | `LOG_LEVEL`            | Use `debug`, `info`, `warn`, `error`        |
| `CORS_ORIGINS`         | *(removed)*            | Not applicable (stdio transport)            |

### Update Your Configuration

**Old .env (v1.0):**
```bash
AZURE_DEVOPS_PAT=ghp_abc123...
AZURE_DEVOPS_ORG_URL=https://dev.azure.com/contoso
MCP_HOST=0.0.0.0
MCP_PORT=8080
LOG_LEVEL=INFO
````

**New .env (v2.0):**

```bash
ADO_ORG=contoso
ADO_MCP_AUTH_TOKEN=ghp_abc123...
AUTHENTICATION_TYPE=envvar
LOG_LEVEL=info
HEALTH_CHECK_PORT=8080
```

### Rebuild Container

```bash
# Pull latest changes
git pull origin main

# Rebuild with new Dockerfile (Node.js 20)
docker build -t azure-devops-mcp:2.0 .

# Stop old container
docker stop azure-devops-mcp

# Start new container with updated env vars
docker run -d \
  --name azure-devops-mcp \
  -p 8080:8080 \
  --env-file .env \
  azure-devops-mcp:2.0
```

---

## 🏥 Health Check

**Endpoint**: `GET /health`

**Response**:

```json
{
  "status": "healthy",
  "service": "Azure DevOps MCP Server (Official)",
  "timestamp": "2025-11-28T10:30:00.000Z",
  "organization": "contoso"
}
```

**Usage in Container Apps**:

```yaml
healthProbe:
  httpGet:
    path: /health
    port: 8080
  initialDelaySeconds: 5
  periodSeconds: 30
  timeoutSeconds: 10
```

---

## 📊 API Rate Limits

Azure DevOps API has the following rate limits:

- **Global Limit**: 200 requests per user per organization per hour
- **Per Resource**: Specific endpoints may have additional limits
- **Burst Protection**: Up to 1000 requests allowed in short bursts

**Best Practices**:

- Implement caching for frequently accessed data
- Use batch operations where available
- Monitor rate limit headers in responses
- Implement exponential backoff for retries

---

## 🔒 Security Considerations

1. **Token Protection**: Store PAT in Azure Key Vault or secure environment variables, never commit to version control
2. **Scope Minimization**: Grant only necessary permissions (Read vs Read & Write)
3. **Token Rotation**: Regenerate PATs every 90 days or less
4. **Network Security**: Official package uses secure HTTPS for all Azure DevOps API communication
5. **Container Security**: Node.js 20-slim base image receives regular security updates
6. **Audit Logging**: Monitor MCP server logs for unusual access patterns

---

## 🐛 Troubleshooting

### Error: "Organization not found" or "Invalid organization name"

**Cause**: `ADO_ORG` contains full URL instead of organization name

**Solution**:

```bash
# ❌ Wrong (full URL)
ADO_ORG=https://dev.azure.com/contoso

# ✅ Correct (organization name only)
ADO_ORG=contoso
```

### Error: "Authentication failed" or "401 Unauthorized"

**Cause**: `ADO_MCP_AUTH_TOKEN` environment variable not set, invalid, or expired

**Solution**:

```bash
# Verify environment variable
echo $ADO_MCP_AUTH_TOKEN  # Linux/macOS
echo %ADO_MCP_AUTH_TOKEN%  # Windows

# Verify in running container
docker exec azure-devops-mcp env | grep ADO_MCP_AUTH_TOKEN

# Set in .env file
ADO_MCP_AUTH_TOKEN=your_token_here
AUTHENTICATION_TYPE=envvar

# Restart container
docker restart azure-devops-mcp
```

### Error: "VS403463: The user is not authorized to access this resource"

**Cause**: PAT missing required scopes or expired

**Solution**:

1. Regenerate PAT with correct scopes (Code, Build, Work Items - Read)
2. Update `.env` file with new token
3. Restart container: `docker restart azure-devops-mcp`

### Health Check Returns 500 or Container Unhealthy

**Cause**: Official MCP process crashed or not spawned correctly

**Solution**:

```bash
# Check container logs
docker logs azure-devops-mcp

# Common issues:
# - Missing ADO_ORG environment variable
# - Invalid organization name
# - npm install failed during build
# - Node.js version < 20

# Rebuild container
docker build --no-cache -t azure-devops-mcp:latest .
docker run -d --name azure-devops-mcp -p 8080:8080 --env-file .env azure-devops-mcp:latest
```

### Container Starts But MCP Server Not Responding

**Cause**: Official package installation failed or incompatible Node.js version

**Solution**:

```bash
# Verify Node.js version in container
docker exec azure-devops-mcp node --version
# Should be v20.x.x or higher

# Verify package installation
docker exec azure-devops-mcp npm list @azure-devops/mcp
# Should show @azure-devops/mcp@1.0.0 or higher

# Rebuild with clean cache
docker build --no-cache -t azure-devops-mcp:latest .
```

---

## 📚 Official Package Documentation

This implementation uses the **official Microsoft Azure DevOps MCP package**:

- **npm Package**: [@azure-devops/mcp](https://www.npmjs.com/package/@azure-devops/mcp)
- **GitHub Repository**: [microsoft/azure-devops-mcp](https://github.com/microsoft/azure-devops-mcp)
- **Documentation**: [Azure DevOps MCP Server Guide](https://github.com/microsoft/azure-devops-mcp#readme)

**Available Domains** (from official package):

- `core` - Organization and project management
- `work` - Work items, boards, queries (WIQL)
- `repositories` - Git repositories, branches, commits
- `pipelines` - Build and release pipelines
- `test-plans` - Test cases, plans, and runs
- `wiki` - Wiki pages and content
- `search` - Code and work item search
- `advanced-security` - Security alerts and scanning

**Authentication Methods**:

- `envvar` - Environment variable (`ADO_MCP_AUTH_TOKEN`) ✅ **Recommended for containers**
- `azcli` - Azure CLI credentials (`az devops login`)
- `interactive` - Browser OAuth flow (not suitable for containers)

---

## 🔗 Related Documentation

- [Azure DevOps REST API Documentation](https://learn.microsoft.com/en-us/rest/api/azure/devops/)
- [WIQL Syntax Reference](https://learn.microsoft.com/en-us/azure/devops/boards/queries/wiql-syntax)
- [Azure DevOps Personal Access Tokens](https://learn.microsoft.com/en-us/azure/devops/organizations/accounts/use-personal-access-tokens-to-authenticate)
- [Model Context Protocol Specification](https://spec.modelcontextprotocol.io/)
- [Azure Container Apps Documentation](https://learn.microsoft.com/en-us/azure/container-apps/)

---

## 🚀 Next Steps

After setting up the Azure DevOps MCP server, explore these related guides:

1. **[GitHub MCP Server](../github/README.md)** - Integrate GitHub repositories, PRs, and issues ⭐⭐ Intermediate
2. **[Microsoft Learn Docs MCP](../microsoft-learn-docs/README.md)** - Search Microsoft documentation ⭐ Beginner
3. **[Multi-Agent Development Guide](../../docs/MULTI_AGENT.md)** - Build agents with multiple MCP servers ⭐⭐⭐ Advanced
4. **[Function Calling Patterns](../../docs/FUNCTION_CALLING.md)** - Use MCP tools in agent code ⭐⭐ Intermediate

---

## 📝 License

This MCP server wrapper is part of the AI Landing Zone Developer Starter Kit and follows the same license terms. The official `@azure-devops/mcp` package is licensed by Microsoft under the MIT License.

---

## 🤝 Contributing

Found an issue with the container wrapper? Have suggestions for improvements?

- **Report Issues**: [AI Landing Zone Issues](https://github.com/your-org/ai-landing-zone/issues)
- **Official Package Issues**: [microsoft/azure-devops-mcp Issues](https://github.com/microsoft/azure-devops-mcp/issues)
- **Contribution Guide**: See [CONTRIBUTING.md](../../CONTRIBUTING.md)

---

## 📋 Version History

### Version 2.0 (November 28, 2025)

- ✨ **Breaking Change**: Migrated from custom Python implementation to official Microsoft `@azure-devops/mcp` npm package
- 🔄 Updated environment variables: `AZURE_DEVOPS_PAT` → `ADO_MCP_AUTH_TOKEN`, `AZURE_DEVOPS_ORG_URL` → `ADO_ORG`
- 🐳 Changed base image: Python 3.11-slim → Node.js 20-slim
- ✅ Added container wrapper for Azure Container Apps compatibility (HTTP health checks)
- 📖 Comprehensive migration guide for v1.0 users
- 🔒 Enhanced security with official Microsoft-maintained package

### Version 1.0 (December 22, 2024)

- 🎉 Initial custom Python FastMCP implementation
- ⚡ Work items, pipelines, repositories, PRs support
- 🏥 HTTP health check endpoint
- 📚 Beginner-friendly documentation
