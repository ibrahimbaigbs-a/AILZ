# Debugging Guide for Azure AI Foundry Agents

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 15 minutes  
**Difficulty Level:** ⭐⭐ Beginner (guided step-by-step)

## Overview

**What is Debugging?**  
Debugging is like being a detective for your code. When something doesn't work right, debugging tools help you pause the program, look at what's happening inside, and find the problem. It's much better than guessing!

**Visual Metaphor:**  
Imagine your code is a conveyor belt in a factory. Debugging lets you:

- ⏸️ Stop the belt at any point
- 🔍 Examine what's on the belt right now
- ➡️ Move it forward one step at a time
- 👀 Watch how items change as they move along

**Why is Debugging Important?**  
Even experienced developers write code with bugs (errors). The difference is they know how to find and fix them quickly using debugging tools instead of randomly changing code and hoping it works.

**What You'll Learn:**

- 🐛 **Breakpoint Debugging** - Pause your code at specific lines to inspect what's happening
- 🔍 **Tracing** - Follow the path your data takes through your code
- 🏠 **Local Testing** - Test with instant responses using Foundry Local
- 📊 **Performance Checking** - Find out why your code might be slow
- 🔧 **Common Problems** - Solutions to issues beginners often face

**📚 Glossary of Terms:**

- **Debugging** - Finding and fixing errors (bugs) in code
- **Breakpoint** - A marker that pauses code execution at a specific line
- **Step Over/Into** - Move through code one line at a time while debugging
- **Variable** - A named container that holds data in your program
- **Call Stack** - Shows the path code took to get to the current point
- **Watch** - Monitor specific variables to see how they change
- **Trace** - Follow the execution path and data flow through your code

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Python Debugging Setup](#python-debugging-setup)
3. [.NET Debugging Setup](#net-debugging-setup)
4. [Local Model Testing](#local-model-testing)
5. [Request/Response Tracing](#requestresponse-tracing)
6. [Performance Profiling](#performance-profiling)
7. [Common Debugging Scenarios](#common-debugging-scenarios)
8. [Debugging Best Practices](#debugging-best-practices)
9. [Troubleshooting](#troubleshooting)
10. [Next Steps](#next-steps)

---

## Prerequisites

Before starting, ensure you have:

- **VS Code** with debugging extensions ([VS Code Setup Guide](vscode-setup.md))
- **Foundry Local CLI** installed ([Installation Guide](foundry-local-setup.md))
- **Environment variables** configured ([Environment Guide](environment-variables.md))
- **Python 3.11+** or **.NET 8.0 SDK** installed
- **Azure CLI** authenticated (optional for cloud debugging)

---

## Python Debugging Setup

### Step 1: Install Python Debugging Extension

```bash
code --install-extension ms-python.python
code --install-extension ms-python.debugpy
```

### Step 2: Create Launch Configuration

Create or update `.vscode/launch.json`:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Python: Agent (Local Development)",
      "type": "debugpy",
      "request": "launch",
      "program": "${workspaceFolder}/agent.py",
      "console": "integratedTerminal",
      "env": {
        "FOUNDRY_LOCAL_ENABLED": "true",
        "LOCAL_MODEL_NAME": "qwen2.5-0.5b",
        "LOG_LEVEL": "DEBUG",
        "PYTHONUNBUFFERED": "1"
      },
      "justMyCode": false,
      "stopOnEntry": false,
      "cwd": "${workspaceFolder}"
    },
    {
      "name": "Python: Agent (Azure AI Foundry)",
      "type": "debugpy",
      "request": "launch",
      "program": "${workspaceFolder}/agent.py",
      "console": "integratedTerminal",
      "envFile": "${workspaceFolder}/.env",
      "env": {
        "FOUNDRY_LOCAL_ENABLED": "false",
        "LOG_LEVEL": "DEBUG",
        "ENABLE_TRACING": "true"
      },
      "justMyCode": false
    },
    {
      "name": "Python: Run Tests with Debugging",
      "type": "debugpy",
      "request": "launch",
      "module": "pytest",
      "args": ["tests/", "-v", "-s", "--log-cli-level=DEBUG"],
      "console": "integratedTerminal",
      "justMyCode": false
    },
    {
      "name": "Python: Debug Current File",
      "type": "debugpy",
      "request": "launch",
      "program": "${file}",
      "console": "integratedTerminal",
      "justMyCode": true
    },
    {
      "name": "Python: Attach to Running Process",
      "type": "debugpy",
      "request": "attach",
      "connect": {
        "host": "localhost",
        "port": 5678
      },
      "pathMappings": [
        {
          "localRoot": "${workspaceFolder}",
          "remoteRoot": "."
        }
      ]
    }
  ]
}
```

### Step 3: Set Breakpoints

1. Open your Python file (e.g., `agent.py`)
2. Click in the gutter next to line numbers to set breakpoints
3. Red dots indicate active breakpoints

**Advanced Breakpoint Types:**

```python
# Standard breakpoint - always breaks
def process_message(message: str):
    result = agent.process(message)  # ← Click here
    return result

# Conditional breakpoint - breaks only when condition is true
# Right-click breakpoint → Edit Breakpoint → Condition
# Example: message.startswith("error")

# Logpoint - logs message without stopping
# Right-click → Add Logpoint
# Example: User message: {message}
```

### Step 4: Start Debugging

**Method 1: Debug View**

1. Open Debug view (`Ctrl+Shift+D`)
2. Select "Python: Agent (Local Development)"
3. Press `F5` or click ▶️

**Method 2: Run Menu**

1. Go to Run → Start Debugging
2. Select configuration

**Method 3: Keyboard Shortcut**

- Press `F5` (starts last used configuration)

### Step 5: Debug Controls

| Action    | Keyboard        | Button |
| --------- | --------------- | ------ |
| Continue  | `F5`            | ▶️     |
| Step Over | `F10`           | ⤵️     |
| Step Into | `F11`           | ⬇️     |
| Step Out  | `Shift+F11`     | ⬆️     |
| Restart   | `Ctrl+Shift+F5` | 🔄     |
| Stop      | `Shift+F5`      | ⏹️     |

### Step 6: Inspect Variables

**Watch Panel:**

1. Open Debug view → Watch section
2. Click + and enter variable name
3. Example: `agent.config.model_name`

**Variables Panel:**

- Automatically shows local variables
- Expand objects to see properties
- Hover over variables in code to see values

**Debug Console:**

- Execute code in current context
- Example: `print(agent.get_state())`
- Access variables and call functions

### Python Debugging Example

```python
from agent_framework import Agent, AgentConfig
from typing import Dict, Any
import logging

# Configure logging for debugging
logging.basicConfig(
    level=logging.DEBUG,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

def create_agent() -> Agent:
    """Create and configure agent - set breakpoint here"""
    config = AgentConfig(
        model_name="gpt-4o",
        temperature=0.7,
        max_tokens=4000
    )
    logger.debug(f"Creating agent with config: {config}")
    return Agent(config)

def process_user_message(message: str) -> Dict[str, Any]:
    """Process user message - set breakpoint to inspect message"""
    logger.debug(f"Received message: {message}")

    agent = create_agent()

    # Set breakpoint here to inspect agent state
    response = agent.process(message)

    # Set conditional breakpoint: response.get("error") is not None
    logger.debug(f"Agent response: {response}")

    return response

if __name__ == "__main__":
    # Set breakpoint here to debug from start
    result = process_user_message("Hello, how can you help me?")
    print(result)
```

---

## .NET Debugging Setup

### Step 1: Install C# Debugging Extension

```bash
code --install-extension ms-dotnettools.csdevkit
code --install-extension ms-dotnettools.csharp
```

### Step 2: Create Launch Configuration

Add to `.vscode/launch.json`:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": ".NET: Agent (Local Development)",
      "type": "coreclr",
      "request": "launch",
      "preLaunchTask": "build",
      "program": "${workspaceFolder}/bin/Debug/net8.0/AgentProject.dll",
      "args": [],
      "cwd": "${workspaceFolder}",
      "console": "internalConsole",
      "stopAtEntry": false,
      "env": {
        "FOUNDRY_LOCAL_ENABLED": "true",
        "LOCAL_MODEL_NAME": "qwen2.5-0.5b",
        "Logging__LogLevel__Default": "Debug",
        "DOTNET_ENVIRONMENT": "Development"
      }
    },
    {
      "name": ".NET: Agent (Azure AI Foundry)",
      "type": "coreclr",
      "request": "launch",
      "preLaunchTask": "build",
      "program": "${workspaceFolder}/bin/Debug/net8.0/AgentProject.dll",
      "args": [],
      "cwd": "${workspaceFolder}",
      "console": "internalConsole",
      "stopAtEntry": false,
      "envFile": "${workspaceFolder}/.env",
      "env": {
        "FOUNDRY_LOCAL_ENABLED": "false",
        "Logging__LogLevel__Default": "Debug",
        "ENABLE_TRACING": "true"
      }
    },
    {
      "name": ".NET: Run Tests",
      "type": "coreclr",
      "request": "launch",
      "preLaunchTask": "build",
      "program": "dotnet",
      "args": [
        "test",
        "${workspaceFolder}/Tests/AgentTests.csproj",
        "--logger",
        "console;verbosity=detailed"
      ],
      "cwd": "${workspaceFolder}",
      "console": "internalConsole"
    },
    {
      "name": ".NET: Attach to Process",
      "type": "coreclr",
      "request": "attach",
      "processId": "${command:pickProcess}"
    }
  ]
}
```

### Step 3: Create Build Task

Create `.vscode/tasks.json`:

```json
{
  "version": "2.0.0",
  "tasks": [
    {
      "label": "build",
      "command": "dotnet",
      "type": "process",
      "args": [
        "build",
        "${workspaceFolder}/AgentProject.csproj",
        "/property:GenerateFullPaths=true",
        "/consoleloggerparameters:NoSummary"
      ],
      "problemMatcher": "$msCompile",
      "group": {
        "kind": "build",
        "isDefault": true
      }
    }
  ]
}
```

### .NET Debugging Example

```csharp
using Microsoft.Agents.AI;
using Microsoft.Extensions.Logging;

public class AgentService
{
    private readonly ILogger<AgentService> _logger;

    public AgentService(ILogger<AgentService> logger)
    {
        _logger = logger;
    }

    public Agent CreateAgent()
    {
        // Set breakpoint here to inspect configuration
        var config = new AgentConfig
        {
            ModelName = "gpt-4o",
            Temperature = 0.7,
            MaxTokens = 4000
        };

        _logger.LogDebug("Creating agent with config: {@Config}", config);
        return new Agent(config);
    }

    public async Task<AgentResponse> ProcessMessageAsync(string message)
    {
        // Set breakpoint to inspect incoming message
        _logger.LogDebug("Received message: {Message}", message);

        var agent = CreateAgent();

        // Set breakpoint here to inspect agent state
        var response = await agent.ProcessAsync(message);

        // Set conditional breakpoint: response.Error != null
        _logger.LogDebug("Agent response: {@Response}", response);

        return response;
    }
}

// Program.cs
class Program
{
    static async Task Main(string[] args)
    {
        // Set breakpoint here to debug from start
        var logger = LoggerFactory.Create(builder =>
            builder.AddConsole().SetMinimumLevel(LogLevel.Debug))
            .CreateLogger<AgentService>();

        var service = new AgentService(logger);
        var result = await service.ProcessMessageAsync("Hello, how can you help me?");

        Console.WriteLine(result);
    }
}
```

---

## Local Model Testing

### Using Foundry Local CLI for Fast Iteration

**Benefits:**

- ⚡ Instant responses (no network latency)
- 💰 No cost (offline testing)
- 🔒 Private (data stays local)
- 🚀 Fast iteration during development

### Step 1: Download Local Model

```bash
# Download lightweight model for testing
foundrylocal models pull qwen2.5-0.5b

# Verify download
foundrylocal models list
```

### Step 2: Test Model Directly

```bash
# Quick test
foundrylocal test qwen2.5-0.5b --prompt "What is Azure AI Foundry?"

# Interactive mode
foundrylocal run qwen2.5-0.5b --interactive

# Test with specific parameters
foundrylocal test qwen2.5-0.5b \
  --prompt "Explain machine learning" \
  --temperature 0.7 \
  --max-tokens 500
```

### Step 3: Integrate with Agent Code

**Python Example:**

```python
import os
from agent_framework import Agent, AgentConfig

def create_local_agent():
    """Create agent using Foundry Local"""

    is_local = os.getenv("FOUNDRY_LOCAL_ENABLED", "false").lower() == "true"

    if is_local:
        config = AgentConfig(
            model_name=os.getenv("LOCAL_MODEL_NAME", "qwen2.5-0.5b"),
            endpoint="http://localhost:8080",  # Foundry Local endpoint
            temperature=0.7,
            max_tokens=1000
        )
        print("🏠 Using Foundry Local for testing")
    else:
        config = AgentConfig(
            model_name="gpt-4o",
            endpoint=os.getenv("AZURE_AI_FOUNDRY_ENDPOINT"),
            api_key=os.getenv("AZURE_AI_FOUNDRY_API_KEY"),
            temperature=0.7,
            max_tokens=4000
        )
        print("☁️ Using Azure AI Foundry")

    return Agent(config)

# Test locally
agent = create_local_agent()
response = agent.process("Hello!")
print(f"Response: {response}")
```

**.NET Example:**

```csharp
using Microsoft.Agents.AI;

public class LocalAgentFactory
{
    public static Agent CreateAgent()
    {
        var isLocal = Environment.GetEnvironmentVariable("FOUNDRY_LOCAL_ENABLED")
            ?.ToLower() == "true";

        AgentConfig config;

        if (isLocal)
        {
            config = new AgentConfig
            {
                ModelName = Environment.GetEnvironmentVariable("LOCAL_MODEL_NAME")
                    ?? "qwen2.5-0.5b",
                Endpoint = "http://localhost:8080", // Foundry Local
                Temperature = 0.7,
                MaxTokens = 1000
            };
            Console.WriteLine("🏠 Using Foundry Local for testing");
        }
        else
        {
            config = new AgentConfig
            {
                ModelName = "gpt-4o",
                Endpoint = Environment.GetEnvironmentVariable("AZURE_AI_FOUNDRY_ENDPOINT"),
                ApiKey = Environment.GetEnvironmentVariable("AZURE_AI_FOUNDRY_API_KEY"),
                Temperature = 0.7,
                MaxTokens = 4000
            };
            Console.WriteLine("☁️ Using Azure AI Foundry");
        }

        return new Agent(config);
    }
}
```

### Step 4: Debug with Local Model

1. Set `FOUNDRY_LOCAL_ENABLED=true` in `.env`
2. Start Foundry Local: `foundrylocal run qwen2.5-0.5b`
3. Set breakpoints in your agent code
4. Start debugging (`F5`)
5. Observe instant responses from local model

**Advantages for Debugging:**

- No waiting for cloud API calls
- Predictable responses for testing
- Can run offline (e.g., on airplane)
- No quota limits

---

## Request/Response Tracing

### Application Insights Integration

**Step 1: Enable Tracing in Code**

**Python:**

```python
from azure.monitor.opentelemetry import configure_azure_monitor
from opentelemetry import trace
from opentelemetry.trace import Status, StatusCode
import os

# Configure Application Insights
if os.getenv("ENABLE_TRACING", "false").lower() == "true":
    configure_azure_monitor(
        connection_string=os.getenv("AZURE_APP_INSIGHTS_CONNECTION_STRING")
    )

# Get tracer
tracer = trace.get_tracer(__name__)

def process_message_with_tracing(message: str):
    """Process message with distributed tracing"""

    with tracer.start_as_current_span("process_message") as span:
        span.set_attribute("message.length", len(message))
        span.set_attribute("message.preview", message[:50])

        try:
            # Your agent logic here
            response = agent.process(message)

            span.set_attribute("response.length", len(response))
            span.set_status(Status(StatusCode.OK))

            return response

        except Exception as e:
            span.set_status(Status(StatusCode.ERROR, str(e)))
            span.record_exception(e)
            raise
```

**.NET:**

```csharp
using Azure.Monitor.OpenTelemetry.AspNetCore;
using System.Diagnostics;

// Configure in Program.cs
builder.Services.AddOpenTelemetry()
    .UseAzureMonitor(options =>
    {
        options.ConnectionString = builder.Configuration["AZURE_APP_INSIGHTS_CONNECTION_STRING"];
    });

// Use in your code
public class AgentService
{
    private static readonly ActivitySource ActivitySource = new("AgentService");

    public async Task<string> ProcessMessageAsync(string message)
    {
        using var activity = ActivitySource.StartActivity("ProcessMessage");
        activity?.SetTag("message.length", message.Length);
        activity?.SetTag("message.preview", message[..Math.Min(50, message.Length)]);

        try
        {
            var response = await agent.ProcessAsync(message);

            activity?.SetTag("response.length", response.Length);
            activity?.SetStatus(ActivityStatusCode.Ok);

            return response;
        }
        catch (Exception ex)
        {
            activity?.SetStatus(ActivityStatusCode.Error, ex.Message);
            activity?.RecordException(ex);
            throw;
        }
    }
}
```

### Step 2: View Traces in Application Insights

1. Open [Azure Portal](https://portal.azure.com)
2. Navigate to Application Insights resource
3. Go to "Transaction search" or "End-to-end transaction"
4. Filter by operation name: `process_message`

**Kusto Query Example:**

```kusto
dependencies
| where timestamp > ago(1h)
| where name contains "process_message"
| project timestamp, name, duration, resultCode, customDimensions
| order by timestamp desc
```

### Step 3: Local Debugging with Tracing

```python
import logging

# Enable detailed logging instead of tracing for local dev
logging.basicConfig(
    level=logging.DEBUG,
    format='%(asctime)s [%(levelname)s] %(name)s: %(message)s'
)

def process_message_with_logging(message: str):
    logger = logging.getLogger(__name__)

    logger.debug(f"Received message: {message}")
    logger.debug(f"Message length: {len(message)}")

    try:
        response = agent.process(message)
        logger.debug(f"Response generated: {len(response)} chars")
        logger.info("Message processed successfully")
        return response

    except Exception as e:
        logger.error(f"Error processing message: {e}", exc_info=True)
        raise
```

---

## Performance Profiling

### Python Profiling

**Using cProfile:**

```python
import cProfile
import pstats
from pstats import SortKey

def profile_agent():
    profiler = cProfile.Profile()
    profiler.enable()

    # Your agent code
    agent = create_agent()
    response = agent.process("Test message")

    profiler.disable()

    # Print stats
    stats = pstats.Stats(profiler)
    stats.sort_stats(SortKey.CUMULATIVE)
    stats.print_stats(10)  # Top 10 functions

if __name__ == "__main__":
    profile_agent()
```

**Using line_profiler:**

```bash
# Install
pip install line-profiler

# Add @profile decorator
@profile
def process_message(message: str):
    response = agent.process(message)
    return response

# Run with kernprof
kernprof -l -v agent.py
```

### .NET Profiling

**Using Diagnostic Tools:**

1. Debug → Performance Profiler (`Alt+F2`)
2. Select "CPU Usage" and "Memory Usage"
3. Click "Start"
4. Run your agent
5. Stop profiling
6. Analyze results

**Using BenchmarkDotNet:**

```csharp
using BenchmarkDotNet.Attributes;
using BenchmarkDotNet.Running;

[MemoryDiagnoser]
public class AgentBenchmarks
{
    private Agent _agent;

    [GlobalSetup]
    public void Setup()
    {
        _agent = new Agent(new AgentConfig { ModelName = "gpt-4o" });
    }

    [Benchmark]
    public async Task ProcessMessage()
    {
        await _agent.ProcessAsync("Hello, how are you?");
    }
}

// Run with: dotnet run -c Release
```

---

## Common Debugging Scenarios

### Scenario 1: Agent Not Responding

**Symptoms:** Agent hangs or times out

**Debug Steps:**

1. Set breakpoint at agent initialization
2. Check configuration values
3. Verify endpoint URL and API key
4. Enable detailed logging
5. Test with Foundry Local first

**Python:**

```python
import requests
import os

def diagnose_connection():
    endpoint = os.getenv("AZURE_AI_FOUNDRY_ENDPOINT")
    api_key = os.getenv("AZURE_AI_FOUNDRY_API_KEY")

    print(f"Endpoint: {endpoint}")
    print(f"API Key: {api_key[:10]}... (truncated)")

    # Test connection
    try:
        response = requests.get(f"{endpoint}/healthcheck", timeout=5)
        print(f"Health check status: {response.status_code}")
    except Exception as e:
        print(f"Connection failed: {e}")

diagnose_connection()
```

### Scenario 2: Incorrect Responses

**Symptoms:** Agent gives wrong or unexpected answers

**Debug Steps:**

1. Log input message and agent response
2. Check temperature and max_tokens settings
3. Verify system prompt configuration
4. Test with different messages
5. Compare local vs cloud responses

**Python:**

```python
def debug_response(message: str):
    logger.debug(f"Input: {message}")
    logger.debug(f"Config: {agent.config}")

    response = agent.process(message)

    logger.debug(f"Response: {response}")
    logger.debug(f"Response length: {len(response)}")
    logger.debug(f"Response type: {type(response)}")

    # Validate response
    assert response, "Response is empty"
    assert isinstance(response, str), "Response is not a string"

    return response
```

### Scenario 3: Memory Leaks

**Symptoms:** Memory usage grows over time

**Debug Steps:**

1. Profile memory usage
2. Check for unclosed connections
3. Verify conversation history cleanup
4. Monitor object creation

**Python:**

```python
import tracemalloc
import gc

def profile_memory():
    tracemalloc.start()

    # Run your agent code
    for i in range(100):
        response = agent.process(f"Message {i}")

    # Get memory snapshot
    current, peak = tracemalloc.get_traced_memory()
    print(f"Current memory: {current / 10**6:.2f} MB")
    print(f"Peak memory: {peak / 10**6:.2f} MB")

    # Show top memory allocations
    snapshot = tracemalloc.take_snapshot()
    top_stats = snapshot.statistics('lineno')

    for stat in top_stats[:10]:
        print(stat)

    tracemalloc.stop()
    gc.collect()
```

### Scenario 4: Slow Performance

**Symptoms:** Agent responses take too long

**Debug Steps:**

1. Time each operation
2. Check network latency
3. Profile CPU usage
4. Optimize prompt length
5. Use local model for testing

**Python:**

```python
import time
from functools import wraps

def timer(func):
    @wraps(func)
    def wrapper(*args, **kwargs):
        start = time.time()
        result = func(*args, **kwargs)
        duration = time.time() - start
        print(f"{func.__name__} took {duration:.2f}s")
        return result
    return wrapper

@timer
def create_agent():
    return Agent(config)

@timer
def process_message(message):
    return agent.process(message)

# Use
agent = create_agent()  # Output: create_agent took 0.05s
response = process_message("Hello")  # Output: process_message took 2.34s
```

---

## Debugging Best Practices

### 1. Use Logging Effectively

```python
import logging

# Configure different log levels for different modules
logging.basicConfig(level=logging.INFO)
logging.getLogger("agent_framework").setLevel(logging.DEBUG)
logging.getLogger("azure").setLevel(logging.WARNING)

# Use structured logging
logger.info("Processing message", extra={
    "message_id": "123",
    "user_id": "456",
    "message_length": 50
})
```

### 2. Add Debug Assertions

```python
def process_message(message: str):
    assert message, "Message cannot be empty"
    assert len(message) <= 10000, "Message too long"
    assert isinstance(message, str), "Message must be string"

    response = agent.process(message)

    assert response, "Response cannot be empty"
    return response
```

### 3. Use Type Hints

```python
from typing import Dict, List, Optional

def process_batch(
    messages: List[str],
    config: Optional[Dict[str, any]] = None
) -> List[Dict[str, str]]:
    """Process multiple messages with optional configuration"""
    results = []
    for message in messages:
        result = process_message(message)
        results.append({"input": message, "output": result})
    return results
```

### 4. Implement Health Checks

```python
def health_check() -> bool:
    """Verify agent is healthy"""
    try:
        # Test with simple message
        response = agent.process("ping")
        return bool(response)
    except Exception as e:
        logger.error(f"Health check failed: {e}")
        return False

if __name__ == "__main__":
    if not health_check():
        logger.error("Agent health check failed!")
        exit(1)
```

### 5. Use Test Data

```python
TEST_MESSAGES = [
    "Hello",
    "What is Azure?",
    "Explain machine learning in simple terms",
    "Error: Invalid input",  # Test error handling
    "",  # Test empty input
    "x" * 10000  # Test long input
]

def run_tests():
    for message in TEST_MESSAGES:
        try:
            response = process_message(message)
            logger.info(f"✓ Test passed: {message[:30]}")
        except Exception as e:
            logger.error(f"✗ Test failed: {message[:30]} - {e}")
```

---

## Troubleshooting

### Issue 1: Breakpoints Not Hitting

**Solution:**

```python
# Ensure justMyCode is false in launch.json
{
  "justMyCode": false
}

# Verify debugger is attached
import sys
if sys.gettrace():
    print("Debugger is attached")
else:
    print("Debugger NOT attached")
```

### Issue 2: Variables Not Showing

**Solution:**

1. Check variable scope (local vs global)
2. Expand object in Variables panel
3. Use Debug Console: `print(variable_name)`
4. Add to Watch panel

### Issue 3: Foundry Local Not Starting

**Solution:**

```bash
# Check if port is available
netstat -ano | findstr :8080  # Windows
lsof -i :8080  # macOS/Linux

# Kill existing process if needed
taskkill /F /PID <pid>  # Windows
kill -9 <pid>  # macOS/Linux

# Restart Foundry Local with different port
foundrylocal run qwen2.5-0.5b --port 8081
```

---

## Next Steps

Now that you can debug effectively, proceed to:

1. **[Azure CLI Guide](azure-cli-guide.md)** - Manage Azure resources
2. **[Hello World Agent (Python)](../../samples/hello-world-python/README.md)** - Build your first agent
3. **[Hello World Agent (.NET)](../../samples/hello-world-dotnet/README.md)** - Build .NET agent
4. **[Testing Guide](../testing/testing-guide.md)** - Comprehensive testing strategies
5. **[Performance Optimization](../performance/optimization-guide.md)** - Optimize agent performance

---

## Additional Resources

- [VS Code Debugging Documentation](https://code.visualstudio.com/docs/editor/debugging)
- [Python Debugging Guide](https://code.visualstudio.com/docs/python/debugging)
- [.NET Debugging in VS Code](https://code.visualstudio.com/docs/csharp/debugging)
- [Application Insights Tracing](https://learn.microsoft.com/en-us/azure/azure-monitor/app/distributed-tracing)
- [OpenTelemetry Python](https://opentelemetry.io/docs/languages/python/)
- [OpenTelemetry .NET](https://opentelemetry.io/docs/languages/net/)

---

**Last Updated:** November 26, 2025  
**Feedback:** Report issues in the [AI Landing Zone repository](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues).
