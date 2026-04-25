<!--=========================README TEMPLATE INSTRUCTIONS=============================
======================================================================================

- THIS README TEMPLATE LARGELY CONSISTS OF COMMENTED OUT TEXT. THIS UNRENDERED TEXT IS MEANT TO BE LEFT IN AS A GUIDE 
  THROUGHOUT THE REPOSITORY'S LIFE WHILE END USERS ONLY SEE THE RENDERED PAGE CONTENT. 
- Any italicized text rendered in the initial template is intended to be replaced IMMEDIATELY upon repository creation.

- This template is default but not mandatory. It was designed to compensate for typical gaps in Microsoft READMEs 
  that slow the pace of work. You may delete it if you have a fully populated README to replace it with.

- Most README sections below are commented out as they are not known early in a repository's life. Others are commented 
  out as they do not apply to every repository. If a section will be appropriate later but not known now, consider 
  leaving it in commented out and adding an issue as a reminder.
- There are additional optional README sections in the external instruction link below. These include; "citation",  
  "built with", "acknowledgments", "folder structure", etc.
- You can easily find the places to add content that will be rendered to the end user by searching 
within the file for "TODO".



- ADDITIONAL EXTERNAL TEMPLATE INSTRUCTIONS:
  -  https://aka.ms/StartRight/README-Template/Instructions

======================================================================================
====================================================================================-->


<!---------------------[  Description  ]------------------<recommended> section below------------------>

# AI First Migrate Platform

> ## ⚠️ Disclaimer
>
> **Important Notice:** The code in this repository is provided **AS-IS** without warranties or guarantees of any kind. This release is considered a **private preview** and may contain incomplete implementations, experimental features, or configurations that require customization before production use.
>
> **Before deploying:**
> - 🔍 Thoroughly review all code, infrastructure templates, and configurations
> - ✏️ Customize for your unique business requirements and technical environment
> - 🧪 Test extensively in non-production environments first
>
> **Found an issue?** We welcome your feedback! Please [submit an Issue](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues) to report bugs, suggest improvements, or ask questions. Your contributions help us enhance this solution for the broader community.

---

<!-- 
INSTRUCTIONS:
- Write description paragraph(s) that can stand alone. Remember 1st paragraph may be consumed by aggregators to improve 
  search experience.
- You description should allow any reader to figure out:
    1. What it does?
    2. Why was it was created?
    3. Who created?
    4. What is it's maturity?
    5. What is the larger context?
- Write for a reasonable person with zero context regarding your product, org, and team. The person may be evaluating if 
this is something they can use.

How to Evaluate & Examples: 
  - https://aka.ms/StartRight/README-Template/Instructions#description
-->

**Unified Platform for the AI Migrate ecosystem of Agents**

This repository provides a comprehensive, enterprise-ready foundation for deploying generative AI workloads on Azure. It consists of two main components:

