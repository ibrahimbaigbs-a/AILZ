# Model Context Protocol (MCP) Integration Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 20-30 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

## Overview

**What is the Model Context Protocol (MCP)?**  
MCP is a standard way for AI agents to use "tools" - think of it like teaching your agent how to use apps on a smartphone. Just like you can open a weather app, calculator app, or email app on your phone, MCP lets your agent use weather tools, calculator tools, database tools, and more.

**In Simple Terms:**  
Out of the box, AI agents can only have conversations. With MCP, they can **do things** like:

- Check the weather
- Search the web
- Read databases
- Send emails
- Calculate math
- And much more!

**Real-World Example:**  
Without MCP:

- **You:** "What's the weather in Seattle?"
- **Agent:** "I don't know, I can only chat."

With MCP:

- **You:** "What's the weather in Seattle?"
- **Agent:** _[Uses weather tool]_ "It's 52°F and partly cloudy in Seattle."

**📚 Glossary of Terms:**

- **MCP (Model Context Protocol)** - A standard way for AI agents to discover and use tools
- **Tool** - A capability the agent can use (like checking weather, doing math, or searching)
- **Function Calling** - When an agent decides it needs to use a tool and calls it
- **Parameter** - Information the tool needs (like "Seattle" for a weather tool)
- **Type-safe** - The system checks that you're passing the right kind of data (prevents errors)
- **Protocol** - An agreed-upon way for different programs to communicate

**What MCP Enables:**

- **Discover tools** - Agent automatically finds available tools in its environment
- **Invoke tools** - Agent calls tools with the correct parameters (type-safe)
- **Receive structured results** - Tools return data in a consistent format
- **Chain tool calls** - Agent can use multiple tools together for complex tasks

## Architecture

```
┌─────────────────┐
│  Azure AI Agent │
└────────┬────────┘
         │
         │ Uses MCP Protocol
         ▼
┌─────────────────┐
│   MCP Server    │  ← Provides tools (weather, calculator, web search, etc.)
└─────────────────┘
```

---

## Python MCP Integration

### Prerequisites

```bash
pip install agent-framework-azure-ai --pre
pip install mcp-framework>=0.1.0  # MCP SDK
pip install azure-identity
```

### Basic MCP Tool Implementation

Create `tools/weather_tool.py`:

```python
"""Weather tool using MCP protocol."""
from mcp_framework import Tool, ToolParameter, ToolResult
from typing import Dict, Any
import requests

class WeatherTool(Tool):
    """Get current weather for a location."""

    @property
    def name(self) -> str:
        return "get_weather"

    @property
    def description(self) -> str:
        return "Get current weather conditions for a specified location"

    @property
    def parameters(self) -> list[ToolParameter]:
        return [
            ToolParameter(
                name="location",
                type="string",
                description="City name or coordinates (e.g., 'Seattle' or '47.6062,-122.3321')",
                required=True
            ),
            ToolParameter(
                name="units",
                type="string",
                description="Temperature units: 'celsius' or 'fahrenheit'",
                required=False,
                default="fahrenheit"
            )
        ]

    def execute(self, parameters: Dict[str, Any]) -> ToolResult:
        """Execute weather lookup."""
        location = parameters.get("location")
        units = parameters.get("units", "fahrenheit")

        try:
            # Call weather API (example using OpenWeatherMap)
            api_key = os.getenv("OPENWEATHER_API_KEY")
            url = f"https://api.openweathermap.org/data/2.5/weather"

            params = {
                "q": location,
                "appid": api_key,
                "units": "imperial" if units == "fahrenheit" else "metric"
            }

            response = requests.get(url, params=params, timeout=10)
            response.raise_for_status()

            data = response.json()

            result = {
                "location": data["name"],
                "temperature": data["main"]["temp"],
                "units": units,
                "conditions": data["weather"][0]["description"],
                "humidity": data["main"]["humidity"],
                "wind_speed": data["wind"]["speed"]
            }

            return ToolResult(
                success=True,
                data=result,
                message=f"Weather in {data['name']}: {data['main']['temp']}°{units[0].upper()}, {data['weather'][0]['description']}"
            )

        except Exception as e:
            return ToolResult(
                success=False,
                error=str(e),
                message=f"Failed to get weather for {location}"
            )
```

