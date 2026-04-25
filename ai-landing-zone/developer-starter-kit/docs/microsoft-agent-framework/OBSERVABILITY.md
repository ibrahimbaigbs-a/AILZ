# Microsoft Agent Framework - Observability Setup Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate (but we'll guide you through it!)

## Overview

**What is Observability?**  
Observability is like having a dashboard for your AI agent that shows you what it's doing, how fast it's responding, and if anything goes wrong. Think of it as a health monitor for your agent - it helps you understand performance, catch errors, and save money.

**In Simple Terms:**  
When your agent is running in production (being used by real people), you need to know:

- Is it working correctly?
- Is it responding quickly enough?
- How much is it costing me?
- Where are the errors happening?

Observability gives you answers to all these questions automatically.

**Real-World Example:**  
Imagine you built an agent that helps customers book appointments. With observability, you can:

- See how many customers used it today
- Find out which requests took too long to respond
- Get alerts when errors happen (before customers complain!)
- Track how much money you're spending on AI API calls
- Debug issues by seeing exactly what the agent was doing when something broke

**📚 Glossary of Terms:**

- **Observability** - The ability to understand what's happening inside your application by looking at its outputs (logs, metrics, traces)
- **Application Insights** - Microsoft's monitoring service that collects and displays observability data
- **Telemetry** - Automatic data collection about your agent's performance and behavior
- **Trace/Span** - A record of a specific operation (like "agent processed user question")
- **Token** - A piece of text that AI models process (roughly ¾ of a word)
- **Sampling** - Only recording some requests instead of all of them (to reduce costs)
- **KQL (Kusto Query Language)** - The language used to search Application Insights data

**Why Set Up Observability?**

- **Performance Monitoring:** Track latency, token usage, and costs in real-time
- **Error Detection:** Identify and diagnose failures quickly with detailed error logs
- **Usage Analytics:** Understand user patterns and agent behavior over time
- **Cost Optimization:** Monitor token consumption and API costs to stay within budget
- **Debugging:** Trace agent execution flow and tool calls to find bugs faster

---

## Quick Start

**Goal:** Get basic observability working in under 5 minutes.

### Python Setup

**Step 1: Install Required Package** 📥

```bash
pip install azure-monitor-opentelemetry
```

> **💡 What is this package?** It's Microsoft's tool that automatically sends your agent's activity data to Application Insights.

**Step 2: Add One Line of Code** ✏️

At the top of your agent file (before creating your agent), add:

```python
"""Basic observability setup for Azure AI Foundry agents."""
from azure.monitor.opentelemetry import setup_observability
from azure.identity import DefaultAzureCredential
from agent_framework import Agent, AgentConfig
import os

# Enable Application Insights - THIS ONE LINE DOES EVERYTHING!
setup_observability(
    connection_string=os.getenv("APPLICATIONINSIGHTS_CONNECTION_STRING")
)
```

> **✅ Success Check:** If this runs without errors, observability is enabled!

**Step 3: Use Your Agent Normally** 🚀

```python
# Create agent (telemetry automatically captured)
credential = DefaultAzureCredential()
config = AgentConfig(
    name="my-agent",
    endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
    deployment="gpt-4o",
    credential=credential
)

agent = Agent(config=config)

# All agent operations are now traced automatically - no changes needed!
response = agent.run("What is Azure AI Foundry?")
print(response)
```

**That's it!** Your agent now automatically sends:

- ✅ Performance metrics (how long each request took)
- ✅ Error logs (when something breaks)
- ✅ Token usage (how much AI processing was used)
- ✅ Request traces (what the agent was doing)

> **💡 Behind the scenes:** The `setup_observability()` function hooks into your agent and automatically records everything. You don't need to add logging code everywhere!

### .NET Setup