| Component | Description | Quick Links |
|-----------|-------------|-------------|
| **AI Landing Zone** | Enterprise-grade Azure infrastructure for AI workloads with Azure AI Foundry, private networking, and security best practices | [Overview](#ai-landing-zone) • [Bicep Docs](ai-landing-zone/bicep/README.md) • [Terraform Docs](ai-landing-zone/terraform/README.md) |
| **Developer Starter Kit** | Ready-to-use samples, tutorials, and templates for building AI agents with Microsoft Agent Framework | [Overview](#developer-onboarding-starter-kit) • [Full Guide](ai-landing-zone/developer-starter-kit/README.md) |

---

## AI Landing Zone

The **AI Landing Zone** is a modular, secure Azure infrastructure built on **Azure Verified Modules (AVM)** that provisions everything needed for enterprise AI development. Available in both **Bicep** and **Terraform** with 100% feature parity.

### Key Capabilities

| Category | Features |
|----------|----------|
| **🤖 AI Services** | Azure AI Foundry (Hub + Projects), Azure OpenAI (GPT-4o, GPT-5 series, o-series reasoning models), AI Search (semantic + vector + hybrid), Embedding Models (text-embedding-3-large), Bot Service (Teams, M365 Copilot channels) |
| **🔒 Security & Compliance** | Private endpoints (all services), Managed identities (zero shared keys), Key Vault (RBAC-enabled), Microsoft Defender for Cloud, Azure Policy. **Compliance:** CIS Microsoft Azure Foundations Benchmark 2.0.0, Microsoft Cloud Security Benchmark (MCSB), Microsoft Secure Future Initiative (SFI), MITRE ATLAS, OWASP GenAI, NIST AI RMF |
| **📊 Data Services** | Cosmos DB (serverless/provisioned, autoscale), Storage Account (Data Lake Gen2, hierarchical namespace), App Configuration (centralized config management) |
| **🌐 Networking** | Hub-spoke VNet topology, Private DNS zones (auto-created or linked), NAT Gateway, Azure Bastion, Network Security Groups, Windows 365 subnet support, Power Platform subnet support |
| **📈 Monitoring & Observability** | Application Insights (dual instance: frontend + backend), Log Analytics workspace, Azure Monitor, Diagnostic settings (all resources), OpenTelemetry support |
| **⚙️ Compute** | Container Apps (GenAI apps), Logic Apps Standard (integration workflows), Virtual Machine Scale Sets (JumpBox for secure access, Build agents for CI/CD), Microsoft Fabric Capacity (data ingestion) |
| **🏢 Enterprise Features** | CAF naming conventions, Configurable tagging strategy, Deployment toggles (enable/disable any component), Phased deployment support, GitHub Actions automation (Bicep + Terraform) |

### Architecture Overview

The landing zone delivers a full AI platform built around **Azure AI Foundry** with the Agent service, AI Search, Cosmos DB, Storage, and Key Vault operating securely. Container Apps enable custom GenAI applications, while Logic Apps provide integration workflows.

**Deployment Flexibility:** Choose to deploy everything or only specific components using deployment toggles. Supports both greenfield deployments and integration with existing platform landing zones.

### 🚀 Recommended: Phased Deployment

> **For most scenarios, we recommend using the [Phased Deployment Guide](ai-landing-zone/docs/PHASED_DEPLOYMENT_USER_GUIDE.md)** to deploy the AI Landing Zone in 6 sequential phases. This approach:
> - ✅ Avoids Azure template size limits (174 MB ARM JSON)
> - ✅ Enables incremental deployment (add services as needed)
> - ✅ Provides better cost control (deploy only what you need)
> - ✅ Reduces deployment risk (smaller deployments are easier to troubleshoot)

| Phase | Services | Time | Monthly Cost |
|-------|----------|------|--------------|
| **Phase 1** (Required) | VNet, AI Search, Storage, Key Vault, Log Analytics, App Insights, Defender | 25-35 min | ~$75-150 |
| **Phase 2** (Recommended) | AI Foundry (gpt-4.1, embeddings), Cosmos DB, Container Apps, Container Registry | 35-45 min | +$150-300 |
| **Phase 3** | JumpBox VMSS, Build VM VMSS, Azure Bastion, Update Manager | 25-35 min | +$200-400 |
| **Phase 4** | Azure Firewall (Premium), Firewall Policy, Route Tables | 20-30 min | +$300-500 |
| **Phase 5** | Application Gateway v2, WAF Policy (OWASP 3.2) | 25-35 min | +$150-300 |
| **Phase 6** | API Management, Bot Service, Logic Apps | 15-25 min | Varies |

**[📖 View Full Phased Deployment Guide →](ai-landing-zone/docs/PHASED_DEPLOYMENT_USER_GUIDE.md)**

### Documentation

| Guide | Description |
|-------|-------------|
| [**⭐ Phased Deployment Guide**](ai-landing-zone/docs/PHASED_DEPLOYMENT_USER_GUIDE.md) | **Recommended** - Deploy in 6 phases for production environments |
| [How to Deploy (Bicep)](ai-landing-zone/bicep/docs/how_to_use.md) | Single deployment Bicep instructions |
| [How to Deploy (Terraform)](ai-landing-zone/terraform/README.md) | Single deployment Terraform instructions |
| [Parameter Reference](ai-landing-zone/bicep/docs/parameters.md) | Complete list of configuration parameters |
| [Cost Optimization](ai-landing-zone/docs/Cost-Optimization.md) | Cost management and optimization strategies |
| [Security Guide](ai-landing-zone/docs/Security.md) | Security best practices and compliance |
| [Networking Guide](ai-landing-zone/docs/Networking.md) | Network architecture and private endpoints |

### Power Platform Deployment

For **Copilot Studio Agents** requiring private endpoint connectivity, the AI Landing Zone includes a **separate Power Platform infrastructure deployment** with dedicated virtual networks.

| Feature | Description |
|---------|-------------|
| **Isolated Networks** | Completely independent VNets (10.210.0.0/16 + 10.211.0.0/16) |
| **Paired Regions** | Primary (westus) + Secondary (eastus) for high availability |
| **Network Injection** | Enterprise Policy enforcement for Power Platform environments |
| **NAT Gateways** | Zone-redundant outbound internet connectivity |

**Deployment Options:**

| IaC | Workflow | Documentation |
|-----|----------|---------------|
| Bicep | `deploy-powerplatform-bicep.yml` | [Power Platform Bicep Guide](ai-landing-zone/bicep/power-platform-README.md) |
| Terraform | `deploy-powerplatform-terraform.yml` | [Power Platform Terraform Guide](ai-landing-zone/power-platform/README.md) |

**Additional Resources:**
- [Power Platform Configuration](ai-landing-zone/docs/POWER_PLATFORM_CONFIGURATION.md)
- [Power Platform Workflow Guide](ai-landing-zone/docs/POWER_PLATFORM_WORKFLOW_GUIDE.md)

---

## Developer Onboarding Starter Kit

The **Azure AI Foundry Developer Onboarding Starter Kit** provides everything developers need to build, test, and deploy AI agents quickly.

### What's Included

| Component | Description |
|-----------|-------------|
| **🚀 Sample Agents** | Hello World (Python/.NET), Multi-Agent Orchestration, File Upload, Multi-Modal |
| **📖 Tutorials** | Step-by-step guides from beginner to production-ready patterns |
| **🏗️ Infrastructure** | Bicep/Terraform templates for project-specific resources |
| **🔧 MCP Servers** | Pre-built integrations (Azure Pricing, GitHub, Azure DevOps, Learn Docs) |
| **🛡️ Security** | Red teaming, compliance frameworks, Key Vault integration |

### Quick Start

```bash
# Clone and navigate to starter kit
cd ai-landing-zone/developer-starter-kit/samples/hello-world-python

# Install Microsoft Agent Framework
pip install agent-framework-azure-ai --pre

# Configure and run
cp .env.example .env  # Edit with your Azure AI Foundry credentials
python hello_world_agent.py
```

### Documentation

| Guide | Description |
|-------|-------------|
| [Full Starter Kit README](ai-landing-zone/developer-starter-kit/README.md) | Complete getting started guide |
| [Local Development Setup](ai-landing-zone/developer-starter-kit/docs/local-development/) | VS Code, debugging, environment setup |
| [Microsoft Agent Framework](ai-landing-zone/developer-starter-kit/docs/microsoft-agent-framework/) | Function calling, orchestration, evaluation |
| [MCP Server Reference](ai-landing-zone/developer-starter-kit/docs/MCP_SERVERS_REFERENCE.md) | Available MCP integrations and configuration |
| [Troubleshooting](ai-landing-zone/developer-starter-kit/docs/TROUBLESHOOTING.md) | Common issues and solutions |
| [Security & Red Teaming](ai-landing-zone/developer-starter-kit/docs/SECURITY_RED_TEAMING.md) | Security testing and compliance |

### Learning Paths

| Path | Audience | Topics |
|------|----------|--------|
| **Beginner** | New to AI agents | Hello World sample, basic function calling, local testing |
| **Intermediate** | Familiar with AI | Multi-agent patterns, MCP integration, Application Insights |
| **Advanced** | Production deployment | Security hardening, cost optimization, custom evaluators |

---

## Repository Structure

```
ai-first-migrate-ailz/
├── ai-landing-zone/
│   ├── bicep/           # Bicep infrastructure templates
│   ├── terraform/       # Terraform infrastructure templates
│   ├── developer-starter-kit/
│   │   ├── samples/     # Ready-to-run agent samples
│   │   ├── docs/        # Developer documentation
│   │   ├── mcp-servers/ # MCP server implementations
│   │   └── templates/   # Configuration templates
│   ├── docs/            # Architecture and operations docs
│   └── scripts/         # Deployment and utility scripts
└── README.md            # This file
```

-----------------------------------------------------------------
<!-----------------------[  License  ]----------------------<optional> section below--------------------->

<!-- 
## License 
--> 

<!-- 
INSTRUCTIONS:
- Licensing is mostly irrelevant within the company for purely internal code. Use this section to prevent potential 
  confusion around:
  - Open source in internal code repository.
  - Multiple licensed code in same repository. 
  - Internal fork of public open source code.

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#license
-->

<!---- [TODO]  CONTENT GOES BELOW ------->

<!------====-- CONTENT GOES ABOVE ------->



<!-----------------------[  Getting Started  ]--------------<recommended> section below------------------>
## Getting Started

<!-- 
INSTRUCTIONS:
  - Write instructions such that any new user can get the project up & running on their machine.
  - This section has subsections described further down of "Prerequisites", "Installing", and "Deployment". 

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#getting-started
-->

<!---- [TODO]  CONTENT GOES BELOW ------->

### Choose Your Path

| Goal | Recommended Approach | Documentation |
|------|----------------------|---------------|
| **Deploy AI infrastructure** | ⭐ **Bicep Phased Deployment** (GitHub Actions) | [Phased Deployment Guide](ai-landing-zone/docs/PHASED_DEPLOYMENT_USER_GUIDE.md) |
| **Build AI agents** | **Developer Starter Kit** + Project Workflow | [Starter Kit README](ai-landing-zone/developer-starter-kit/README.md) |
| **Both (recommended)** | Deploy Phase 1-2 first → Use Project Workflow for agents | See [Step-by-Step Guide](#step-by-step-guide-recommended) below |

### Step-by-Step Guide (Recommended)

**Step 1: Deploy AI Landing Zone Infrastructure**

Use the **Bicep Phased Deployment** GitHub Actions workflow to deploy the required Azure infrastructure:

1. Navigate to **Actions** → **▶️ Deploy AI Landing Zone Bicep (Phased)**
2. Configure the deployment:
   - **Environment**: Select your GitHub environment (Integration, staging, prod)
   - **Location**: Choose your Azure region (e.g., `eastus2`)
   - **Phase 1** (Core): ✅ Enable (VNet, AI Search, Storage, Key Vault, Monitoring)
   - **Phase 2** (AI/Data): ✅ Enable (AI Foundry, Cosmos DB, Container Apps)
3. Click **Run workflow**

| Phase | What Gets Deployed | Time | Monthly Cost |
|-------|-------------------|------|--------------|
| **Phase 1** | VNet, AI Search, Storage, Key Vault, Log Analytics, App Insights, Defender | 25-35 min | ~$75-150 |
| **Phase 2** | AI Foundry (gpt-4.1, embeddings), Cosmos DB, Container Apps, Container Registry | 35-45 min | +$150-300 |

**Step 2: Deploy Your First AI Agent Project**

Use the **Deploy New Agent Project** GitHub Actions workflow to scaffold and deploy an agent:

1. Navigate to **Actions** → **Deploy New Agent Project (Bicep)**
2. Configure the deployment:
   - **Project Path**: `samples/hello-world-python` (or your custom agent path)
   - **Security Group Object ID**: Your Entra ID group GUID (for RBAC)
   - **Deployment Mode**: `scaffold-python` (generate new project) or `deploy-existing` (use existing code)
   - **LLM Model**: `gpt-4.1` (or your preferred model)
   - **MCP Servers**: `azure-pricing,github,azure-devops,microsoft-learn-docs` (optional integrations)
3. Click **Run workflow**

The workflow will:
- ✅ Create a dedicated resource group for your agent project
- ✅ Provision Azure Storage Account and Cosmos DB container
- ✅ Connect to existing AI Foundry and deploy your selected LLM model
- ✅ Configure Application Insights telemetry
- ✅ Set up RBAC for your security group
- ✅ Deploy selected MCP servers to Container Apps (optional)

### GitHub Actions Workflows Reference

| Workflow | Purpose | Documentation |
|----------|---------|---------------|
| **▶️ Deploy AI Landing Zone Bicep (Phased)** | Deploy AI infrastructure in phases | [Phased Guide](ai-landing-zone/docs/PHASED_DEPLOYMENT_USER_GUIDE.md) |
| **Deploy New Agent Project (Bicep)** | Scaffold and deploy AI agent projects | [Starter Kit](ai-landing-zone/developer-starter-kit/README.md) |
| **Deploy New Agent Project (Terraform)** | Terraform variant for agent projects | [Terraform Docs](ai-landing-zone/terraform/README.md) |
| **Deploy Power Platform (Bicep/Terraform)** | Copilot Studio private endpoint networks | [Power Platform Guide](ai-landing-zone/docs/POWER_PLATFORM_WORKFLOW_GUIDE.md) |

<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[ Prerequisites  ]-----------------<optional> section below--------------------->
### Prerequisites

<!--------------------------------------------------------
INSTRUCTIONS:
- Describe what things a new user needs to install in order to install and use the repository. 

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#prerequisites
---------------------------------------------------------->

<!---- [TODO]  CONTENT GOES BELOW ------->

**For GitHub Actions Deployment (Recommended):**
- Azure subscription with Contributor access
- GitHub repository with configured Environment (Azure OIDC federation)
- Microsoft Entra ID Security Group for RBAC assignments

**For Local CLI Deployment:**
- Azure CLI (`az`) or Azure Developer CLI (`azd`)
- Bicep CLI or Terraform CLI  
- Git for cloning the repository

**For Developer Starter Kit:**
- Python 3.10+ or .NET 8.0+
- Azure AI Foundry endpoint and credentials (created by Phase 2 deployment)
- (Optional) Visual Studio Code with Azure AI Foundry extension

<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Installing  ]-------------------<optional> section below------------------>
### Installing

<!--
INSTRUCTIONS:
- A step by step series of examples that tell you how to get a development environment and your code running. 
- Best practice is to include examples that can be copy and pasted directly from the README into a terminal.

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#installing

<!---- [TODO]  CONTENT GOES BELOW ------->

**Option 1: GitHub Actions (Recommended)**

No local installation required! Use the GitHub Actions workflows directly from the repository's **Actions** tab.

**Option 2: Local Development & Testing**

For local agent development and testing (after infrastructure is deployed via GitHub Actions):

```bash
# Clone the repository
git clone https://github.com/mcaps-microsoft/ai-first-migrate-ailz.git
cd ai-first-migrate-ailz

# Navigate to developer starter kit
cd ai-landing-zone/developer-starter-kit/samples/hello-world-python

# Install Agent Framework and dependencies
pip install agent-framework-azure-ai --pre

# Configure environment
cp .env.example .env  # Edit with your Azure AI Foundry credentials

# Run your agent
python hello_world_agent.py
```

> **💡 Note**: The recommended phased deployment approach requires the GitHub Actions workflow ([deploy-ailz-bicep-phased.yml](.github/workflows/deploy-ailz-bicep-phased.yml)). For advanced users who need CLI-based deployment, see the [Bicep deployment guide](ai-landing-zone/bicep/docs/how_to_use.md) for `azd`-based deployment options.

<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Tests  ]------------------------<optional> section below--------------------->
<!-- 
## Tests
 -->

<!--
INSTRUCTIONS:
- Explain how to run the tests for this project. You may want to link here from Deployment (CI/CD) or Contributing sections.

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#tests
-->

<!---- [TODO]  CONTENT GOES BELOW ------->
<!--

*Explain what these tests test and why* 

```
Give an example
``` 

-->
<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Deployment (CI/CD)  ]-----------<optional> section below--------------------->
### Deployment (CI/CD)

