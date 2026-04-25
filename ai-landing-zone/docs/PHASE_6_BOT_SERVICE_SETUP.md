# Phase 6: Azure Bot Service Setup Guide

**Version**: 1.0  
**Last Updated**: December 10, 2025  
**Estimated Setup Time**: 15-20 minutes  
**Difficulty Level**: ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

- **Azure Bot Service**: Azure service for building, testing, and deploying intelligent bots that integrate with Microsoft Teams and other channels
- **Microsoft Entra ID (formerly Azure AD)**: Microsoft's cloud-based identity and access management service
- **App Registration**: A security principal in Entra ID that defines a bot's identity and permissions
- **Client ID (Application ID)**: Unique identifier for the Entra ID App Registration
- **Messaging Endpoint**: HTTPS URL where Azure Bot Service sends messages to your bot application
- **Multi-Tenant App**: Application that can be accessed by users from multiple Azure AD tenants
- **Bot Channels**: Communication platforms (Teams, Skype, Web Chat, etc.) where the bot can interact with users

---

## Overview

This guide explains how to deploy Azure Bot Service as part of Phase 6 of the AI Landing Zone. The Bot Service enables your AI agents to publish to Microsoft Teams and Microsoft 365 Copilot channels.

## Prerequisites

Before deploying Phase 6 with Bot Service, you must:

1. ✅ **Complete Phases 1-5** of the AI Landing Zone deployment
2. ✅ **Have Azure CLI installed** and authenticated (`az login`)
3. ✅ **Have Owner or Contributor role** on the target subscription
4. ✅ **Have Application Administrator role** in Entra ID (required for App Registration)

---

## Step 1: Create Azure AD App Registration

Azure Bot Service requires a Microsoft Entra ID App Registration for authentication.

### 1.1 Create App Registration via Azure Portal

```powershell
# Option 1: Create via Azure Portal (recommended for first-time setup)
# Navigate to: Azure Portal -> Entra ID -> App registrations -> New registration
```

1. Navigate to **Azure Portal** → **Microsoft Entra ID** → **App registrations**
2. Click **New registration**
3. Configure the registration:
   - **Name**: `bot-ailz-int-eastus2-001` (or your preferred name)
   - **Supported account types**: Select **Accounts in any organizational directory (Any Azure AD directory - Multitenant)**
   - **Redirect URI**: Leave blank (not required for bot service)
4. Click **Register**

### 1.2 Copy Application (Client) ID

After registration:

1. On the App Registration **Overview** page, copy the **Application (client) ID**
2. Save this ID - you'll need it for the `botServiceDefinition.msaAppId` parameter
3. **Example**: `12345678-1234-1234-1234-123456789abc`

### 1.3 Create Client Secret (Optional)

> **Note**: The client secret is NOT required for the Infrastructure deployment but is required when configuring your bot application code.

