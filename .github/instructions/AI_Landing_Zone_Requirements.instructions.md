---
applyTo: "**"
description: "Requirements to implement for the AI Landing Zone solution to support AI First Delivery scenarios."
---

# AI First Delivery Requirements

- Perform a full scan of the existing AI Landing Zones code base to understand design patterns, principles, and context before implementing the requirements outlined below.
- Ensure you follow strictly the rules defined in `Rules_To_Extend_AI_Landing_Zone.instructions.md` to implement the requirements outlined below.

## General Requirements

- Provide a fully configurable naming convention for all Azure resources (existing and new) that aligns with the Azure Cloud Adoption Framework (CAF) naming strategy and resource abbreviations.
- Replace the existing `baseName` for Azure resources with the new naming convention. If a new naming convention is unavailable, default to the existing `baseName`.
- Provide fully configurable tagging for all Azure resources (existing and new) following the CAF tagging strategy.
- Add a new AVM to deploy Microsoft Fabric Capacity resources for data ingestion and processing scenarios.
- Add a new AVM to deploy Azure Bot Service so Azure AI Foundry Agents can publish to Microsoft Teams and M365 Copilot channels.
- Add a new AVM to deploy an Azure Logic Apps Standard Workflow Service Plan to support custom Logic App development.
- Create two configurable GitHub Actions workflows—one for Azure Bicep and one for Terraform—to enable non-technical users to automate deployments through GitHub CI/CD.
- Ensure Azure resources are deployed in dependency-aware order so prerequisites are in place before each module runs, preventing timing issues or inconsistent states.
- Ensure Azure resources and their SKUs are verifiably available in the target deployment region, to guarantee successful deployments.
- Ensure all GitHub Actions workflows incorporate logic to verify resource and SKU availability in the target deployment region , to guarantee sucessful deployments.
- Ensure GitHub Actions workflows only execute resource and SKU availability checks for modules enabled via deployment toggles in the tfvars and parameter files so that every toggle-controlled deployment succeeds without unnecessary validation failures.
- Consolidate all resource provider registration, SKU capacity, and model availability checks into a single centralized validation job that runs before any deployment phase begins, enabling fail-fast behavior and reducing deployment cycle time.
- All deployment workflow phases must derive the Azure region from the workflow input `location` parameter, not from hardcoded values in parameter files or tfvars, to prevent region mismatch between the workflow and the deployed resources.
- Support a 'Test' environment option (`tst`) in addition to existing environment options (e.g., `dev`, `int`, `prd`) to enable dedicated test environments with appropriate naming conventions and tagging.

## Consistency Requirements

- Ensure that all new AVMs follow the same structure, design patterns, and principles as the existing AVMs in the AI Landing Zone solution.
- Ensure that all new AVMs adhere to the same naming conventions, tagging strategies, and deployment toggles as the existing AVMs in the AI Landing Zone solution.
- Ensure that all new AVMs are compatible with the existing infrastructure and services deployed by the AI Landing Zone solution.
- Ensure that all new and existing AVMs, resources, and services are consistent between the Bicep and Terraform implementations of the AI Landing Zone solution.
- Ensure that all new AVMs include comprehensive documentation, including usage instructions, configuration options, and deployment steps, following the documentation style of the existing AVMs in the AI Landing Zone solution.

## Azure AI Foundry Requirements

- The Azure AI Foundry resource must be deployed with a System Assigned Identity so that it can authenticate against the following services with these roles:
  - "Search Index Data Contributor" on the Azure AI Search Resource.
  - "Search Service Contributor" on the Azure AI Search Resource.
  - "Storage Blob Data Contributor" on the main Azure Storage Account.
  - "Storage Table Data Contributor" on the main Azure Storage Account.
  - "Storage Table Data Reader" on the main Azure Storage Account.
  - "Cosmos DB Built-in Data Contributor" on the main Cosmos DB account.
- The Azure AI Foundry RBAC role assignments must be configurable via deployment toggle to allow users to skip RBAC assignments during deployment when identity polling encounters transient issues, enabling flexible multi-stage deployment workflows and manual RBAC management scenarios.
- The RBAC deployment toggle must default to enabled (create role assignments automatically) to maintain backward compatibility and preserve existing deployment behavior.
- When the RBAC deployment toggle is disabled, infrastructure deployment must complete successfully without identity polling, and users must be warned that manual RBAC configuration is required for AI Search integration.
- When the RBAC deployment toggle is disabled (set to false), any RBAC cleanup or deletion logic must be skipped to preserve existing role assignments, preventing accidental removal of manually configured permissions.
- The Azure AI Foundry Resource must be automatically configured to capture telemetry to Azure Application Insights backend instance using private endpoints.
- The Azure AI Foundry Resource must be automatically linked to the existing Azure Application Insights frontend instance deployed in the AI Landing Zone infrastructure to enable consistent telemetry and monitoring across all projects.
- The Azure AI Foundry Resource must be automatically linked to the existing Azure AI Search instance deployed in the AI Landing Zone infrastructure to enable seamless search capabilities for developers.
- The Azure AI Foundry Resource must be automatically linked to the existing Azure Storage Account deployed in the AI Landing Zone infrastructure to enable secure and efficient data storage for developers.
- The Azure AI Foundry Resource must be automatically linked to the existing Cosmos DB instance deployed in the AI Landing Zone infrastructure to enable scalable and reliable data management for developers.
- The Azure AI Foundry Resource must be automatically linked to the existing Key Vault instance deployed in the AI Landing Zone infrastructure to securely manage secrets and credentials.
- The Azure AI Foundry Resource must be configured to use private endpoints for secure communication with the Azure AI Search, Azure Storage Account, and Cosmos DB instances, following best practices for network security and data protection.
- The Azure AI Foundry Resource must be configured to use managed identity authentication for accessing the Azure AI Search, Azure Storage Account, Cosmos DB instances and Application Insights backend instance, eliminating the need for Shared Keys or connection strings.
- The Azure AI Foundry Resource must be deployed with the Embedding Model text-embedding-3-large so that Azure AI Search can index the files it reads from the Azure Blob Storage.
- The Embedding Model (text-embedding-3-large) must be configurable by the user during deployment following the deployment toggles approach.
- Before deployment, verify that the selected Azure region supports the Embedding Model (text-embedding-3-large) to avoid deployment failures. If the region does not support it, provide a clear error message to the user and skip the deployment of the Embedding Model to avoid deployment failures.
- The Azure AI Foundry Resource must be deployed with `networkAcls defaultAction: 'Deny'` as a defense-in-depth measure to block all non-private-endpoint traffic by default.
- When Private Endpoints are used for all services accessing Azure AI Foundry, the Azure AI Foundry Resource network bypass must be set to `'None'` (trusted services bypass disabled) to enforce zero-trust network access exclusively through private endpoints.
- The Azure AI Foundry Resource network settings must allow "Trusted Microsoft Services" using the appropriate configuration ("Allow Azure services on the trusted services list to access this cognitive services account") to access the resource. (This requirement is no longer needed if Private Endpoints are used for all services accessing Azure AI Foundry.)
- The Azure AI Foundry Resource must be deployed with diagnostic settings enabled to send logs and metrics to the existing Log Analytics workspace deployed in the AI Landing Zone infrastructure.
- The Azure AI Foundry default project must be created automatically during deployment to simplify initial setup and provide a ready-to-use environment for developers.
- The Azure AI Foundry default project must be named using CAF naming conventions to ensure consistency and easy identification.
- The Azure AI Foundry default project must be configured to use the existing Azure AI Search instance deployed in the AI Landing Zone infrastructure to enable seamless search capabilities for developers.
- The Azure AI Foundry default project must be configured to use the existing Azure Storage Account deployed in the AI Landing Zone infrastructure to enable secure and efficient data storage for developers.
- The Azure AI Foundry default project must be configured to use the existing Cosmos DB instance deployed in the AI Landing Zone infrastructure to enable scalable and reliable data management for developers.
- The Azure AI Foundry default project must be configured to use private endpoints for secure communication with the Azure AI Search, Azure Storage Account, and Cosmos DB instances, following best practices for network security and data protection.
- The Azure AI Foundry default project must be configured to use managed identity authentication for accessing the Azure AI Search, Azure Storage Account, and Cosmos DB instances, eliminating the need for Shared Keys or connection strings.
- The Azure AI Foundry default project must be configured to automatically send telemetry data to the Azure Application Insights frontend instance deployed in the AI Landing Zone infrastructure, including performance metrics, error logs, and usage statistics.
- The Azure AI Foundry default project identity must be granted the "Key Vault Secrets Officer" role on the Azure Key Vault instance to enable reading and writing secrets required for workspace connections and agent configuration.
- The Azure AI Foundry account identity must be granted the "Key Vault Secrets Officer" role on the Azure Key Vault instance to enable the AI Foundry service to manage secrets for workspace connections.
- The Azure AI Foundry default project identity must be granted the "Storage Blob Data Contributor" role on the main Azure Storage Account to enable data access for project workloads.
- The Azure AI Foundry default project identity must be granted the "Cosmos DB Built-in Data Contributor" SQL role assignment on the main Cosmos DB account to enable data-plane read/write access for agent state management and conversation history.
- The Cosmos DB SQL role assignment must be verified post-deployment, with automatic fallback to direct Azure CLI role assignment if the initial deployment method fails, to ensure reliable data-plane access.