<!-- 
INSTRUCTIONS:
- Describe how to deploy if applicable. Deployment includes website deployment, packages, or artifacts.
- Avoid potential new contributor frustrations by making it easy to know about all compliance and continuous integration 
    that will be run before pull request approval.
- NOTE: Setting up an Azure DevOps pipeline gets you all 1ES compliance and build tooling such as component governance. 
  - More info: https://aka.ms/StartRight/README-Template/integrate-ado

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#deployment-and-continuous-integration
-->

<!---- [TODO]  CONTENT GOES BELOW ------->
This repository includes production-ready GitHub Actions workflows for automated deployment:

| Workflow | Description | Triggers |
|----------|-------------|----------|
| **Deploy AI Landing Zone Bicep (Phased)** | Enterprise infrastructure deployment in 6 phases | `workflow_dispatch` |
| **Deploy New Agent Project (Bicep)** | Scaffold and deploy AI agent projects with MCP servers | `workflow_dispatch` |
| **Deploy New Agent Project (Terraform)** | Terraform variant for agent project deployment | `workflow_dispatch` |
| **Deploy Power Platform (Bicep/Terraform)** | Dedicated VNets for Copilot Studio private endpoints | `workflow_dispatch` |
| **Security Baseline Assessment** | Automated security scanning with Checkov and secret detection | Per-deployment |