```csharp
using Azure.Monitor.OpenTelemetry.Exporter;
using Azure.Identity;
using Microsoft.Agents.AI.AzureAI;
using OpenTelemetry;
using OpenTelemetry.Resources;
using OpenTelemetry.Trace;

namespace AILandingZone.Observability
{
    public class ObservabilitySetup
    {
        public static TracerProvider SetupObservability()
        {
            var connectionString = Environment.GetEnvironmentVariable("APPLICATIONINSIGHTS_CONNECTION_STRING");

            return Sdk.CreateTracerProviderBuilder()
                .SetResourceBuilder(ResourceBuilder.CreateDefault()
                    .AddService("my-agent-service")
                    .AddAttributes(new Dictionary<string, object>
                    {
                        ["environment"] = "production",
                        ["version"] = "1.0.0"
                    }))
                .AddSource("Azure.AI.*")
                .AddSource("Microsoft.Agents.*")
                .AddAzureMonitorTraceExporter(options =>
                {
                    options.ConnectionString = connectionString;
                })
                .Build();
        }

        public static async Task Main(string[] args)
        {
            // Setup observability (call ONCE at application startup)
            using var tracerProvider = SetupObservability();

            // Create agent (telemetry automatically captured)
            var credential = new DefaultAzureCredential();
            var config = new AgentConfig
            {
                Name = "my-agent",
                Endpoint = Environment.GetEnvironmentVariable("AZURE_AI_FOUNDRY_ENDPOINT"),
                Deployment = "gpt-4o",
                Credential = credential
            };

            var agent = new Agent(config);

            // All agent operations are automatically traced
            var response = await agent.RunAsync("What is Azure AI Foundry?");
            Console.WriteLine(response);
        }
    }
}
```

---

## Configuration

### Environment Variables

Required environment variables:

```bash
# Application Insights connection string
APPLICATIONINSIGHTS_CONNECTION_STRING="InstrumentationKey=xxx;IngestionEndpoint=https://xxx.in.applicationinsights.azure.com/"

# Azure AI Foundry endpoint
AZURE_AI_FOUNDRY_ENDPOINT="https://xxx.cognitiveservices.azure.com/"
AZURE_AI_FOUNDRY_DEPLOYMENT="gpt-4o"
```

### Getting Application Insights Connection String

1. **Azure Portal:**

   - Navigate to your Application Insights resource
   - Go to **Overview** → **Connection String**
   - Copy the connection string

2. **Azure CLI:**

   ```bash
   az monitor app-insights component show \
     --app <your-app-insights-name> \
     --resource-group <your-resource-group> \
     --query connectionString -o tsv
   ```

3. **From AI Landing Zone Deployment:**
   - Frontend Application Insights: For user-facing applications
   - Backend Application Insights: For backend services and agents

---

## Advanced Configuration

### Custom Sampling

Control telemetry volume with sampling:

**Python:**

```python
from azure.monitor.opentelemetry import setup_observability
from opentelemetry.sdk.trace.sampling import ParentBasedTraceIdRatio

# Sample 50% of traces (reduces costs)
setup_observability(
    connection_string=os.getenv("APPLICATIONINSIGHTS_CONNECTION_STRING"),
    trace_sampling_ratio=0.5
)
```

**.NET:**

```csharp
Sdk.CreateTracerProviderBuilder()
    .SetSampler(new ParentBasedSampler(
        new TraceIdRatioBasedSampler(0.5)  // Sample 50% of traces
    ))
    .AddAzureMonitorTraceExporter(options =>
    {
        options.ConnectionString = connectionString;
    })
    .Build();
```

### Custom Attributes

Add custom metadata to traces:

**Python:**

```python
from opentelemetry import trace
from azure.monitor.opentelemetry import setup_observability

setup_observability(
    connection_string=os.getenv("APPLICATIONINSIGHTS_CONNECTION_STRING"),
    resource_attributes={
        "service.name": "architecture-analyzer",
        "service.version": "1.2.0",
        "deployment.environment": "production",
        "team": "platform-engineering"
    }
)

# Add custom span attributes
tracer = trace.get_tracer(__name__)

with tracer.start_as_current_span("custom-operation") as span:
    span.set_attribute("user.id", "user-123")
    span.set_attribute("operation.complexity", "high")

    # Your code here
    result = agent.run("Analyze this architecture")

    span.set_attribute("result.token_count", len(result.split()))
```

**.NET:**

```csharp
using System.Diagnostics;
using OpenTelemetry;

var activitySource = new ActivitySource("MyAgentService");

using var activity = activitySource.StartActivity("custom-operation");
activity?.SetTag("user.id", "user-123");
activity?.SetTag("operation.complexity", "high");

var result = await agent.RunAsync("Analyze this architecture");

activity?.SetTag("result.token_count", result.Split(' ').Length);
```

### Cost Tracking

Monitor token usage and costs:

**Python:**