## Azure AI Foundry Capability Host Requirements

- The Azure AI Foundry must support deployment of capability hosts (Agent Service) to enable agent runtime capabilities within AI Foundry projects.
- Capability hosts are immutable Azure resources — deployment automation must detect existing capability hosts and skip re-creation on subsequent runs to prevent deployment failures.
- Capability host deployment must include retry logic with configurable attempts and backoff intervals to handle transient provisioning failures.
- Capability host deployment must include state verification after provisioning to confirm the resource reached a terminal success state before proceeding.
- Capability host deployment must temporarily enable shared key access on the Storage Account during provisioning (required by the agent service) and automatically disable it after deployment completes, using an EXIT trap to ensure security cleanup occurs even on failure.
- Capability host deployment must be idempotent — re-running the workflow must not fail due to pre-existing immutable resources.

## Azure AI Foundry Developer Onboarding Starter Kit Requirements

### General Requirements

- Provide a comprehensive Azure AI Foundry Developer Onboarding Starter Kit to help new developers quickly get started with Azure AI Foundry development.
- The starter kit must include sample code, documentation, and best practices for developing with Azure AI Foundry.
- The starter kit must be easily accessible and downloadable from the AI Landing Zone solution repository.
- The starter kit must be regularly updated to ensure compatibility with the latest Azure AI Foundry features and capabilities.
- The starter kit must include examples of common use cases and scenarios to help developers understand how to leverage Azure AI Foundry effectively.
- The starter kit must include guidance on how to integrate Azure AI Foundry with other Azure services and third-party tools.
- The starter kit must include troubleshooting tips and resources to help developers overcome common challenges and issues.
- The starter kit must be designed to be user-friendly and easy to navigate, with clear instructions and explanations.
- The starter kit must be compatible with both Azure Bicep and Terraform implementations of the AI Landing Zone solution.

### Local Development Environment Requirements

- The starter kit must include comprehensive guidance for setting up local development environments to enable offline development and testing.
- Include Foundry Local CLI installation instructions for both Windows (`winget install Microsoft.FoundryLocal`) and macOS (`brew install foundrylocal`).
- Provide VS Code integration guidance with Azure AI Foundry extension and recommended extensions for Python/TypeScript development.
- Include Development Container (devcontainer.json) configurations for consistent, reproducible development environments across team members.
- Provide local debugging and testing workflows that enable developers to test agents locally before deployment.
- Include environment variable management guidance with .env file templates and secure credential handling practices.
- Document how to run local model testing using Foundry Local with models like qwen2.5-0.5b for rapid iteration.
- Provide guidance on using Azure CLI and Azure Developer CLI (azd) for local-to-cloud workflows.

### Microsoft Agent Framework Integration Requirements

- The starter kit must include explicit guidance and sample code for using Microsoft Agent Framework as the primary SDK for agent development.
- Include installation instructions for Microsoft Agent Framework: `pip install agent-framework-azure-ai --pre` for Python (with emphasis on the required `--pre` flag).
- Include installation instructions for .NET: `dotnet add package Microsoft.Agents.AI.AzureAI --prerelease` (with emphasis on the required `--prerelease` flag).
- Provide sample agents demonstrating Model Context Protocol (MCP) integration for extensible tool capabilities.
- Include examples of multi-agent orchestration patterns including sequential, concurrent, group chat, and handoff patterns.
- Document observability setup using `setup_observability()` for automatic Application Insights integration.
- Include best practices for function calling, tool usage, and custom agent executors.
- Provide examples of multi-modal agents supporting both text and vision capabilities. Use the latest Azure OpenAI multi-modal models including GPT-5.2 series (gpt-5.2, gpt-5.2-mini), GPT-5.1 series (gpt-5.1, gpt-5.1-chat, gpt-5.1-codex), GPT-5 series (gpt-5, gpt-5-mini, gpt-5-nano, gpt-5-chat, gpt-5-pro), GPT-4.1 series (gpt-4.1, gpt-4.1-mini, gpt-4.1-nano), o-series reasoning models (o4-mini, o3, o3-mini, o3-pro, codex-mini), and GPT-4o series (gpt-4o, gpt-4o-mini). Include examples demonstrating vision analysis for architecture diagrams, document processing, and image understanding scenarios. Document support for 3rd party multi-modal models available via Azure Foundry including DeepSeek V3.1/R1 series, Llama 4 Maverick/3.3, Grok 3/4 series, and Mistral Document AI when applicable for specialized use cases.
- Include workflow-as-agent patterns for complex orchestration scenarios.
- Document agent evaluation patterns using Azure AI Foundry evaluation SDK.
- Include examples of human-in-the-loop workflows for agent supervision and intervention.
- Provide guidance on agent prompt optimization and versioning strategies.

### Model Context Protocol (MCP) Server Integration Requirements

**Core MCP Integration Requirements:**

- GitHub Actions workflows must support **comma-separated MCP server selection** via workflow input parameter (e.g., `"azure-pricing,github,azure-devops,microsoft-learn-docs"`).
- Default value for MCP server selection: `"azure-pricing,github,azure-devops,microsoft-learn-docs,azure"` (most common servers for agent development).
- Workflows must automatically **provision selected MCP servers** to Azure Container Apps in the project's resource group.
- Each MCP server must be deployed with **proper environment variables, secrets, and managed identity authentication**.
- Workflows must **generate .env templates** with MCP server URLs for local development integration.
- All MCP servers must follow **consistent naming convention**: `mcp-<server-name>-<project-name>-<environment>` (e.g., `mcp-github-myagent-dev`).

