# GitHub MCP Server (Official)

**Version**: 2.0  
**Last Updated**: November 28, 2025  
**Estimated Setup Time**: 10-15 minutes  
**Difficulty Level**: ⭐⭐ Intermediate

Model Context Protocol (MCP) server for GitHub integration using the **official GitHub MCP Server** (https://github.com/github/github-mcp-server). This provides AI agents with comprehensive GitHub capabilities including repository management, code search, pull requests, issues, GitHub Actions, code security, and more.

## 📚 What Changed in Version 2.0

**Migration from Custom Python to Official GitHub Implementation:**

- **v1.x (Custom)**: 343-line custom Python FastMCP server with 4 basic tools
- **v2.0 (Official)**: Official GitHub MCP Server Docker image with **100+ tools** across **20+ toolsets**
- **Why Upgrade**: GitHub-maintained updates, enterprise features, advanced capabilities, better performance

**Key Improvements:**

- ✅ **100+ Official Tools**: Comprehensive GitHub API coverage maintained by GitHub
- ✅ **20+ Toolsets**: Modular categories for fine-grained control
- ✅ **Enterprise Support**: GitHub Enterprise Server (GHES) and GitHub Enterprise Cloud (GHE Cloud)
- ✅ **Advanced Modes**: Read-only mode, lockdown mode, dynamic toolsets
- ✅ **Zero Maintenance**: Official image updates automatically with GitHub API changes
- ✅ **MIT Licensed**: Free and open source

## 📚 Glossary of Terms

- **MCP (Model Context Protocol)**: Standard protocol for connecting AI agents to external data sources
- **Toolset**: Category of related GitHub operations (e.g., repos, issues, pull_requests)
- **Read-Only Mode**: Safety mode that prevents all GitHub modifications
- **Lockdown Mode**: Security mode limiting public repo content to users with push access
- **Dynamic Toolsets**: Allows AI agents to enable toolsets on demand
- **GHES**: GitHub Enterprise Server (self-hosted GitHub instance)
- **GHE Cloud**: GitHub Enterprise Cloud (managed enterprise GitHub)
- **stdio Transport**: Communication method where MCP server uses standard input/output

## What is GitHub MCP Server?

The GitHub MCP Server is an **official GitHub-maintained service** that enables AI agents to interact with GitHub using the Model Context Protocol. Think of it as a **secure bridge** between AI agents and GitHub, providing structured access to repositories, issues, pull requests, actions, security features, and more.

**In Simple Terms:**  
Instead of AI agents making raw API calls to GitHub (which requires complex authentication and error handling), the GitHub MCP Server provides a standardized set of **100+ tools** organized into **20+ categories** (toolsets). Agents simply call tools like `get_file_contents` or `create_pull_request`, and the MCP server handles all GitHub API interactions securely.

## Why Use Official GitHub MCP Server?

**Benefits:**

- **Comprehensive Coverage**: 100+ tools across repos, issues, PRs, actions, security, discussions, gists, and more
- **Official Support**: Maintained by GitHub, guaranteed compatibility with GitHub API changes
- **Enterprise Ready**: Supports GHES and GHE Cloud with custom host configuration
- **Security Features**: Read-only mode, lockdown mode, fine-grained token scopes
- **Performance**: Written in Go for high performance and low resource usage
- **Zero Maintenance**: Docker image updates automatically from GitHub Container Registry

**Use Cases:**

- **Developer Agents**: Automate code reviews, PR management, issue triage
- **DevOps Automation**: Manage GitHub Actions workflows, deployments, CI/CD pipelines
- **Security Scanning**: Access code security, Dependabot alerts, secret scanning
- **Documentation**: Sync GitHub wikis, discussions, project documentation
- **Team Collaboration**: Manage orgs, teams, notifications, stargazers

## Prerequisites

- **Docker**: For running official GitHub MCP Server container
- **GitHub Personal Access Token (PAT)**: From https://github.com/settings/tokens/new
- **Required Token Scopes**:
  - `repo` - Full repository access (code, issues, PRs)
  - `read:org` - Read organization membership
  - `read:user` - Read user profile data
  - `workflow` - GitHub Actions workflows (if using actions toolset)
  - `read:packages` - Read packages (if using packages-related features)

## Available Toolsets (20+)

The official GitHub MCP Server organizes tools into modular **toolsets**. You can enable specific toolsets based on your use case:

| Toolset         | Description                                   | Example Tools                                                       |
| --------------- | --------------------------------------------- | ------------------------------------------------------------------- |
| `context`       | Current user and GitHub context (recommended) | `get_current_user`, `get_rate_limit`                                |
| `repos`         | Repository management                         | `list_repos`, `get_repo`, `create_repo`, `get_file_contents`        |
| `issues`        | Issue tracking                                | `list_issues`, `create_issue`, `update_issue`, `add_comment`        |
| `pull_requests` | Pull request operations                       | `list_prs`, `create_pr`, `merge_pr`, `request_reviewers`            |
| `actions`       | GitHub Actions workflows and CI/CD            | `list_workflows`, `trigger_workflow`, `get_workflow_run`            |
| `code_security` | Code scanning and security                    | `list_code_scanning_alerts`, `get_code_scanning_analysis`           |
| `dependabot`    | Dependabot operations                         | `list_dependabot_alerts`, `update_dependabot_alert`                 |
| `discussions`   | GitHub Discussions                            | `list_discussions`, `create_discussion`, `add_discussion_comment`   |
| `gists`         | GitHub Gist operations                        | `list_gists`, `create_gist`, `update_gist`                          |
| `git`           | Low-level Git API operations                  | `get_commit`, `create_blob`, `create_tree`, `create_commit`         |
| `labels`        | Label management                              | `list_labels`, `create_label`, `update_label`, `add_labels_to_issue |

`                |
|`notifications`        | GitHub Notifications                            |`list_notifications`, `mark_as_read`, `get_thread`                 |
|`orgs`                 | Organization management                         |`list_orgs`, `get_org`, `list_org_members`                         |
|`projects`             | GitHub Projects (classic and new)               |`list_projects`, `create_project`, `update_project`                |
|`secret_protection`    | Secret scanning                                 |`list_secret_scanning_alerts`, `update_secret_scanning_alert`      |
|`security_advisories`  | Security advisory management                    |`list_repository_advisories`, `create_repository_advisory`         |
|`stargazers`           | Stargazer operations                            |`list_stargazers`, `star_repo`, `unstar_repo`                      |
|`users`                | User management                                 |`get_user`, `list_followers`, `list_following`                     |
|`experiments` | Experimental features | Various experimental GitHub API features |

**Special Toolset Keywords:**

- **`default`**: Enables context, repos, issues, pull_requests, users (recommended for most use cases)
- **`all`**: Enables ALL available toolsets (100+ tools)

## Setup

### 1. Create GitHub Personal Access Token

1. Visit https://github.com/settings/tokens/new
2. Select scopes:
   - ✅ `repo` (full repository access)
   - ✅ `read:org` (organization membership)
   - ✅ `read:user` (user profile)
   - ✅ `workflow` (GitHub Actions - optional)
3. Generate token and **copy it securely**

### 2. Configure Environment

```bash
cd mcp-servers/github
cp .env.example .env
# Edit .env and set GITHUB_PERSONAL_ACCESS_TOKEN
```

**Example .env configuration:**

```env
# Required
GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxx

# Toolsets (default, all, or comma-separated list)
GITHUB_TOOLSETS=default

# Optional: Read-only mode (prevents modifications)
GITHUB_READ_ONLY=

# Optional: Lockdown mode (stricter access controls)
GITHUB_LOCKDOWN_MODE=

# Optional: Log level (error, warn, info, debug)
LOG_LEVEL=info
```

### 3. Build Docker Image

```bash
docker build -t github-mcp-server .
```

### 4. Run Container

```bash
docker run -d \
  -p 8080:8080 \
  -e GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxx \
  -e GITHUB_TOOLSETS=default \
  -e LOG_LEVEL=info \
  --name github-mcp \
  github-mcp-server
```

### 5. Verify Health

```bash
curl http://localhost:8080/health
```

**Expected Response:**

```json
{
  "status": "healthy",
  "service": "GitHub MCP Server (Official)",
  "version": "latest",
  "toolsets": "default",
  "read_only": false,
  "lockdown_mode": false,
  "github_host": "https://github.com",
  "timestamp": "2025-11-28T10:30:00.000Z"
}
```

## Configuration Options

### Toolset Configuration

**Enable Default Toolsets** (context, repos, issues, pull_requests, users):

```bash
GITHUB_TOOLSETS=default
```

**Enable All Toolsets** (100+ tools):

```bash
GITHUB_TOOLSETS=all
```

**Enable Specific Toolsets** (comma-separated):

```bash
GITHUB_TOOLSETS=repos,issues,pull_requests,actions,code_security
```

**Enable Individual Tools** (additive with toolsets):

```bash
GITHUB_TOOLSETS=default
GITHUB_TOOLS=get_file_contents,create_pull_request,trigger_workflow
```

### Operational Modes

**Read-Only Mode** (prevents all modifications):

```bash
GITHUB_READ_ONLY=1
```

Use cases:

- Development and testing environments
- Security audits and compliance checks
- Agent training and experimentation

**Lockdown Mode** (limits public repo content to users with push access):

```bash
GITHUB_LOCKDOWN_MODE=1
```

Use cases:

- Enterprise security requirements
- Prevent information leakage from public repos
- Compliance with data access policies

**Dynamic Toolsets** (enable toolsets on demand):

```bash
GITHUB_DYNAMIC_TOOLSETS=1
```

Use cases:

- Allow AI agents to request additional toolsets as needed
- Reduce initial tool count for better LLM performance
- Adaptive toolset loading based on agent tasks

### Enterprise Configuration

**GitHub Enterprise Server (GHES)**:

```bash
GITHUB_HOST=https://github.example.com
GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

**GitHub Enterprise Cloud**:

```bash
GITHUB_HOST=https://github.com
GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

## Example Use Cases

### Use Case 1: Code Review Agent

**Scenario**: AI agent reviews pull requests and provides feedback

**Configuration**:

```env
GITHUB_TOOLSETS=repos,pull_requests,code_security,actions
GITHUB_READ_ONLY=  # Allow comments and reviews
```

**Tools Used**:

- `list_prs` - Get open pull requests
- `get_file_contents` - Read changed files
- `create_pr_review` - Submit code review
- `list_code_scanning_alerts` - Check security issues

### Use Case 2: DevOps Automation Agent

**Scenario**: AI agent manages GitHub Actions workflows and deployments

**Configuration**:

```env
GITHUB_TOOLSETS=repos,actions,issues,notifications
GITHUB_READ_ONLY=  # Allow workflow triggers
```

**Tools Used**:

- `list_workflows` - Get available workflows
- `trigger_workflow` - Start deployments
- `get_workflow_run` - Check run status
- `create_issue` - Report deployment failures

### Use Case 3: Security Scanning Agent

**Scenario**: AI agent monitors security alerts and Dependabot updates

**Configuration**:

```env
GITHUB_TOOLSETS=repos,code_security,dependabot,secret_protection,security_advisories
GITHUB_READ_ONLY=1  # Read-only security monitoring
```

**Tools Used**:

- `list_code_scanning_alerts` - Get code security issues
- `list_dependabot_alerts` - Get dependency vulnerabilities
- `list_secret_scanning_alerts` - Detect leaked secrets
- `list_repository_advisories` - Get security advisories

### Use Case 4: Documentation Sync Agent

**Scenario**: AI agent synchronizes documentation between GitHub and external systems

**Configuration**:

```env
GITHUB_TOOLSETS=repos,discussions,gists
GITHUB_READ_ONLY=  # Allow documentation updates
```

**Tools Used**:

- `get_file_contents` - Read markdown files
- `create_or_update_file` - Update documentation
- `list_discussions` - Sync GitHub Discussions
- `create_gist` - Share code snippets

## Migration from v1.x (Custom Python)

If you're upgrading from the custom Python implementation (v1.x), follow these steps:

### Step 1: Backup Custom Implementation

```bash
cd mcp-servers/github
mv server.py server.py.v1-archive
mv requirements.txt requirements.txt.v1-archive
```

### Step 2: Update Environment Variables

**Old (.env v1.x)**:

```env
GITHUB_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxx
MCP_HOST=0.0.0.0
MCP_PORT=8080
```

**New (.env v2.0)**:

```env
GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxx
GITHUB_TOOLSETS=default
LOG_LEVEL=info
```

### Step 3: Update Docker Commands

**Old (v1.x)**:

```bash
docker build -t github-mcp-server .
docker run -d -p 8080:8080 -e GITHUB_TOKEN=xxx github-mcp-server
```

**New (v2.0)**:

```bash
docker build -t github-mcp-server .
docker run -d -p 8080:8080 -e GITHUB_PERSONAL_ACCESS_TOKEN=xxx -e GITHUB_TOOLSETS=default github-mcp-server
```

### Step 4: Update Agent Tool Calls

**Old (v1.x custom tools)**:

```python
# v1.x had 4 custom tools: list_repositories, search_code, (PRs, issues implied)
repos = await agent.call_tool("list_repositories", owner="microsoft")
```

**New (v2.0 official tools)**:

```python
# v2.0 has 100+ official tools with consistent naming
repos = await agent.call_tool("list_repos", owner="microsoft")
code = await agent.call_tool("get_file_contents", owner="microsoft", repo="vscode", path="README.md")
pr = await agent.call_tool("create_pr", owner="microsoft", repo="vscode", title="Fix typo", head="fix-typo", base="main")
```

**Tool Mapping (v1 → v2)**:

| v1.x Custom Tool    | v2.0 Official Tool                    | Notes                               |
| ------------------- | ------------------------------------- | ----------------------------------- |
| `list_repositories` | `list_repos`                          | Same functionality, shorter name    |
| `search_code`       | `search_code` (in repos toolset)      | Available in repos toolset          |
| (PR operations)     | `pull_requests` toolset (10+ tools)   | Full PR lifecycle management        |
| (Issue operations)  | `issues` toolset (10+ tools)          | Full issue lifecycle management     |
| (Not available)     | `actions` toolset (workflow tools)    | NEW: GitHub Actions automation      |
| (Not available)     | `code_security` toolset (security)    | NEW: Code scanning, security alerts |
| (Not available)     | `dependabot` toolset (dependencies)   | NEW: Dependabot alerts and updates  |
| (Not available)     | `discussions` toolset (community)     | NEW: GitHub Discussions support     |
| (Not available)     | `gists` toolset (code sharing)        | NEW: Gist creation and management   |
| (Not available)     | `git` toolset (low-level Git API)     | NEW: Direct Git object manipulation |
| (Not available)     | `secret_protection` (secret scanning) | NEW: Secret leak detection          |
| (Not available)     | `security_advisories` (advisories)    | NEW: Security advisory management   |

### Step 5: Verify Migration

```bash
# Check health endpoint
curl http://localhost:8080/health

# Expected response shows official server
{
  "status": "healthy",
  "service": "GitHub MCP Server (Official)",
  "version": "latest",
  "toolsets": "default"
}
```

## Troubleshooting

### Common Issues

**Issue 1: Container won't start**

**Symptom**: Docker container exits immediately

**Solution**:

```bash
# Check logs
docker logs github-mcp

# Common causes:
# 1. Missing GITHUB_PERSONAL_ACCESS_TOKEN
docker run ... -e GITHUB_PERSONAL_ACCESS_TOKEN=ghp_xxx ...

# 2. Invalid token format
# Ensure token starts with 'ghp_' (classic) or 'github_pat_' (fine-grained)
```

**Issue 2: Health check fails**

**Symptom**: `/health` endpoint returns 503 Unhealthy

**Solution**:

```bash
# Check if github-mcp-server binary is running
docker exec github-mcp ps aux | grep github-mcp-server

# Check wrapper logs
docker logs github-mcp

# Common causes:
# 1. MCP process crashed (check logs for errors)
# 2. Invalid GITHUB_PERSONAL_ACCESS_TOKEN (401 authentication errors)
# 3. Network connectivity issues (can't reach github.com)
```

**Issue 3: "403 Forbidden" errors**

**Symptom**: Tools return "Resource not accessible by personal access token"

**Solution**:

```bash
# Check token scopes
# Go to https://github.com/settings/tokens
# Ensure token has required scopes: repo, read:org, read:user, workflow

# For GitHub Actions toolset, add 'workflow' scope
# For packages, add 'read:packages' scope
```

**Issue 4: Enterprise Server connection fails**

**Symptom**: "Unable to connect to GITHUB_HOST"

**Solution**:

```bash
# Verify GITHUB_HOST format
GITHUB_HOST=https://github.example.com  # ✅ Correct (with https://)
GITHUB_HOST=github.example.com          # ❌ Incorrect (missing protocol)

# Test connectivity from container
docker exec github-mcp curl -I https://github.example.com

# Check enterprise server SSL certificate
# Add ca-certificates if using self-signed certs
```

**Issue 5: Toolsets not recognized**

**Symptom**: "Unknown toolset" or "toolset not found" errors

**Solution**:

```bash
# Use valid toolset names (lowercase, underscores)
GITHUB_TOOLSETS=pull_requests  # ✅ Correct
GITHUB_TOOLSETS=pullRequests   # ❌ Incorrect

# Verify toolset name from official list
# See "Available Toolsets" section above

# Use 'all' to enable everything for testing
GITHUB_TOOLSETS=all
```

## Architecture

### Official GitHub MCP Server (Go Binary)

```
┌─────────────────────────────────────────────────────────────────┐
│                     Azure Container Apps                        │
│                                                                 │
│  ┌────────────────────────────────────────────────────────┐   │
│  │  Node.js Wrapper (index.js)                            │   │
│  │                                                         │   │
│  │  ┌──────────────────┐      ┌────────────────────────┐ │   │
│  │  │ HTTP Health      │      │ Official GitHub MCP    │ │   │
│  │  │ Server           │      │ Server (Go Binary)     │ │   │
│  │  │                  │      │                        │ │   │
│  │  │ Port: 8080       │      │ Transport: stdio       │ │   │
│  │  │ Endpoints:       │      │ Image: ghcr.io/github/ │ │   │
│  │  │ - /health        │◄─────┤   github-mcp-server    │ │   │
│  │  │ - /healthz       │      │                        │ │   │
│  │  └──────────────────┘      └────────────────────────┘ │   │
│  │                                     │                  │   │
│  │                                     ▼                  │   │
│  │                             ┌────────────────────────┐ │   │
│  │                             │ GitHub API             │ │   │
│  │                             │ (github.com or GHES)   │ │   │
│  │                             └────────────────────────┘ │   │
│  └────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

**Key Components:**

1. **Official GitHub MCP Server (Go)**: Binary from ghcr.io/github/github-mcp-server, uses stdio transport
2. **Node.js Wrapper (index.js)**: Spawns Go binary, adds HTTP health check server
3. **Health Server**: Port 8080 with /health and /healthz endpoints for Container Apps
4. **GitHub API**: Authenticates with GITHUB_PERSONAL_ACCESS_TOKEN, supports github.com and GHES

## Resources

- **Official GitHub MCP Server**: https://github.com/github/github-mcp-server
- **Docker Image**: ghcr.io/github/github-mcp-server
- **MCP Protocol Specification**: https://modelcontextprotocol.io/
- **GitHub REST API**: https://docs.github.com/rest
- **GitHub Token Scopes**: https://docs.github.com/apps/oauth-apps/building-oauth-apps/scopes-for-oauth-apps

## Next Steps

After setting up GitHub MCP Server, explore these related guides:

- **Azure DevOps MCP Server**: Integrate Azure DevOps for CI/CD workflows
- **MS Learn Docs MCP Server**: Search Microsoft documentation
- **Multi-Agent Orchestration**: Combine GitHub MCP with other agents
- **Function Calling Patterns**: Best practices for MCP tool usage

## Support

For issues with the **official GitHub MCP Server**, report to:

- GitHub Issues: https://github.com/github/github-mcp-server/issues

For issues with **this Docker wrapper implementation**, report to:

- AI Landing Zone Issues: (Your repository issues link)

## License

Official GitHub MCP Server: MIT License  
This wrapper implementation: (Your license)

- `limit` (optional): Max results (default: 20)

**Example:**

```python
# Search for "async function" in TypeScript files
results = await agent.call_tool(
    "search_code",
    query="async function",
    language="typescript",
    limit=5
)
```

### `list_pull_requests`

List pull requests for a repository.

**Parameters:**

- `repo` (required): Repository name (owner/repo format)
- `state` (optional): Filter by state ('open', 'closed', 'all')
- `sort` (optional): Sort by ('created', 'updated', 'popularity')
- `limit` (optional): Max results (default: 30)

**Example:**

```python
# List open PRs for microsoft/vscode
prs = await agent.call_tool(
    "list_pull_requests",
    repo="microsoft/vscode",
    state="open"
)
```

### `list_issues`

List issues for a repository.

**Parameters:**

- `repo` (required): Repository name (owner/repo format)
- `state` (optional): Filter by state ('open', 'closed', 'all')
- `labels` (optional): Comma-separated label names
- `limit` (optional): Max results (default: 30)

**Example:**

```python
# List open issues with "bug" label
issues = await agent.call_tool(
    "list_issues",
    repo="microsoft/vscode",
    state="open",
    labels="bug"
)
```

## Health Check

```bash
curl http://localhost:8080/health
```

**Response:**

```json
{
  "status": "healthy",
  "service": "GitHub MCP Server",
  "github_connected": true,
  "timestamp": "2025-11-27T10:30:00.000Z"
}
```

## API Rate Limits

GitHub API has rate limits:

- **Authenticated**: 5,000 requests per hour
- **Unauthenticated**: 60 requests per hour

The server automatically uses your `GITHUB_TOKEN` for authentication to get higher rate limits.

## Security Considerations

- **Token Protection**: Never commit your GitHub token to source control
- **Scopes**: Use minimum required scopes for your use case
- **Token Rotation**: Regularly rotate tokens (recommended: every 90 days)
- **CORS**: Configure `CORS_ORIGINS` appropriately for production

## Troubleshooting

**Error: "GitHub client not initialized"**

- Ensure `GITHUB_TOKEN` environment variable is set
- Verify token has required scopes

**Error: "API rate limit exceeded"**

- Wait for rate limit reset (check `X-RateLimit-Reset` header)
- Use authenticated requests (requires `GITHUB_TOKEN`)

**Error: "Resource not found"**

- Verify repository name format is correct (owner/repo)
- Ensure token has access to the repository

## Learn More

- [GitHub REST API Documentation](https://docs.github.com/en/rest)
- [Model Context Protocol](https://modelcontextprotocol.io)
- [FastMCP Framework](https://github.com/jlowin/fastmcp)
- [PyGithub Library](https://pygithub.readthedocs.io/)
