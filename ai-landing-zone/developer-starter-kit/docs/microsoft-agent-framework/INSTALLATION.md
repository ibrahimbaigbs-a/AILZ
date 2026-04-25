# Microsoft Agent Framework - Installation Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 5-10 minutes  
**Difficulty Level:** ⭐ Beginner-Friendly

## Overview

**What is Microsoft Agent Framework?**  
Microsoft Agent Framework is the official toolkit for building AI agents that work with Azure AI Foundry. Think of it as the foundation that lets you create chatbots, assistants, and automated helpers that can understand requests, use tools, and get work done.

**In Simple Terms:**  
If you want to build an AI agent (like a smart assistant that can check weather, send emails, or answer questions), this framework gives you everything you need to get started quickly and easily.

**Why Use This Framework?**

- 🚀 **Fast Setup** - Install with one command and start building agents immediately
- 🔧 **Built-in Tools** - Comes with features for multi-agent workflows, monitoring, and more
- 🌐 **Azure Integration** - Works seamlessly with Azure AI Foundry and OpenAI models
- 📊 **Automatic Monitoring** - Track your agent's performance without extra code
- 🤝 **Multi-Agent Support** - Build teams of specialized agents that work together

**📚 Glossary of Terms:**

- **SDK (Software Development Kit)** - A collection of tools and code libraries that help you build applications
- **Agent** - A program that uses AI to have conversations and complete tasks automatically
- **Preview/Pre-release** - Early version of software that's still being tested and improved
- **Package** - A bundle of code that adds features to your programming language
- **Virtual Environment** - An isolated space for your project's dependencies (keeps things organized)
- **Dependency** - External code your project needs to work

---

## ⚠️ Important: Pre-release Packages

Microsoft Agent Framework is currently in **preview** (early access). You **must** use special flags when installing:

- Python: `--pre` flag
- .NET: `--prerelease` flag

> **💡 Why the special flags?** Package managers normally hide preview software to protect you from unstable code. These flags tell the package manager "I know this is preview software and I want to use it anyway."

---

## Python Installation

### Prerequisites

Before installing, make sure you have:

- **Python 3.11 or higher** - Check your version:

  ```bash
  python --version
  ```

  > **Expected Output:** `Python 3.11.x` or higher

- **pip 23.0 or higher** - Check your version:
  ```bash
  pip --version
  ```
  > **Expected Output:** `pip 23.x.x` or higher

> **❓ Don't have Python?** Download from [python.org](https://www.python.org/downloads/) or follow our [Python Setup Guide](../local-development/python-setup.md)

### Step-by-Step Installation

**Step 1: Open Your Terminal** ✏️

- **Windows:** Press `Win + X`, select "Terminal" or "PowerShell"
- **macOS:** Press `Cmd + Space`, type "Terminal", press Enter
- **Linux:** Press `Ctrl + Alt + T`

**Step 2: Install the Framework** 📥

```bash
pip install agent-framework-azure-ai --pre
```

**⚠️ CRITICAL:** The `--pre` flag is **required**. Without it, pip won't find the package.

> **💡 What does this command do?**
>
> - `pip install` - Tells Python to download and install a package
> - `agent-framework-azure-ai` - The name of the Microsoft Agent Framework package
> - `--pre` - Allows installation of preview (pre-release) versions

**Step 3: Wait for Installation** ⏳

You'll see output like:

```
Collecting agent-framework-azure-ai
  Downloading agent_framework_azure_ai-0.1.0-py3-none-any.whl
Installing collected packages: agent-framework-azure-ai
Successfully installed agent-framework-azure-ai-0.1.0
```

> **✅ Success Check:** You should see "Successfully installed" message (typically takes 1-2 minutes)

**Step 4: Verify Installation** ✔️

```bash
python -c "import agent_framework; print(agent_framework.__version__)"
```

**Expected Output:**

```
0.1.0
```