**Supported MCP Servers (Priority Tier 1 - High Priority):**

1. **Azure Pricing MCP** - Integrates with Microsoft's Azure Retail Prices API to provide service family listings, product filtering, and monthly cost calculations for cloud pricing analysis and budget planning workflows.
2. **GitHub MCP** - Repository management, PR reviews, issue tracking, code search via GitHub API.
3. **Azure DevOps MCP** - Work items, pipelines, boards integration for DevOps workflows.
4. **Microsoft Learn Docs MCP** - Documentation search and retrieval from Microsoft Learn API.
5. **Azure MCP** - Azure resource management, resource group operations, subscription management, and Azure Resource Manager (ARM) operations via Azure SDK.

**Supported MCP Servers (Priority Tier 2 - Medium Priority):** 6. **MarkItDown MCP** - Document conversion (PDF, DOCX, HTML to Markdown) for document processing agents. 7. **Playwright MCP** - Web automation, testing, scraping capabilities for browser-based tasks. 8. **SQL Server MCP** - Database queries and schema inspection for data-driven agents. 9. **Terraform MCP** - Infrastructure as Code (IaC) operations, Terraform state inspection, resource management, and plan execution for infrastructure automation agents.

**Supported MCP Servers (Priority Tier 3 - Future Enhancement):** 10. **Azure AI Foundry MCP** - Model deployment and management operations via Foundry SDK. 11. **Microsoft 365 Agents Toolkit MCP** - Teams, Outlook, SharePoint integration via Microsoft Graph API.

**Deployment Automation Requirements:**

- Workflows must **detect which MCP servers are selected** from the comma-separated input and deploy only those servers.
- Each MCP server must be deployed as **separate Azure Container App** with external ingress enabled for HTTP access.
- MCP servers must use **system-assigned managed identity** for Azure resource access (Key Vault, Storage, etc.).
- Workflows must **automatically configure CORS** for cross-origin MCP requests from agent applications.
- Workflows must **register MCP server URLs** as environment variables in the agent project's configuration.
- Include **health check validation** after deployment to verify MCP servers are responding correctly (HTTP 200 status).
- MCP server deployment must be **idempotent** - re-running workflow should update existing servers, not fail.

**Configuration Generation Requirements:**

- Generate `mcp_config.json` in project directory with all enabled MCP server endpoints and authentication details.
- Generate `.env.mcp` file with `<SERVER_NAME>_MCP_URL` environment variables for each enabled server.
- Update agent's `requirements.txt` (Python) or `package.json` (Node.js) to include MCP SDK dependencies automatically.
- Provide **scaffolded code samples** showing how to use each enabled MCP server with proper error handling.
- Include **inline comments** in generated code explaining MCP server capabilities and usage patterns.

**Microsoft Agent Framework Workflow Integration Requirements:**

- Workflows must **automatically install** Microsoft Agent Framework during project scaffolding step.
- Python projects: Execute `pip install agent-framework-azure-ai --pre` during scaffold automation.
- .NET projects: Execute `dotnet add package Microsoft.Agents.AI.AzureAI --prerelease` during scaffold automation.
- Node.js projects: Execute `npm install @microsoft/agent-framework-azure-ai@prerelease` during scaffold automation.
- Workflows must **validate framework installation** and verify version compatibility with Azure AI Foundry.
- Scaffolded agents must **auto-import** Agent Framework modules and include `setup_observability()` call in initialization.
- Generated agent code must include **comprehensive comments** explaining Agent Framework patterns (function calling, multi-agent orchestration).
- Workflows must generate **agent configuration templates** compatible with Agent Framework conventions.
- Include **validation step** in workflows to verify Agent Framework SDK is properly installed before proceeding with deployment.

**Documentation Requirements:**

- Include **MCP server selection guidance** in workflow README explaining how to select servers via comma-separated input.
- Document **each MCP server's capabilities and use cases** with concrete examples (e.g., GitHub MCP for PR automation).
- Provide **troubleshooting guide** for common MCP connectivity issues (CORS errors, authentication failures, timeout issues).
- Include **example prompts** for each MCP server type showing how agents should invoke MCP tools.
- Document **MCP server authentication patterns** (OAuth flows, API key management, managed identity usage).
- Include **cost implications section** for MCP server deployments (Container Apps compute costs, data transfer costs).
- Provide **MCP server upgrade guide** explaining how to update MCP servers when new versions are released.

**Security and Compliance Requirements:**

- All MCP servers must use **HTTPS with TLS 1.2+** for secure communication between agents and MCP endpoints.
- MCP server authentication must use **Azure AD tokens (managed identity)** when possible instead of API keys.
- API keys and secrets must be stored in **Azure Key Vault**, not environment variables or configuration files.
- MCP servers must **log all tool invocations** to Application Insights for audit trails and compliance monitoring.
- Include **rate limiting** configuration for each MCP server to prevent abuse and control costs (e.g., 100 requests/minute).
- Implement **circuit breaker** patterns for MCP server failures to prevent cascading failures in agent applications.
- MCP servers must follow **least privilege principle** - grant only necessary permissions via managed identity RBAC.

**Error Handling Requirements:**

- Workflows must **gracefully handle MCP server provisioning failures** without blocking entire deployment.
- If an MCP server fails to deploy, workflows must **continue with other servers** and report failures in summary.
- Generate **deployment summary report** showing which MCP servers succeeded/failed with detailed error messages.
- Include **remediation steps** in error messages for failed MCP server deployments (e.g., "Check Container Apps quota").
- Implement **retry logic** (3 attempts with exponential backoff: 5s, 15s, 45s) for transient failures during MCP provisioning.
- Workflows must **validate MCP server health** after deployment and mark as failed if health check returns non-200 status.
- Include **rollback mechanism** to remove partially deployed MCP servers if critical errors occur during configuration.

### Sample Project Requirements

- The starter kit must include a sample project that demonstrates the deployment and configuration of Azure AI Foundry using both Azure Bicep and Terraform.
- The sample project must include a sample agent with tools and features that showcases the capabilities of Azure AI Foundry.
- The sample agent must demonstrate core features including multi-turn conversation handling, tool/function calling (weather, calculator, web search examples), and MCP integration.
- The sample agent must showcase advanced features including file upload and processing with Azure Blob Storage integration, multi-modal support (text + vision), and proper error handling.
- Include sample code demonstrating agent evaluation workflows with metrics collection and performance analysis.
- Provide examples of different agent architectures (single agent, multi-agent, workflow-based).
- Include sample prompts and prompt engineering best practices for consistent agent behavior.
- The sample project must automatically deploy an LLM model available in the target Azure region.
- The LLM model must be configurable by the user during deployment following the deployment toggles approach.
- The LLM model deployment must verify that the selected Azure region supports the model to avoid deployment failures. If the region does not support it, provide a clear error message to the user and skip the deployment of the LLM model to avoid deployment failures.
- Automatically link the LLM model to the project's Azure AI Foundry instance to enable seamless integration and functionality.
- Automatically link the sample project to the existing Azure AI Foundry instance deployed in the AI Landing Zone infrastructure to enable seamless integration and functionality.
- The GitHub Actions workflows must include input parameters to specify the LLM model to deploy and link to the Azure AI Foundry instance.

