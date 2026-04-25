# Developer Starter Kit - Glossary

**Version:** 1.0  
**Last Updated:** November 26, 2025

This glossary explains technical terms used throughout the Developer Starter Kit documentation. Terms are organized by category for easy reference.

---

## 🖥️ General Computing Terms

### CLI (Command Line Interface)

A text-based way to interact with your computer or programs. Instead of clicking buttons, you type commands. Think of it as texting instructions to your computer.

**Example:** Typing `dir` (Windows) or `ls` (macOS/Linux) to list files in a folder.

### Terminal / Shell / Command Prompt

The window where you type CLI commands. On Windows it's called "PowerShell" or "Command Prompt", on macOS/Linux it's called "Terminal".

### PATH Environment Variable

A list of folders where your computer looks for programs. When you type a command, your computer checks these folders to find the program to run.

**Why it matters:** If a program isn't in your PATH, you can't run it by just typing its name.

### Package Manager

A tool that automatically downloads and installs software. Like an app store, but for developer tools.

**Examples:**

- Windows: `winget`, `chocolatey`
- macOS: `Homebrew`
- Linux: `apt`, `yum`

### MSI Installer

**MSI** = Microsoft Installer. A file type (`.msi`) used on Windows to install programs. You double-click it, and a setup wizard guides you through installation.

### Admin / Administrator / Root

A user account with permission to make system-wide changes. Think of it as "manager mode" for your computer.

**How to get admin access on Windows:** Right-click a program and select "Run as Administrator"

---

## ☁️ Cloud & Azure Terms

### Cloud

Computers owned by Microsoft (or other companies) that run services over the internet. Instead of running software on your laptop, it runs on Microsoft's powerful servers.

**Benefits:** More powerful, always available, automatically backed up.

### Azure

Microsoft's cloud platform. It's like renting space on Microsoft's computers to run your applications.

### Azure Subscription

Your billing account for Azure. Like a credit card account - you need one to use Azure services. Organizations often have multiple subscriptions for different teams or projects.

### Resource Group

A folder in Azure that contains related resources. For example, all the parts of one project might go in one resource group.

**Think of it as:** A labeled box where you keep all the pieces of a project together.

### Azure Region

The physical location where Azure data centers are located. Examples: "East US", "West Europe", "Australia East".

**Why it matters:** Choose a region close to your users for faster performance.

### Endpoint

The web address (URL) where a service can be accessed.

**Example:** `https://myaiservice.openai.azure.com/`

### API Key / Access Key

A secret password that proves your code has permission to use a service. Like a key to unlock a door, but for cloud services.

**Security Rule:** Never put API keys directly in your code or commit them to Git!

### Connection String

A specially formatted text that contains all the information needed to connect to a service (address, username, password, database name, etc.).

**Example:** `Server=myserver;Database=mydb;User=admin;Password=secret123`

### Service Principal

A non-human identity for automated scripts. Think of it as creating a "robot user" that applications can use to log in automatically (instead of requiring a real person to type their password).

### Managed Identity

Similar to Service Principal, but managed by Azure automatically. Your code can authenticate without storing any passwords.

**Best practice:** Use Managed Identities instead of API keys whenever possible.

---

## 🤖 AI & Agent Terms

### AI Agent

A program that uses artificial intelligence to have conversations, make decisions, or complete tasks. More advanced than a simple chatbot because it can use tools and reason about complex requests.

**Examples:** Customer service bots, coding assistants, personal schedulers.

### Model

The AI "brain" that processes text and generates responses. Different models have different capabilities and costs.

**Examples:**

- GPT-4o: Advanced model for complex reasoning
- qwen2.5-0.5b: Small model for local testing

### Azure AI Foundry

Microsoft's platform for building AI applications. It provides pre-built AI models, tools for training custom models, and deployment infrastructure.

**Think of it as:** A complete workshop with all the tools you need to build AI applications.

### Foundry Local CLI

A tool that lets you test AI agents on your own computer using small models, without needing an internet connection or Azure account.

**Benefits:** Free, fast, private testing before deploying to the cloud.

### Tool / Function Calling

