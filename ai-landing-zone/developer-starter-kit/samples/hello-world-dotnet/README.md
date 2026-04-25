# Hello World .NET Agent

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 10 minutes  
**Difficulty Level:** ⭐ Beginner-Friendly

## Overview

**What is This Project?**  
This is your first AI agent built with C# and .NET! It's a simple chatbot that can have conversations and use "tools" (like checking weather or doing math). Think of it as training wheels for AI development - you can see how everything works before building complex agents.

**What Will This Agent Do?**

- 💬 Have conversations (like ChatGPT, but simpler)
- ☀️ Check the weather (demo tool - returns fake data for learning)
- 🔢 Calculate math (demo tool - shows how agents can perform actions)
- 🏠 Run locally on your computer (no cloud needed for testing)
- ☁️ Connect to Azure (when you're ready to use real AI models)

**Perfect For:**

- ✅ Learning how AI agents work with .NET/C#
- ✅ Testing code changes instantly
- ✅ Understanding tool/function calling
- ✅ Your first step before building real agents

**Features Explained in Plain Language:**

- **Basic Conversation** - The agent can chat using a simple AI model
- **Tool Calling** - The agent can perform actions (like checking weather)
- **Local Testing** - Test on your computer without internet
- **Cloud Ready** - Works with Azure when you upgrade from local testing
- **Monitoring** - Track how your agent performs (optional)
- **Tested** - Includes unit tests to verify everything works
- **Secure** - Shows how to keep passwords safe

**📚 Glossary:**

- **Agent** - A program that uses AI to chat and perform tasks
- **Tool/Function** - An action the agent can perform (weather check, calculation, etc.)
- **Local Development** - Running code on your computer, not in the cloud
- **.NET** - Microsoft's programming framework for building applications
- **C#** - Programming language used in this project (pronounced "C-Sharp")
- **NuGet** - Package manager for .NET (like an app store for code libraries)

## Table of Contents

- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Project Structure](#project-structure)
- [Configuration](#configuration)
- [Running the Agent](#running-the-agent)
- [Testing](#testing)
- [Debugging](#debugging)
- [Deployment](#deployment)
- [Extending the Agent](#extending-the-agent)
- [Troubleshooting](#troubleshooting)

## Prerequisites

**Required Software:**

| Software           | Minimum Version                  | Installation Guide                                                 |
| ------------------ | -------------------------------- | ------------------------------------------------------------------ |
| .NET SDK           | 8.0+                             | [Download](https://dotnet.microsoft.com/download)                  |
| Azure Subscription | N/A (optional for local testing) | [Free Account](https://azure.microsoft.com/free/)                  |
| Foundry Local CLI  | Latest                           | [Setup Guide](../../docs/local-development/foundry-local-setup.md) |
| Azure CLI          | 2.50+                            | [Setup Guide](../../docs/local-development/azure-cli-guide.md)     |
| VS Code            | 1.80+                            | [Setup Guide](../../docs/local-development/vscode-setup.md)        |

**Recommended Extensions for VS Code:**

- C# Dev Kit
- Azure AI Foundry
- .NET Extension Pack

## Quick Start

**⏱️ Time: 5 minutes**

### Step 1: Navigate to Project Directory 📁

```powershell
cd ai-landing-zone/developer-starter-kit/samples/hello-world-dotnet
```

### Step 2: Restore Dependencies 📦

> **💡 What does this do?** Downloads all the code libraries (NuGet packages) your project needs.

```powershell
dotnet restore
```

**✅ Success Check:** You should see "Restore succeeded" message.

### Step 3: Configure Environment Variables 🔧

> **💡 What are environment variables?** Secure settings stored outside your code (like passwords and API keys).

**Option A: Local Testing (No Azure Needed)**

Create a file named `appsettings.Development.json`:

```json
{
  "FoundryLocal": {
    "Enabled": true,
    "ModelName": "qwen2.5-0.5b"
  },
  "AzureAI": {
    "Enabled": false
  }
}
```

**Option B: Azure AI Foundry (Cloud Testing)**

Create `appsettings.Development.json` with your Azure details:

```json
{
  "FoundryLocal": {
    "Enabled": false
  },
  "AzureAI": {
    "Enabled": true,
    "Endpoint": "https://YOUR-RESOURCE-NAME.openai.azure.com/",
    "ApiKey": "YOUR-API-KEY",
    "DeploymentName": "gpt-4o"
  }
}
```

> **🔒 Security Tip:** Never commit `appsettings.Development.json` to Git! It's already in `.gitignore`.

### Step 4: Build the Project 🔨

```powershell
dotnet build
```

**✅ Success Check:** You should see "Build succeeded" with 0 errors.

### Step 5: Run the Agent 🚀

```powershell
dotnet run
```

**Expected Output:**

```
Hello World Agent Started!
Type 'help' for available commands, 'exit' to quit.

You: hello
Agent: Hi there! I'm your Hello World agent. How can I help you today?

You: what's the weather in Seattle?
Agent: [Using Weather Tool] The weather in Seattle is 65°F and Partly Cloudy.

You: calc 15 * 23
Agent: [Using Calculator Tool] The result is: 345

You: exit
Agent: Goodbye! Thanks for chatting!
```

> **✅ Success!** If you see the agent responding, congratulations! Your first .NET AI agent is working!

## Project Structure

```
hello-world-dotnet/
├── Program.cs                    # Entry point - starts the agent
├── Agent.cs                      # Main agent logic and conversation handling
├── Config.cs                     # Configuration management (local vs cloud)
├── Tools/
│   ├── IAgentTool.cs            # Interface that all tools implement
│   ├── WeatherTool.cs           # Demo: Get weather for a city
│   └── CalculatorTool.cs        # Demo: Perform calculations
├── Tests/
│   ├── AgentTests.cs            # Unit tests for agent behavior
│   └── ToolTests.cs             # Unit tests for tools
├── appsettings.json             # Default configuration
├── appsettings.Development.json # Development settings (you create this)
├── .gitignore                   # Files to exclude from Git
├── hello-world-dotnet.csproj    # Project file with dependencies
└── README.md                    # This file

**File Explanations:**

- **Program.cs** - The "main" function that starts your program
- **Agent.cs** - Contains the AI agent's brain and conversation logic
- **Config.cs** - Loads settings from appsettings.json files
- **Tools/** - Demo functions the agent can call (weather, calculator)
- **Tests/** - Automated tests to verify code works correctly
- **.csproj** - Defines project dependencies and build settings
```

## Configuration

### Configuration File Structure

The agent uses **layered configuration**:

1. **appsettings.json** - Base settings (committed to Git)
2. **appsettings.Development.json** - Local development overrides (NOT committed)
3. **Environment Variables** - Highest priority (overrides files)

### Configuration Options

| Setting                                | Type   | Description                   | Example                          |
| -------------------------------------- | ------ | ----------------------------- | -------------------------------- |
| `FoundryLocal:Enabled`                 | bool   | Use local model for testing   | `true`                           |
| `FoundryLocal:ModelName`               | string | Local model to use            | `"qwen2.5-0.5b"`                 |
| `AzureAI:Enabled`                      | bool   | Use Azure AI Foundry          | `false`                          |
| `AzureAI:Endpoint`                     | string | Azure AI Foundry endpoint URL | `"https://...openai.azure.com/"` |
| `AzureAI:ApiKey`                       | string | Azure AI Foundry API key      | `"sk-..."`                       |
| `AzureAI:DeploymentName`               | string | Model deployment name         | `"gpt-4o"`                       |
| `ApplicationInsights:ConnectionString` | string | Telemetry connection          | Optional                         |

### Environment Variable Overrides

You can override any setting using environment variables:

**PowerShell:**

```powershell
$env:AzureAI__Endpoint = "https://my-resource.openai.azure.com/"
$env:AzureAI__ApiKey = "your-api-key"
dotnet run
```

**Bash:**

```bash
export AzureAI__Endpoint="https://my-resource.openai.azure.com/"
export AzureAI__ApiKey="your-api-key"
dotnet run
```

> **💡 Note:** Use double underscores (`__`) to represent nested JSON levels.

## Running the Agent

### Local Development Mode (Recommended for Beginners)

**Requirements:** Foundry Local CLI installed

```powershell
# Ensure Foundry Local is running
foundrylocal start

# Run the agent
dotnet run
```

**Benefits:**

- ⚡ Instant responses (no internet latency)
- 💰 Free (no Azure charges)
- 🔒 Private (data stays on your machine)
- 🐛 Easy debugging

### Azure AI Foundry Mode

**Requirements:** Azure subscription with AI Foundry resource

1. **Create Azure AI Foundry Resource**

```bash
az cognitiveservices account create \
  --name my-ai-foundry \
  --resource-group my-resource-group \
  --kind AIServices \
  --sku S0 \
  --location eastus
```

2. **Get Connection Details**

```bash
# Get endpoint
az cognitiveservices account show \
  --name my-ai-foundry \
  --resource-group my-resource-group \
  --query "properties.endpoint" -o tsv

# Get API key
az cognitiveservices account keys list \
  --name my-ai-foundry \
  --resource-group my-resource-group \
  --query "key1" -o tsv
```

3. **Update Configuration**

Add to `appsettings.Development.json`:

```json
{
  "FoundryLocal": {
    "Enabled": false
  },
  "AzureAI": {
    "Enabled": true,
    "Endpoint": "YOUR-ENDPOINT",
    "ApiKey": "YOUR-API-KEY",
    "DeploymentName": "gpt-4o"
  }
}
```

4. **Run Agent**

```powershell
dotnet run
```

## Testing

### Running Unit Tests

**All Tests:**

```powershell
dotnet test
```

**Expected Output:**

```
Passed!  - Failed:     0, Passed:    15, Skipped:     0, Total:    15
```

**With Detailed Output:**

```powershell
dotnet test --logger "console;verbosity=detailed"
```

**Specific Test:**

```powershell
dotnet test --filter "FullyQualifiedName~WeatherTool"
```

### Test Coverage

**View Coverage Report:**

```powershell
dotnet test --collect:"XPlat Code Coverage"
```

Coverage reports are saved to `TestResults/` directory.

### What Do the Tests Check?

**AgentTests.cs:**

- ✅ Agent initializes correctly
- ✅ Processes user messages
- ✅ Maintains conversation history
- ✅ Calls tools when appropriate
- ✅ Handles errors gracefully

**ToolTests.cs:**

- ✅ Weather tool returns data for valid cities
- ✅ Calculator tool computes correctly
- ✅ Tools handle invalid input safely
- ✅ Security: Calculator rejects dangerous expressions

## Debugging

### VS Code Debugging Setup

**Step 1: Open Project in VS Code**

```powershell
code .
```

**Step 2: Open Debug Panel**

Press `F5` or click the "Run and Debug" icon in the sidebar.

**Step 3: Set Breakpoints**

Click to the left of any line number to set a breakpoint (red dot appears).

**Recommended Breakpoint Locations:**

- `Agent.cs` line with `ProcessMessageAsync` - See how messages are processed
- `WeatherTool.cs` line with `ExecuteAsync` - Watch tool execution
- `Program.cs` line with `await agent.RunAsync()` - Debug agent startup

**Step 4: Start Debugging**

Press `F5` or click "Start Debugging" in the Debug panel.

### Debug Controls

| Key             | Action    | Description                                   |
| --------------- | --------- | --------------------------------------------- |
| `F5`            | Continue  | Run until next breakpoint                     |
| `F10`           | Step Over | Execute current line, skip function internals |
| `F11`           | Step Into | Enter function to debug inside it             |
| `Shift+F11`     | Step Out  | Exit current function                         |
| `Ctrl+Shift+F5` | Restart   | Restart debugging session                     |
| `Shift+F5`      | Stop      | Stop debugging                                |

### Debug with Foundry Local

**Benefits:** Instant responses for quick debugging cycles.

```powershell
# Start Foundry Local
foundrylocal start

# Debug in VS Code (F5)
# Messages will use local model for fast testing
```

### Common Debugging Scenarios

**Agent Not Responding:**

1. Check configuration: `dotnet user-secrets list`
2. Verify Foundry Local is running: `foundrylocal status`
3. Check logs in Output panel

**Tool Not Being Called:**

1. Set breakpoint in `Agent.cs` where tools are registered
2. Verify tool is in the tools list
3. Check user message matches tool trigger pattern

## Deployment

### Deploy to Azure Container Apps

**Prerequisites:**

- Azure subscription
- Azure Container Registry (ACR)
- Azure Container Apps environment

**Step 1: Build Container Image**

```bash
docker build -t myagent:latest .
```

**Step 2: Push to Azure Container Registry**

```bash
az acr login --name myregistry
docker tag myagent:latest myregistry.azurecr.io/myagent:latest
docker push myregistry.azurecr.io/myagent:latest
```

**Step 3: Deploy to Container Apps**

```bash
az containerapp create \
  --name hello-world-agent \
  --resource-group my-resource-group \
  --environment my-environment \
  --image myregistry.azurecr.io/myagent:latest \
  --target-port 8080 \
  --ingress external \
  --registry-server myregistry.azurecr.io
```

### Deploy to Azure App Service

```bash
az webapp create \
  --name hello-world-agent \
  --resource-group my-resource-group \
  --plan my-app-service-plan \
  --runtime "DOTNET|8.0"

dotnet publish -c Release -o ./publish
az webapp deployment source config-zip \
  --resource-group my-resource-group \
  --name hello-world-agent \
  --src ./publish.zip
```

## Extending the Agent

### Adding a New Tool

**Step 1: Create Tool Class**

Create `Tools/SearchTool.cs`:

```csharp
using System.ComponentModel;

namespace HelloWorldAgent.Tools;

public class SearchTool : IAgentTool
{
    public string Name => "search";

    [Description("Search the web for information")]
    public async Task<string> ExecuteAsync(
        [Description("The search query")] string query)
    {
        // TODO: Implement actual web search
        return $"Search results for: {query}";
    }
}
```

**Step 2: Register Tool in Agent**

In `Agent.cs`, add to constructor:

```csharp
public Agent(AgentConfig config)
{
    _config = config;
    _tools = new List<IAgentTool>
    {
        new WeatherTool(),
        new CalculatorTool(),
        new SearchTool()  // Add your new tool
    };
}
```

**Step 3: Test Tool**

Run the agent and try:

```
You: search for C# best practices
Agent: [Using Search Tool] Search results for: C# best practices
```

### Adding Conversation Persistence

**Step 1: Install Cosmos DB SDK**

```powershell
dotnet add package Microsoft.Azure.Cosmos
```

**Step 2: Create Conversation Store**

```csharp
using Microsoft.Azure.Cosmos;

public class ConversationStore
{
    private readonly Container _container;

    public async Task SaveMessageAsync(string conversationId, Message message)
    {
        await _container.CreateItemAsync(message, new PartitionKey(conversationId));
    }

    public async Task<List<Message>> GetHistoryAsync(string conversationId)
    {
        var query = _container.GetItemQueryIterator<Message>(
            $"SELECT * FROM c WHERE c.conversationId = '{conversationId}'");

        var results = new List<Message>();
        while (query.HasMoreResults)
        {
            var response = await query.ReadNextAsync();
            results.AddRange(response);
        }
        return results;
    }
}
```

### Adding Application Insights Telemetry

**Step 1: Install SDK**

```powershell
dotnet add package Microsoft.ApplicationInsights
dotnet add package Microsoft.ApplicationInsights.WorkerService
```

**Step 2: Configure in Program.cs**

```csharp
using Microsoft.ApplicationInsights;
using Microsoft.ApplicationInsights.Extensibility;

var telemetryConfig = TelemetryConfiguration.CreateDefault();
telemetryConfig.ConnectionString = config.ApplicationInsights.ConnectionString;
var telemetryClient = new TelemetryClient(telemetryConfig);

// Track custom events
telemetryClient.TrackEvent("AgentStarted");
telemetryClient.TrackMetric("MessageProcessed", 1);
```

## Troubleshooting

### Common Issues

#### Build Errors

**Error: "The type or namespace name could not be found"**

**Solution:** Restore NuGet packages

```powershell
dotnet restore
dotnet build
```

#### Runtime Errors

**Error: "Unable to connect to Foundry Local"**

**Solutions:**

1. Check Foundry Local is running:

   ```powershell
   foundrylocal status
   ```

2. Start Foundry Local:

   ```powershell
   foundrylocal start
   ```

3. Verify model is available:
   ```powershell
   foundrylocal models list
   ```

**Error: "Azure AI Foundry authentication failed"**

**Solutions:**

1. Verify API key is correct:

   ```bash
   az cognitiveservices account keys list --name YOUR-RESOURCE --resource-group YOUR-RG
   ```

2. Check endpoint format (must end with `/`):

   ```
   https://YOUR-RESOURCE.openai.azure.com/
   ```

3. Verify deployment exists:
   ```bash
   az cognitiveservices account deployment list --name YOUR-RESOURCE --resource-group YOUR-RG
   ```

#### Test Failures

**Error: "Test discovery failed"**

**Solution:** Rebuild test project

```powershell
dotnet clean
dotnet build
dotnet test
```

### Getting Help

**Resources:**

- 📖 [Official .NET Documentation](https://docs.microsoft.com/dotnet/)
- 🤖 [Microsoft Agent Framework Docs](https://learn.microsoft.com/azure/ai-foundry/agents/)
- 💬 [Azure AI Community](https://techcommunity.microsoft.com/t5/azure-ai/ct-p/AzureAI)
- 📝 [Developer Starter Kit Glossary](../../docs/GLOSSARY.md)

**Need More Help?**

- Check the [Debugging Guide](../../docs/local-development/debugging-guide.md)
- Review [Environment Variables Guide](../../docs/local-development/environment-variables.md)
- See [Azure CLI Guide](../../docs/local-development/azure-cli-guide.md) for Azure setup

---

**🎉 Congratulations!** You've completed your first .NET AI agent. Next steps:

- Explore the Python version for comparison
- Build a custom tool for your use case
- Deploy to Azure and share with your team
