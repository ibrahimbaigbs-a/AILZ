# VS Code Integration Guide for Azure AI Foundry Development

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Beginner (some technical steps)

## Overview

**What is Visual Studio Code (VS Code)?**  
VS Code is a free text editor made by Microsoft specifically for writing code. Think of it as Microsoft Word, but designed for programmers. It has helpful features like spell-check for code and built-in testing tools.

**Why Do I Need This Guide?**  
VS Code works great out-of-the-box, but adding the right "plugins" (called extensions) makes it even better for AI development. This guide helps you install those plugins and configure settings automatically.

**In Simple Terms:**  
We're going to turn VS Code into a specialized workspace for building AI agents - like setting up a workshop with all the right tools before starting a project.

**What You'll Configure:**

- 🔌 **Extensions** - Add-ons that give VS Code superpowers for AI development
- ⚙️ **Settings** - Automatic configurations so everything works smoothly
- 🐛 **Debugging Tools** - Features to help you find and fix code problems easily
- 💡 **IntelliSense** - Smart code suggestions while you type (like autocomplete)
- 🔍 **Testing Tools** - Built-in ways to verify your code works correctly

**📚 Glossary of Terms:**

- **Extension** - A plugin that adds new features to VS Code
- **Workspace** - Your project folder with all its settings
- **IntelliSense** - Smart autocomplete that suggests code as you type
- **Debugging** - The process of finding and fixing errors in code
- **Terminal** - A text window inside VS Code where you type commands
- **Linting** - Automatic checking for code quality and common mistakes

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Install VS Code Extensions](#install-vs-code-extensions)
3. [Workspace Settings Configuration](#workspace-settings-configuration)
4. [Debugging Configuration](#debugging-configuration)
5. [IntelliSense Setup](#intellisense-setup)
6. [Integrated Terminal Setup](#integrated-terminal-setup)
7. [Recommended VS Code Settings](#recommended-vs-code-settings)
8. [Keyboard Shortcuts](#keyboard-shortcuts)
9. [Troubleshooting](#troubleshooting)
10. [Next Steps](#next-steps)

---

## Prerequisites

- **VS Code:** Version 1.80 or later ([Download](https://code.visualstudio.com/))
- **Foundry Local CLI:** Installed ([Setup Guide](foundry-local-setup.md))
- **Python 3.11+** or **.NET 8.0 SDK** (depending on your development language)
- **Azure CLI:** 2.50+ ([Installation Guide](azure-cli-guide.md))
- **Git:** For version control

---

## Install VS Code Extensions

### Required Extensions

Install these extensions for Azure AI Foundry development:

#### 1. Azure AI Foundry Extension

```bash
code --install-extension ms-azuretools.vscode-azure-ai-foundry
```

**Features:**

- Direct connection to Azure AI Foundry resources
- Model deployment management
- Agent execution and monitoring
- Integrated tracing and logging

#### 2. Python Extension Pack (for Python developers)

```bash
code --install-extension ms-python.python
code --install-extension ms-python.vscode-pylance
code --install-extension ms-toolsai.jupyter
```

**Features:**

- IntelliSense for Python
- Debugging and testing
- Jupyter notebook support
- Linting and formatting

#### 3. C# Dev Kit (for .NET developers)

```bash
code --install-extension ms-dotnettools.csdevkit
code --install-extension ms-dotnettools.csharp
```

**Features:**

- IntelliSense for C#
- Debugging and testing
- NuGet package management
- Solution explorer

### Recommended Extensions

#### Development Tools

```bash
# Docker support for containerized agents
code --install-extension ms-azuretools.vscode-docker

# YAML support for configuration files
code --install-extension redhat.vscode-yaml

# Azure Account integration
code --install-extension ms-vscode.azure-account

# REST Client for API testing
code --install-extension humao.rest-client

# GitLens for enhanced Git integration
code --install-extension eamodio.gitlens
```

#### Code Quality

```bash
# EditorConfig for consistent formatting
code --install-extension editorconfig.editorconfig

# Markdown linting
code --install-extension davidanson.vscode-markdownlint

# Code spell checker
code --install-extension streetsidesoftware.code-spell-checker
```

### Verify Installation

1. Open VS Code
2. Press `Ctrl+Shift+X` (Windows/Linux) or `Cmd+Shift+X` (macOS)
3. Check that all extensions are installed and enabled

---

## Workspace Settings Configuration

Create optimized workspace settings for agent development.

### Step 1: Create Workspace Settings File

Navigate to your project root and create `.vscode/settings.json`:

```json
{
  // Python Configuration
  "python.defaultInterpreterPath": "${workspaceFolder}/.venv/bin/python",
  "python.terminal.activateEnvironment": true,
  "python.analysis.typeCheckingMode": "basic",
  "python.analysis.autoImportCompletions": true,
  "python.analysis.inlayHints.functionReturnTypes": true,
  "python.analysis.inlayHints.variableTypes": true,

  // Python Linting
  "python.linting.enabled": true,
  "python.linting.pylintEnabled": false,
  "python.linting.flake8Enabled": true,
  "python.linting.flake8Args": [
    "--max-line-length=120",
    "--ignore=E203,E266,E501,W503"
  ],

  // Python Formatting
  "python.formatting.provider": "black",
  "python.formatting.blackArgs": ["--line-length=120"],
  "[python]": {
    "editor.formatOnSave": true,
    "editor.codeActionsOnSave": {
      "source.organizeImports": "explicit"
    },
    "editor.defaultFormatter": "ms-python.black-formatter"
  },

  // .NET Configuration
  "dotnet.defaultSolution": "${workspaceFolder}/AgentSolution.sln",
  "omnisharp.enableEditorConfigSupport": true,
  "omnisharp.enableRoslynAnalyzers": true,

  // C# Formatting
  "[csharp]": {
    "editor.formatOnSave": true,
    "editor.codeActionsOnSave": {
      "source.organizeImports": "explicit"
    },
    "editor.defaultFormatter": "ms-dotnettools.csharp"
  },

  // File Associations
  "files.associations": {
    "*.bicep": "bicep",
    "*.bicepparam": "bicep",
    "*.tf": "terraform",
    "*.tfvars": "terraform",
    ".env.*": "properties"
  },

  // Files to Exclude from Explorer
  "files.exclude": {
    "**/.git": true,
    "**/.venv": true,
    "**/__pycache__": true,
    "**/bin": true,
    "**/obj": true,
    "**/*.pyc": true,
    "**/.pytest_cache": true
  },

  // Search Exclusions
  "search.exclude": {
    "**/.venv": true,
    "**/node_modules": true,
    "**/bin": true,
    "**/obj": true,
    "**/__pycache__": true
  },

  // Azure AI Foundry Settings
  "azureAIFoundry.enableTelemetry": true,
  "azureAIFoundry.autoRefresh": true,
  "azureAIFoundry.defaultModel": "gpt-4o",

  // Terminal Settings
  "terminal.integrated.env.windows": {
    "FOUNDRY_LOCAL_ENABLED": "true"
  },
  "terminal.integrated.env.linux": {
    "FOUNDRY_LOCAL_ENABLED": "true"
  },
  "terminal.integrated.env.osx": {
    "FOUNDRY_LOCAL_ENABLED": "true"
  },

  // Editor Settings
  "editor.rulers": [80, 120],
  "editor.renderWhitespace": "boundary",
  "editor.formatOnSave": true,
  "editor.codeActionsOnSave": {
    "source.fixAll": "explicit"
  },

  // Git Settings
  "git.autofetch": true,
  "git.confirmSync": false,
  "git.enableSmartCommit": true
}
```

### Step 2: Create Launch Configuration for Debugging

Create `.vscode/launch.json` (we'll populate this in the Debugging Configuration section).

### Step 3: Create Tasks Configuration

Create `.vscode/tasks.json` for common development tasks:

```json
{
  "version": "2.0.0",
  "tasks": [
    {
      "label": "Install Python Dependencies",
      "type": "shell",
      "command": "${command:python.interpreterPath}",
      "args": ["-m", "pip", "install", "-r", "requirements.txt"],
      "problemMatcher": [],
      "group": {
        "kind": "build",
        "isDefault": false
      }
    },
    {
      "label": "Run Local Agent (Python)",
      "type": "shell",
      "command": "${command:python.interpreterPath}",
      "args": ["agent.py"],
      "problemMatcher": [],
      "group": {
        "kind": "test",
        "isDefault": true
      }
    },
    {
      "label": "Run Tests (Python)",
      "type": "shell",
      "command": "${command:python.interpreterPath}",
      "args": ["-m", "pytest", "tests/", "-v"],
      "problemMatcher": [],
      "group": "test"
    },
    {
      "label": "Build .NET Project",
      "type": "shell",
      "command": "dotnet",
      "args": ["build", "${workspaceFolder}/AgentProject.csproj"],
      "problemMatcher": "$msCompile",
      "group": {
        "kind": "build",
        "isDefault": true
      }
    },
    {
      "label": "Run Local Agent (.NET)",
      "type": "shell",
      "command": "dotnet",
      "args": ["run", "--project", "${workspaceFolder}/AgentProject.csproj"],
      "problemMatcher": "$msCompile",
      "group": "test"
    },
    {
      "label": "Foundry Local - Pull Model",
      "type": "shell",
      "command": "foundrylocal",
      "args": ["models", "pull", "qwen2.5-0.5b"],
      "problemMatcher": []
    },
    {
      "label": "Foundry Local - Test Agent",
      "type": "shell",
      "command": "foundrylocal",
      "args": ["test", "${input:modelName}", "--prompt", "${input:testPrompt}"],
      "problemMatcher": []
    }
  ],
  "inputs": [
    {
      "id": "modelName",
      "type": "pickString",
      "description": "Select local model",
      "options": ["qwen2.5-0.5b", "phi-3-mini", "llama-3.2-1b"],
      "default": "qwen2.5-0.5b"
    },
    {
      "id": "testPrompt",
      "type": "promptString",
      "description": "Enter test prompt",
      "default": "Hello, how can you help me today?"
    }
  ]
}
```

---

## Debugging Configuration

### Python Debugging Configuration

Create `.vscode/launch.json` with Python debugging setups:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Python: Agent (Local)",
      "type": "debugpy",
      "request": "launch",
      "program": "${workspaceFolder}/agent.py",
      "console": "integratedTerminal",
      "env": {
        "FOUNDRY_LOCAL_ENABLED": "true",
        "MODEL_NAME": "qwen2.5-0.5b",
        "LOG_LEVEL": "DEBUG"
      },
      "justMyCode": false,
      "stopOnEntry": false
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
        "LOG_LEVEL": "DEBUG"
      },
      "justMyCode": false
    },
    {
      "name": "Python: Run Tests",
      "type": "debugpy",
      "request": "launch",
      "module": "pytest",
      "args": ["tests/", "-v", "-s"],
      "console": "integratedTerminal",
      "justMyCode": false
    },
    {
      "name": "Python: Current File",
      "type": "debugpy",
      "request": "launch",
      "program": "${file}",
      "console": "integratedTerminal",
      "justMyCode": false
    }
  ]
}
```

### .NET Debugging Configuration

Add these to the same `.vscode/launch.json`:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": ".NET: Agent (Local)",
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
        "MODEL_NAME": "qwen2.5-0.5b",
        "Logging__LogLevel__Default": "Debug"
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
        "Logging__LogLevel__Default": "Debug"
      }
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

### Debugging Tips

**Set Breakpoints:**

- Click in the gutter next to line numbers to set breakpoints
- Use conditional breakpoints: Right-click breakpoint → Edit Breakpoint → Add condition

**Watch Variables:**

- Hover over variables to see values
- Add variables to Watch panel (`Ctrl+Shift+D` → Watch section)

**Step Through Code:**

- `F10` - Step Over
- `F11` - Step Into
- `Shift+F11` - Step Out
- `F5` - Continue

**Debug Console:**

- Execute code in current context
- Inspect variables and call functions
- Available in Debug view (`Ctrl+Shift+Y`)

---

## IntelliSense Setup

### Python IntelliSense

**Step 1: Configure Pylance Type Checking**

Add to `.vscode/settings.json`:

```json
{
  "python.analysis.typeCheckingMode": "basic",
  "python.analysis.autoImportCompletions": true,
  "python.analysis.completeFunctionParens": true,
  "python.analysis.inlayHints.functionReturnTypes": true,
  "python.analysis.inlayHints.variableTypes": true,
  "python.analysis.inlayHints.callArgumentNames": "partial"
}
```

**Step 2: Create Type Stubs for Agent Framework**

The `agent-framework-azure-ai` package includes type stubs. Ensure it's installed:

```bash
pip install agent-framework-azure-ai --pre
```

**Step 3: Verify IntelliSense**

Create a test file:

```python
from agent_framework import Agent, AgentConfig

# IntelliSense should show available properties
config = AgentConfig(
    # Press Ctrl+Space to see completions
)

agent = Agent(config)
# Type 'agent.' to see available methods
```

### .NET IntelliSense

**Step 1: Ensure OmniSharp is Enabled**

Add to `.vscode/settings.json`:

```json
{
  "omnisharp.enableEditorConfigSupport": true,
  "omnisharp.enableRoslynAnalyzers": true,
  "omnisharp.enableImportCompletion": true
}
```

**Step 2: Install NuGet Packages**

```bash
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease
```

**Step 3: Verify IntelliSense**

Create a test file:

```csharp
using Microsoft.Agents.AI;

public class TestAgent
{
    public void Test()
    {
        var config = new AgentConfig
        {
            // Press Ctrl+Space to see completions
        };

        var agent = new Agent(config);
        // Type 'agent.' to see available methods
    }
}
```

### Troubleshooting IntelliSense

**Python:**

```bash
# Restart Pylance language server
Ctrl+Shift+P → "Python: Restart Language Server"

# Rebuild Python environment
python -m pip install --upgrade agent-framework-azure-ai --pre
```

**.NET:**

```bash
# Restart OmniSharp
Ctrl+Shift+P → "OmniSharp: Restart OmniSharp"

# Clear OmniSharp cache
dotnet nuget locals all --clear
dotnet restore
```

---

## Integrated Terminal Setup

### Configure PowerShell (Windows)

Add to `.vscode/settings.json`:

```json
{
  "terminal.integrated.defaultProfile.windows": "PowerShell",
  "terminal.integrated.profiles.windows": {
    "PowerShell": {
      "source": "PowerShell",
      "icon": "terminal-powershell",
      "args": ["-NoLogo"]
    }
  }
}
```

### Configure Bash (macOS/Linux)

Add to `.vscode/settings.json`:

```json
{
  "terminal.integrated.defaultProfile.osx": "zsh",
  "terminal.integrated.defaultProfile.linux": "bash"
}
```

### Auto-Activate Python Virtual Environment

When you open a terminal, VS Code will automatically activate your Python virtual environment if configured correctly:

```json
{
  "python.terminal.activateEnvironment": true,
  "python.defaultInterpreterPath": "${workspaceFolder}/.venv/bin/python"
}
```

---

## Recommended VS Code Settings

### User Settings vs. Workspace Settings

**User Settings** (global across all projects):

- `Ctrl+,` or `File → Preferences → Settings`
- Affects all VS Code windows

**Workspace Settings** (project-specific):

- `.vscode/settings.json` in project root
- Only affects current workspace

### Essential User Settings

Press `Ctrl+,` and search for these settings:

- **Auto Save:** `Files: Auto Save` → `afterDelay`
- **Format on Save:** `Editor: Format On Save` → ✓
- **Trim Trailing Whitespace:** `Files: Trim Trailing Whitespace` → ✓
- **Insert Final Newline:** `Files: Insert Final Newline` → ✓
- **Word Wrap:** `Editor: Word Wrap` → `on`
- **Minimap:** `Editor: Minimap Enabled` → (your preference)

---

## Keyboard Shortcuts

### Essential Shortcuts

| Action                 | Windows/Linux  | macOS         |
| ---------------------- | -------------- | ------------- |
| Command Palette        | `Ctrl+Shift+P` | `Cmd+Shift+P` |
| Quick Open File        | `Ctrl+P`       | `Cmd+P`       |
| Toggle Terminal        | `` Ctrl+` ``   | `` Cmd+` ``   |
| Toggle Sidebar         | `Ctrl+B`       | `Cmd+B`       |
| Search Files           | `Ctrl+Shift+F` | `Cmd+Shift+F` |
| Go to Definition       | `F12`          | `F12`         |
| Peek Definition        | `Alt+F12`      | `Opt+F12`     |
| Format Document        | `Shift+Alt+F`  | `Shift+Opt+F` |
| Multi-Cursor           | `Alt+Click`    | `Opt+Click`   |
| Select All Occurrences | `Ctrl+Shift+L` | `Cmd+Shift+L` |

### Debugging Shortcuts

| Action            | Shortcut    |
| ----------------- | ----------- |
| Start Debugging   | `F5`        |
| Step Over         | `F10`       |
| Step Into         | `F11`       |
| Step Out          | `Shift+F11` |
| Continue          | `F5`        |
| Stop Debugging    | `Shift+F5`  |
| Toggle Breakpoint | `F9`        |

### Custom Shortcuts for Agent Development

Create `.vscode/keybindings.json`:

```json
[
  {
    "key": "ctrl+shift+t",
    "command": "workbench.action.tasks.runTask",
    "args": "Run Local Agent (Python)"
  },
  {
    "key": "ctrl+shift+r",
    "command": "workbench.action.tasks.runTask",
    "args": "Run Tests (Python)"
  }
]
```

---

## Troubleshooting

### Issue 1: Extensions Not Loading

**Solution:**

```bash
# Reinstall extension
code --uninstall-extension ms-azuretools.vscode-azure-ai-foundry
code --install-extension ms-azuretools.vscode-azure-ai-foundry

# Check extension logs
Ctrl+Shift+P → "Developer: Show Logs" → Select extension
```

### Issue 2: Python Interpreter Not Detected

**Solution:**

```bash
# Select interpreter manually
Ctrl+Shift+P → "Python: Select Interpreter"

# Or create virtual environment
python -m venv .venv
# Reload VS Code window
Ctrl+Shift+P → "Developer: Reload Window"
```

### Issue 3: Debugging Not Starting

**Solution:**

1. Check `.vscode/launch.json` syntax (JSON validator)
2. Ensure `program` path is correct
3. Check Python/Node/dotnet is in PATH
4. View Debug Console for error messages (`Ctrl+Shift+Y`)

### Issue 4: IntelliSense Slow or Not Working

**Solution:**

```bash
# Python
Ctrl+Shift+P → "Python: Restart Language Server"

# .NET
Ctrl+Shift+P → "OmniSharp: Restart OmniSharp"

# Clear workspace cache
Ctrl+Shift+P → "Developer: Reload Window"
```

---

## Next Steps

Now that VS Code is configured, proceed to:

1. **[Environment Variables Setup](environment-variables.md)** - Configure Azure connections
2. **[Debugging Guide](debugging-guide.md)** - Deep dive into debugging workflows
3. **[Development Container Setup](../devcontainer/README.md)** - Containerized development (optional)
4. **[Hello World Agent (Python)](../../samples/hello-world-python/README.md)** - Build your first agent
5. **[Hello World Agent (.NET)](../../samples/hello-world-dotnet/README.md)** - Build your first .NET agent

---

## Additional Resources

- [VS Code Documentation](https://code.visualstudio.com/docs)
- [Python in VS Code](https://code.visualstudio.com/docs/languages/python)
- [C# in VS Code](https://code.visualstudio.com/docs/languages/csharp)
- [Debugging in VS Code](https://code.visualstudio.com/docs/editor/debugging)
- [Azure AI Foundry Extension](https://marketplace.visualstudio.com/items?itemName=ms-azuretools.vscode-azure-ai-foundry)

---

**Last Updated:** November 26, 2025  
**Feedback:** Report issues in the [AI Landing Zone repository](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues).