```python
from opentelemetry import trace

tracer = trace.get_tracer(__name__)

class CostTracker:
    """Track agent costs with telemetry."""

    # Pricing per 1M tokens (update based on your model)
    PRICING = {
        "gpt-4o": {"input": 2.50, "output": 10.00},
        "gpt-4o-mini": {"input": 0.15, "output": 0.60},
        "gpt-5": {"input": 5.00, "output": 15.00}
    }

    def track_agent_call(self, agent_name: str, model: str, input_tokens: int, output_tokens: int):
        """Track cost and emit telemetry."""

        pricing = self.PRICING.get(model, {"input": 0, "output": 0})

        input_cost = (input_tokens / 1_000_000) * pricing["input"]
        output_cost = (output_tokens / 1_000_000) * pricing["output"]
        total_cost = input_cost + output_cost

        with tracer.start_as_current_span("agent-cost-tracking") as span:
            span.set_attribute("agent.name", agent_name)
            span.set_attribute("agent.model", model)
            span.set_attribute("tokens.input", input_tokens)
            span.set_attribute("tokens.output", output_tokens)
            span.set_attribute("cost.input_usd", round(input_cost, 4))
            span.set_attribute("cost.output_usd", round(output_cost, 4))
            span.set_attribute("cost.total_usd", round(total_cost, 4))

        return total_cost

# Usage
tracker = CostTracker()
cost = tracker.track_agent_call(
    agent_name="architecture-analyzer",
    model="gpt-4o",
    input_tokens=1500,
    output_tokens=500
)
print(f"Cost: ${cost:.4f}")
```

**.NET:**

```csharp
public class CostTracker
{
    private static readonly ActivitySource ActivitySource = new("AgentCostTracking");

    private static readonly Dictionary<string, (double Input, double Output)> Pricing = new()
    {
        { "gpt-4o", (2.50, 10.00) },
        { "gpt-4o-mini", (0.15, 0.60) },
        { "gpt-5", (5.00, 15.00) }
    };

    public double TrackAgentCall(string agentName, string model, int inputTokens, int outputTokens)
    {
        var pricing = Pricing.GetValueOrDefault(model, (0, 0));

        var inputCost = (inputTokens / 1_000_000.0) * pricing.Input;
        var outputCost = (outputTokens / 1_000_000.0) * pricing.Output;
        var totalCost = inputCost + outputCost;

        using var activity = ActivitySource.StartActivity("agent-cost-tracking");
        activity?.SetTag("agent.name", agentName);
        activity?.SetTag("agent.model", model);
        activity?.SetTag("tokens.input", inputTokens);
        activity?.SetTag("tokens.output", outputTokens);
        activity?.SetTag("cost.input_usd", Math.Round(inputCost, 4));
        activity?.SetTag("cost.output_usd", Math.Round(outputCost, 4));
        activity?.SetTag("cost.total_usd", Math.Round(totalCost, 4));

        return totalCost;
    }
}
```

---

## Monitoring Agent Operations

### Agent Execution Tracing

Track end-to-end agent workflows:

**Python:**

```python
from opentelemetry import trace
from contextlib import contextmanager

tracer = trace.get_tracer(__name__)

@contextmanager
def trace_agent_operation(operation_name: str, **kwargs):
    """Context manager for tracing agent operations."""
    with tracer.start_as_current_span(operation_name) as span:
        # Add operation metadata
        for key, value in kwargs.items():
            span.set_attribute(key, value)

        try:
            yield span
        except Exception as e:
            span.set_status(trace.Status(trace.StatusCode.ERROR, str(e)))
            span.record_exception(e)
            raise

# Usage
with trace_agent_operation(
    "architecture-analysis",
    project_url="https://dev.azure.com/org/project",
    user_id="user-123"
) as span:

    result = agent.run("Analyze the architecture")

    span.set_attribute("analysis.node_count", 15)
    span.set_attribute("analysis.security_issues", 3)
```

**.NET:**

```csharp
public class AgentOperationTracer
{
    private static readonly ActivitySource ActivitySource = new("AgentOperations");

    public static async Task<T> TraceOperationAsync<T>(
        string operationName,
        Func<Activity?, Task<T>> operation,
        Dictionary<string, object> attributes = null)
    {
        using var activity = ActivitySource.StartActivity(operationName);

        if (attributes != null)
        {
            foreach (var kvp in attributes)
            {
                activity?.SetTag(kvp.Key, kvp.Value);
            }
        }

        try
        {
            return await operation(activity);
        }
        catch (Exception ex)
        {
            activity?.SetStatus(ActivityStatusCode.Error, ex.Message);
            activity?.RecordException(ex);
            throw;
        }
    }
}

// Usage
var result = await AgentOperationTracer.TraceOperationAsync(
    "architecture-analysis",
    async (activity) =>
    {
        var result = await agent.RunAsync("Analyze the architecture");

        activity?.SetTag("analysis.node_count", 15);
        activity?.SetTag("analysis.security_issues", 3);

        return result;
    },
    new Dictionary<string, object>
    {
        { "project_url", "https://dev.azure.com/org/project" },
        { "user_id", "user-123" }
    }
);
```