### GitHub Actions Deployment Workflows Requirements

- The starter kit must include two GitHub Actions workflows that automate the deployment of the sample project using both Azure Bicep and Terraform.
- The GitHub Actions workflows must follow the same structure, design patterns, and principles as the existing GitHub Actions workflows in the AI Landing Zone solution.
- The GitHub Actions workflows must adhere to the same naming conventions, tagging strategies, and deployment toggles as the existing GitHub Actions workflows in the AI Landing Zone solution.
- The GitHub Actions workflows must include comprehensive documentation, including usage instructions, configuration options, and deployment steps, following the documentation style of the existing GitHub Actions workflows in the AI Landing Zone solution.
- The GitHub Actions workflows must allow developers to easily deploy new projects connected automatically to the existing Azure AI Foundry instance deployed in the AI Landing Zone infrastructure.
- The GitHub Actions workflows must automatically configure the necessary settings and parameters to connect to the existing Azure AI Foundry instance, reducing manual configuration and setup time for developers.
- The GitHub Actions workflows must be designed to be user-friendly and easy to navigate, with clear instructions and explanations.
- The GitHub Actions workflows must automatically provision a dedicated resource group for each new project to ensure proper organization, management and accountability of resources following the existing AI Landing Zone design patterns.
- The GitHub Actions workflows must include options for developers to customize the deployment and configuration of their projects, allowing them to tailor the setup to their specific needs and requirements.
- The GitHub Actions workflows must allow developers to override their project tagging strategy to align with their organizational standards while maintaining consistency with the existing AI Landing Zone tagging conventions.
- The GitHub Actions workflows must be compatible with the existing infrastructure and services deployed by the AI Landing Zone solution.

### Validation and Error Handling Requirements

- The GitHub Actions workflows must include comprehensive pre-deployment validation checks to prevent deployment failures.
- Pre-deployment validation must verify that the target Azure region supports all required services and SKUs including Azure AI Foundry, Azure OpenAI, Azure AI Search, and Cosmos DB.
- Pre-deployment validation must check embedding model availability in the target region (e.g., text-embedding-3-large) and provide clear error messages if unavailable.
- Pre-deployment validation must verify subscription quotas and limits for compute, storage, and API calls to prevent quota-related failures.
- Pre-deployment validation must check for network address space conflicts with existing virtual networks to prevent subnet overlap issues.
- Pre-deployment validation must verify DNS zone availability and automatically handle cross-resource-group DNS zone conflicts.
- The GitHub Actions workflows must include validation checks to ensure that the project tagging strategy adheres to best practices and organizational policies.
- The GitHub Actions workflows must provide clear error messages and remediation guidance if the project tagging strategy does not meet the required standards.
- The GitHub Actions workflows must include error handling and troubleshooting guidance to help developers resolve any issues that may arise during deployment or configuration.
- Error messages must include specific remediation steps with links to relevant documentation and troubleshooting guides.
- The workflows must support automatic rollback on critical failures to prevent partial deployments that leave resources in inconsistent states.
- Include post-deployment validation tests to verify that all resources are correctly configured and accessible.
- The GitHub Actions workflows must include comprehensive logging and monitoring capabilities to track the deployment and configuration process, allowing developers to easily identify and troubleshoot any issues that may arise.

### Security and Compliance Requirements

- The GitHub Actions workflows must include security scanning in the CI/CD pipeline using tools like Checkov for infrastructure as code security analysis.
- Include Bicep linting and validation using `bicep build` and `bicep lint` to ensure code quality and best practices.
- Include Terraform validation using `terraform fmt`, `terraform validate`, and `terraform plan` to ensure syntax correctness and logical consistency.
- The workflows must include secret detection capabilities to prevent accidental credential exposure in code repositories.
- The GitHub Actions workflows must include an input parameter to specify the Security Group Object ID that will be granted access to the new project resources.
- The GitHub Actions workflows must automatically assign the specified Security Group Object ID the "Cognitive Services OpenAI Contributor" role on the new project resources to ensure proper access control and security.
- The GitHub Actions workflows must automatically assign the specified Security Group Object ID the Owner role on the new project resource group to ensure proper access control and security.
- All authentication between Azure services must use managed identities; no Shared Keys or connection strings should be stored in code or parameters.
- Sensitive configuration values must be stored in Azure Key Vault and referenced via managed identity authentication.
- The workflows must integrate with Microsoft Defender for Cloud to provide continuous security assessment and recommendations.
- Include Azure Policy assignments to enforce organizational compliance requirements on all deployed resources.
- The workflows must enable diagnostic settings on all resources to capture audit logs for compliance and security monitoring.

### Cost Management and Governance Requirements

- The GitHub Actions workflows must include pre-deployment cost estimation using Azure Pricing Calculator integration or cost estimation APIs.
- The GitHub Actions workflows must automatically configure budget alerts for each project with thresholds based on expected usage patterns.
- Include resource tagging strategy for cost allocation and tracking across projects, teams, and departments.
- Provide guidance on resource lifecycle management including automatic shutdown schedules for development and test environments.
- Include recommendations for cost optimization such as reserved capacity for Cosmos DB and appropriate SKU selections.
- The GitHub Actions workflows must generate cost reports and projections to help developers understand the financial impact of their deployments.
- Include guidance on using Azure Cost Management + Billing for ongoing cost monitoring and optimization.

### Resource Group and Regional Deployment Requirements

- The project must be deployed in the same Azure region as the existing AI Landing Zone solution to ensure optimal performance and compliance with data residency requirements.
- The project resource group must be deployed with the same naming conventions and tagging strategies as the existing AI Landing Zone solution to ensure consistency and compliance.
- The project tagging strategy must be configurable via input parameters in the GitHub Actions workflows, providing flexibility for developers to define tags that suit their project management and governance needs.

### Application Insights Integration Requirements

- The project must be connected automatically to the Azure Application Insights frontend instance deployed in the AI Landing Zone infrastructure to ensure consistent telemetry and monitoring across all projects.
- The project must be configured to automatically send telemetry data to the Azure Application Insights instance, including performance metrics, error logs, and usage statistics.
- The project must be configured to use the appropriate SDKs and libraries to enable seamless integration with Azure Application Insights.
- The project must be configured to support OpenTelemetry standards to ensure compatibility with other monitoring and observability tools.
- The project must be configured to use private endpoints for secure communication with the Azure Application Insights instance, following best practices for network security and data protection.
- Include guidance on agent-specific telemetry collection including token usage, cost tracking, latency metrics, and error rates.
- Document how to use Application Insights Agent details view for unified monitoring across Azure AI Foundry agents.
- Provide examples of custom telemetry and logging for debugging agent behavior and performance optimization.

### Azure AI Search Integration Requirements

- The project must be connected automatically to the existing Azure AI Search instance deployed in the AI Landing Zone infrastructure to enable seamless search capabilities for developers.
- The project must be configured to use private endpoints for secure communication with the Azure AI Search instance, following best practices for network security and data protection.
- Include guidance on configuring Azure AI Search indexers to ingest data from the project's Azure Storage Account.
- Document how to use managed identity authentication between Azure AI Search and Azure Storage for secure data access.
- Provide examples of semantic search and vector search configurations for AI-powered search scenarios.