The ability for an AI agent to perform actions beyond just chatting. For example, checking weather, searching databases, or sending emails.

**How it works:** The agent decides when to use a tool, calls it with the right parameters, and incorporates the results into its response.

### Prompt

The text input you give to an AI model. Can be a question, instruction, or conversation context.

**Example Prompts:**

- "What's the weather in Seattle?"
- "Calculate 15 \* 23"
- "Write a Python function to sort a list"

### Token

The basic unit of text that AI models process. Roughly 1 token = 4 characters, or about 0.75 words.

**Why it matters:** Models have token limits (e.g., 8,000 tokens) and pricing is per token.

### Embedding

A way of converting text into numbers that capture meaning. Similar words have similar embeddings.

**Use case:** Search, recommendations, similarity detection.

---

## 💻 Development Terms

### IDE (Integrated Development Environment)

A program designed for writing code. It has features like syntax highlighting, debugging, and auto-completion.

**Examples:** Visual Studio Code, Visual Studio, PyCharm

### VS Code / Visual Studio Code

A free, lightweight code editor made by Microsoft. Very popular for Python, JavaScript, and Azure development.

**Not to be confused with:** Visual Studio (a larger IDE for Windows/C# development)

### Extension

A plugin that adds new features to VS Code. Like apps on your phone, but for your code editor.

**Examples:** Python extension adds Python support, Azure extension adds Azure tools.

### IntelliSense

Smart autocomplete in VS Code. As you type, it suggests code completions based on context.

**Think of it as:** Predictive text for code, like on your phone keyboard.

### Linting / Linter

Automatic checking of code for common mistakes, style issues, and potential bugs. Like spell-check and grammar-check, but for code.

**Examples:**

- Python: `pylint`, `flake8`
- TypeScript: `eslint`

### Debugging

The process of finding and fixing errors (bugs) in code.

### Debugger

A tool that lets you pause code execution, inspect variables, and step through code line-by-line.

### Breakpoint

A marker you place in your code that tells the debugger "pause here". When the code reaches that line, execution stops and you can inspect what's happening.

**How to set:** Click to the left of a line number in VS Code.

### Call Stack

Shows the sequence of function calls that led to the current point in code. Think of it as breadcrumbs showing how you got here.

### Environment Variable

A setting stored outside your code, like a configuration file. Used for passwords, API keys, and settings that change between environments (local/test/production).

### .env File

A text file that stores environment variables. Each line is `NAME=value`.

**Example:**

```
API_KEY=abc123
DATABASE_URL=postgresql://localhost/mydb
```

### Virtual Environment

An isolated space for a Python project's dependencies. Prevents different projects from conflicting with each other.

**Why it matters:** Project A might need Django 3.0, Project B needs Django 4.0. Virtual environments let both exist on the same computer.

**Commands:**

- Create: `python -m venv .venv`
- Activate: `.venv\Scripts\activate` (Windows) or `source .venv/bin/activate` (macOS/Linux)

---

## 🐍 Python Terms

### Python

A popular programming language known for being easy to learn. Widely used for AI, data science, and web development.

### pip

Python's package manager. Used to install libraries (packages) that your code needs.

**Command:** `pip install package-name`

### requirements.txt

A file that lists all the Python packages your project needs. Allows others to install the same packages with one command.

**Usage:** `pip install -r requirements.txt`

### pytest

A popular Python testing framework. Helps you write and run tests to verify your code works.

---

## 🔷 .NET / C# Terms

### .NET

Microsoft's programming framework. Supports multiple languages (C#, F#, VB.NET) and platforms (Windows, macOS, Linux).

### C# (C-Sharp)

A programming language developed by Microsoft. Popular for Windows applications, games (Unity), and Azure services.

### NuGet

The package manager for .NET, like pip for Python.

### dotnet CLI

Command-line tool for creating, building, and running .NET projects.

---

## 🔐 Security Terms

### Authentication

Proving who you are (logging in with username/password).

### Authorization

Determining what you're allowed to do after logging in (permissions).

### RBAC (Role-Based Access Control)

A system where permissions are assigned to roles, and users are assigned to roles.

**Example:**

- Role: "Developer" → Permissions: Read code, Write code
- Role: "Admin" → Permissions: Read code, Write code, Delete resources

### Credential

Any secret information used to prove identity: passwords, API keys, certificates, tokens.

### Encryption

Converting data into a secret code to prevent unauthorized access.

**Example:** When you see `https://` in a URL, your connection is encrypted.

---

## 📊 Monitoring Terms

### Telemetry

Automatic collection of data about how your application is performing (errors, response times, usage patterns).

### Application Insights

Azure's service for collecting and analyzing telemetry from your applications.

### Logging

Recording information about what your application is doing. Helps diagnose problems and understand behavior.

**Log Levels:**

- DEBUG: Detailed information for diagnosing issues
- INFO: General informational messages
- WARNING: Something unexpected, but not critical
- ERROR: Something failed, needs attention

### Tracing

Following the path a request takes through your application. Useful for understanding complex workflows and finding bottlenecks.

---

## 📦 Version Control Terms

### Git

A system for tracking changes to code over time. Like "track changes" in Microsoft Word, but much more powerful.

### GitHub

A website that hosts Git repositories online. Allows collaboration and backups.

### Repository (Repo)

A folder tracked by Git, containing all your code and its history.

### Commit

Saving a snapshot of your code changes to Git history.

**Command:** `git commit -m "Description of changes"`

### .gitignore

A file that tells Git which files to ignore (don't track). Used for secrets, build outputs, and temporary files.

**Example content:**

```
.env
*.log
node_modules/
```

---

## 🚀 Deployment Terms

### Deployment

The process of making your application available for use. Moving code from your computer to a server where users can access it.

### CI/CD (Continuous Integration / Continuous Deployment)

Automated processes that test and deploy your code every time you make changes.

**Benefits:** Catch bugs early, deploy faster, reduce manual work.

### GitHub Actions

GitHub's built-in CI/CD system. Runs workflows automatically when you push code.

---

## 🔧 Infrastructure Terms

### Infrastructure as Code (IaC)

Defining your cloud resources (servers, databases, networks) using code files instead of clicking through web portals.

**Benefits:** Repeatable, version controlled, automated.

### Bicep

Microsoft's language for defining Azure resources as code. Simpler than ARM templates.

### Terraform

A popular Infrastructure as Code tool that works with many cloud providers (not just Azure).

### Resource

Anything you create in Azure: virtual machines, databases, storage accounts, AI services, etc.

### SKU (Stock Keeping Unit)

The specific tier/size of an Azure resource. Determines performance and cost.

**Example:** Azure App Service SKU options: F1 (free), B1 (basic), P1V2 (premium)

---

## 📁 File Types

### .md (Markdown)

A simple text format for creating formatted documents. This file is written in Markdown!

**Common syntax:**

- `# Heading`
- `**bold**`
- `- list item`
- `` `code` ``

### .json

JavaScript Object Notation. A format for storing structured data (like a configuration file).

**Example:**

```json
{
  "name": "My App",
  "version": "1.0.0",
  "debug": true
}
```

### .yaml / .yml

Another format for configuration files. Simpler than JSON, uses indentation.

**Example:**

```yaml
name: My App
version: 1.0.0
debug: true
```

### .env

File storing environment variables (see Environment Variable above).

### .bicep

File defining Azure resources as code using Bicep language.

---

## 🎓 Learning Resources

Want to learn more about these terms?

- **Microsoft Learn:** https://learn.microsoft.com (Free courses and documentation)
- **VS Code Docs:** https://code.visualstudio.com/docs
- **Python Docs:** https://docs.python.org/3/tutorial/
- **Git Handbook:** https://guides.github.com/introduction/git-handbook/
- **Azure Docs:** https://docs.microsoft.com/azure/

---

## 🆘 Still Confused?

If you encounter a term not in this glossary:

1. **Search Microsoft Learn:** Most Azure terms are explained there
2. **Ask in comments:** If you're following a guide, ask in the PR/issue comments
3. **Community forums:** Stack Overflow, Reddit r/azure, Microsoft Q&A

**Remember:** Everyone starts as a beginner. Don't be afraid to ask questions!