> **✅ Success Check:** If you see a version number, installation is complete!  
> **❌ Troubleshooting:** If you see errors, check the [Common Issues](#common-installation-issues) section below.

### Common Installation Issues

#### Issue: Package not found

**Symptom:**

```
ERROR: Could not find a version that satisfies the requirement agent-framework-azure-ai
```

**Solution:**
You forgot the `--pre` flag. Run:

```bash
pip install agent-framework-azure-ai --pre
```

#### Issue: Dependency conflicts

**Symptom:**

```
ERROR: pip's dependency resolver does not currently take into account all the packages that are installed
```

**Solution:**
Create a fresh virtual environment:

```bash
python -m venv .venv
source .venv/bin/activate  # On Windows: .venv\Scripts\activate
pip install --upgrade pip
pip install agent-framework-azure-ai --pre
```

### Requirements.txt Integration

For project dependency management, add to `requirements.txt`:

```txt
# Microsoft Agent Framework (Preview)
agent-framework-azure-ai  # pip will use --pre flag during install
```

**When installing from requirements.txt**, you must still use the `--pre` flag:

```bash
pip install -r requirements.txt --pre
```

---

## .NET Installation

### Prerequisites

- .NET 8.0 SDK or higher
- NuGet Package Manager

### Installation Command

```bash
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease
```

**⚠️ CRITICAL:** The `--prerelease` flag is **required**. Without it, NuGet will not find the package.

### Verify Installation

```bash
dotnet list package | findstr Microsoft.Agents.AI.AzureAI
```

Expected output:

```
> Microsoft.Agents.AI.AzureAI    [version]    [version]
```

### Common Installation Issues

#### Issue: Package not found

**Symptom:**

```
error NU1102: Unable to find package 'Microsoft.Agents.AI.AzureAI' with version (>= [version])
```

**Solution:**
You forgot the `--prerelease` flag. Run:

```bash
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease
```

#### Issue: Version conflicts

**Symptom:**

```
error NU1107: Version conflict detected for Microsoft.Agents.AI.AzureAI
```

**Solution:**
Update all Microsoft.Agents.\* packages to the same prerelease version:

```bash
dotnet list package --outdated --include-prerelease
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease
```

### .csproj Integration

After installation, your `.csproj` file will include:

```xml
<ItemGroup>
  <PackageReference Include="Microsoft.Agents.AI.AzureAI" Version="[version]-preview" />
</ItemGroup>
```

---

## Additional Dependencies

### Python - Complete Installation

For a full-featured agent with Azure integration:

```bash
# Core Agent Framework
pip install agent-framework-azure-ai --pre

# Azure SDK Dependencies
pip install azure-identity>=1.15.0
pip install azure-ai-inference>=1.0.0b1

# Observability (optional but recommended)
pip install azure-monitor-opentelemetry-exporter>=1.0.0
pip install opentelemetry-instrumentation>=0.43b0
```

### .NET - Complete Installation

For a full-featured agent with Azure integration:

```bash
# Core Agent Framework
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease

# Azure SDK Dependencies
dotnet add package Azure.Identity
dotnet add package Azure.AI.Inference --prerelease

# Observability (optional but recommended)
dotnet add package Azure.Monitor.OpenTelemetry.Exporter
dotnet add package OpenTelemetry.Extensions.Hosting
```

---

## Environment Setup

### Authentication

The Agent Framework uses **Azure Identity** for authentication. Configure one of:

**Option 1: Azure CLI (Development)**

```bash
az login
az account set --subscription <subscription-id>
```

**Option 2: Environment Variables (Production)**

```bash
export AZURE_TENANT_ID="your-tenant-id"
export AZURE_CLIENT_ID="your-client-id"
export AZURE_CLIENT_SECRET="your-client-secret"
```

**Option 3: Managed Identity (Azure-hosted)**
No configuration needed - automatically uses system or user-assigned identity.

### Azure AI Foundry Configuration

Set the following environment variables:

```bash
# Required
export AZURE_AI_FOUNDRY_ENDPOINT="https://your-instance.openai.azure.com/"
export AZURE_AI_FOUNDRY_DEPLOYMENT="gpt-4o"  # or your deployment name

# Optional
export AZURE_AI_FOUNDRY_API_VERSION="2024-02-15-preview"
```

---

## Quick Start Validation

### Python Quick Start

Create `test_agent.py`:

```python
from azure.identity import DefaultAzureCredential
from agent_framework import Agent

# Initialize credential
credential = DefaultAzureCredential()

# Create a simple agent
agent = Agent(
    name="test-agent",
    credential=credential,
    endpoint="https://your-instance.openai.azure.com/",
    deployment="gpt-4o"
)

# Test agent response
response = agent.run("Hello, world!")
print(f"Agent response: {response}")
```

Run:

```bash
python test_agent.py
```

### .NET Quick Start

Create `TestAgent.cs`:

```csharp
using Azure.Identity;
using Microsoft.Agents.AI.AzureAI;

var credential = new DefaultAzureCredential();

var agent = new Agent(
    name: "test-agent",
    credential: credential,
    endpoint: "https://your-instance.openai.azure.com/",
    deployment: "gpt-4o"
);

var response = await agent.RunAsync("Hello, world!");
Console.WriteLine($"Agent response: {response}");
```

Run:

```bash
dotnet run
```

---

## Troubleshooting

### Import/Using Errors

**Python:**

```python
# ❌ Wrong
from agent_framework_azure_ai import Agent

# ✅ Correct
from agent_framework import Agent
```

**.NET:**

```csharp
// ❌ Wrong
using Microsoft.Agents.AI.Azure;

// ✅ Correct
using Microsoft.Agents.AI.AzureAI;
```

### Authentication Failures

**Symptom:**

```
DefaultAzureCredential failed to retrieve a token
```

**Solution:**

1. Verify Azure CLI is authenticated: `az account show`
2. Check environment variables are set correctly
3. Verify managed identity is assigned (if running on Azure)

### Version Compatibility

**Always use the latest preview version:**

```bash
# Python - upgrade to latest
pip install --upgrade agent-framework-azure-ai --pre

# .NET - check for updates
dotnet list package --outdated --include-prerelease
```

---

## Next Steps

- [MCP Integration Guide](./MCP_INTEGRATION.md) - Learn to extend agents with Model Context Protocol
- [Observability Setup](./OBSERVABILITY.md) - Configure Application Insights telemetry
- [Multi-Agent Orchestration](./ORCHESTRATION.md) - Build systems with multiple agents
- [Agent Evaluation](./EVALUATION.md) - Measure and improve agent performance

---

## Resources

- [Microsoft Agent Framework Documentation](https://learn.microsoft.com/azure/ai-services/agents/)
- [Azure AI Foundry Documentation](https://learn.microsoft.com/azure/ai-studio/)
- [Azure Identity Documentation](https://learn.microsoft.com/python/api/overview/azure/identity-readme)
- [GitHub Issues](https://github.com/Azure/azure-sdk-for-python/issues) - Report bugs or request features