### MCP Server Setup

Create `mcp_server.py`:

```python
"""MCP server providing tools to agents."""
from mcp_framework import MCPServer
from tools.weather_tool import WeatherTool
from tools.calculator_tool import CalculatorTool
from tools.web_search_tool import WebSearchTool

def create_mcp_server() -> MCPServer:
    """Create and configure MCP server with available tools."""

    server = MCPServer(
        name="ai-landing-zone-tools",
        version="1.0.0",
        description="Tool server for AI Landing Zone agents"
    )

    # Register tools
    server.register_tool(WeatherTool())
    server.register_tool(CalculatorTool())
    server.register_tool(WebSearchTool())

    return server

if __name__ == "__main__":
    server = create_mcp_server()
    server.start(host="localhost", port=8000)
    print(f"✅ MCP Server running on http://localhost:8000")
    print(f"📦 Available tools: {', '.join(server.list_tools())}")
```

### Agent with MCP Integration

Create `agent_with_mcp.py`:

```python
"""Agent that uses MCP tools."""
from azure.identity import DefaultAzureCredential
from agent_framework import Agent, AgentConfig
from mcp_framework import MCPClient
import os

def create_agent_with_tools():
    """Create agent with MCP tool access."""

    # Connect to MCP server
    mcp_client = MCPClient(server_url="http://localhost:8000")

    # Initialize Azure credential
    credential = DefaultAzureCredential()

    # Configure agent
    config = AgentConfig(
        name="mcp-enabled-agent",
        endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
        deployment=os.getenv("AZURE_AI_FOUNDRY_DEPLOYMENT", "gpt-4o"),
        credential=credential,
        tools=mcp_client.get_tools(),  # Load tools from MCP server
        tool_choice="auto"  # Let agent decide when to use tools
    )

    agent = Agent(config=config)
    return agent

# Example usage
if __name__ == "__main__":
    agent = create_agent_with_tools()

    # Agent automatically uses weather tool
    response = agent.run("What's the weather like in Seattle?")
    print(response)

    # Agent automatically uses calculator tool
    response = agent.run("What is 15% of 250?")
    print(response)

    # Agent chains multiple tools
    response = agent.run(
        "Get the weather in New York and San Francisco, "
        "then calculate the temperature difference"
    )
    print(response)
```

---

## .NET MCP Integration

### Prerequisites

```bash
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease
dotnet add package MCP.Framework --prerelease
dotnet add package Azure.Identity
```

### Basic MCP Tool Implementation

Create `Tools/WeatherTool.cs`:

```csharp
using MCP.Framework;
using System.Text.Json;

namespace AILandingZone.Tools
{
    public class WeatherTool : ITool
    {
        public string Name => "get_weather";

        public string Description => "Get current weather conditions for a specified location";

        public List<ToolParameter> Parameters => new()
        {
            new ToolParameter
            {
                Name = "location",
                Type = "string",
                Description = "City name or coordinates",
                Required = true
            },
            new ToolParameter
            {
                Name = "units",
                Type = "string",
                Description = "Temperature units: 'celsius' or 'fahrenheit'",
                Required = false,
                Default = "fahrenheit"
            }
        };

        public async Task<ToolResult> ExecuteAsync(Dictionary<string, object> parameters)
        {
            try
            {
                var location = parameters["location"].ToString();
                var units = parameters.GetValueOrDefault("units", "fahrenheit").ToString();

                // Call weather API
                var apiKey = Environment.GetEnvironmentVariable("OPENWEATHER_API_KEY");
                var url = $"https://api.openweathermap.org/data/2.5/weather?q={location}&appid={apiKey}&units={(units == "fahrenheit" ? "imperial" : "metric")}";

                using var client = new HttpClient();
                var response = await client.GetStringAsync(url);
                var data = JsonSerializer.Deserialize<WeatherResponse>(response);

                var result = new
                {
                    location = data.Name,
                    temperature = data.Main.Temp,
                    units,
                    conditions = data.Weather[0].Description,
                    humidity = data.Main.Humidity,
                    wind_speed = data.Wind.Speed
                };

                return new ToolResult
                {
                    Success = true,
                    Data = result,
                    Message = $"Weather in {data.Name}: {data.Main.Temp}°{units[0]}, {data.Weather[0].Description}"
                };
            }
            catch (Exception ex)
            {
                return new ToolResult
                {
                    Success = false,
                    Error = ex.Message,
                    Message = $"Failed to get weather for {parameters["location"]}"
                };
            }
        }
    }
}
```

