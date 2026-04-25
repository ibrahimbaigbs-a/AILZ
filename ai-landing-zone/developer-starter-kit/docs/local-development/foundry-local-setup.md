# Foundry Local CLI - Installation and Setup Guide

**Version:** 1.0  
**Last Updated:** November 26, 2025  
**Estimated Setup Time:** 10-15 minutes  
**Difficulty Level:** ⭐ Beginner-Friendly

## Overview

**What is Foundry Local CLI?**  
Foundry Local CLI is a tool that lets you test AI agents on your own computer without needing an internet connection or Azure account. Think of it as a practice environment where you can experiment safely before deploying to the cloud.

**In Simple Terms:**  
Instead of paying for cloud resources every time you test your code, Foundry Local runs a small AI model on your computer for free. It's perfect for learning and development.

**Key Benefits:**

- 🚀 **Fast Testing** - Get instant responses without waiting for cloud connections
- 💰 **Cost Savings** - No cloud charges while you're learning and developing
- 🔒 **Privacy** - Your test data stays on your computer
- 🐛 **Easy Debugging** - Quickly fix issues without cloud deployment delays
- 🎯 **Beginner-Friendly** - Start coding without Azure setup complexity

**📚 Glossary of Terms:**

- **CLI (Command Line Interface)** - A text-based way to give commands to your computer (like typing instructions)
- **Local** - On your own computer, not in the cloud
- **Agent** - A program that uses AI to have conversations or complete tasks
- **Model** - The AI "brain" that processes requests and generates responses
- **Cloud** - Microsoft's computers (Azure) that run services over the internet

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Windows Installation](#windows-installation)
3. [macOS Installation](#macos-installation)
4. [Linux Installation](#linux-installation)
5. [Verification and Testing](#verification-and-testing)
6. [Version Compatibility Matrix](#version-compatibility-matrix)
7. [Troubleshooting](#troubleshooting)
8. [Next Steps](#next-steps)

---

## Prerequisites

Before installing Foundry Local CLI, ensure you have:

- **Operating System:**
  - Windows 10 or later (64-bit)
  - macOS 11 (Big Sur) or later
  - Linux (Ubuntu 20.04+, Debian 11+, RHEL 8+, or equivalent)
- **System Requirements:**

  - 8 GB RAM minimum (16 GB recommended for running local models)
  - 10 GB free disk space
  - Internet connection for initial download

- **Optional but Recommended:**
  - [Visual Studio Code](https://code.visualstudio.com/) 1.80 or later
  - [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) 2.50 or later
  - [Git](https://git-scm.com/downloads) 2.30 or later

---

## Windows Installation

### Method 1: Using Windows Package Manager (winget) - ⭐ Easiest Method

> **💡 What is winget?** Windows Package Manager is like an app store for developer tools. It automatically downloads and installs programs with one command.

**Step 1: Open PowerShell or Windows Terminal** ✏️

1. Press `Win + X` keys together on your keyboard
2. From the menu, select "Windows Terminal" or "PowerShell (Admin)"
3. You'll see a black or blue window with text - this is your terminal

> **✅ Success Check:** You should see a prompt like `PS C:\Users\YourName>` with a blinking cursor.

**Step 2: Install Foundry Local CLI** 📥

1. Copy this command:

   ```powershell
   winget install Microsoft.FoundryLocal
   ```

2. Paste it into your terminal (right-click to paste)
3. Press Enter
4. Wait while it downloads and installs (1-2 minutes)

> **✅ Success Check:** You should see "Successfully installed" message.
>
> **❌ Troubleshooting:** If you see "winget not found", your Windows version may be too old. Use Method 2 instead.

**Step 3: Verify Installation** ✔️

1. Type this command:

   ```powershell
   foundrylocal --version
   ```

2. Press Enter

**Expected Output:**

```
Foundry Local CLI version 1.0.0
```

> **✅ Success Check:** If you see the version number, installation is complete!
>
> **❌ Troubleshooting:** If you see "command not found", close and reopen your terminal, then try again.

### Method 2: Manual Installation via MSI Installer

**Step 1: Download the Installer**

Visit the official release page:

```
https://aka.ms/foundry-local-windows
```

**Step 2: Run the MSI Installer**

1. Double-click the downloaded `.msi` file
2. Follow the installation wizard prompts
3. Accept the license agreement
4. Choose installation directory (default: `C:\Program Files\FoundryLocal`)
5. Click "Install"

**Step 3: Add to PATH (if not automatic)**

If the installer didn't add Foundry Local to PATH:

1. Open System Properties → Environment Variables
2. Edit "Path" under System Variables
3. Add: `C:\Program Files\FoundryLocal\bin`
4. Click "OK" and restart your terminal

**Step 4: Verify Installation**

```powershell
foundrylocal --version
```

### Windows-Specific Configuration

**Enable Long Path Support (Windows 10/11):**

```powershell
# Run as Administrator
New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" `
  -Name "LongPathsEnabled" -Value 1 -PropertyType DWORD -Force
```

---

## macOS Installation

### Method 1: Using Homebrew - Recommended

**Step 1: Install Homebrew (if not already installed)**

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

**Step 2: Add Microsoft Tap**

```bash
brew tap microsoft/foundry
```

**Step 3: Install Foundry Local CLI**

```bash
brew install foundrylocal
```

**Step 4: Verify Installation**

```bash
foundrylocal --version
```

**Expected Output:**

```
Foundry Local CLI version 1.0.0
```

### Method 2: Manual Installation via PKG Installer

**Step 1: Download the Installer**

Visit the official release page:

```
https://aka.ms/foundry-local-macos
```

Download the appropriate version:

- **Intel Macs:** `foundrylocal-x86_64.pkg`
- **Apple Silicon (M1/M2/M3):** `foundrylocal-arm64.pkg`

**Step 2: Run the PKG Installer**

1. Double-click the downloaded `.pkg` file
2. Follow the installation wizard prompts
3. Enter your password when prompted (admin access required)
4. Click "Install"

**Step 3: Verify Installation**

```bash
foundrylocal --version
```

### macOS-Specific Configuration

**Allow Execution (if Gatekeeper blocks it):**

```bash
sudo xattr -r -d com.apple.quarantine /usr/local/bin/foundrylocal
```

**Grant Full Disk Access (for model storage):**

1. Open System Preferences → Security & Privacy → Privacy
2. Select "Full Disk Access"
3. Click the lock to make changes
4. Click "+" and add Terminal or VS Code

---

## Linux Installation

### Method 1: Using APT (Debian/Ubuntu) - Recommended

**Step 1: Add Microsoft Package Repository**

```bash
# Download and install Microsoft signing key
curl -sSL https://packages.microsoft.com/keys/microsoft.asc | sudo apt-key add -

# Add repository
sudo sh -c 'echo "deb [arch=amd64] https://packages.microsoft.com/repos/foundry stable main" > /etc/apt/sources.list.d/foundry.list'
```

**Step 2: Update Package Index**

```bash
sudo apt-get update
```

**Step 3: Install Foundry Local CLI**

```bash
sudo apt-get install foundrylocal
```

**Step 4: Verify Installation**

```bash
foundrylocal --version
```

### Method 2: Using YUM/DNF (RHEL/CentOS/Fedora)

**Step 1: Add Microsoft Package Repository**

```bash
# Import Microsoft signing key
sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc

# Add repository
sudo sh -c 'echo -e "[foundry]\nname=Foundry Local\nbaseurl=https://packages.microsoft.com/yumrepos/foundry\nenabled=1\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" > /etc/yum.repos.d/foundry.repo'
```

**Step 2: Install Foundry Local CLI**

```bash
# For RHEL/CentOS 8+
sudo dnf install foundrylocal

# For RHEL/CentOS 7
sudo yum install foundrylocal
```

**Step 3: Verify Installation**

```bash
foundrylocal --version
```

### Method 3: Manual Installation via Tarball

**Step 1: Download the Tarball**

```bash
# For x86_64
curl -LO https://aka.ms/foundry-local-linux-x64

# For ARM64
curl -LO https://aka.ms/foundry-local-linux-arm64
```

**Step 2: Extract and Install**

```bash
# Extract
tar -xzf foundrylocal-linux-*.tar.gz

# Move to /usr/local/bin
sudo mv foundrylocal /usr/local/bin/

# Make executable
sudo chmod +x /usr/local/bin/foundrylocal
```

**Step 3: Verify Installation**

```bash
foundrylocal --version
```

### Linux-Specific Configuration

**Set up Model Storage Directory:**

```bash
# Create directory
mkdir -p ~/.foundry/models

# Set permissions
chmod 755 ~/.foundry/models
```

---

## Verification and Testing

After installation on any platform, perform these verification steps:

### 1. Check Version

```bash
foundrylocal --version
```

**Expected Output:**

```
Foundry Local CLI version 1.0.0
```

### 2. Check Help Documentation

```bash
foundrylocal --help
```

**Expected Output:**

```
Foundry Local CLI - Run Azure AI Foundry agents locally

Usage:
  foundrylocal [command] [options]

Commands:
  init        Initialize a new agent project
  run         Run an agent locally
  test        Test an agent with sample inputs
  models      Manage local models
  config      Configure Foundry Local settings

Options:
  --version   Display version information
  --help      Display help information
```

### 3. Download a Test Model

```bash
# Download lightweight model for testing (qwen2.5-0.5b)
foundrylocal models pull qwen2.5-0.5b
```

**Expected Output:**

```
Downloading qwen2.5-0.5b...
[████████████████████████████████] 100% - 500 MB
Model qwen2.5-0.5b downloaded successfully
```

### 4. List Downloaded Models

```bash
foundrylocal models list
```

**Expected Output:**

```
Available Local Models:
- qwen2.5-0.5b (500 MB) - Last used: Never
```

### 5. Test Model Execution

```bash
# Quick test with prompt
foundrylocal test qwen2.5-0.5b --prompt "Hello, how are you?"
```

**Expected Output:**

```
Response from qwen2.5-0.5b:
Hello! I'm doing well, thank you for asking. How can I assist you today?
```

---

## Version Compatibility Matrix

| Foundry Local CLI | Python SDK                      | .NET SDK                           | Azure AI Foundry     | Supported Models                       |
| ----------------- | ------------------------------- | ---------------------------------- | -------------------- | -------------------------------------- |
| 1.0.0             | agent-framework-azure-ai 1.0.0+ | Microsoft.Agents.AI.AzureAI 1.0.0+ | November 2025 Update | qwen2.5-0.5b, phi-3-mini, llama-3.2-1b |
| 0.9.0 (beta)      | agent-framework-azure-ai 0.9.0+ | Microsoft.Agents.AI.AzureAI 0.9.0+ | October 2025 Update  | qwen2.5-0.5b, phi-3-mini               |

**Recommended Versions (as of November 2025):**

- **Foundry Local CLI:** 1.0.0+
- **Python SDK:** `pip install agent-framework-azure-ai --pre`
- **.NET SDK:** `dotnet add package Microsoft.Agents.AI.AzureAI --prerelease`
- **VS Code Extension:** Azure AI Foundry 1.5.0+

---

## Troubleshooting

### Common Issues and Solutions

#### Issue 1: "foundrylocal: command not found"

**Symptoms:** Running `foundrylocal` returns "command not found" or similar error.

**Solutions:**

**Windows:**

```powershell
# Check if installation directory is in PATH
$env:Path -split ';' | Select-String "FoundryLocal"

# If not found, add manually
[Environment]::SetEnvironmentVariable("Path", $env:Path + ";C:\Program Files\FoundryLocal\bin", "User")

# Restart terminal
```

**macOS/Linux:**

```bash
# Check if foundrylocal is in PATH
which foundrylocal

# If not found, add to shell profile
echo 'export PATH="/usr/local/bin:$PATH"' >> ~/.bashrc  # or ~/.zshrc for zsh
source ~/.bashrc
```

#### Issue 2: Model Download Fails

**Symptoms:** `foundrylocal models pull` fails with network or timeout errors.

**Solutions:**

```bash
# Check internet connection
ping packages.microsoft.com

# Retry with increased timeout
foundrylocal models pull qwen2.5-0.5b --timeout 600

# Use alternative mirror (if available)
foundrylocal config set mirror https://mirror.azure.com/foundry-models
foundrylocal models pull qwen2.5-0.5b

# Check disk space
df -h  # Linux/macOS
Get-PSDrive C  # Windows PowerShell
```

#### Issue 3: Permission Denied on macOS

**Symptoms:** macOS blocks execution with "cannot be opened because it is from an unidentified developer".

**Solutions:**

```bash
# Remove quarantine attribute
sudo xattr -r -d com.apple.quarantine /usr/local/bin/foundrylocal

# Allow in System Preferences
# Go to System Preferences → Security & Privacy → General → "Allow Anyway"
```

#### Issue 4: Model Execution is Slow

**Symptoms:** Local model responses take >30 seconds or system becomes unresponsive.

**Solutions:**

```bash
# Check system resources
foundrylocal config show

# Use smaller model
foundrylocal models pull phi-3-mini  # Smaller than qwen2.5-0.5b

# Reduce context window
foundrylocal config set max-tokens 512

# Enable GPU acceleration (if available)
foundrylocal config set use-gpu true
```

#### Issue 5: Port Already in Use

**Symptoms:** Error message "Address already in use" when starting local agent.

**Solutions:**

**Windows:**

```powershell
# Find process using port (e.g., 8000)
netstat -ano | findstr :8000

# Kill the process (replace <PID> with actual process ID)
taskkill /PID <PID> /F
```

**macOS/Linux:**

```bash
# Find process using port (e.g., 8000)
lsof -i :8000

# Kill the process (replace <PID> with actual process ID)
kill -9 <PID>

# Or use a different port
foundrylocal run --port 8080
```

#### Issue 6: "No module named 'agent_framework'" in Python

**Symptoms:** Python import errors when using Agent Framework locally.

**Solutions:**

```bash
# Ensure correct SDK is installed with --pre flag
pip install agent-framework-azure-ai --pre --upgrade

# Verify installation
pip show agent-framework-azure-ai

# Check Python version (3.11+ required)
python --version
```

#### Issue 7: .NET SDK Package Not Found

**Symptoms:** `dotnet add package` fails to find Microsoft.Agents.AI.AzureAI.

**Solutions:**

```bash
# Add NuGet source for prerelease packages
dotnet nuget add source https://api.nuget.org/v3/index.json

# Install with --prerelease flag
dotnet add package Microsoft.Agents.AI.AzureAI --prerelease

# Clear NuGet cache if issues persist
dotnet nuget locals all --clear
dotnet restore
```

### Getting Help

If issues persist after trying the solutions above:

1. **Check Official Documentation:**

   - [Foundry Local CLI Documentation](https://learn.microsoft.com/en-us/azure/ai-foundry/local-cli)
   - [Microsoft Agent Framework Docs](https://learn.microsoft.com/en-us/azure/ai-foundry/agent-framework)

2. **Community Support:**

   - [Microsoft Q&A - Azure AI Foundry](https://learn.microsoft.com/en-us/answers/topics/azure-ai-foundry.html)
   - [GitHub Discussions](https://github.com/microsoft/azure-ai-foundry/discussions)

3. **Report Issues:**
   - [Foundry Local CLI Issues](https://github.com/microsoft/foundry-local/issues)
   - Include: OS version, Foundry Local version, error messages, steps to reproduce

---

## Next Steps

Now that you have Foundry Local CLI installed, proceed to:

1. **[VS Code Integration Guide](vscode-setup.md)** - Configure your IDE for agent development
2. **[Environment Variables Setup](environment-variables.md)** - Configure Azure connections
3. **[Debugging Guide](debugging-guide.md)** - Set up local debugging workflows
4. **[Hello World Agent (Python)](../../samples/hello-world-python/README.md)** - Build your first agent
5. **[Hello World Agent (.NET)](../../samples/hello-world-dotnet/README.md)** - Build your first .NET agent

---

## Additional Resources

- **Official Documentation:**

  - [Azure AI Foundry Overview](https://learn.microsoft.com/en-us/azure/ai-foundry/)
  - [Microsoft Agent Framework](https://learn.microsoft.com/en-us/azure/ai-foundry/agent-framework)
  - [Foundry Local CLI Reference](https://learn.microsoft.com/en-us/azure/ai-foundry/local-cli-reference)

- **Model Catalog:**

  - [Available Local Models](https://learn.microsoft.com/en-us/azure/ai-foundry/local-models)
  - [Model Performance Benchmarks](https://learn.microsoft.com/en-us/azure/ai-foundry/model-benchmarks)

- **Sample Code:**
  - [Azure AI Foundry Samples Repository](https://github.com/Azure-Samples/azure-ai-foundry-samples)
  - [Agent Framework Examples](https://github.com/microsoft/agent-framework-examples)

---

**Last Updated:** November 26, 2025  
**Feedback:** Please report issues or suggestions in the [AI Landing Zone repository](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues).