### Azure Storage Account Requirements

- A new Azure Storage Account must be deployed for each new project to store project-specific data and resources, ensuring proper organization and management of storage resources.
- The Azure Storage Account must use the Standard general-purpose v2 performance tier to support Azure Data Lake Storage Gen2 capabilities.
- The Azure Storage Account must have hierarchical namespace (HNS) enabled at account creation time to support Azure Data Lake Storage Gen2 capabilities for efficient data management and analytics. Note: HNS cannot be enabled retroactively on existing accounts without migration.
- The Azure Storage Account access tier must be configurable (Hot, Cool, or Cold) with Hot tier recommended for active development scenarios.
- The Azure Storage Account must be deployed with a System Assigned Identity so that it can authenticate against the Azure AI Foundry Resource with the "Cognitive Services OpenAI Contributor" role.
- The Azure Storage Account must be deployed with Role-Based-Access-Control to support Entra ID authentication (Azure AD) with no Shared Key access enabled.
- The Azure Storage Account must be configured to use private endpoints for secure communication, following best practices for network security and data protection.
- The Azure Storage Account must be deployed with appropriate access controls and permissions to ensure data security and compliance with organizational policies.
- The Azure Storage Account must be configured to grant access to the specified Security Group Object ID with the necessary permissions to manage and access the storage resources (Storage Blob Data Contributor role).
- The project must be connected automatically to the new Azure Storage Account deployed for the project, enabling seamless data access and management for developers.
- Include guidance on blob container organization and lifecycle management policies for automated data archival and deletion.
- Document secure file upload and download patterns using managed identity and SAS tokens for time-limited access.

### Private Endpoint and DNS Configuration Requirements

- All Azure resources that support private endpoints must be configured with private endpoints within the AI Landing Zone virtual network.
- The following Private DNS Zones must be automatically created or linked if they already exist in the subscription:
  - privatelink.blob.core.windows.net (Storage Account - Blob service)
  - privatelink.dfs.core.windows.net (Storage Account - Data Lake Gen2 service)
  - privatelink.search.windows.net (Azure AI Search)
  - privatelink.documents.azure.com (Cosmos DB)
  - privatelink.services.ai.azure.com (Azure AI Foundry)
  - privatelink.openai.azure.com (Azure OpenAI)
- The deployment automation must automatically import existing Private DNS zones when detected across different resource groups to prevent deployment failures and DNS conflicts.
- Virtual network links must be automatically created between the Private DNS zones and the AI Landing Zone virtual network.
- A records must be automatically registered for all private endpoints to enable proper DNS resolution.
- The workflows must include validation to ensure DNS resolution works correctly for all private endpoints before completing deployment.
- Include troubleshooting guidance for common private endpoint and DNS resolution issues.

### Cosmos DB Container Requirements

- A new Cosmos DB container must be deployed for each new project to store project-specific data and resources, ensuring proper organization and management of database resources.
- The Cosmos DB container must be added automatically to the existing Cosmos DB account deployed in the AI Landing Zone infrastructure to leverage existing database management and scalability features.
- The Cosmos DB container must use an appropriate partition key strategy based on access patterns (default recommendation: `/projectId` or custom based on workload requirements).
- The Cosmos DB container must be configured with appropriate throughput allocation: 400 RU/s minimum for provisioned throughput or serverless mode for unpredictable workloads.
- The Cosmos DB container must support autoscale throughput to handle variable workload patterns and optimize costs.
- The Cosmos DB container indexing policy must default to indexing all paths with options to customize for production optimization.
- The Cosmos DB container must be deployed with a System Assigned Identity so that it can authenticate against the Azure AI Foundry Resource with the "Cognitive Services OpenAI Contributor" role.
- The Cosmos DB container must be deployed with Role-Based-Access-Control to support Entra ID authentication (Azure AD) using the "Cosmos DB Built-in Data Contributor" role.
- The Cosmos DB container must be configured to grant access to the specified Security Group Object ID with the necessary permissions to manage and access the database resources.
- The Cosmos DB container must be configured to use private endpoints for secure communication, following best practices for network security and data protection.
- The project must be connected automatically to the new Cosmos DB container deployed for the project, enabling seamless data access and management for developers.
- Include guidance on Cosmos DB best practices including partition key selection, query optimization, and indexing strategies.
- Document backup and disaster recovery configurations including point-in-time restore capabilities.

### Documentation Structure Requirements

- The starter kit documentation must be organized for different user personas with clear navigation paths.
- Include a Quick Start guide (5-10 minutes) with prerequisites checklist, one-click deployment via GitHub Actions, and verification steps.
- Include a comprehensive Developer Guide covering local development setup, agent development patterns, testing and debugging workflows, and deployment procedures.
- Include Architecture documentation with infrastructure diagrams for both Bicep and Terraform implementations, network topology diagrams showing private endpoints and DNS configuration, security model documentation covering RBAC and managed identities, and data flow diagrams.
- Include a dedicated Troubleshooting section covering common deployment errors with solutions, authentication and permission issues, network connectivity problems, and performance optimization tips.
- Include API reference documentation for custom tools and functions used in sample agents.
- Include best practices guides for prompt engineering, agent orchestration, cost optimization, and security hardening.
- All documentation must follow the documentation style and formatting conventions of the existing AI Landing Zone solution.

### Agent Red Teaming, Security Testing, and Compliance Requirements

- Include guidance on red teaming practices for AI agents, including adversarial prompt testing and vulnerability assessments.
- Provide security testing checklists for AI agents, covering data privacy, access controls, and threat modeling.
- Document compliance considerations for AI agents, including data residency, audit logging, and regulatory requirements (e.g., GDPR, HIPAA).
- Automate security baseline assessments using Microsoft Defender for Cloud for deployed resources.
- Automate Red Teaming simulations for every deployment using the AI Red Teaming Agent to identify potential vulnerabilities in agent deployments.
- Automate the implementation of security best practices for AI agents based on Microsoft security guidelines and frameworks, including Microsoft Foundry's Risk and Safety Evaluations, MITRE ATT&CK framework, and NIST AI Risk Management Framework.
- Include remediation guidance for common security findings and compliance gaps.
- Verify that all deployed resources comply with organizational security policies and standards.
- Automate the provisioning of continuous monitoring recommendations for AI agent security and compliance posture.
- Automate the generation of compliance reports for AI agent deployments.
- Document integration with Microsoft Purview for data governance and compliance tracking.

### Advanced Features Requirements

- Include integration guidance for Foundry Control Plane compliance features for guardrail policies and security management.
- Automate the integration of Foundry Control Plane policies during deployment to enforce organizational compliance requirements.
- Document advanced agent orchestration patterns using Foundry Workflows for complex multi-agent scenarios.
- Provide multi-region deployment patterns for high availability and disaster recovery scenarios.
- Include performance benchmarking tools and guidance for load testing agents at scale.
- Provide migration guides for developers moving from other AI platforms (e.g., OpenAI, Anthropic, LangChain standalone).
- Include examples of custom evaluators for domain-specific agent quality assessment.
- Document integration patterns with Power Platform and Copilot Studio for low-code/no-code scenarios.
- Provide guidance on implementing agent memory and conversation state management patterns.
- Include examples of integrating third-party tools and APIs via MCP (Model Context Protocol).
- Document patterns for implementing rate limiting, circuit breakers, and retry logic in production agents.
- Include guidance on A/B testing different agent configurations and prompt variations.