All workflows include:
- ✅ Azure OIDC federation (no stored credentials)
- ✅ Pre-deployment validation (resource/SKU availability)
- ✅ Security scanning (Checkov, secret detection)
- ✅ Cost estimation before deployment
- ✅ Retry logic for transient Azure API failures
<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Versioning and Changelog  ]-----<optional> section below--------------------->

<!-- ### Versioning and Changelog -->

<!-- 
INSTRUCTIONS:
- If there is any information on a changelog, history, versioning style, roadmap or any related content tied to the 
  history and/or future of your project, this is a section for it.

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#versioning-and-changelog
-->

<!---- [TODO]  CONTENT GOES BELOW ------->
<!-- We use [SemVer](https://aka.ms/StartRight/README-Template/semver) for versioning. -->
<!------====-- CONTENT GOES ABOVE ------->


-----------------------------------------------

<!-----------------------[  Access  ]-----------------------<recommended> section below------------------>
## Access

<!-- 
INSTRUCTIONS:
- Please use this section to reduce the all-too-common friction & pain of getting read access and role-based permissions 
  to repos inside Microsoft. Please cover (a) Gaining a role with read, write, other permissions. (b) sharing a link to 
  this repository such that people who are not members of the organization can access it.
- If the repository is set to internalVisibility, you may also want to refer to the "Sharing a Link to this Repository" sub-section 
of the [README-Template instructions](https://aka.ms/StartRight/README-Template/Instructions#sharing-a-link-to-this-repository) so new GitHub EMU users know to get 1ES-Enterprise-Visibility MyAccess group access and therefore will have read rights to any repo set to internalVisibility.

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#how-to-share-an-accessible-link-to-this-repository
-->


<!---- [TODO]  CONTENT GOES BELOW ------->

<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Contributing  ]-----------------<recommended> section below------------------>
## Contributing

<!--
INSTRUCTIONS: 
- Establish expectations and processes for existing & new developers to contribute to the repository.
  - Describe whether first step should be email, teams message, issue, or direct to pull request.
  - Express whether fork or branch preferred.
- CONTRIBUTING content Location:
  - You can tell users how to contribute in the README directly or link to a separate CONTRIBUTING.md file.
  - The README sections "Contacts" and "Reuse Expectations" can be seen as subsections to CONTRIBUTING.
  
How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#contributing
-->

<!---- [TODO]  CONTENT GOES BELOW ------->
_This repository prefers outside contributors start forks rather than branches. For pull requests more complicated 
than typos, it is often best to submit an issue first._

If you are a new potential collaborator who finds reaching out or contributing to another project awkward, you may find 
it useful to read these [tips & tricks](https://aka.ms/StartRight/README-Template/innerSource/2021_02_TipsAndTricksForCollaboration) 
on InnerSource Communication.
<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Contacts  ]---------------------<recommended> section below------------------>
<!-- 
#### Contacts  
-->
<!--
INSTRUCTIONS: 
- To lower friction for new users and contributors, provide a preferred contact(s) and method (email, TEAMS, issue, etc.)

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#contacts
-->

<!---- [TODO]  CONTENT GOES BELOW ------->

<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Support & Reuse Expectations  ]-----<recommended> section below-------------->
 
