# Hello World Python Agent

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 10 minutes  
**Difficulty Level:** ⭐ Beginner-Friendly

## Overview

**What is This Project?**  
This is your first AI agent! It's a simple chatbot that can have conversations and use "tools" (like checking weather or doing math). Think of it as training wheels for AI development - you can see how everything works before building complex agents.

**What Will This Agent Do?**

- 💬 Have conversations (like ChatGPT, but simpler)
- ☀️ Check the weather (demo tool - returns fake data for learning)
- 🔢 Calculate math (demo tool - shows how agents can perform actions)
- 🏠 Run locally on your computer (no cloud needed for testing)
- ☁️ Connect to Azure (when you're ready to use real AI models)

**Perfect For:**

- ✅ Learning how AI agents work
- ✅ Testing code changes instantly
- ✅ Understanding tool/function calling
- ✅ Your first step before building real agents

**Features Explained in Plain Language:**

- **Basic Conversation** - The agent can chat using a simple AI model
- **Tool Calling** - The agent can perform actions (like checking weather)
- **Local Testing** - Test on your computer without internet
- **Cloud Ready** - Works with Azure when you upgrade from local testing
- **Monitoring** - Track how your agent performs (optional)
- **Tested** - Includes tests to verify everything works
- **Secure** - Shows how to keep passwords safe

**📚 Glossary:**

- **Agent** - A program that uses AI to chat and perform tasks
- **Tool/Function** - An action the agent can perform (weather check, calculation, etc.)
- **Local Development** - Running code on your computer, not in the cloud
- **Virtual Environment** - An isolated space for your Python project's dependencies
- **Dependency** - External code libraries your project needs to work

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Quick Start](#quick-start)
3. [Project Structure](#project-structure)
4. [Configuration](#configuration)
5. [Running the Agent](#running-the-agent)
6. [Testing](#testing)
7. [Debugging](#debugging)
8. [Deployment](#deployment)
9. [Next Steps](#next-steps)

---

## Prerequisites

Before starting, ensure you have:

- **Python 3.11+** installed
- **Azure subscription** with AI Foundry resource (for cloud mode)
- **Foundry Local CLI** installed ([Installation Guide](../../docs/local-development/foundry-local-setup.md))
- **Azure CLI** authenticated ([Azure CLI Guide](../../docs/local-development/azure-cli-guide.md))
- **VS Code** with Python extension ([VS Code Setup](../../docs/local-development/vscode-setup.md))

---

## Quick Start

### Step 1: Clone and Navigate

```bash
cd ai-landing-zone/developer-starter-kit/samples/hello-world-python
```

### Step 2: Create Virtual Environment

```bash
# Create virtual environment
python -m venv .venv

# Activate (Windows)
.venv\Scripts\activate

# Activate (macOS/Linux)
source .venv/bin/activate
```

### Step 3: Install Dependencies

```bash
# Upgrade pip
python -m pip install --upgrade pip

# Install requirements
pip install -r requirements.txt
```

### Step 4: Configure Environment

```bash
# Copy environment template
cp .env.example .env

# Edit .env with your values (for cloud mode)
# Or keep FOUNDRY_LOCAL_ENABLED=true for local testing
```

### Step 5: Run the Agent

```bash
# Run with local model (no Azure required)
python agent.py

# Or run with Azure AI Foundry
# Set FOUNDRY_LOCAL_ENABLED=false in .env first
python agent.py
```

**Expected Output:**

```
🤖 Hello World Agent
Environment: Local (Foundry Local)
Model: qwen2.5-0.5b

Agent: Hello! I'm your AI assistant. How can I help you today?

You: What's the weather in Seattle?
Agent: [Calling weather tool]
Agent: The weather in Seattle is currently 52°F, partly cloudy.

You: exit
Agent: Goodbye! Have a great day!
```

---

## Project Structure

```
hello-world-python/
├── agent.py                 # Main agent implementation
├── tools.py                 # Tool/function definitions
├── config.py                # Configuration management
├── requirements.txt         # Python dependencies
├── .env.example            # Environment variable template
├── README.md               # This file
├── pytest.ini              # Pytest configuration
└── tests/
    ├── __init__.py
    ├── test_agent.py       # Agent tests
    └── test_tools.py       # Tool tests
```

---

## Configuration

### Environment Variables

Create `.env` file from `.env.example`:

```bash
# Local Development (default - no Azure required)
FOUNDRY_LOCAL_ENABLED=true
LOCAL_MODEL_NAME=qwen2.5-0.5b
LOCAL_PORT=8080

# Azure AI Foundry (for cloud mode)
AZURE_AI_FOUNDRY_ENDPOINT=https://your-instance.services.ai.azure.com
AZURE_AI_FOUNDRY_API_KEY=your-api-key-here
AZURE_AI_FOUNDRY_MODEL_DEPLOYMENT=gpt-4o-deployment

# Application Settings
LOG_LEVEL=INFO
ENABLE_TRACING=false
AGENT_NAME=HelloWorldAgent
AGENT_VERSION=1.0.0

# Application Insights (optional)
AZURE_APP_INSIGHTS_CONNECTION_STRING=InstrumentationKey=your-key-here
```

### Configuration Options

| Variable                            | Default             | Description                                 |
| ----------------------------------- | ------------------- | ------------------------------------------- |
| `FOUNDRY_LOCAL_ENABLED`             | `true`              | Use local model (true) or Azure (false)     |
| `LOCAL_MODEL_NAME`                  | `qwen2.5-0.5b`      | Foundry Local model name                    |
| `LOCAL_PORT`                        | `8080`              | Foundry Local port                          |
| `AZURE_AI_FOUNDRY_ENDPOINT`         | -                   | Azure AI Foundry endpoint URL               |
| `AZURE_AI_FOUNDRY_API_KEY`          | -                   | Azure AI Foundry API key                    |
| `AZURE_AI_FOUNDRY_MODEL_DEPLOYMENT` | `gpt-4o-deployment` | Model deployment name                       |
| `LOG_LEVEL`                         | `INFO`              | Logging level (DEBUG, INFO, WARNING, ERROR) |
| `ENABLE_TRACING`                    | `false`             | Enable Application Insights tracing         |

---

## Running the Agent

### Local Mode (Recommended for Development)

1. Start Foundry Local CLI:

```bash
foundrylocal run qwen2.5-0.5b
```

2. Run agent:

```bash
python agent.py
```

### Cloud Mode (Azure AI Foundry)

1. Ensure `.env` has Azure credentials
2. Set `FOUNDRY_LOCAL_ENABLED=false`
3. Run agent:

```bash
python agent.py
```

### Interactive Commands

While the agent is running:

- Type messages to chat
- Type `help` for available commands
- Type `weather <city>` to get weather (demo tool)
- Type `calc <expression>` to calculate (demo tool)
- Type `exit` or `quit` to stop

### Command-Line Options

```bash
# Run with debug logging
LOG_LEVEL=DEBUG python agent.py

# Run with specific model
LOCAL_MODEL_NAME=gpt-3.5-turbo python agent.py

# Run with tracing enabled
ENABLE_TRACING=true python agent.py
```

---

## Testing

### Run All Tests

```bash
# Run all tests with pytest
pytest

# Run with coverage
pytest --cov=. --cov-report=html

# Run with verbose output
pytest -v

# Run specific test file
pytest tests/test_agent.py
```

### Run Specific Tests

```bash
# Test agent initialization
pytest tests/test_agent.py::test_agent_initialization

# Test tool calling
pytest tests/test_tools.py::test_weather_tool

# Run tests matching pattern
pytest -k "weather"
```

### Test Output

```
============================= test session starts =============================
collected 8 items

tests/test_agent.py::test_agent_initialization PASSED                   [ 12%]
tests/test_agent.py::test_process_message PASSED                        [ 25%]
tests/test_agent.py::test_conversation_history PASSED                   [ 37%]
tests/test_tools.py::test_weather_tool PASSED                           [ 50%]
tests/test_tools.py::test_calculator_tool PASSED                        [ 62%]
tests/test_tools.py::test_tool_registration PASSED                      [ 75%]

============================== 8 passed in 2.34s ===============================
```

---

## Debugging

### VS Code Debugging

1. Open project in VS Code
2. Set breakpoints in `agent.py` or `tools.py`
3. Press `F5` or select "Python: Agent (Local Development)" configuration
4. Interact with agent and debug as needed

See [Debugging Guide](../../docs/local-development/debugging-guide.md) for details.

### Enable Debug Logging

```python
# Edit config.py or set environment variable
import os
os.environ['LOG_LEVEL'] = 'DEBUG'

# Run agent
python agent.py
```

### Common Issues

#### Agent Not Responding

```bash
# Check Foundry Local is running
foundrylocal models list

# Test direct connection
curl http://localhost:8080/health
```

#### Import Errors

```bash
# Reinstall dependencies
pip install -r requirements.txt --force-reinstall
```

#### Azure Authentication

```bash
# Verify Azure credentials
az account show

# Get new API key
az cognitiveservices account keys list \
  --name your-ai-foundry-name \
  --resource-group your-resource-group
```

---

## Deployment

### Deploy to Azure

Use the provided GitHub Actions workflow or Azure CLI:

```bash
# Deploy using azd
azd deploy

# Or use custom deployment script
./deploy.sh
```

See [Deployment Guide](../../.github/workflows/README.md) for details.

### Environment-Specific Configuration

Create environment-specific `.env` files:

```bash
# Development
.env.development

# Testing
.env.test

# Production
.env.production
```

Load appropriate file:

```python
from dotenv import load_dotenv
import os

env = os.getenv('ENVIRONMENT', 'development')
load_dotenv(f'.env.{env}')
```

---

## Next Steps

Now that you have a working agent:

1. **Add Custom Tools** - Extend `tools.py` with your own functions
2. **Integrate Data Sources** - Connect to databases, APIs, or file storage
3. **Add Memory** - Implement conversation state persistence
4. **Deploy to Production** - Use GitHub Actions for CI/CD
5. **Monitor Performance** - Set up Application Insights dashboards
6. **Build .NET Agent** - Try the [.NET version](../hello-world-dotnet/README.md)

### Extend This Agent

**Add New Tool:**

```python
# In tools.py
def search_web(query: str) -> str:
    """Search the web for information"""
    # Your implementation
    return f"Search results for: {query}"

# Register in agent.py
agent.register_tool("search_web", search_web)
```

**Add Conversation Memory:**

```python
# Store in Cosmos DB
from azure.cosmos import CosmosClient

client = CosmosClient(endpoint, credential)
database = client.get_database_client("agents")
container = database.get_container_client("conversations")

# Save message
container.upsert_item({
    "id": message_id,
    "user": user_id,
    "message": message,
    "response": response,
    "timestamp": datetime.now().isoformat()
})
```

---

## Additional Resources

- [Microsoft Agent Framework Documentation](https://learn.microsoft.com/en-us/azure/ai-foundry/agent-framework/)
- [Azure AI Foundry Documentation](https://learn.microsoft.com/en-us/azure/ai-foundry/)
- [Python Agent Framework GitHub](https://github.com/microsoft/agent-framework)
- [Local Development Guide](../../docs/local-development/foundry-local-setup.md)
- [VS Code Debugging Guide](../../docs/local-development/debugging-guide.md)
- [Azure CLI Guide](../../docs/local-development/azure-cli-guide.md)

---

**Last Updated:** November 26, 2025  
**Feedback:** Report issues in the [AI Landing Zone repository](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues).