### Multi-Agent Orchestration Tracing

Track distributed agent workflows:

**Python:**

```python
from opentelemetry import trace

tracer = trace.get_tracer(__name__)

async def orchestrated_workflow(user_query: str):
    """Multi-agent workflow with distributed tracing."""

    with tracer.start_as_current_span("orchestration-workflow") as parent_span:
        parent_span.set_attribute("query", user_query)

        # Step 1: Research Agent
        with tracer.start_as_current_span("research-phase") as research_span:
            research_span.set_attribute("agent.name", "research-agent")
            research_result = await research_agent.run_async(f"Research: {user_query}")
            research_span.set_attribute("result.length", len(research_result))

        # Step 2: Analysis Agent
        with tracer.start_as_current_span("analysis-phase") as analysis_span:
            analysis_span.set_attribute("agent.name", "analysis-agent")
            analysis_result = await analysis_agent.run_async(f"Analyze: {research_result}")
            analysis_span.set_attribute("result.length", len(analysis_result))

        # Step 3: Report Agent
        with tracer.start_as_current_span("report-phase") as report_span:
            report_span.set_attribute("agent.name", "report-agent")
            final_report = await report_agent.run_async(f"Report: {analysis_result}")
            report_span.set_attribute("result.length", len(final_report))

        parent_span.set_attribute("workflow.status", "completed")
        return final_report
```

**.NET:**

```csharp
public class OrchestrationTracer
{
    private static readonly ActivitySource ActivitySource = new("AgentOrchestration");

    public async Task<string> OrchestratedWorkflowAsync(string userQuery)
    {
        using var parentActivity = ActivitySource.StartActivity("orchestration-workflow");
        parentActivity?.SetTag("query", userQuery);

        try
        {
            // Step 1: Research Agent
            string researchResult;
            using (var researchActivity = ActivitySource.StartActivity("research-phase"))
            {
                researchActivity?.SetTag("agent.name", "research-agent");
                researchResult = await researchAgent.RunAsync($"Research: {userQuery}");
                researchActivity?.SetTag("result.length", researchResult.Length);
            }

            // Step 2: Analysis Agent
            string analysisResult;
            using (var analysisActivity = ActivitySource.StartActivity("analysis-phase"))
            {
                analysisActivity?.SetTag("agent.name", "analysis-agent");
                analysisResult = await analysisAgent.RunAsync($"Analyze: {researchResult}");
                analysisActivity?.SetTag("result.length", analysisResult.Length);
            }

            // Step 3: Report Agent
            string finalReport;
            using (var reportActivity = ActivitySource.StartActivity("report-phase"))
            {
                reportActivity?.SetTag("agent.name", "report-agent");
                finalReport = await reportAgent.RunAsync($"Report: {analysisResult}");
                reportActivity?.SetTag("result.length", finalReport.Length);
            }

            parentActivity?.SetTag("workflow.status", "completed");
            return finalReport;
        }
        catch (Exception ex)
        {
            parentActivity?.SetStatus(ActivityStatusCode.Error, ex.Message);
            throw;
        }
    }
}
```

---

## Querying Telemetry in Application Insights

### Common Queries

#### 1. Agent Performance

```kusto
// Average response time by agent
traces
| where timestamp > ago(24h)
| where customDimensions.["agent.name"] != ""
| summarize
    avg_duration_ms = avg(todouble(customDimensions.["http.duration_ms"])),
    p95_duration_ms = percentile(todouble(customDimensions.["http.duration_ms"]), 95),
    count = count()
  by agent_name = tostring(customDimensions.["agent.name"])
| order by avg_duration_ms desc
```

#### 2. Token Usage and Costs

```kusto
// Daily token usage and costs by model
traces
| where timestamp > ago(7d)
| where customDimensions.["tokens.input"] != ""
| extend
    model = tostring(customDimensions.["agent.model"]),
    input_tokens = toint(customDimensions.["tokens.input"]),
    output_tokens = toint(customDimensions.["tokens.output"]),
    cost_usd = todouble(customDimensions.["cost.total_usd"])
| summarize
    total_input_tokens = sum(input_tokens),
    total_output_tokens = sum(output_tokens),
    total_cost_usd = sum(cost_usd),
    call_count = count()
  by bin(timestamp, 1d), model
| order by timestamp desc, total_cost_usd desc
```

