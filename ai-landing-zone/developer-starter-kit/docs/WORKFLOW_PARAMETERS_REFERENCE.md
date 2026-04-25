# Workflow Parameters Reference

**Version:** 1.0  
**Last Updated:** December 2, 2025  
**Estimated Reading Time:** 20-25 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Table of Contents

- [Overview](#overview)
- [Glossary of Terms](#glossary-of-terms)
- [Parameter Categories](#parameter-categories)
- [Required Parameters](#required-parameters)
- [Optional Parameters](#optional-parameters)
- [Advanced Configuration](#advanced-configuration)
- [Parameter Validation Rules](#parameter-validation-rules)
- [Examples by Scenario](#examples-by-scenario)
- [Troubleshooting](#troubleshooting)
- [Resources](#resources)

---

## Overview

The **Deploy New Agent Project** workflows accept **10 input parameters** that control infrastructure deployment, project scaffolding, security configuration, and resource provisioning. This reference provides comprehensive documentation for each parameter.

**Parameter Breakdown:**

- **3 Required Parameters** - Must be provided for every deployment
- **7 Optional Parameters** - Have sensible defaults, override as needed

**Key Design Principles:**

- **Selection = Intent** - Selecting a model (not "none") implies deployment enabled
- **Auto-Discovery** - Azure region inherited from AI Landing Zone infrastructure
- **No Redundant Toggles** - Boolean flags removed where selection implies intent

---

## 📚 Glossary of Terms

| Term                  | Definition                                                                |
| --------------------- | ------------------------------------------------------------------------- |
| **Workflow Dispatch** | Manual trigger for GitHub Actions workflows from the Actions tab          |
| **Input Parameter**   | Configurable value passed to the workflow at runtime                      |
| **Default Value**     | Pre-configured value used when parameter is not explicitly provided       |
| **Choice Parameter**  | Dropdown selection from predefined options                                |
| **String Parameter**  | Free-form text input                                                      |
| **Boolean Parameter** | True/false toggle                                                         |
| **GUID**              | Globally Unique Identifier (format: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx) |
| **Object ID**         | Azure AD unique identifier for users, groups, or service principals       |
| **JSON**              | JavaScript Object Notation - structured data format `{"key": "value"}`    |

---

## Parameter Categories

Parameters are organized into 5 functional categories:

### 1. **Core Deployment Parameters** (3 required)

- `project_path` - Project location
- `environment` - Deployment environment (dev/staging/prod)
- `security_group_object_id` - RBAC security group

### 2. **Scaffolding Parameters** (2 optional)

- `deployment_mode` - How to deploy (existing code vs. scaffold new)
- `orchestration_pattern` - Multi-agent orchestration architecture

### 3. **Resource Discovery Parameters** (1 optional)

- `ai_landing_zone_resource_group` - AI Landing Zone resource group override (auto-discovers region)

### 4. **MCP Server Parameters** (1 optional)

- `mcp_servers` - Comma-separated list of MCP servers to provision (empty or "none" = skip)

### 5. **AI Model Parameters** (2 optional)

- `embedding_model` - Embedding model selection ("none" = skip deployment)
- `chat_model` - Chat/LLM model selection ("none" = skip deployment)

### 6. **Security & Tagging Parameters** (1 optional)

- `custom_tags` - Custom resource tags in JSON format

---

## Required Parameters

### 1. `project_path`

**Description:** Path to the agent project directory within the repository.

**Type:** String  
**Required:** Yes  
**Format:** `path/to/project` (relative to repository root)

**Valid Examples:**

```yaml
project_path: samples/hello-world-python
project_path: samples/my-custom-agent
project_path: ai-foundry-agents/intake-agent
```

**Invalid Examples:**

```yaml
project_path: /samples/hello-world-python  ❌ (no leading slash)
project_path: C:\samples\hello-world-python  ❌ (no absolute paths)
project_path: samples\hello-world-python  ❌ (use forward slashes)
```

**How It's Used:**

- Determines the project name (extracted from last path segment)
- Locates source code for deployment
- Used in resource naming (e.g., `rg-hello-world-python-dev`)

**Tips:**

- ✅ Use lowercase with hyphens: `my-agent-project`
- ✅ Keep paths short and descriptive
- ❌ Avoid spaces, special characters, or uppercase

---

### 2. `environment`

**Description:** Deployment environment for resource isolation and tagging.

**Type:** Choice (dropdown)  
**Required:** Yes  
**Options:** `dev`, `test`, `prod`  
**Default:** `dev`

**Use Cases:**

| Environment | When to Use                    | Characteristics                            |
| ----------- | ------------------------------ | ------------------------------------------ |
| `dev`       | Active development and testing | Relaxed security, lower SKUs, short-lived  |
| `test`      | QA, integration testing, UAT   | Production-like, automated testing enabled |
| `prod`      | Live production workloads      | High availability, monitoring, backups     |

**How It's Used:**

- Added to resource names: `rg-myproject-dev` vs `rg-myproject-prod`
- Applied as tag: `Environment=dev`
- Determines default SKUs and configurations
- Controls lifecycle policies (auto-delete for dev)

**Best Practices:**

- ✅ Use `dev` for experimental features
- ✅ Use `staging` for pre-production validation
- ✅ Use `prod` only for customer-facing deployments
- ✅ Deploy to `dev` first, promote to `staging`, then `prod`

**Example:**

```yaml
environment: dev      # For development
environment: staging  # For pre-production testing
environment: prod     # For production
```

**Note on Azure Region:**
Projects automatically inherit the **same Azure region** as the AI Landing Zone infrastructure. This ensures:

- ✅ Low network latency between services
- ✅ Consistent data residency and compliance
- ✅ No region mismatch configuration errors

The region is auto-discovered from the AI Landing Zone resource group location.

---

### 3. `security_group_object_id`

**Description:** Azure AD Security Group Object ID for RBAC assignments. Members of this group will receive Owner role on deployed resources.

**Type:** String  
**Required:** Yes  
**Format:** GUID (`xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`)

**How to Obtain:**

**Option 1: Azure Portal**

1. Navigate to [Azure Active Directory](https://portal.azure.com/#view/Microsoft_AAD_IAM/ActiveDirectoryMenuBlade/~/Overview)
2. Click **Groups**
3. Select your security group
4. Copy **Object ID** from Overview page

**Option 2: Azure CLI**

```bash
az ad group show \
  --group "AI-Landing-Zone-Developers" \
  --query id -o tsv
```

**Output:**

```
12345678-1234-1234-1234-123456789abc
```

**Option 3: Create New Security Group**

```bash
# Create group
az ad group create \
  --display-name "AI-Agent-Developers" \
  --mail-nickname "ai-agent-devs" \
  --description "Developers with Owner access to AI agent projects"

# Get Object ID
az ad group show --group "AI-Agent-Developers" --query id -o tsv
```

**Validation:**
The workflow validates:

- ✅ GUID format (8-4-4-4-12 characters)
- ✅ Security group exists in Azure AD
- ✅ Service principal has permissions to assign roles

**How It's Used:**

- Assigns **Owner** role on resource group
- Assigns **Storage Blob Data Contributor** on Storage Account
- Assigns **Search Index Contributor** and **Search Service Contributor** on AI Search (if enabled)

**Example:**

```yaml
security_group_object_id: 12345678-1234-1234-1234-123456789abc
```

**Common Errors:**

| Error                     | Cause                               | Fix                                             |
| ------------------------- | ----------------------------------- | ----------------------------------------------- |
| "Invalid GUID format"     | Wrong format                        | Ensure 8-4-4-4-12 format with lowercase letters |
| "Principal not found"     | Group doesn't exist                 | Verify group exists in Azure AD                 |
| "Insufficient privileges" | Service principal lacks permissions | Grant `User Access Administrator` role          |

For detailed RBAC configuration, see [RBAC Configuration Guide](RBAC_CONFIGURATION_GUIDE.md).

---

## Optional Parameters

### 5. `deployment_mode`

**Description:** Determines how the project is deployed - using existing code or scaffolding new code.

**Type:** Choice (dropdown)  
**Required:** No  
**Default:** `deploy-existing`

**Options:**

| Mode                  | Description                                              | When to Use                                 |
| --------------------- | -------------------------------------------------------- | ------------------------------------------- |
| `deploy-existing`     | Deploy existing agent code from `project_path`           | You have working agent code ready to deploy |
| `scaffold-python`     | Generate new Python agent with Microsoft Agent Framework | Starting new Python agent from scratch      |
| `scaffold-dotnet`     | Generate new .NET agent with Microsoft.Agents.AI.AzureAI | Starting new C#/.NET agent from scratch     |
| `scaffold-nodejs`     | Generate new Node.js/TypeScript agent                    | Starting new JavaScript/TypeScript agent    |
| `infrastructure-only` | Deploy Azure resources without agent code                | Testing infrastructure or pre-provisioning  |

**How It's Used:**

- `deploy-existing`: Deploys infrastructure + existing code
- `scaffold-*`: Generates project structure + deploys infrastructure + deploys scaffolded code
- `infrastructure-only`: Deploys infrastructure only, skips code deployment

**Scaffolding Outputs:**

**Python (`scaffold-python`):**

- Creates `requirements.txt` with `agent-framework-azure-ai`
- Generates `agent.py` with sample agent code
- Includes MCP integration examples
- Adds `README.md` with usage instructions

**.NET (`scaffold-dotnet`):**

- Creates `.csproj` file with `Microsoft.Agents.AI.AzureAI` package
- Generates `Program.cs` with sample agent code
- Includes MCP integration examples
- Adds `README.md` with usage instructions

**Node.js (`scaffold-nodejs`):**

- Creates `package.json` with `@microsoft/agent-framework-azure-ai`
- Generates TypeScript project structure
- Includes MCP integration examples
- Adds `README.md` with usage instructions

**Example:**

```yaml
# Deploy existing agent
deployment_mode: deploy-existing
project_path: samples/my-existing-agent

# Scaffold new Python agent
deployment_mode: scaffold-python
project_path: samples/my-new-agent
orchestration_pattern: sequential  # Optional

# Infrastructure only (no code)
deployment_mode: infrastructure-only
project_path: samples/infra-test
```

---

### 6. `orchestration_pattern`

**Description:** Multi-agent orchestration architecture pattern to use when scaffolding new agents.

**Type:** Choice (dropdown)  
**Required:** No  
**Default:** `none`  
**Applies To:** `scaffold-python`, `scaffold-dotnet`, `scaffold-nodejs` deployment modes only

**Options:**

| Pattern      | Description                                | Use Case                            | Agent Count |
| ------------ | ------------------------------------------ | ----------------------------------- | ----------- |
| `none`       | Single agent, no orchestration             | Simple tasks, single responsibility | 1 agent     |
| `sequential` | Agents execute in order (waterfall)        | Multi-step workflows, data pipeline | 2-5 agents  |
| `concurrent` | Agents execute in parallel                 | Independent tasks, batch processing | 2-10 agents |
| `group-chat` | Agents collaborate via shared conversation | Brainstorming, consensus building   | 3-6 agents  |
| `handoff`    | Agents pass tasks to specialists           | Complex routing, escalation         | 3-8 agents  |

**Detailed Pattern Specifications:**

#### `none` - Single Agent

**Architecture:**

```
User Input → Agent → Response
```

**When to Use:**

- Simple Q&A bots
- Single-purpose automation (e.g., sentiment analysis)
- Proof-of-concept agents

**Generated Code Structure:**

```python
# Python example
from agent_framework import Agent

agent = Agent(
    name="SimpleAgent",
    instructions="You are a helpful assistant",
    tools=[web_search, calculator]
)

response = agent.run("What is 2+2?")
```

**Example Use Cases:**

- Weather information bot
- Calculator agent
- Simple document summarization

---

#### `sequential` - Sequential Execution

**Architecture:**

```
User Input → Agent 1 → Agent 2 → Agent 3 → Final Response
```

**When to Use:**

- Data transformation pipelines
- Multi-step analysis workflows
- Document processing (extract → analyze → summarize)

**Generated Code Structure:**

```python
# Python example
from agent_framework import Agent, SequentialRunner

# Define agents in execution order
extractor = Agent(name="DataExtractor", tools=[pdf_parser])
analyzer = Agent(name="DataAnalyzer", tools=[sentiment_analysis])
summarizer = Agent(name="Summarizer", tools=[])

# Sequential execution
runner = SequentialRunner(agents=[extractor, analyzer, summarizer])
result = runner.run("Process this document: sales-report.pdf")
```

**Data Flow:**

1. **Agent 1** output → **Agent 2** input
2. **Agent 2** output → **Agent 3** input
3. **Agent 3** output → final result

**Example Use Cases:**

- **Data Pipeline:** Extract data → Validate → Transform → Load
- **Document Processing:** OCR → Extract entities → Classify → Store
- **Customer Support:** Classify ticket → Fetch context → Generate response

**Advantages:**

- ✅ Predictable execution order
- ✅ Easy to debug (linear flow)
- ✅ Simple error handling

**Disadvantages:**

- ❌ Slower (no parallelization)
- ❌ Single point of failure
- ❌ Can't skip steps dynamically

---

#### `concurrent` - Parallel Execution

**Architecture:**

```
             ┌─ Agent 1 ─┐
User Input ──┼─ Agent 2 ─┼─→ Aggregator → Final Response
             └─ Agent 3 ─┘
```

**When to Use:**

- Independent tasks that can run simultaneously
- Batch processing multiple items
- Aggregating data from multiple sources

**Generated Code Structure:**

```python
# Python example
from agent_framework import Agent, ConcurrentRunner
import asyncio

# Define independent agents
news_agent = Agent(name="NewsAgent", tools=[news_api])
weather_agent = Agent(name="WeatherAgent", tools=[weather_api])
stock_agent = Agent(name="StockAgent", tools=[stock_api])

# Concurrent execution
runner = ConcurrentRunner(agents=[news_agent, weather_agent, stock_agent])
results = await runner.run_async("Get me morning briefing")

# Aggregate results
final_response = f"News: {results[0]}\nWeather: {results[1]}\nStocks: {results[2]}"
```

**Data Flow:**

1. All agents execute **simultaneously**
2. Results aggregated when all complete
3. Final response combines all outputs

**Example Use Cases:**

- **Morning Briefing:** Fetch news + weather + stocks concurrently
- **Competitive Analysis:** Scrape multiple competitor websites in parallel
- **Multi-Source Search:** Query multiple databases/APIs simultaneously

**Advantages:**

- ✅ Fast (parallel execution)
- ✅ Efficient for independent tasks
- ✅ Scales to many agents

**Disadvantages:**

- ❌ Complex error handling (partial failures)
- ❌ Requires aggregation logic
- ❌ Can't share state between agents

---

#### `group-chat` - Collaborative Discussion

**Architecture:**

```
User Input → Shared Context
              ↓
        ┌─────┴─────┐
        ↓     ↓     ↓
    Agent1 Agent2 Agent3
        ↓     ↓     ↓
        └─────┬─────┘
              ↓
         Final Consensus
```

**When to Use:**

- Brainstorming and ideation
- Multi-perspective analysis
- Consensus building
- Code review by multiple specialized agents

**Generated Code Structure:**

```python
# Python example
from agent_framework import Agent, GroupChatRunner

# Define specialized agents
architect = Agent(
    name="Architect",
    instructions="You design system architecture"
)
security_expert = Agent(
    name="SecurityExpert",
    instructions="You review security implications"
)
cost_analyst = Agent(
    name="CostAnalyst",
    instructions="You analyze cost implications"
)

# Group chat with round-robin participation
runner = GroupChatRunner(
    agents=[architect, security_expert, cost_analyst],
    max_rounds=5,  # Up to 5 discussion rounds
    consensus_strategy="majority_vote"
)

result = runner.run("Design a scalable e-commerce platform")
```

**Conversation Flow:**

1. User provides initial prompt
2. Each agent contributes perspective
3. Agents respond to each other's ideas
4. Continue until consensus or max rounds
5. Final response aggregates insights

**Example Use Cases:**

- **Architecture Review:** Architect + Security + Cost agents discuss design
- **Code Review:** Code Quality + Security + Performance agents review PR
- **Product Planning:** PM + Engineer + Designer agents collaborate on features

**Advantages:**

- ✅ Rich, multi-perspective analysis
- ✅ Agents can challenge each other
- ✅ Produces comprehensive insights

**Disadvantages:**

- ❌ Can be verbose/lengthy
- ❌ May not reach consensus
- ❌ Higher token costs (multiple LLM calls)

---

#### `handoff` - Task Routing and Escalation

**Architecture:**

```
User Input → Router Agent
               ↓
     ┌─────────┼─────────┐
     ↓         ↓         ↓
Specialist1 Specialist2 Specialist3
     ↓                   ↓
   Router ────────────→ Escalation Agent
                         ↓
                   Final Response
```

**When to Use:**

- Complex routing logic (customer support tiers)
- Escalation workflows
- Multi-domain expertise (legal + technical + financial)

**Generated Code Structure:**

```python
# Python example
from agent_framework import Agent, HandoffRunner

# Define router and specialists
router = Agent(
    name="Router",
    instructions="Route user requests to appropriate specialist",
    tools=[classify_intent]
)

tech_support = Agent(
    name="TechSupport",
    instructions="Handle technical issues",
    tools=[knowledge_base, diagnostics]
)

billing_support = Agent(
    name="BillingSupport",
    instructions="Handle billing inquiries",
    tools=[billing_db, payment_processor]
)

escalation_agent = Agent(
    name="EscalationAgent",
    instructions="Handle complex cases requiring human review"
)

# Handoff configuration
runner = HandoffRunner(
    router=router,
    specialists={
        "technical": tech_support,
        "billing": billing_support,
        "escalation": escalation_agent
    },
    max_handoffs=3  # Prevent infinite loops
)

result = runner.run("My credit card was charged twice")
# Router → Billing Support → (if unresolved) Escalation Agent
```

**Handoff Logic:**

1. **Router** classifies request
2. Routes to appropriate **Specialist**
3. Specialist attempts resolution
4. If unsuccessful, hands off to next agent or escalates
5. Final response from resolving agent

**Example Use Cases:**

- **Customer Support:** L1 → L2 → L3 → Manager escalation
- **Legal Review:** Paralegal → Attorney → Senior Partner
- **Medical Diagnosis:** Nurse → GP → Specialist → Surgeon

**Advantages:**

- ✅ Efficient routing (right agent for task)
- ✅ Clear escalation path
- ✅ Specialization improves quality

**Disadvantages:**

- ❌ Complex routing logic
- ❌ Requires good classification
- ❌ Can create handoff loops

---

**Orchestration Pattern Selection Guide:**

| Requirement                | Recommended Pattern |
| -------------------------- | ------------------- |
| Single task, no complexity | `none`              |
| Multi-step data pipeline   | `sequential`        |
| Independent parallel tasks | `concurrent`        |
| Need multiple perspectives | `group-chat`        |
| Routing and escalation     | `handoff`           |

**Example Configurations:**

```yaml
# Single agent (no orchestration)
orchestration_pattern: none

# Sequential pipeline (document processing)
orchestration_pattern: sequential

# Concurrent tasks (morning briefing)
orchestration_pattern: concurrent

# Collaborative discussion (architecture review)
orchestration_pattern: group-chat

# Routing and escalation (customer support)
orchestration_pattern: handoff
```

**Note:** This parameter is **ignored** when `deployment_mode` is `deploy-existing` or `infrastructure-only`.

---

### 7. `ai_landing_zone_resource_group`

**Description:** Override the AI Landing Zone resource group name for resource discovery. If empty, uses `.github/ai-landing-zone-config.yml`.

**Type:** String  
**Required:** No  
**Default:** Empty (uses config file)

**How It's Used:**

- When **empty**: Reads from `.github/ai-landing-zone-config.yml`
- When **provided**: Uses specified resource group for discovery

**When to Override:**

- Multiple AI Landing Zone deployments in same subscription
- Custom resource group naming
- Testing against different environments

**Example:**

**Scenario 1: Use Config File (Recommended)**

```yaml
ai_landing_zone_resource_group: "" # Empty - uses config file
```

Config file (`.github/ai-landing-zone-config.yml`):

```yaml
ai_foundry_instance_name: "aif-main-prod"
cosmos_db_account_name: "cosmos-main-prod"
cosmos_db_resource_group: "rg-ai-landing-zone-prod"
ai_search_service_name: "search-main-prod"
application_insights_connection_string: "InstrumentationKey=..."
resource_group_name: "rg-ai-landing-zone-prod"
```

**Scenario 2: Override for Testing**

```yaml
ai_landing_zone_resource_group: "rg-ai-landing-zone-test"
```

**Tips:**

- ✅ Use config file for consistency across workflows
- ✅ Override for testing or multi-environment scenarios
- ❌ Don't hardcode in workflows - use config file

---

### 8. `mcp_servers`

**Description:** Comma-separated list of Model Context Protocol (MCP) servers to deploy.

**Type:** String  
**Required:** No  
**Default:** `azure-pricing,github,azure-devops,microsoft-learn-docs`

**Available MCP Servers:**

**Tier 1 (High Priority) - Recommended:**

- `azure-pricing` - Azure cost analysis and pricing queries
- `github` - GitHub repository management, PR reviews, issue tracking
- `azure-devops` - Azure DevOps work items, pipelines, boards
- `microsoft-learn-docs` - Microsoft documentation search
- `azure` - Azure resource management via ARM

**Tier 2 (Medium Priority):**

- `markitdown` - Document conversion (PDF, DOCX, HTML → Markdown)
- `playwright` - Web automation, testing, scraping
- `sqlserver` - SQL Server database queries and schema inspection
- `terraform` - Infrastructure as Code operations

**Example:**

**Minimal (Cost-Conscious):**

```yaml
mcp_servers: "azure-pricing"
```

**Standard (Default):**

```yaml
mcp_servers: "azure-pricing,github,azure-devops,microsoft-learn-docs"
```

**Comprehensive:**

```yaml
mcp_servers: "azure-pricing,github,azure-devops,microsoft-learn-docs,azure,markitdown,playwright,sqlserver,terraform"
```

**How It's Used:**

- Each server deployed as separate Azure Container App
- Servers get external ingress for HTTP access
- URLs registered in agent configuration
- Health checks validate deployment

**MCP Server Costs:**

| Server Count        | Estimated Monthly Cost |
| ------------------- | ---------------------- |
| 1 server            | ~$30-50/month          |
| 4 servers (default) | ~$120-200/month        |
| 9 servers (all)     | ~$270-450/month        |

Costs based on Azure Container Apps consumption plan.

**Tips:**

- ✅ Start with defaults, add more as needed
- ✅ Use `azure-pricing` for cost-aware agents
- ✅ Use `github` for development automation agents
- ❌ Don't deploy all servers unless needed (increases cost)

---

### 9. `deploy_mcp_servers`

**Description:** Enable or disable MCP server deployment to Azure Container Apps.

**Type:** Boolean  
**Required:** No  
**Default:** `true`

**Options:**

- `true` - Deploy selected MCP servers to Azure Container Apps
- `false` - Skip MCP server deployment (infrastructure only)

**When to Set to `false`:**

- Infrastructure testing without MCP servers
- Cost reduction (skip Container Apps)
- Using external MCP servers (not provisioned by workflow)

**Example:**

```yaml
# Deploy MCP servers (default)
deploy_mcp_servers: true
mcp_servers: 'azure-pricing,github'

# Skip MCP server deployment
deploy_mcp_servers: false
mcp_servers: ''  # Ignored when deploy_mcp_servers=false
```

---

### 10. `deploy_embedding_model`

**Description:** Deploy embedding model to AI Foundry hub for Azure AI Search indexing.

**Type:** Boolean  
**Required:** No  
**Default:** `true`

**Options:**

- `true` - Deploy embedding model (required for Azure AI Search vector search)
- `false` - Skip embedding model deployment

**When to Set to `false`:**

- Not using Azure AI Search
- Embedding model already deployed
- Testing infrastructure without models

**How It's Used:**

- Deploys specified embedding model to AI Foundry hub
- Validates model availability in selected region
- Links model to AI Foundry project for Azure AI Search indexing

**Example:**

```yaml
# Deploy embedding model (default)
deploy_embedding_model: true
embedding_model_name: 'text-embedding-3-large'

# Skip embedding model
deploy_embedding_model: false
```

---

### 11. `embedding_model_name`

**Description:** Embedding model to deploy for vector search and semantic indexing.

**Type:** String  
**Required:** No  
**Default:** `text-embedding-3-large`

**Available Models:**

| Model                    | Dimensions | Performance  | Cost   | Use Case                  |
| ------------------------ | ---------- | ------------ | ------ | ------------------------- |
| `text-embedding-3-large` | 3072       | Best quality | High   | Production, high accuracy |
| `text-embedding-3-small` | 1536       | Good quality | Medium | Balanced cost/performance |
| `text-embedding-ada-002` | 1536       | Legacy       | Low    | Budget-conscious          |

**Region Availability:**
The workflow automatically validates embedding model availability in the selected region before deployment.

**Example:**

```yaml
# Production (best quality)
embedding_model_name: 'text-embedding-3-large'

# Cost-optimized
embedding_model_name: 'text-embedding-3-small'

# Legacy
embedding_model_name: 'text-embedding-ada-002'
```

**Tips:**

- ✅ Use `text-embedding-3-large` for production
- ✅ Use `text-embedding-3-small` for dev/test
- ❌ Don't use `ada-002` for new projects (legacy)

---

### 12. `deploy_chat_model`

**Description:** Deploy chat/LLM model to AI Foundry hub for agent conversations.

**Type:** Boolean  
**Required:** No  
**Default:** `true`

**Options:**

- `true` - Deploy chat model for agent LLM operations
- `false` - Skip chat model deployment

**When to Set to `false`:**

- Chat model already deployed
- Using external LLM endpoint
- Testing infrastructure without models

**Example:**

```yaml
# Deploy chat model (default)
deploy_chat_model: true
chat_model_name: 'gpt-4o'

# Skip chat model
deploy_chat_model: false
```

---

### 13. `chat_model_name`

**Description:** Chat/LLM model to deploy for agent reasoning and conversation.

**Type:** Choice (dropdown)  
**Required:** No  
**Default:** `gpt-4o`

**Available Models (45 options):**

**GPT-5 Series (Latest - Recommended for Production):**

- `gpt-5.1` - 400K context, best reasoning
- `gpt-5.1-chat` - 128K context, conversational
- `gpt-5.1-codex` - Code specialized
- `gpt-5`, `gpt-5-mini`, `gpt-5-nano`, `gpt-5-chat`, `gpt-5-pro`

**GPT-4.1 Series:**

- `gpt-4.1`, `gpt-4.1-mini`, `gpt-4.1-nano`

**o-Series (Reasoning Models):**

- `o3`, `o3-mini`, `o3-pro`, `o4-mini`, `codex-mini`

**GPT-4o Series (Production-Ready):**

- `gpt-4o` - 128K context, balanced performance
- `gpt-4o-mini` (default) - Cost-effective, fast
- `gpt-4` - Legacy GPT-4 Turbo

**Anthropic Claude Series:**

- `claude-4.5-sonnet`, `claude-4.5-opus` (Latest)
- `claude-3.5-sonnet`, `claude-3.5-haiku`
- `claude-3-opus`, `claude-3-sonnet`, `claude-3-haiku`

**Google Gemini Series:**

- `gemini-3.5-pro`, `gemini-2.5-pro` (Latest)
- `gemini-2.0-flash`, `gemini-1.5-pro`, `gemini-1.5-flash`, `gemini-1.0-pro`

**Meta Llama Series:**

- `llama-4-maverick` (Latest)
- `llama-3.3-70b`, `llama-3.1-405b`, `llama-3.1-70b`, `llama-3.1-8b`

**Mistral Series:**

- `mistral-large-2`, `mistral-small`, `mistral-nemo`, `mistral-document-ai`

**DeepSeek Series:**

- `deepseek-v3.1`, `deepseek-r1`, `deepseek-coder`

**xAI Grok Series:**

- `grok-4`, `grok-3`, `grok-2`

**Model Selection Guide:**

| Use Case                | Recommended Model                                   | Rationale                |
| ----------------------- | --------------------------------------------------- | ------------------------ |
| **Production agents**   | `gpt-5.1`, `gpt-4o`                                 | Best reasoning, reliable |
| **Development/testing** | `gpt-4o-mini`                                       | Cost-effective, fast     |
| **Code generation**     | `gpt-5.1-codex`, `deepseek-coder`                   | Specialized for code     |
| **Reasoning/analysis**  | `o3`, `o3-mini`                                     | Advanced reasoning       |
| **Cost-conscious**      | `gpt-4o-mini`, `claude-3-haiku`, `gemini-2.0-flash` | Low cost                 |
| **GDPR/EU compliance**  | Models available in EU regions                      | Data residency           |

**Region Availability:**
The workflow automatically validates chat model availability in the selected region before deployment.

**Example:**

```yaml
# Production (best quality)
chat_model_name: 'gpt-5.1'

# Balanced (default)
chat_model_name: 'gpt-4o'

# Cost-optimized
chat_model_name: 'gpt-4o-mini'

# Reasoning-focused
chat_model_name: 'o3-mini'

# Code generation
chat_model_name: 'gpt-5.1-codex'
```

**Cost Comparison (per 1M tokens):**

| Model               | Input Cost | Output Cost |
| ------------------- | ---------- | ----------- |
| `gpt-5.1`           | $5.00      | $15.00      |
| `gpt-4o`            | $2.50      | $10.00      |
| `gpt-4o-mini`       | $0.15      | $0.60       |
| `claude-3.5-sonnet` | $3.00      | $15.00      |
| `gemini-2.0-flash`  | $0.10      | $0.40       |

---

### 14. `deploy_ai_foundry_rbac`

**Description:** Deploy AI Foundry RBAC role assignments (Search Index Contributor, Search Service Contributor).

**Type:** Boolean  
**Required:** No  
**Default:** `true`

**Options:**

- `true` - Automatically assign AI Foundry RBAC roles
- `false` - Skip RBAC assignments (manual configuration required)

**Assigned Roles:**

- ✅ **Search Index Contributor** on Azure AI Search (allows indexing operations)
- ✅ **Search Service Contributor** on Azure AI Search (allows service management)

**When to Set to `false`:**

- Identity polling encounters transient failures
- Manual RBAC management preferred
- Multi-stage deployment workflows

**How It's Used:**

- Assigns roles to AI Foundry managed identity
- Enables Azure AI Search integration
- Required for file upload and indexing scenarios

**Example:**

```yaml
# Automatic RBAC (default)
deploy_ai_foundry_rbac: true

# Manual RBAC (skip automatic assignment)
deploy_ai_foundry_rbac: false
```

**If Set to `false`:**
You must manually assign roles:

```bash
# Get AI Foundry managed identity Object ID
AI_FOUNDRY_ID=$(az cognitiveservices account identity show \
  --name "aif-myproject-dev" \
  --resource-group "rg-ai-landing-zone-prod" \
  --query principalId -o tsv)

# Assign Search Index Contributor
az role assignment create \
  --assignee "$AI_FOUNDRY_ID" \
  --role "Search Index Data Contributor" \
  --scope "/subscriptions/.../resourceGroups/.../providers/Microsoft.Search/searchServices/search-main-prod"

# Assign Search Service Contributor
az role assignment create \
  --assignee "$AI_FOUNDRY_ID" \
  --role "Search Service Contributor" \
  --scope "/subscriptions/.../resourceGroups/.../providers/Microsoft.Search/searchServices/search-main-prod"
```

---

### 15. `custom_tags`

**Description:** Custom resource tags in JSON format. Merged with default tags (Environment, Project, ManagedBy, CreatedDate).

**Type:** String (JSON)  
**Required:** No  
**Default:** `{}`

**Format:** Valid JSON object with string key-value pairs

**Default Tags (Always Applied):**

- `Environment` - From `environment` parameter
- `Project` - Extracted from `project_path`
- `ManagedBy` - Always `GitHubActions`
- `CreatedDate` - ISO 8601 timestamp

**Azure Tag Restrictions:**

- **Tag name:** 1-512 characters
- **Tag value:** 1-256 characters
- **Total tags:** Maximum 50 (including 4 defaults = max 46 custom tags)
- **Reserved prefixes:** Cannot use `microsoft.*`, `azure.*`, `windows.*`

**Valid Examples:**

**Minimal:**

```json
{ "CostCenter": "CC-12345" }
```

**Standard:**

```json
{ "CostCenter": "CC-12345", "Owner": "TeamAlpha", "Department": "Engineering" }
```

**Comprehensive:**

```json
{
  "CostCenter": "CC-12345",
  "Owner": "TeamAlpha",
  "Department": "Engineering",
  "BusinessUnit": "CloudOps",
  "Compliance": "PCI-DSS",
  "DataClassification": "Confidential"
}
```

**Invalid Examples:**

```json
{CostCenter:"CC-12345"}  ❌ Missing quotes around key
{'CostCenter':'CC-12345'}  ❌ Single quotes not allowed
{"CostCenter":"CC-12345",}  ❌ Trailing comma
{"microsoft.internal":"value"}  ❌ Reserved prefix
{"CostCenter":""}  ❌ Empty value
```

**Validation:**
The workflow validates:

- ✅ Valid JSON syntax
- ✅ Tag names 1-512 characters
- ✅ Tag values 1-256 characters
- ✅ Total tags ≤ 50 (including defaults)

**Example:**

```yaml
# No custom tags (defaults only)
custom_tags: '{}'

# Cost center tracking
custom_tags: '{"CostCenter":"CC-12345","BillingCode":"PROJ-2025-AI"}'

# Full governance
custom_tags: '{"CostCenter":"CC-12345","Owner":"TeamAlpha","Department":"Engineering","BusinessUnit":"CloudOps","Compliance":"SOC2","DataClassification":"Internal"}'
```

For detailed tagging guidance, see [Custom Tagging Guide](CUSTOM_TAGGING_GUIDE.md).

---

## Advanced Configuration

### Combining Parameters for Common Scenarios

#### Scenario 1: Production Deployment with Governance

**Goal:** Deploy production agent with full governance tags and security.

```yaml
project_path: samples/customer-support-agent
environment: prod
azure_region: eastus
security_group_object_id: 12345678-1234-1234-1234-123456789abc
deployment_mode: deploy-existing
orchestration_pattern: none # Ignored for deploy-existing
ai_landing_zone_resource_group: "" # Use config file
mcp_servers: "azure-pricing,github,microsoft-learn-docs"
deploy_mcp_servers: true
deploy_embedding_model: true
embedding_model_name: "text-embedding-3-large"
deploy_chat_model: true
chat_model_name: "gpt-5.1" # Best quality for production
deploy_ai_foundry_rbac: true
custom_tags: '{"CostCenter":"CC-12345","Owner":"ProdTeam","Compliance":"SOC2","Criticality":"High"}'
```

#### Scenario 2: Development Agent with Sequential Pipeline

**Goal:** Scaffold new Python agent with sequential orchestration for data pipeline.

```yaml
project_path: samples/data-pipeline-agent
environment: dev
azure_region: westus2
security_group_object_id: 87654321-4321-4321-4321-210987654321
deployment_mode: scaffold-python
orchestration_pattern: sequential # Multi-step pipeline
ai_landing_zone_resource_group: ""
mcp_servers: "azure-pricing,markitdown,sqlserver"
deploy_mcp_servers: true
deploy_embedding_model: true
embedding_model_name: "text-embedding-3-small" # Cost-effective for dev
deploy_chat_model: true
chat_model_name: "gpt-4o-mini" # Fast and cheap for dev
deploy_ai_foundry_rbac: true
custom_tags: '{"CostCenter":"CC-67890","Owner":"DevTeam","AutoDelete":"30days"}'
```

#### Scenario 3: Infrastructure Testing (No Code, No Models)

**Goal:** Test infrastructure deployment without deploying code or models.

```yaml
project_path: samples/infra-test
environment: test
azure_region: eastus
security_group_object_id: 11111111-2222-3333-4444-555555555555
deployment_mode: infrastructure-only
orchestration_pattern: none # Ignored for infrastructure-only
ai_landing_zone_resource_group: "rg-ai-landing-zone-test" # Override for testing
mcp_servers: ""
deploy_mcp_servers: false # Skip MCP
deploy_embedding_model: false # Skip embedding model
embedding_model_name: ""
deploy_chat_model: false # Skip chat model
chat_model_name: ""
deploy_ai_foundry_rbac: false # Skip RBAC for now
custom_tags: "{}" # No custom tags
```

---

## Parameter Validation Rules

The workflows validate all parameters before deployment:

### Pre-Deployment Validation

| Validation                       | Check                     | Action on Failure  |
| -------------------------------- | ------------------------- | ------------------ |
| **Security Group Object ID**     | Valid GUID format         | ❌ Fail workflow   |
| **Custom Tags JSON**             | Valid JSON syntax         | ❌ Fail workflow   |
| **Tag Name Length**              | 1-512 characters          | ❌ Fail workflow   |
| **Tag Value Length**             | 1-256 characters          | ❌ Fail workflow   |
| **Total Tag Count**              | ≤ 50 tags                 | ❌ Fail workflow   |
| **Embedding Model Availability** | Model available in region | ⚠️ Skip deployment |
| **Chat Model Availability**      | Model available in region | ⚠️ Skip deployment |
| **AI Foundry Instance**          | Instance exists           | ❌ Fail workflow   |
| **Cosmos DB Account**            | Account exists            | ❌ Fail workflow   |

### Validation Output Example

```
✅ Security Group Object ID: Valid GUID format
✅ Custom Tags: Valid JSON (6 tags)
✅ Total Tags: 10 (4 default + 6 custom) - Within limit
✅ Embedding Model: text-embedding-3-large available in eastus
✅ Chat Model: gpt-5.1 available in eastus
✅ AI Foundry Instance: aif-main-prod found
✅ Cosmos DB Account: cosmos-main-prod found
```

---

## Examples by Scenario

### Example 1: Simple Python Agent

```yaml
project_path: samples/hello-world-python
environment: dev
azure_region: eastus
security_group_object_id: 12345678-1234-1234-1234-123456789abc
deployment_mode: deploy-existing
custom_tags: "{}" # Use defaults only
```

### Example 2: Multi-Agent Customer Support

```yaml
project_path: samples/customer-support-agent
environment: prod
azure_region: eastus
security_group_object_id: 12345678-1234-1234-1234-123456789abc
deployment_mode: scaffold-python
orchestration_pattern: handoff # L1 → L2 → L3 escalation
mcp_servers: "azure-pricing,github,azure-devops"
chat_model_name: "gpt-5.1" # Production quality
custom_tags: '{"CostCenter":"CC-12345","Owner":"SupportTeam","Criticality":"High"}'
```

### Example 3: Document Processing Pipeline

```yaml
project_path: samples/doc-processing-agent
environment: test
azure_region: westus2
security_group_object_id: 87654321-4321-4321-4321-210987654321
deployment_mode: scaffold-python
orchestration_pattern: sequential # Extract → Analyze → Store
mcp_servers: "markitdown,sqlserver,azure"
chat_model_name: "gpt-4o"
custom_tags: '{"CostCenter":"CC-67890","Owner":"DataTeam","DataClassification":"Confidential"}'
```

---

## Troubleshooting

### Common Parameter Issues

#### Issue: "Security Group Object ID validation failed"

**Cause:** Invalid GUID format

**Fix:**

```bash
# Get correct Object ID
az ad group show --group "AI-Agent-Developers" --query id -o tsv
```

#### Issue: "Custom tags JSON validation failed"

**Cause:** Invalid JSON syntax

**Fix:**

```bash
# Validate JSON locally
echo '{"CostCenter":"CC-12345"}' | jq empty && echo "Valid" || echo "Invalid"
```

#### Issue: "Model not available in region"

**Cause:** Selected model not supported in chosen region

**Fix:**

```bash
# Check available models
az cognitiveservices account list-models --location eastus --query "[].name"
```

#### Issue: "Orchestration pattern ignored"

**Cause:** Using `orchestration_pattern` with `deploy-existing` mode

**Fix:** Orchestration pattern only applies to `scaffold-*` modes.

---

## Resources

### Official Documentation

- [GitHub Actions Workflow Syntax](https://docs.github.com/actions/reference/workflow-syntax-for-github-actions)
- [Azure Regions](https://azure.microsoft.com/global-infrastructure/geographies/)
- [Azure RBAC Roles](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles)
- [Azure OpenAI Models](https://learn.microsoft.com/azure/ai-services/openai/concepts/models)

### Internal Guides

- [Workflow Usage Guide](WORKFLOW_USAGE_GUIDE.md) - Step-by-step deployment
- [Custom Tagging Guide](CUSTOM_TAGGING_GUIDE.md) - Tagging best practices
- [RBAC Configuration Guide](RBAC_CONFIGURATION_GUIDE.md) - Permission management

### Tools

- [JSONLint](https://jsonlint.com/) - Validate JSON syntax
- [Azure Pricing Calculator](https://azure.microsoft.com/pricing/calculator/) - Estimate costs
- [Azure Regions](https://azure.microsoft.com/global-infrastructure/services/) - Check service availability

---

**Questions or Issues?**

- 📧 Email: ai-landing-zone-support@example.com
- 💬 Teams: AI Landing Zone Support Channel
- 🐛 GitHub Issues: [Create Issue](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues/new)