1. Navigate to **Certificates & secrets**
2. Click **New client secret**
3. Add description: `Bot Service Secret`
4. Select expiration: **24 months** (recommended)
5. Click **Add**
6. **IMPORTANT**: Copy the secret **Value** immediately (it won't be shown again)
7. Store the secret in Azure Key Vault (recommended) or secure password manager

---

## Step 2: Update Bot Service Configuration

Edit `ai-landing-zone/bicep/infra/dev-full-phased.bicepparam`:

### 2.1 Update Deployment Toggle

Ensure Bot Service is enabled:

```bicep
param deployToggles = {
  // ... other phases ...
  botService: true // ✅ Enable Bot Service deployment
  fabricCapacity: false
  logicAppsWorkflowStandard: false
}
```

### 2.2 Configure Bot Service Definition

Update the `botServiceDefinition` parameter with your values:

```bicep
param botServiceDefinition = {
  // Required: Bot messaging endpoint (HTTPS URL to your bot application)
  endpoint: 'https://bot-ailz-int-eastus2-001.azurewebsites.net/api/messages'

  // Required: Microsoft Entra App (client) ID from Step 1.2
  msaAppId: '12345678-1234-1234-1234-123456789abc' // ⚠️ REPLACE with your actual App ID

  // Optional: Display name for the bot
  displayName: 'AI Landing Zone Bot - Integration'

  // Optional: Description
  description: 'Azure Bot Service for AI Landing Zone integration environment'

  // Optional: SKU (F0 = Free, S1 = Standard)
  sku: {
    name: 'F0' // Free tier (suitable for testing/dev)
  }

  // Optional: Microsoft Entra App type
  msaAppType: 'MultiTenant' // MultiTenant, SingleTenant, or UserAssignedMSI

  // Optional: Enable Microsoft Teams channel by default
  channels: [
    {
      name: 'MsTeamsChannel'
      properties: {
        isEnabled: true
      }
    }
    {
      name: 'M365Extensions' // Microsoft 365 Copilot integration
    }
  ]
}
```

### 2.3 Important Configuration Notes

**Endpoint URL Requirements**:

- Must be **HTTPS** (not HTTP)
- Must end with `/api/messages` (standard bot messaging endpoint)
- Must be publicly accessible when bot is in production
- Can use Azure Web App, Azure Functions, or any HTTPS endpoint

**App ID Requirements**:

- Must be a valid GUID from your Entra ID App Registration
- Must exist in the same tenant as the deployment (or be a multi-tenant app)

**SKU Options**:

- `F0`: Free tier (10,000 messages/month, suitable for dev/test)
- `S1`: Standard tier ($0.50 per 1,000 messages, production workloads)

---

## Step 3: Deploy Phase 6

Run the Phase 6 deployment workflow:

```powershell
# From repository root
cd ai-landing-zone

# Trigger Phase 6 deployment via GitHub Actions
# Navigate to: GitHub -> Actions -> "Deploy AI Landing Zone (Bicep) - Phased" -> Run workflow
# Select: Phase 6
```

**GitHub Actions Workflow Parameters**:

- **Phase to Deploy**: `6` (Phase 6 only)
- **Azure Location**: `eastus2` (or your preferred region)
- **Resource Group Name**: Your existing Phase 1-5 resource group
- **Soft Delete Version**: Use existing value (e.g., `v1`)

### Deployment Time

- **Expected Duration**: 5-10 minutes
- **Resources Deployed**: Bot Service, MsTeamsChannel, M365Extensions

### ✅ Verify Deployment Success

Check the GitHub Actions workflow output for:

```json
"outputs": {
  "botServiceResourceId": {
    "type": "String",
    "value": "/subscriptions/.../botServices/bot-ailz-int-eastus2-001"
  },
  "botServiceName": {
    "type": "String",
    "value": "bot-ailz-int-eastus2-001"
  },
  "botServiceEndpoint": {
    "type": "String",
    "value": "https://bot-ailz-int-eastus2-001.azurewebsites.net/api/messages"
  },
  "botServiceMsaAppId": {
    "type": "String",
    "value": "12345678-1234-1234-1234-123456789abc"
  }
}
```

---

## Step 4: Verify Bot Service in Azure Portal

1. Navigate to **Azure Portal** → **Resource Groups** → Your AI Landing Zone resource group
2. Find the Bot Service resource: `bot-ailz-int-eastus2-001`
3. Verify configuration:
   - **Messaging endpoint**: Matches your configured URL
   - **Microsoft App ID**: Matches your Entra ID App Registration
   - **Channels**: Microsoft Teams and M365Extensions are enabled
   - **Configuration**: Application Insights is connected (if appInsightsResourceId was provided)

### Application Insights Integration

Phase 6 automatically connects the Bot Service to Application Insights (from Phase 2) for telemetry:

- **Bot messages**: Logged to Application Insights
- **User interactions**: Tracked for analytics
- **Error tracking**: Centralized logging for troubleshooting

Query telemetry in Application Insights:

```kusto
traces
| where customDimensions.Category == "Microsoft.Bot.Service"
| project timestamp, message, severityLevel
| order by timestamp desc
```

---

## Step 5: Configure Bot Application Code

After infrastructure deployment, configure your bot application:

### 5.1 Environment Variables

Set these environment variables in your bot application (Azure Web App, Function App, etc.):

```bash
# Bot Configuration
MicrosoftAppId=12345678-1234-1234-1234-123456789abc  # From App Registration
MicrosoftAppPassword=<your-client-secret>            # From App Registration client secret
MicrosoftAppTenantId=<your-tenant-id>                # Optional for multi-tenant

# Application Insights (Auto-configured in Phase 6)
APPLICATIONINSIGHTS_CONNECTION_STRING=<auto-populated>
```

### 5.2 Bot Framework SDK

Install the appropriate SDK for your language:

**Python**:

```bash
pip install botbuilder-core botbuilder-schema botframework-connector
```

**.NET**:

```bash
dotnet add package Microsoft.Bot.Builder
dotnet add package Microsoft.Bot.Builder.Integration.AspNet.Core
```

**Node.js**:

```bash
npm install botbuilder botframework-connector
```

---

## Troubleshooting

### Issue 1: Deployment Fails with "Invalid App ID"

**Error Message**: `The Microsoft App ID provided is not valid or does not exist`

**Solution**:

1. Verify the App Registration exists in Entra ID
2. Copy the **Application (client) ID** from the App Registration **Overview** page
3. Ensure the ID is a valid GUID (format: `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`)
4. Verify you're deploying to the correct Azure subscription/tenant

### Issue 2: Endpoint URL Not Reachable

**Error Message**: `The messaging endpoint is not reachable`

**Solution**:

1. Ensure the endpoint URL is **HTTPS** (not HTTP)
2. Verify the endpoint is publicly accessible
3. Test the endpoint: `Invoke-WebRequest -Uri "https://your-endpoint/api/messages" -Method POST`
4. Check firewall rules and network security groups
5. Ensure your bot application is running and listening on the correct port

### Issue 3: Bot Service Not Deployed in Phase 6

**Symptom**: Deployment succeeds but Bot Service is missing in outputs

**Solution**:

1. Verify `deployToggles.botService: true` in bicepparam file
2. Ensure `botServiceDefinition` parameter is provided with required fields (`endpoint`, `msaAppId`)
3. Check deployment logs for validation errors
4. Verify the Bot Service wrapper module exists: `wrappers/avm.res.botservice.bot.bicep`

### Issue 4: Application Insights Not Connected

**Symptom**: Bot telemetry not appearing in Application Insights

**Solution**:

1. Verify Application Insights was deployed in Phase 2
2. Check `appInsightsResourceId` parameter is provided to Phase 6 deployment
3. Verify the Bot Service has Application Insights configuration in Azure Portal
4. Restart the bot application to establish connection
5. Query Application Insights logs: `traces | where customDimensions.Category contains "Bot"`

---

## Best Practices

### Security

1. **Store Client Secrets Securely**: Never commit client secrets to source control. Use Azure Key Vault.
2. **Use Managed Identity**: When possible, use User-Assigned Managed Identity instead of client secrets.
3. **Rotate Secrets Regularly**: Set client secret expiration and rotate before expiry.
4. **Restrict Network Access**: Use Private Endpoints for production deployments.

### Monitoring

1. **Enable Application Insights**: Always connect Bot Service to Application Insights (auto-configured in Phase 6).
2. **Create Alerts**: Set up alerts for bot errors, high latency, or message volume spikes.
3. **Dashboard**: Create Azure Dashboard to monitor bot health metrics.

### Cost Optimization

1. **Use F0 SKU for Dev/Test**: Free tier provides 10,000 messages/month.
2. **Monitor Message Volume**: Upgrade to S1 SKU only when F0 limit is exceeded.
3. **Disable Unused Channels**: Remove channels you're not using to reduce complexity.

---

## Next Steps

After deploying Bot Service:

1. ✅ **Develop Bot Logic**: Implement bot conversation flows using Bot Framework SDK
2. ✅ **Test in Bot Emulator**: Use Bot Framework Emulator for local testing
3. ✅ **Deploy Bot Application**: Deploy bot code to Azure Web App or Function App
4. ✅ **Test in Microsoft Teams**: Add bot to Teams and test end-to-end functionality
5. ✅ **Configure M365 Copilot**: Extend bot to Microsoft 365 Copilot channel
6. ✅ **Implement Authentication**: Add OAuth authentication for user-specific actions
7. ✅ **Production Deployment**: Deploy to production environment with S1 SKU

---

## Related Documentation

- [Azure Bot Service Documentation](https://learn.microsoft.com/en-us/azure/bot-service/)
- [Bot Framework SDK](https://github.com/microsoft/botframework-sdk)
- [Microsoft Teams Integration](https://learn.microsoft.com/en-us/microsoftteams/platform/bots/what-are-bots)
- [Microsoft 365 Copilot Extensions](https://learn.microsoft.com/en-us/microsoft-365-copilot/extensibility/)
- [Application Insights for Bots](https://learn.microsoft.com/en-us/azure/bot-service/bot-builder-telemetry-application-insights)

---

**Document Version**: 1.0  
**Last Updated**: December 10, 2025  
**Maintained By**: AI Landing Zone Team
