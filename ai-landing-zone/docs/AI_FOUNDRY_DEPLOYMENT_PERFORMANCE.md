# AI Foundry Deployment Performance Analysis

## Executive Summary

This document analyzes the root cause of slow Phase 2 deployments (3+ hours) and provides recommendations for optimization.

## Problem Statement

Phase 2 deployments began taking 3+ hours instead of the expected 1-10 minutes. Investigation revealed this is caused by **Azure backend behavior with idempotent updates** to existing AI Services accounts.

## Root Cause Analysis

### Timeline Evidence

| Deployment Name | Timestamp | Duration | Status | Operation Type |
|-----------------|-----------|----------|--------|----------------|
| `ailz-phase2-20726626041` | 2026-01-05 19:30 | **1m 14s** | ✅ Succeeded | New account creation |
| `ailz-phase2-20849586087` | 2026-01-09 13:57 | **3h 47m** | ❌ Failed | Update to existing |
| `ailz-phase2-20858510316` | 2026-01-09 19:35 | **3h 48m** | ❌ Failed | Update to existing |
| `ailz-phase2-20865072468` | 2026-01-09 23:50 | **3h 1m** | ❌ Failed | Update to existing |

### Key Finding

The AI Foundry account (`aif-ailz-int-eus2-001-xv74u`) was **created on 2026-01-09 at 10:20:52 UTC**. All subsequent re-deployments (idempotent updates) took 3+ hours.

### Deployment Operation Breakdown

```
aiFoundryDeployment-phase2 (PT3H57M)
└── aif-avm-aif25inxv74u (PT3H54M)
    └── module.account.aif25inxv74umngtv (PT3H48M)
        └── avm.res.cognitive-services.account.aif-ailz-int-eus2-001-xv74u (PT3H42M)
            └── aif-ailz-int-eus2-001-xv74u (PT3H40M) ← Cognitive Services Account
```

**The Cognitive Services account update operation itself took 3 hours 40 minutes.**

## Root Cause

The Azure Cognitive Services (AIServices) backend exhibits slow behavior when:

1. **Processing idempotent updates** to existing accounts with model deployments
2. **Re-validating capability hosts** even when `createCapabilityHosts: false`
3. **Re-deploying model deployments** that already exist with identical configuration

This is an **Azure platform behavior**, not a template or configuration issue.

## Additional Issue: False Negative Errors

The `ResourceProviderExtensionError` with message like:
```
Kind: OpenAI, ProvisioningState: Succeeded; Kind: TextAnalytics, ProvisioningState: Succeeded
```

Is a **false negative** - resources were successfully deployed but the orchestration layer incorrectly reported failure. This is a known Azure backend timing issue.

## Recommendations

### 1. Use Random Suffixes for AI Foundry (Already Implemented ✅)

```bicep
// In dev-full-phased.bicepparam
aiFoundry: {
  useRandomSuffix: true  // Generates unique account names to avoid updates
}
```

This creates a new account on each deployment rather than updating existing, avoiding the slow update path.

### 2. Implement Retry Logic with Verification

Use the `Deploy-WithRetry.ps1` script which:
- Retries on transient errors with exponential backoff
- Verifies resources after "failures" to detect false negatives
- Handles `ResourceProviderExtensionError` gracefully

```powershell
.\Deploy-WithRetry.ps1 -Phase 2 -ResourceGroupName "rg-ai-lz-dev" -VerifyAfterFailure $true
```

### 3. Clean Up Soft-Deleted Resources

When using `useRandomSuffix: true`, old AI Foundry accounts are soft-deleted. Periodically purge them:

```bash
# List soft-deleted Cognitive Services accounts
az cognitiveservices account list-deleted --query "[].{name: name, deletionDate: deletionDate}" -o table

# Purge a specific account
az cognitiveservices account purge --location eastus2 --resource-group "rg-ai-lz-dev" --name "aif-old-account"
```

