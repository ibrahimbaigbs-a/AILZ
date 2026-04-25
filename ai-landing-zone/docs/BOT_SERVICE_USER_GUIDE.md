# Azure Bot Service - User Guide

**Version:** 1.0  
**Last Updated:** February 4, 2026  
**Applies To:** AI Landing Zone v1.9.4 (Bicep & Terraform)  
**Feature:** Azure Bot Service integration for AI Foundry Agents  
**Difficulty Level:** ⭐⭐ Intermediate

---

## Overview

The AI Landing Zone provides automated deployment of Azure Bot Service to enable AI Foundry agents to publish to Microsoft Teams, Microsoft 365 Copilot, and other bot channels. This guide covers prerequisites, configuration, troubleshooting, and common scenarios.

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Quick Start](#quick-start)
3. [Configuration Guide](#configuration-guide)
4. [Troubleshooting](#troubleshooting)
5. [Common Scenarios](#common-scenarios)
6. [Advanced Topics](#advanced-topics)
7. [Reference](#reference)

---

## Prerequisites

### 1. Create Microsoft Entra App Registration

Azure Bot Service requires a Microsoft Entra ID (formerly Azure AD) app registration for authentication. **You must create this manually before deployment.**

#### Step-by-Step: Create App Registration

1. Navigate to [Azure Portal](https://portal.azure.com) → **Microsoft Entra ID**
2. Select **App registrations** → **New registration**
3. Configure the application:
   - **Name:** `AIFoundryBotService` (or your preferred name)
   - **Supported account types:** Single tenant (recommended) or Multi-tenant
   - **Redirect URI:** Leave blank (Bot Service doesn't require web redirect)
4. Click **Register**
5. **Copy the Application (client) ID** - You'll need this as `msa_app_id`

#### Create Client Secret (Required for Bot Channels)

1. In the app registration, go to **Certificates & secrets**
2. Click **New client secret**
3. Add description: `Bot Service Secret`
4. Set expiration (90 days, 180 days, or custom)
5. Click **Add**
6. **⚠️ IMMEDIATELY COPY THE SECRET VALUE** - It won't be shown again
7. Store securely in Azure Key Vault or credential manager

**Important Notes:**

- The App ID is **public** and can be stored in tfvars/parameters
- The client **secret** is sensitive - **NEVER commit to version control**
- Manage secrets via Azure Key Vault, GitHub Secrets, or secure parameter files
- Rotate secrets before expiration to avoid service disruption

### 2. Verify App Registration Prerequisites

Before deployment, verify your app registration exists:

**Using Azure CLI:**

```bash
# Replace with your App ID
APP_ID="your-app-id-here"

# Verify service principal exists
az ad sp list --filter "appId eq '${APP_ID}'" --query '[].{AppId:appId, DisplayName:displayName}' --output table
```

**Expected Output:**

```
AppId                                  DisplayName
-------------------------------------  -------------------
12345678-1234-1234-1234-123456789012  AIFoundryBotService
```

If no results: App ID doesn't exist or is incorrect - return to Step 1.

### 3. Check for Existing Bot Service Conflicts

The AI Landing Zone deployment **validates that the App ID is not already in use** by another Bot Service in your subscription. This prevents deployment failures.

**Check manually:**

```bash
# Replace with your App ID
APP_ID="your-app-id-here"

# Query Bot Service resources
az bot show --resource-group <resource-group> --name <bot-name> --query 'properties.msaAppId' --output tsv
```

If the App ID is already used, you have two options:

1. **Reuse existing bot** - Configure `existing_resource_id` (Terraform) or `resourceIds.botServiceResourceId` (Bicep)
2. **Create new app registration** - Generate a new App ID for this deployment

---

## Quick Start

### Terraform Configuration

**Minimum Configuration** (`dev-full.tfvars`):

```hcl
# Enable Bot Service deployment
bot_service_definition = {
  deploy = true

  # Required: App ID from Microsoft Entra App Registration
  msa_app_id = "12345678-1234-1234-1234-123456789012"

  # Required: Bot messaging endpoint (where bot code is hosted)
  endpoint_url = "https://your-function-app.azurewebsites.net/api/messages"
}
```

**Full Configuration with Optional Parameters:**

```hcl
bot_service_definition = {
  deploy       = true
  msa_app_id   = "12345678-1234-1234-1234-123456789012"
  endpoint_url = "https://your-function-app.azurewebsites.net/api/messages"

  # Optional: Explicit name (overrides CAF naming)
  name = "my-bot-service"

  # Optional: Custom tags
  tags = {
    Environment = "Production"
    Project     = "AIAgents"
  }

  # Optional: Reuse existing Bot Service
  existing_resource_id = "/subscriptions/.../resourceGroups/.../providers/Microsoft.BotService/botServices/existing-bot"
}
```

### Bicep Configuration

**Parameter File** (`main.bicepparam`):

```bicep
// Enable Bot Service deployment
param deployToggles = {
  botService: true
  // ... other toggles ...
}

// Bot Service configuration
param botServiceDefinition = {
  deploy: true
  msaAppId: '12345678-1234-1234-1234-123456789012'
  endpointUrl: 'https://your-function-app.azurewebsites.net/api/messages'
}
```

### Deploy via GitHub Actions

**Prerequisites:**

- GitHub repository with AI Landing Zone code
- Azure credentials configured in GitHub secrets
- Microsoft Entra App Registration created (see Prerequisites)

**Terraform Deployment:**

1. Update `terraform/examples/dev-full.tfvars` with your `msa_app_id`
2. Commit and push changes
3. Go to **Actions** → **Deploy AI Landing Zone (Terraform)**
4. Click **Run workflow**
5. Configure inputs:
   - **action:** `apply`
   - **tfvars-file:** `dev-full.tfvars`
   - **resource-group-name:** `rg-ailz-dev`
   - **location:** `eastus2`
6. Click **Run workflow**

**Bicep Deployment:**

1. Update `bicep/infra/main.bicepparam` with your bot configuration
2. Commit and push changes
3. Go to **Actions** → **Deploy AI Landing Zone (Bicep)**
4. Click **Run workflow**
5. Configure inputs similar to Terraform
6. Click **Run workflow**

**Automated Validation:**

Both workflows include **pre-deployment validation** that checks:

- ✅ App ID exists in Microsoft Entra ID
- ✅ App ID is not already used by another Bot Service
- ✅ Configuration is valid

If validation fails, you'll see clear error messages with remediation steps **before** infrastructure deployment starts.

---

## Configuration Guide

### Required Parameters

| Parameter         | Terraform                       | Bicep                      | Description                     | Example       |
| ----------------- | ------------------------------- | -------------------------- | ------------------------------- | ------------- |
| **Deploy Toggle** | `bot_service_definition.deploy` | `deployToggles.botService` | Enable/disable Bot Service      | `true`        |
| **App ID**        | `msa_app_id`                    | `msaAppId`                 | Microsoft Entra App (client) ID | `12345...`    |
| **Endpoint URL**  | `endpoint_url`                  | `endpointUrl`              | Bot messaging endpoint          | `https://...` |

### Optional Parameters

| Parameter             | Terraform              | Bicep                              | Description        | Default       |
| --------------------- | ---------------------- | ---------------------------------- | ------------------ | ------------- |
| **Name**              | `name`                 | `name`                             | Bot resource name  | CAF-generated |
| **Tags**              | `tags`                 | `tags`                             | Resource tags      | Global tags   |
| **Existing Resource** | `existing_resource_id` | `resourceIds.botServiceResourceId` | Reuse existing bot | `null`        |

### Endpoint URL Best Practices

The `endpoint_url` is where Azure Bot Service sends incoming messages. Common patterns:

**Azure Functions:**

```
https://func-ailz-dev-eastus2.azurewebsites.net/api/messages
```

**Azure App Service:**

```
https://app-ailz-dev.azurewebsites.net/api/messages
```

**Azure Container Apps:**

```
https://myagent.internal.azurecontainerapps.io/api/messages
```

**Important:**

- Must be HTTPS (except localhost for testing)
- Must return HTTP 200 for health checks
- Configure CORS if calling from web client
- Use Application Insights integration for telemetry

### Application Insights Integration

The AI Landing Zone automatically configures Bot Service telemetry to the **frontend Application Insights instance**:

**Terraform:** Automatic configuration via `local.tf` logic

```terraform
# Automatically populates from frontend App Insights
application_insights_connection_string = data.azurerm_application_insights.frontend.connection_string
```

**Bicep:** Automatic configuration via module outputs

```bicep
// Automatically links to frontend App Insights
botServiceModule.outputs.telemetryConfigured == true
```

**Benefits:**

- Conversational AI metrics (messages, users, channels)
- Bot performance telemetry
- User interaction analytics
- Unified monitoring with frontend applications

---

## Troubleshooting

### Common Error: App ID Does Not Exist

**Symptoms:**

```
❌ VALIDATION FAILED: App ID does not exist in Microsoft Entra ID tenant

Configured msa_app_id: 12345678-1234-1234-1234-123456789012

The Microsoft Entra ID application (service principal) could not be found.
Possible causes:
  1. App ID is incorrect or contains typos
  2. App registration was deleted from Entra ID
  3. Wrong tenant (check az account show)
```

**Resolution:**

1. **Verify App ID format:**

   - Must be a valid GUID: `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`
   - Check for typos, extra spaces, or quotes

2. **Check tenant context:**

   ```bash
   # Verify current tenant
   az account show --query '{Tenant:tenantId, Name:name}' --output table

   # List all service principals (filter by display name)
   az ad sp list --query "[?displayName=='AIFoundryBotService'].{AppId:appId, DisplayName:displayName}"
   ```

3. **Create new app registration** (if deleted):
   - Follow [Prerequisites](#prerequisites) section
   - Use new App ID in configuration

### Common Error: App ID Already in Use

**Symptoms:**

```
❌ VALIDATION FAILED: App ID already in use by existing Bot Service

Configured msa_app_id: 12345678-1234-1234-1234-123456789012
Existing Bot Service: /subscriptions/.../botServices/existing-bot

The same App ID cannot be used by multiple Bot Service resources.
Resolution:
  Option 1: Reuse existing bot by setting existing_resource_id
  Option 2: Create new Microsoft Entra app registration with different App ID
```

**Resolution:**

**Option 1: Reuse Existing Bot (Recommended)**

_Terraform:_

```hcl
bot_service_definition = {
  existing_resource_id = "/subscriptions/sub-id/resourceGroups/rg-name/providers/Microsoft.BotService/botServices/existing-bot"
  deploy               = false # Skip creation, use existing
}
```

_Bicep:_

```bicep
param resourceIds = {
  botServiceResourceId: '/subscriptions/.../botServices/existing-bot'
}

param deployToggles = {
  botService: false // Reuse, don't create new
}
```

**Option 2: Create New App Registration**

1. Create new app in Microsoft Entra ID (see [Prerequisites](#prerequisites))
2. Update `msa_app_id` / `msaAppId` with new value
3. Redeploy

### Common Error: Endpoint URL Validation Failed

**Symptoms:**

- Bot Service deployed successfully
- Channels show "Connection failed" error
- Test chat doesn't respond

**Causes:**

1. Endpoint URL returns non-200 status code
2. Function/app not deployed yet
3. CORS issues blocking requests
4. Authentication failures

**Resolution:**

1. **Verify endpoint health:**

   ```bash
   # Test endpoint manually
   curl -X POST https://your-function-app.azurewebsites.net/api/messages \
     -H "Content-Type: application/json" \
     -d '{"type":"message","text":"test"}'

   # Expected: HTTP 200
   ```

2. **Check Function/App deployment:**

   - Verify code is deployed to Function App / App Service
   - Check application logs for errors
   - Ensure dependencies are installed

3. **Update Bot Service endpoint:**
   ```bash
   # Update endpoint after deployment
   az bot update --resource-group rg-ailz-dev \
     --name bot-ailz-dev \
     --endpoint "https://new-endpoint.azurewebsites.net/api/messages"
   ```

### Common Error: Terraform Identity Polling Timeout

**Symptoms:**

```
Error: timeout while waiting for state to become 'succeeded'
...polling for system-assigned managed identity...
```

**Cause:**
Transient Azure API delays during identity provisioning (timing issue, not configuration error).

**Resolution:**

**Immediate Workaround:**

```hcl
# Skip RBAC assignments during initial deployment
enable_ai_foundry_rbac_assignments = false
```

**Apply RBAC in Second Run:**

```hcl
# After infrastructure is stable
enable_ai_foundry_rbac_assignments = true
```

```bash
terraform apply -auto-approve
```

**Long-term Fix:**

- Microsoft is working on improving identity polling reliability
- AI Landing Zone has preconditions to fail early with clear messages
- Use two-stage deployment when encountering this issue

### Common Error: Region Not Supported

**Symptoms:**

```
Error: creating Bot Service: features unavailable in region 'westeurope'
```

**Cause:**
Not all Azure regions support all Bot Service SKUs or features.

**Resolution:**

1. **Check regional availability:**

   - https://azure.microsoft.com/global-infrastructure/services/?products=bot-services

2. **Use supported region:**

   - `eastus`, `eastus2`, `westus`, `westus2` (generally supported)
   - Update `location` parameter in tfvars/bicepparam

3. **Deploy Bot Service in different region than other resources:**
   _Terraform:_

   ```hcl
   # Bot Service in eastus2, other resources in westeurope
   location = "westeurope"

   bot_service_definition = {
     deploy = true
     location_override = "eastus2" # Override for Bot Service only
   }
   ```

---

## Common Scenarios

### Scenario 1: First-Time Bot Service Deployment

**Goal:** Deploy Bot Service for new AI Foundry agent integration.

**Steps:**

1. **Create Entra App Registration**

   - Navigate to Azure Portal → Microsoft Entra ID
   - Create new app registration
   - Copy App ID: `12345678-1234-1234-1234-123456789012`
   - Create client secret and store securely

2. **Configure Deployment**

   _Terraform (`dev-full.tfvars`):_

   ```hcl
   bot_service_definition = {
     deploy       = true
     msa_app_id   = "12345678-1234-1234-1234-123456789012"
     endpoint_url = "https://placeholder.example.com/api/messages" # Update later
   }
   ```

3. **Deploy Infrastructure**

   ```bash
   # Via GitHub Actions (recommended)
   # See "Deploy via GitHub Actions" section

   # OR local deployment
   cd terraform
   terraform init
   terraform plan -var-file=examples/dev-full.tfvars
   terraform apply -var-file=examples/dev-full.tfvars
   ```

4. **Deploy Bot Code to Function App**

   - Create Azure Function with HTTP trigger endpoint
   - Implement Bot Framework SDK message handler
   - Deploy function code

5. **Update Endpoint URL**

   ```hcl
   bot_service_definition = {
     endpoint_url = "https://func-ailz-dev.azurewebsites.net/api/messages"
   }
   ```

6. **Reapply Configuration**

   ```bash
   terraform apply -var-file=examples/dev-full.tfvars
   ```

7. **Test in Azure Portal**
   - Navigate to Bot Service resource
   - Click "Test in Web Chat"
   - Send test message

### Scenario 2: Reusing Existing Bot Service

**Goal:** Connect AI Landing Zone to pre-existing Bot Service (avoid creating duplicate).

**Steps:**

1. **Get Existing Bot Resource ID**

   ```bash
   az bot show --resource-group rg-existing \
     --name existing-bot \
     --query 'id' \
     --output tsv

   # Output: /subscriptions/sub-id/resourceGroups/rg-existing/providers/Microsoft.BotService/botServices/existing-bot
   ```

2. **Configure to Reuse**

   _Terraform:_

   ```hcl
   bot_service_definition = {
     existing_resource_id = "/subscriptions/sub-id/resourceGroups/rg-existing/providers/Microsoft.BotService/botServices/existing-bot"
     deploy               = false # Don't create new
   }
   ```

   _Bicep:_

   ```bicep
   param resourceIds = {
     botServiceResourceId: '/subscriptions/sub-id/resourceGroups/rg-existing/providers/Microsoft.BotService/botServices/existing-bot'
   }

   param deployToggles = {
     botService: false
   }
   ```

3. **Deploy**
   - Infrastructure deployment will reference existing bot
   - No new Bot Service created
   - Can still configure agents to use this bot

### Scenario 3: Multi-Stage Deployment (Identity Polling Issues)

**Goal:** Deploy infrastructure in two stages to avoid transient identity polling errors.

**Stage 1: Deploy Infrastructure (Skip RBAC)**

_Terraform (`dev-full.tfvars`):_

```hcl
# Stage 1 configuration
enable_ai_foundry_rbac_assignments = false

bot_service_definition = {
  deploy       = true
  msa_app_id   = "12345678-1234-1234-1234-123456789012"
  endpoint_url = "https://placeholder.example.com/api/messages"
}
```

```bash
terraform apply -var-file=examples/dev-full.tfvars
# Completes successfully, skips RBAC polling
```

**Stage 2: Apply RBAC Assignments**

_Update `dev-full.tfvars`:_

```hcl
# Stage 2 configuration
enable_ai_foundry_rbac_assignments = true # Re-enable
```

```bash
terraform apply -var-file=examples/dev-full.tfvars
# Applies RBAC now that identities are stable
```

**Benefits:**

- Avoids transient identity polling timeouts
- Infrastructure deployed quickly
- RBAC applied in controlled second pass

### Scenario 4: Rotating App Registration Secret

**Goal:** Update Bot Service client secret before expiration.

**Steps:**

1. **Create New Secret in Entra**

   - Navigate to Azure Portal → Microsoft Entra ID → App Registrations
   - Select your bot app registration
   - Go to Certificates & secrets
   - Create new client secret
   - Copy new secret value

2. **Update Secret in Bot Channels Configuration**

   - Bot Service → Channels → Configure channel
   - Update client secret field
   - Save changes

3. **Update Bot Code (if using secret)**

   - Update environment variables / Key Vault references
   - Redeploy bot application code

4. **Delete Old Secret After Verification**
   - Verify bot is working with new secret
   - Delete old secret from Entra ID app registration

**Important:**

- App ID (`msa_app_id`) doesn't change during secret rotation
- No infrastructure redeployment needed
- Test thoroughly before deleting old secret

---

## Advanced Topics

### Integration with AI Foundry Agents

**Publishing AI Foundry Agent to Teams:**

1. Deploy Bot Service (see Quick Start)
2. Create AI Foundry agent in Azure AI Foundry portal
3. Configure agent for Teams deployment:

   - Agent Settings → Channels → Add Microsoft Teams
   - Provide Bot Service resource ID
   - Configure authentication with Entra App ID

4. Test in Teams:
   - Install bot in Teams channel
   - Send message to bot
   - Verify AI Foundry agent responds

### Custom Bot Channels

The AI Landing Zone Bot Service supports multiple channels:

- **Microsoft Teams** - Enterprise collaboration
- **Microsoft 365 Copilot** - Copilot extensibility
- **Web Chat** - Embed in website
- **Direct Line** - Custom channel integration
- **Slack** - Third-party collaboration
- **Facebook Messenger** - Consumer messaging

**Enable Channels:**

1. Navigate to Bot Service in Azure Portal
2. Select **Channels**
3. Click **+ Add a channel**
4. Select channel type (Teams, Web Chat, etc.)
5. Configure channel-specific settings
6. Save configuration

### Monitoring and Diagnostics

**View Bot Service Telemetry:**

1. Navigate to Bot Service → Monitoring → Insights
2. View metrics:
   - Total messages sent/received
   - Active users count
   - Channel distribution
   - Error rate

**Application Insights Integration:**

```bash
# Query bot messages
az monitor app-insights query \
  --app <app-insights-id> \
  --analytics-query "traces | where message contains 'BotMessage' | take 100"
```

**Diagnostic Logs:**

Enable diagnostic settings to send logs to Log Analytics:

```bash
az monitor diagnostic-settings create \
  --resource <bot-service-id> \
  --name 'bot-diagnostics' \
  --workspace <log-analytics-id> \
  --logs '[{"category":"BotRequest","enabled":true}]'
```

### Security Best Practices

1. **App Registration Security:**

   - Use single-tenant app registrations for internal bots
   - Rotate client secrets every 90 days
   - Store secrets in Azure Key Vault
   - Use Managed Identity when possible

2. **Network Security:**

   - Restrict endpoint URL to HTTPS only
   - Implement IP allowlisting on Function App
   - Enable Private Link for Bot Service (preview)

3. **Authentication:**

   - Use Azure Bot Service OAuth for user authentication
   - Implement token validation in bot code
   - Require authenticated users for sensitive operations

4. **Compliance:**
   - Enable audit logging
   - Review Microsoft 365 Message Center for compliance changes
   - Configure data residency requirements

---

## Reference

### Documentation Links

- **Microsoft Official Docs:**

  - [Azure Bot Service Documentation](https://learn.microsoft.com/azure/bot-service/)
  - [Bot Framework SDK](https://learn.microsoft.com/azure/bot-service/bot-service-overview)
  - [Microsoft Entra App Registrations](https://learn.microsoft.com/entra/identity-platform/quickstart-register-app)

- **AI Landing Zone Docs:**
  - [BOT_SERVICE_WORKFLOW_VALIDATION.md](./BOT_SERVICE_WORKFLOW_VALIDATION.md) - Workflow validation details
  - [BOT_SERVICE_AUTOMATION_IMPLEMENTATION_PLAN.md](./BOT_SERVICE_AUTOMATION_IMPLEMENTATION_PLAN.md) - Implementation plan
  - [BOT_SERVICE_APP_ID_CONFLICT_FEASIBILITY.md](./BOT_SERVICE_APP_ID_CONFLICT_FEASIBILITY.md) - Conflict detection design

### CLI Commands Reference

**Create App Registration:**

```bash
# Create app registration
az ad app create --display-name "AIFoundryBotService"

# Get App ID
az ad app list --display-name "AIFoundryBotService" --query '[].appId' --output tsv

# Create service principal
az ad sp create --id <app-id>
```

**Manage Bot Service:**

```bash
# Show bot details
az bot show --resource-group <rg> --name <bot-name>

# Update endpoint
az bot update --resource-group <rg> --name <bot-name> --endpoint <new-url>

# Delete bot
az bot delete --resource-group <rg> --name <bot-name>
```

**Verify Configuration:**

```bash
# Check if App ID exists
az ad sp list --filter "appId eq '<app-id>'" --query '[].displayName'

# Check for Bot Service conflicts
az bot list --query "[?properties.msaAppId=='<app-id>'].{Name:name,RG:resourceGroup}"
```

### Support Channels

**Issues & Questions:**

- GitHub Issues: [mcaps-microsoft/ai-first-migrate-ailz/issues](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues)
- Internal Teams Channel: AI Landing Zone Support

**Microsoft Support:**

- Azure Support Portal: https://portal.azure.com/#blade/Microsoft_Azure_Support/HelpAndSupportBlade
- Bot Service specific: Select "Bot Service" as service type

---

## Changelog

| Date       | Version | Changes                                      |
| ---------- | ------- | -------------------------------------------- |
| 2025-11-26 | 1.0     | Initial comprehensive user guide created     |
| 2025-11-18 | 0.9     | Workflow validation documentation            |
| 2025-11-15 | 0.5     | Implementation plan and feasibility analysis |

---

**Questions or Feedback?**
Please open a GitHub issue or contact the AI Landing Zone team.