## Azure AI Search Requirements

- The Azure AI Search Resource must be deployed with a System Assigned Identity so that it can authenticate against the following services with these roles:
  - "Storage Blob Data Reader" on the main Azure Storage Account.
  - "Cognitive Services OpenAI Contributor" on the Azure AI Foundry Resource
  - "Cognitive Services Contributor" on the Azure AI Foundry Resource
- The Azure AI Search Resource must be deployed with Role-Based-Access-Control to support Entra ID authentication (Azure AD).
- The Azure AI Search Resource must be deployed to support Premium Features.
- The Azure AI Search Resource must be configured to use private endpoints for secure communication, following best practices for network security and data protection.
- The Azure AI Search Resource must be connected automatically to the existing Azure Storage Account deployed in the AI Landing Zone infrastructure to enable seamless data ingestion and indexing for developers.
- The Azure AI Search Resource must be connected automatically to the existing Azure AI Foundry instance deployed in the AI Landing Zone infrastructure to enable seamless integration and functionality for developers.
- The Azure AI Search Resource must be configured to use managed identity authentication between Azure AI Search and Azure Storage for secure data access.
- The Azure AI Search Resource must be configured to use Shared Private Links for secure network connectivity to the Azure Storage Account (blob storage) and Azure AI Foundry instance (openai_account).

## Azure Bot Service Requirements

- The Azure Bot Service must be deployed with a user-provided Microsoft Entra App ID to enable authentication and channel registration.
- The Azure Bot Service deployment must automatically link to the frontend Application Insights instance for conversational AI telemetry (user interactions, bot messages, channel activity).
- When Application Insights configuration values (instrumentation key, application ID) are null in the Bot Service definition, the deployment must automatically populate these from the frontend Application Insights instance.
- The Bot Service deployment must include tenant-wide App ID validation before deployment to prevent duplicate App ID usage and ensure the App ID exists in Microsoft Entra ID.
- The App ID validation must support both GitHub Actions workflow-level validation (using Azure CLI and REST API) and Terraform-level validation (using PowerShell external data source).
- The GitHub Actions workflow validation must:
  - Query Microsoft Entra ID service principals using Azure CLI with OData filters
  - Use Azure REST API as fallback when Azure CLI is unavailable
  - Fail the workflow early with clear error messages if App ID conflicts are detected or App ID doesn't exist
  - Provide detailed remediation guidance in error messages
- The Terraform validation must:
  - Use PowerShell external data source (`validate-bot-app-id.ps1`) to query Microsoft Entra ID
  - Always exit with code 0 (per Terraform external data source requirements) and communicate errors via JSON output
  - Use Terraform precondition checks to fail deployment early if validation errors occur or App ID doesn't exist
  - Provide clear error messages distinguishing between validation errors and App ID existence failures
- The PowerShell validation script must:
  - Check Azure CLI availability and authentication status
  - Query Microsoft Entra ID service principals using `az rest` with OData $filter on appId
  - Return JSON output with `exists`, `app_id`, and `error` fields
  - Handle errors gracefully and communicate them via JSON (not exit codes)
  - Include comprehensive error handling and troubleshooting guidance
- All Bot Service configuration variables must include comprehensive validation:
  - Endpoint URL required when deploying Bot Service
  - Microsoft Entra App ID (msa_app_id) required for authentication
  - App ID must be valid GUID format
- The Bot Service deployment must be configurable via deployment toggles following the existing pattern with the `bot_service_definition.deploy` flag.
- The implementation must follow security best practices:
  - No secrets stored in code or parameters (App ID is public identifier)
  - Client secrets managed separately in Azure Key Vault or via secure credential store
  - Validation scripts exit with code 0 to comply with Terraform external data source requirements
- All implementation files must follow the existing AI Landing Zone design patterns and naming conventions.
- Documentation must include:
  - Prerequisites for creating Microsoft Entra App registration manually
  - Step-by-step guide for obtaining App ID from Azure Portal
  - Troubleshooting guide for common validation failures
  - Examples of valid Bot Service configuration in tfvars and parameter files

## Azure Key Vault Requirements
- The Azure Key Vault must be deployed with Role-Based-Access-Control to support Entra ID authentication (Azure AD).
- The Azure Key Vault must be configured to grant access to the specified Security Groups Object IDs with the necessary permissions to manage and access the Key Vault resources.
- The Security Groups Object IDs must be configurable by the user during deployment following the deployment toggles approach.
- The Security Groups Object IDs must be used to grant access to both read and write secrets in the Azure Key Vault with the "Key Vault Secrets User" role.
- The Azure Key Vault must be configured to use private endpoints for secure communication, following best practices for network security and data protection.
- Deployment automation must detect and recover soft-deleted Key Vault secrets before writing new values to prevent `ConflictError` failures during phased or re-run deployments.
- Workspace connection reconciliation must support both conditional mode (create only if missing) and force mode (overwrite existing) to ensure idempotent Key Vault secret management across deployment retries.

## Azure Application Configuration Requirements
- The Azure Application Configuration must be deployed with Role-Based-Access-Control to support Entra ID authentication (Azure AD).
- The Azure Application Configuration must be configured to grant access to the specified Security Groups Object IDs with the necessary permissions to manage and access the Application Configuration resources.
- The Security Groups Object IDs must be configurable by the user during deployment following the deployment toggles approach.
- The Security Groups Object IDs must be used to grant access to both read and write configurations in the Azure Application Configuration with the "App Configuration Data Reader" and "App Configuration Data Owner" roles.
- The Azure Application Configuration must be configured to use private endpoints for secure communication, following best practices for network security and data protection.

## Networking Requirements

- Any new subnet added either to the primary or secondary virtual network must not overlap with existing subnets in either virtual network and its ip address range must be configurable and consistent with the virtual network address space.
- Add a dedicated subnet in the primary virtual network to support the deployment of Windows 365 (Cloud PCs) for users requiring secure, managed desktop environments to develop agents in Azure AI Foundry and Copilot Studio.
- The target subnet must comply with Microsoft best practices for Windows 365 networking.
- Add a dedicated subnet in the existing virtual network to support Microsoft Fabric and Azure Logic Apps connectivity for data and document ingestion scenarios.
- Ensure that all subnets are properly associated with Network Security Groups (NSGs) to control inbound and outbound traffic.
- Ensure that all resources that support private endpoints are configured to use private endpoints within the appropriate virtual network based on user configuration.
- Ensure that all resources that support private endpoints have DNS configurations set up correctly to resolve to the private endpoint IP addresses.
- Ensure that Private DNS virtual network links are automatically imported when pre-existing zones are detected across the subscription to prevent deployment failures and DNS conflicts.
- Ensure deployment automation includes cross-resource-group DNS zone conflict detection and auto-remediation to guarantee successful deployments regardless of existing infrastructure state.
- Ensure that all resources that support private endpoints have appropriate firewall rules configured to allow traffic from the private endpoint IP addresses.
- Ensure that all resources that support private endpoints have monitoring and logging enabled to track access and usage through the private endpoints.
- Add a dedicated PenTestSubnet in the primary virtual network to support Microsoft Defender for Cloud Just-In-Time (JIT) VM Access for penetration testing and security assessment scenarios.
- The PenTestSubnet must not have a Firewall User Defined Route (UDR) to ensure that JIT access from Azure Security Center is not blocked by forced tunneling.
- The PenTestSubnet must be associated with a dedicated NSG that permits JIT injection from Azure Security Center service tags.
- The PenTestSubnet must be automatically addable to existing virtual networks on re-runs without disrupting other subnets or network configurations.
- Virtual network resource API version must be pinned to a version that supports all required features (e.g., High Security Private Endpoints) to prevent deployment failures from API version incompatibilities.