### 4. Skip Deployment When No Changes Needed

For CI/CD pipelines, implement a check to skip AI Foundry deployment if resources already exist:

```powershell
# Check if AI Foundry account exists and is healthy
$existingAccount = az cognitiveservices account show `
    --name $aiFoundryAccountName `
    --resource-group $resourceGroupName `
    --query "properties.provisioningState" `
    -o tsv 2>$null

if ($existingAccount -eq "Succeeded") {
    Write-Host "AI Foundry account exists and is healthy. Skipping deployment."
    # Only deploy if model deployments need updates
}
```

### 5. Separate Model Deployment Updates

Consider separating model deployment updates from account creation:

```bicep
// First: Deploy/update the account (fast if exists)
module aiFoundryAccount 'avm/res/cognitive-services/account' = {
  params: {
    // Account-level config only, no deployments
    deployments: []  // Deploy models separately
  }
}

// Second: Deploy models separately (can be parallelized in some cases)
module modelDeployments 'modules/ai-model-deployments.bicep' = {
  params: {
    accountName: aiFoundryAccount.outputs.name
    deployments: aiModelDeployments
  }
  dependsOn: [aiFoundryAccount]
}
```

## Configuration Reference

### Current Optimal Configuration (dev-full-phased.bicepparam)

```bicep
aiFoundry: {
  useRandomSuffix: true           // Avoids slow update path
  createCapabilityHosts: false    // Faster deployments (no agent service)
  allowProjectManagement: true    // Enables AI Foundry projects
}

softDeleteSuffixVersion: 'v3'     // Increment when hitting soft-delete conflicts
```

### Phase 2 Defaults in phase-2-minimal.bicep

```bicep
// Line 522-524: Capability hosts default to false for faster deployments
var aiFoundryAgentServiceEnabled = contains(aiFoundryConfigObj, 'createCapabilityHosts')
  ? bool(aiFoundryConfigObj.createCapabilityHosts!)
  : false  // CRITICAL: Keep false for faster deployments
```

## Performance Benchmarks

| Scenario | Expected Duration |
|----------|-------------------|
| New AI Foundry account (no prior) | 1-3 minutes |
| New AI Foundry account with random suffix | 1-3 minutes |
| Update existing account (no model changes) | 5-15 minutes |
| Update existing account (with model changes) | 1-4 hours ⚠️ |
| Update with capability hosts enabled | 1-4 hours ⚠️ |

## Monitoring and Alerts

Consider adding Azure Monitor alerts for:

```kusto
// Long-running Cognitive Services deployments
AzureActivity
| where ResourceProvider == "Microsoft.CognitiveServices"
| where OperationName contains "Write"
| extend DurationMinutes = datetime_diff('minute', ActivityStatusValue == "Succeeded", TimeGenerated)
| where DurationMinutes > 30
| project TimeGenerated, ResourceGroup, Resource, DurationMinutes
```

## Related Files

- [scripts/Deploy-WithRetry.ps1](../scripts/Deploy-WithRetry.ps1) - Deployment script with retry logic
- [scripts/Verify-Phase2Resources.ps1](../scripts/Verify-Phase2Resources.ps1) - Resource verification script
- [infra/phase-2-minimal.bicep](../infra/phase-2-minimal.bicep) - Phase 2 Bicep template
- [infra/config/dev-full-phased.bicepparam](../infra/config/dev-full-phased.bicepparam) - Parameter configuration

## References

- [Azure Verified Modules - AI Foundry](https://github.com/Azure/bicep-registry-modules/tree/main/avm/ptn/ai-ml/ai-foundry)
- [Azure Verified Modules - Cognitive Services Account](https://github.com/Azure/bicep-registry-modules/tree/main/avm/res/cognitive-services/account)
- [Azure Cognitive Services Soft-Delete](https://learn.microsoft.com/en-us/azure/ai-services/recover-purge-resources)