### MCP Server Setup

Create `MCPServer.cs`:

```csharp
using MCP.Framework;
using AILandingZone.Tools;

namespace AILandingZone
{
    public class ToolServer
    {
        public static MCPServer CreateServer()
        {
            var server = new MCPServer(
                name: "ai-landing-zone-tools",
                version: "1.0.0",
                description: "Tool server for AI Landing Zone agents"
            );

            // Register tools
            server.RegisterTool(new WeatherTool());
            server.RegisterTool(new CalculatorTool());
            server.RegisterTool(new WebSearchTool());

            return server;
        }

        public static async Task Main(string[] args)
        {
            var server = CreateServer();
            await server.StartAsync("localhost", 8000);

            Console.WriteLine("✅ MCP Server running on http://localhost:8000");
            Console.WriteLine($"📦 Available tools: {string.Join(", ", server.ListTools())}");

            await Task.Delay(-1); // Keep running
        }
    }
}
```

### Agent with MCP Integration

Create `AgentWithMCP.cs`:

```csharp
using Azure.Identity;
using Microsoft.Agents.AI.AzureAI;
using MCP.Framework;

namespace AILandingZone
{
    public class MCPEnabledAgent
    {
        public static async Task<Agent> CreateAgentWithTools()
        {
            // Connect to MCP server
            var mcpClient = new MCPClient("http://localhost:8000");

            // Initialize Azure credential
            var credential = new DefaultAzureCredential();

            // Configure agent
            var config = new AgentConfig
            {
                Name = "mcp-enabled-agent",
                Endpoint = Environment.GetEnvironmentVariable("AZURE_AI_FOUNDRY_ENDPOINT"),
                Deployment = Environment.GetEnvironmentVariable("AZURE_AI_FOUNDRY_DEPLOYMENT") ?? "gpt-4o",
                Credential = credential,
                Tools = await mcpClient.GetToolsAsync(),
                ToolChoice = "auto"
            };

            return new Agent(config);
        }

        public static async Task Main(string[] args)
        {
            var agent = await CreateAgentWithTools();

            // Agent automatically uses weather tool
            var response1 = await agent.RunAsync("What's the weather like in Seattle?");
            Console.WriteLine(response1);

            // Agent automatically uses calculator tool
            var response2 = await agent.RunAsync("What is 15% of 250?");
            Console.WriteLine(response2);

            // Agent chains multiple tools
            var response3 = await agent.RunAsync(
                "Get the weather in New York and San Francisco, then calculate the temperature difference"
            );
            Console.WriteLine(response3);
        }
    }
}
```

---

## Advanced MCP Patterns

### 1. Conditional Tool Access

Control which tools are available based on user permissions:

```python
def create_agent_with_role_based_tools(user_role: str):
    """Create agent with tools based on user role."""
    mcp_client = MCPClient(server_url="http://localhost:8000")

    # Define role-to-tools mapping
    role_tools = {
        "admin": ["get_weather", "execute_sql", "deploy_service"],
        "developer": ["get_weather", "search_docs", "run_tests"],
        "user": ["get_weather", "search_docs"]
    }

    # Filter tools by role
    all_tools = mcp_client.get_tools()
    allowed_tools = [t for t in all_tools if t.name in role_tools.get(user_role, [])]

    config = AgentConfig(
        name=f"{user_role}-agent",
        endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
        credential=DefaultAzureCredential(),
        tools=allowed_tools
    )

    return Agent(config=config)
```

### 2. Tool Result Caching

Cache expensive tool calls:

```python
from functools import lru_cache
import hashlib
import json

class CachedWeatherTool(WeatherTool):
    """Weather tool with result caching."""

    @lru_cache(maxsize=128)
    def _get_weather_cached(self, location: str, units: str) -> dict:
        """Cached weather lookup."""
        # Original implementation
        return super().execute({"location": location, "units": units})

    def execute(self, parameters: Dict[str, Any]) -> ToolResult:
        """Execute with caching."""
        location = parameters.get("location")
        units = parameters.get("units", "fahrenheit")

        # Use cached version
        return self._get_weather_cached(location, units)
```

### 3. Parallel Tool Execution

Execute multiple tools concurrently:

```python
import asyncio

async def parallel_tool_execution(agent, queries: list[str]):
    """Execute multiple queries in parallel."""
    tasks = [agent.run_async(query) for query in queries]
    results = await asyncio.gather(*tasks)
    return results

# Usage
queries = [
    "What's the weather in Seattle?",
    "What's the weather in Boston?",
    "What's the weather in Miami?"
]

results = asyncio.run(parallel_tool_execution(agent, queries))
for query, result in zip(queries, results):
    print(f"{query}\n{result}\n")
```

---

## Best Practices

### 1. Tool Error Handling

Always handle tool failures gracefully:

```python
def execute(self, parameters: Dict[str, Any]) -> ToolResult:
    try:
        # Tool logic
        result = perform_operation(parameters)
        return ToolResult(success=True, data=result)
    except ValueError as e:
        # User input error
        return ToolResult(success=False, error=str(e), message="Invalid parameters")
    except requests.HTTPError as e:
        # API error
        return ToolResult(success=False, error=str(e), message="External service unavailable")
    except Exception as e:
        # Unexpected error
        return ToolResult(success=False, error=str(e), message="Internal tool error")
```

### 2. Tool Parameter Validation

Validate parameters before execution:

```python
def execute(self, parameters: Dict[str, Any]) -> ToolResult:
    # Validate required parameters
    if "location" not in parameters:
        return ToolResult(success=False, error="Missing required parameter: location")

    # Validate parameter types
    if not isinstance(parameters["location"], str):
        return ToolResult(success=False, error="Parameter 'location' must be a string")

    # Validate parameter values
    valid_units = ["celsius", "fahrenheit"]
    units = parameters.get("units", "fahrenheit")
    if units not in valid_units:
        return ToolResult(success=False, error=f"Parameter 'units' must be one of: {valid_units}")

    # Proceed with execution
    # ...
```

### 3. Tool Documentation

Document tools clearly for LLM understanding:

```python
@property
def description(self) -> str:
    return """
    Get current weather conditions for a specified location.

    Returns temperature, conditions, humidity, and wind speed.
    Supports both city names and GPS coordinates.

    Examples:
    - "Seattle" → Weather in Seattle, WA
    - "47.6062,-122.3321" → Weather at coordinates
    - "London, UK" → Weather in London, United Kingdom
    """
```

---

## Troubleshooting

### Tool Not Found

**Symptom:** Agent says "I don't have access to that tool"

**Solution:**

1. Verify MCP server is running: `curl http://localhost:8000/tools`
2. Check tool registration in server
3. Ensure agent config includes tools from MCP client

### Tool Execution Timeout

**Symptom:** Tool calls hang or timeout

**Solution:**

- Add timeout to tool execution:

```python
import asyncio

async def execute_with_timeout(self, parameters, timeout=30):
    try:
        return await asyncio.wait_for(
            self.execute(parameters),
            timeout=timeout
        )
    except asyncio.TimeoutError:
        return ToolResult(success=False, error="Tool execution timed out")
```

---

## Next Steps

- [Multi-Agent Orchestration](./ORCHESTRATION.md) - Coordinate multiple agents with MCP
- [Observability](./OBSERVABILITY.md) - Monitor tool usage and performance
- [Custom Tools](./CUSTOM_TOOLS.md) - Build your own MCP tools
- [Security](./SECURITY.md) - Secure tool access and execution

---

## Resources

- [Model Context Protocol Specification](https://modelcontextprotocol.io/)
- [Microsoft Agent Framework Tools Documentation](https://learn.microsoft.com/azure/ai-services/agents/tools)
- [Sample Tools Repository](https://github.com/microsoft/agent-framework-samples)