## Container Apps Environment Requirements

- The Azure Container Apps Environment must be deployed with mutual TLS (mTLS) authentication enabled by default to enforce encrypted service-to-service communication within the environment.
- The Azure Container Apps Environment must be deployed with peer-to-peer traffic encryption enabled by default to protect data in transit between container replicas and nodes.
- The Azure Container Apps Environment must support dedicated workload profiles with configurable compute (CPU and memory) to enable resource isolation for self-hosted GitHub runners and other workloads.
- The Container Apps Environment security configuration (mTLS and peer encryption) must be consistent across all deployment paths (Bicep, Terraform, phased workflows, and runner workflows).
- The Container Apps Environment must be deployed with private endpoints and integrated into the AI Landing Zone virtual network for secure communication.

## ACA Self-Hosted GitHub Runner Requirements

- The AI Landing Zone must support deployment of Azure Container Apps-based self-hosted GitHub runners for executing CI/CD workflows within the private network perimeter.
- The ACA GitHub runner must be deployed with configurable minimum and maximum node counts, with production defaults of minimum 3 nodes and maximum 10 nodes to balance availability and cost.
- The ACA GitHub runner polling interval must be configurable with a default of 15 seconds to control how frequently the runner checks for new workflow jobs.
- The ACA GitHub runner replica timeout must be configurable with a default of 2 hours (7200 seconds) to handle long-running deployment workflows without premature termination.
- The ACA GitHub runner must automatically generate environment-specific labels (e.g., `ailz-dev`, `ailz-int`, `ailz-prd`) to enable precise workflow targeting across multiple environments.
- The ACA GitHub runner deployment must include a region selection input matching the available AI Landing Zone deployment regions to ensure runners are co-located with infrastructure resources.
- The ACA GitHub runner must authenticate to GitHub using a Personal Access Token (PAT) stored securely in Azure Key Vault, with managed identity used to retrieve the token at runtime.
- The ACA GitHub runner deployment must be configurable via deployment toggles following the existing pattern to allow users to enable or disable runner infrastructure independently.

## Power Platform Requirements

- Add a new AVM to deploy a new primary and secondary virtual network completely independent from the main deployment for scenarios where Copilot Studio Agents must use private endpoints.
- Therefore, a new tfvars and parameters file must be created for both Bicep and Terraform implementations to support the new primary and secondary virtual networks deployment to be used excusively by the new Power Platform AVM and related resources.
- The new tfvars and parameters files must be fully configurable by the user during deployment following the deployment toggles approach.
- The new tfvars and parameters files must follow the same naming conventions and tagging strategies as the existing tfvars and parameters files in the AI Landing Zone solution.
- The new tfvars and parameters must be used exclusively by the new Power Platform AVM and related resources to ensure complete isolation from the main AI Landing Zone deployment.
- The new tfvars and parameters files must include comprehensive documentation, including usage instructions, configuration options, and deployment steps, following the documentation style of the existing tfvars and parameters files in the AI Landing Zone solution.
- The new tfvars and parameters files must be stored in the appropriate directories within the AI Landing Zone solution to maintain organization and accessibility.
- The new tfvars and parameters files must be version-controlled alongside the rest of the AI Landing Zone solution to track changes and updates over time.
- The new primary and secondary virtual network address spaces must be fully configurable by the user during deployment following the deployment toggles approach.
- The new primary and secondary virtual network resource names and tags must follow the same naming conventions and tagging strategies as the existing virtual networks in the AI Landing Zone solution.
- Ensure the new secondary virtual network address space is consistent with the new primary virtual network address space and the existing virtual network address space of the main AI Landing Zone deployment to avoid IP address conflicts.
- The new primary and secondary virtual networks must be deployed in Azure paired regions to support high availability and disaster recovery (for example `westus` paired with `eastus`). Make location configurable for both virtual networks.
- Add a dedicated subnet in both the new primary and secondary virtual networks to support Power Platform in line with the official "Virtual Network support overview" and "Configure Virtual Network support for outbound connections from agents" guidance from Microsoft official documentation.
- Any new subnet added either to the new primary or secondary virtual network must not overlap with existing subnets in either virtual network and its ip address range must be configurable and consistent with the virtual network address space.
- Ensure that all subnets are properly associated with Network Security Groups (NSGs) to control inbound and outbound traffic.
- The current primary and secondary virtual networks input parameters used in the current deployment GitHub Actions workflows for both Bicep and Terraform must be removed as they will be replaced by the new AVM and new GitHub Actions workflows.
- The current Power Platform enterprise policy location input parameter used in the current deployment GitHub Actions workflows for both Bicep and Terraform must be removed as it will be replaced by the new AVM and new GitHub Actions workflows.
- The current Power Platform enterprise policy location input parameter used in the current deployment GitHub Actions workflows for both Bicep and Terraform must be available in the two new GitHub Actions workflows for Bicep and Terraform.
- Add two new GitHub Actions workflows to deploy the new Power Platform AVM for both Bicep and Terraform implementations.
- The new GitHub Actions workflows must use exclusively the new tfvars and parameters files created for the new primary and secondary virtual networks and Power Platform deployment.
- The new GitHub Actions workflows must follow the same structure, design patterns, and principles as the existing GitHub Actions workflows in the AI Landing Zone solution.
- The new GitHub Actions workflows must adhere to the same naming conventions, tagging strategies, and deployment toggles as the existing GitHub Actions workflows in the AI Landing Zone solution.
- The new GitHub Actions workflows must be compatible with the existing infrastructure and services deployed by the AI Landing Zone solution.
- The new GitHub Actions workflows must include comprehensive documentation, including usage instructions, configuration options, and deployment steps, following the documentation style of the existing GitHub Actions workflows in the AI Landing Zone solution.
- Add a new AVM to deploy an enterprise policy that enforces virtual network integration (Network Injection) for Power Platform environments so Copilot Studio Agents communicate solely via private endpoints.
- Automatically link the new enterprise policy to the relevant subnets in both the new primary and secondary virtual networks.
- Add a new AVM to deploy Azure NAT Gateway resources in both the new primary and secondary virtual networks to enable outbound internet connectivity for Power Platform environments while maintaining private endpoint communication.
- Ensure that the Azure NAT Gateway resources are properly associated with the relevant subnets in both the new primary and secondary virtual networks.
- Ensure to follow the guidance provided in the official Microsoft documentation for "Virtual Network support overview" and "Configure Virtual Network support for outbound connections from agents" when implementing the above requirements.

# JumpBox Virtual Machine Requirements