#### 3. Error Rate

```kusto
// Error rate by agent
traces
| where timestamp > ago(24h)
| where customDimensions.["agent.name"] != ""
| extend
    agent_name = tostring(customDimensions.["agent.name"]),
    status_code = toint(customDimensions.["http.status_code"])
| summarize
    total_calls = count(),
    error_calls = countif(status_code >= 400),
    error_rate_pct = (todouble(countif(status_code >= 400)) / count()) * 100
  by agent_name
| order by error_rate_pct desc
```

#### 4. Orchestration Workflow Analysis

```kusto
// Trace multi-agent workflow execution
traces
| where timestamp > ago(1h)
| where operation_Name == "orchestration-workflow"
| project
    timestamp,
    workflow_status = tostring(customDimensions.["workflow.status"]),
    query = tostring(customDimensions.["query"]),
    duration_ms = todouble(customDimensions.["http.duration_ms"])
| order by timestamp desc
```

---

## Best Practices

### 1. Structured Logging

Use consistent attribute naming:

```python
# Good: Structured attributes
span.set_attribute("agent.name", "analyzer")
span.set_attribute("agent.model", "gpt-4o")
span.set_attribute("operation.type", "analysis")

# Bad: Unstructured strings
span.set_attribute("message", "Analyzer agent using gpt-4o for analysis")
```

### 2. Sensitive Data Handling

Never log sensitive information:

```python
# Good: Redact sensitive data
span.set_attribute("user.id", user_id)  # ✅ User ID is fine
span.set_attribute("project.url", sanitize_url(project_url))  # ✅ Sanitized

# Bad: Exposing secrets
span.set_attribute("api.key", api_key)  # ❌ NEVER
span.set_attribute("password", password)  # ❌ NEVER
```

### 3. Performance Impact

Minimize telemetry overhead:

```python
# Good: Sample expensive operations
if random.random() < 0.1:  # Sample 10%
    with tracer.start_as_current_span("detailed-analysis"):
        # Expensive detailed tracing
        pass

# Good: Use appropriate sampling
setup_observability(
    connection_string=conn_string,
    trace_sampling_ratio=0.5  # Sample 50% in production
)
```

### 4. Correlation IDs

Enable end-to-end tracing:

```python
import uuid
from opentelemetry import trace

def process_request(request_id: str = None):
    """Process request with correlation ID."""
    request_id = request_id or str(uuid.uuid4())

    with tracer.start_as_current_span("process-request") as span:
        span.set_attribute("request.id", request_id)

        # Pass request_id to downstream services
        result = agent.run(
            "Analyze this",
            metadata={"request_id": request_id}
        )

        return result
```

---

## Troubleshooting

### Telemetry Not Appearing

**Check connection string:**

```python
import os
print(os.getenv("APPLICATIONINSIGHTS_CONNECTION_STRING"))
```

**Verify setup call:**

```python
# Must be called ONCE at startup
from azure.monitor.opentelemetry import setup_observability
setup_observability(connection_string="...")
```

**Check network connectivity:**

```bash
# Test ingestion endpoint
curl https://your-region.in.applicationinsights.azure.com/
```

### High Telemetry Costs

**Enable sampling:**

```python
setup_observability(
    connection_string=conn_string,
    trace_sampling_ratio=0.1  # Reduce to 10%
)
```

**Filter noisy spans:**

```python
from opentelemetry.sdk.trace.sampling import ParentBasedTraceIdRatio

# Sample only errors and slow operations
setup_observability(
    connection_string=conn_string,
    trace_sampling_ratio=0.1
)
```

---

## Next Steps

- [Agent Evaluation](./EVALUATION.md) - Measure agent quality using telemetry
- [Multi-Agent Orchestration](./ORCHESTRATION.md) - Monitor distributed agent workflows
- [Prompt Optimization](./PROMPT_OPTIMIZATION.md) - Use telemetry to improve prompts
- [Cost Management](../cost-optimization/COST_TRACKING.md) - Track and optimize costs

---

## Resources

- [Azure Monitor OpenTelemetry Documentation](https://learn.microsoft.com/azure/azure-monitor/app/opentelemetry-overview)
- [Application Insights Agent Monitoring](https://learn.microsoft.com/azure/ai-services/agents/observability)
- [OpenTelemetry Python SDK](https://opentelemetry.io/docs/languages/python/)
- [OpenTelemetry .NET SDK](https://opentelemetry.io/docs/languages/net/)