### Support & Reuse Expectations

 
<!-- 
INSTRUCTIONS:
- To avoid misalignments use this section to set expectations in regards to current and future state of:
  - The level of support the owning team provides new users/contributors and 
  - The owning team's expectations in terms of incoming InnerSource requests and contributions.

How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#support-and-reuse-expectations
-->

<!---- [TODO]  CONTENT GOES BELOW ------->

_The creators of this repository **DO NOT EXPECT REUSE**._

If you do use it, please let us know via an email or 
leave a note in an issue, so we can best understand the value of this repository.
<!------====-- CONTENT GOES ABOVE ------->


<!-----------------------[  Limitations  ]----------------------<optional> section below----------------->

<!-- 
### Limitations 
--> 

<!-- 
INSTRUCTIONS:
- Use this section to make readers aware of any complications or limitations that they need to be made aware of.
  - State:
    - Export restrictions
    - If telemetry is collected
    - Dependencies with non-typical license requirements or limitations that need to not be missed. 
    - trademark limitations
 
How to Evaluate & Examples:
  - https://aka.ms/StartRight/README-Template/Instructions#limitations
-->

<!---- [TODO]  CONTENT GOES BELOW ------->

<!------====-- CONTENT GOES ABOVE ------->

--------------------------------------------


<!-----------------------[  Links to Platform Policies  ]-------<recommended> section below-------------->
## How to Accomplish Common User Actions
<!-- 
INSTRUCTIONS: 
- This section links to information useful to any user of this repository new to internal GitHub policies & workflows.
-->

 If you have trouble doing something related to this repository, please keep in mind that the following actions require 
 using [GitHub inside Microsoft (GiM) tooling](https://aka.ms/gim/docs) and not the normal GitHub visible user interface!
- [Switching between EMU GitHub and normal GitHub without logging out and back in constantly](https://aka.ms/StartRight/README-Template/maintainingMultipleAccount)
- [Creating a repository](https://aka.ms/StartRight)
- [Changing repository visibility](https://aka.ms/StartRight/README-Template/policies/jit) 
- [Gaining repository permissions, access, and roles](https://aka.ms/StartRight/README-TEmplates/gim/policies/access)
- [Enabling easy access to your low sensitivity and widely applicable repository by setting it to Internal Visibility and having any FTE who wants to see it join the 1ES Enterprise Visibility MyAccess Group](https://aka.ms/StartRight/README-Template/gim/innersource-access)
- [Migrating repositories](https://aka.ms/StartRight/README-Template/troubleshoot/migration)
- [Setting branch protection](https://aka.ms/StartRight/README-Template/gim/policies/branch-protection)
- [Setting up GitHubActions](https://aka.ms/StartRight/README-Template/policies/actions)
- [and other actions](https://aka.ms/StartRight/README-Template/gim/policies)

This README started as a template provided as part of the 
[StartRight](https://aka.ms/gim/docs/startright) tool that is used to create new repositories safely. Feedback on the
[README template](https://aka.ms/StartRight/README-Template) used in this repository is requested as an issue. 

<!-- version: 2023-04-07 [Do not delete this line, it is used for analytics that drive template improvements] -->