- The JumpBox Virtual Machine must be deployed with a System Assigned Identity so that it can authenticate against Azure Key Vault to securely retrieve any necessary secrets or credentials.
- The JumpBox Virtual Machine must be deployed and configured to use Azure AD Join to allow users to authenticate using their Microsoft Entra ID credentials.
- The JumpBox Virtual Machine must be deployed with a Virtual Machine Scale Set to allow for easy scaling and management of multiple instances if needed.
- The number of instances in the JumpBox Virtual Machine Scale Set must be configurable in the input parameters of the AI Landing Zone GitHub Actions workflows to allow users to choose the appropriate number of instances based on their requirements. A minimum of two instances must be supported for high availability scenarios by default.
- The Virtual Machine Scale Set must be configured with automatic OS image upgrades to ensure that the JumpBox Virtual Machines are always running the latest security patches and updates.
- The JumpBox Virtual Machine must be deployed with Azure Managed Disks to provide high availability and durability for the VM storage.
- The JumpBox Virtual Machine OS must be configurable in the input parameters of the AI Landing Zone GitHub Actions workflows to allow users to choose between Windows Server and Windows Client compatible operating systems.
- The available OS options must include at least Windows Server 2022, Windows Server 2025 and Windows 11 with the latest updates.
- The JumpBox Virtual Machine size must be configurable in the input parameters of the AI Landing Zone GitHub Actions workflows to allow users to select an appropriate VM SKU based on their performance and budget requirements.
- The JumpBox Virtual machine size options must include: Standard_B2s, Standard_B2ms, Standard_D2s_v5, Standard_D4s_v3 (default), Standard_D4s_v5, Standard_D8s_v3, Standard_E4s_v3, and Standard_E8s_v3 to ensure availability across different Azure regions.
- The JumpBox Virtual Machine must be deployed with Azure Bastion to provide secure and seamless RDP and SSH connectivity without exposing the VM to the public internet.
- The version property of the image must be set to latest. Use application health probes or Application Health extension to manage OS image updates.- The VMSS `computerNamePrefix` must be deterministic and stable across workflow re-runs to ensure idempotent deployments; hostname rotation must only occur when explicitly triggered via a configurable version input parameter (e.g., `vmssHostnameVersion`).
# Build Virtual Machine Requirements

- The Build Virtual Machine must be deployed with a System Assigned Identity so that it can authenticate against Azure Key Vault to securely retrieve any necessary secrets or credentials.
- The Build Virtual Machine must be deployed and configured to use Azure AD Join to allow users to authenticate using their Microsoft Entra ID credentials.
- The Build Virtual Machine must be deployed with a Virtual Machine Scale Set to allow for easy scaling and management of multiple instances if needed.
- The number of instances in the Build Virtual Machine Scale Set must be configurable in the input parameters of the AI Landing Zone GitHub Actions workflows to allow users to choose the appropriate number of instances based on their requirements. A minimum of two instances must be supported for high availability scenarios by default.
- The Virtual Machine Scale Set must be configured with automatic OS image upgrades to ensure that the Build Virtual Machines are always running the latest security patches and updates.
- The Build Virtual Machine must be deployed with Azure Managed Disks to provide high availability and durability for the VM storage.
- The Build Virtual Machine OS must be Linux-based, with options for popular distributions such as Ubuntu 20.04 LTS and Ubuntu 22.04 LTS to support common development and build environments.
- The Build Virtual Machine size must be configurable in the input parameters of the AI Landing Zone GitHub Actions workflows to allow users to select an appropriate VM SKU based on their performance and budget requirements.
- The Build Virtual machine size options must include: Standard_B2s, Standard_B2ms, Standard_D2s_v5, Standard_D4s_v3 (default), Standard_D4s_v5, Standard_D8s_v3, Standard_E4s_v3, and Standard_E8s_v3 to ensure availability across different Azure regions.
- The Build Virtual Machine must be deployed with Azure Bastion to provide secure and seamless RDP and SSH connectivity without exposing the VM to the public internet.
- The version property of the image must be set to latest. Use application health probes or Application Health extension to manage OS image updates.- The VMSS `computerNamePrefix` must be deterministic and stable across workflow re-runs to ensure idempotent deployments; hostname rotation must only occur when explicitly triggered via a configurable version input parameter (e.g., `vmssHostnameVersion`).
## Monitoring & Logging Requirements

- Deploy Azure Monitor, Azure Log Analytics, and Azure Application Insights to provide comprehensive monitoring and logging capabilities for all existing and new Azure resources.
- Deploy two configurable instances of Azure Application Insights - one for front end applications and one for backend services.
- When enabled, ensure that Azure Monitor is configured to collect and analyze logs and metrics from all existing and new Azure resources.
- When enabled, ensure that Azure Log Analytics is configured to aggregate and analyze logs from all existing and new Azure resources.
- When enabled, ensure that Azure Application Insights is configured to monitor the performance and availability of all existing and new Azure resources respecting the frontend and backend instances. For example, frontend applications like Azure Web Apps should send telemetry to the frontend Application Insights instance, while backend services like Azure AI Foundry should send telemetry to the backend Application Insights instance.
- The deployment of each Application Insights instance (frontend and backend) must be independently configurable via separate deployment toggles to allow granular control over monitoring infrastructure.
- A global diagnostic settings deployment toggle must be provided to enable or disable diagnostic settings across all Azure resources in a single configuration, supporting Azure Policy compatibility and reducing configuration overhead.

## Security Requirements

- Ensure all existing and new Azure resources comply with the CIS Microsoft Azure Foundations Benchmark 2.0.0 regulatory compliance initiative and policies.
- Ensure all existing and new Azure resources comply with the Microsoft Cloud Security Benchmark regulatory compliance initiative and policies.
- Ensure all existing and new Azure resources follow Microsoft Secure Future Initiative (SFI) patterns and practices.
- Ensure that Microsoft Defender for Cloud and Azure Policy are configurable to be enabled or disabled based on user preference using deployment toggles like the rest of the AVMs. By default, both services should be enabled.
- When enabled, ensure that Microsoft Defender for Cloud and Azure Policy are integrated to provide continuous security assessment and compliance monitoring for all existing and new Azure resources.
- When enabled, ensure that Azure Policy is enabled and configured to enforce security best practices and compliance for all existing and new Azure resources.
- When enabled, ensure that Microsoft Defender for Cloud is enabled and configured to monitor all existing and new Azure resources for security threats and vulnerabilities.
- When enabled, ensure that Azure Security Center is enabled and configured to provide security recommendations and alerts for all existing and new Azure resources.
- When enabled, ensure that Azure Key Vault is used to securely store and manage all sensitive information, such as secrets, keys, and certificates, for all existing and new Azure resources.
- Microsoft Defender for Cloud subscription-scope pricing plan writes must be serialized (not parallelized) to prevent `409 Conflict` errors when multiple plans are registered simultaneously.
- Deprecated Microsoft Defender for Cloud pricing plans (e.g., `ContainerRegistry`) must be removed from deployment templates and superseded by their current replacements (e.g., `Containers`) to prevent deployment warnings and ensure compliance with current Azure pricing tiers.
- The specified Security Groups Object IDs must be granted the "Storage Blob Data Contributor" role on the main Azure Storage Account to enable data access for security group members across all AI Landing Zone resources.

## Implementation Progress

All implementation notes have been moved to `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` to keep this document focused on requirements only.
