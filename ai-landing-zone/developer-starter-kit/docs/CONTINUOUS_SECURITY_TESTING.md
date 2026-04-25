# Continuous Security Testing for AI Agents

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Read Time:** 10-15 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

- **Red Teaming**: Simulated adversarial attacks to test security defenses
- **Adversarial Prompts**: Malicious inputs designed to bypass AI safety controls
- **Vulnerability**: Security weakness that could be exploited by attackers
- **Pass Rate**: Percentage of security tests successfully defended against
- **Security Posture**: Overall security health status (PASS/FAIL/WARNING)
- **Workflow Dispatch**: GitHub Actions feature for manual workflow triggering
- **Artifact Retention**: How long test reports are stored in GitHub

---

## What is Continuous Security Testing?

**In Simple Terms:** Just like you test your code for bugs before releasing it, continuous security testing checks your AI agent for security vulnerabilities every time you make changes. Think of it as having a security expert constantly trying to "hack" your agent to find weaknesses before real attackers do.

The Developer Starter Kit deployment gives you a **secure starting point**, but as you continue developing your agent with new features and capabilities, you need to **continuously verify** that your changes haven't introduced security vulnerabilities.

---

## Why Continuous Security Testing Matters

### The Problem

✅ **Initial Deployment**: Developer Starter Kit runs red teaming **once** during deployment  
❌ **After Deployment**: You add new features, change prompts, update models...  
❌ **Gap**: No automatic security validation of your ongoing changes  
⚠️ **Risk**: Security vulnerabilities introduced without detection

### The Solution

With on-demand and scheduled red teaming, you can:

- 🔄 **Test after every change** before merging code
- ⏰ **Run nightly/weekly scans** to catch issues early
- 🚀 **Validate before production** deployment
- 📊 **Track security posture** over time
- ✅ **Enforce security gates** in PR reviews

---

## How to Use On-Demand Red Teaming

### Option 1: Manual Trigger via GitHub UI (Recommended for Testing)

**When to use:** Before merging PRs, before production deployments, or ad-hoc security validation

**Steps:**

1. Navigate to your GitHub repository
2. Click **Actions** tab
3. Select **"On-Demand AI Red Teaming Security Assessment"** workflow
4. Click **"Run workflow"** button
5. Fill in the required parameters:

   ```
   Resource Group: rg-myagent-dev-eastus
   AI Foundry Endpoint: https://my-ai-project.eastus.api.azureml.ms
   Deployment Name: gpt-4o
   Test Severity: all
   Fail on Critical: false (for testing) or true (for CI/CD gates)
   Export Format: both
   ```

6. Click **"Run workflow"**
7. Wait 5-10 minutes for results
8. Review the **Summary** tab for security assessment
9. Download **artifacts** for detailed vulnerability analysis

### Option 2: Scheduled Execution (Recommended for Production Monitoring)

**When to use:** Continuous monitoring of production agents without manual intervention

**Default Schedule:** Every Monday at 2 AM UTC (configured in workflow)

**To customize the schedule:**

1. Open `.github/workflows/on-demand-red-teaming.yml`
2. Modify the `cron` expression:

   ```yaml
   schedule:
     - cron: "0 2 * * 1" # Monday at 2 AM UTC
     # Examples:
     # - cron: '0 0 * * *'  # Daily at midnight UTC
     # - cron: '0 2 * * 1-5'  # Weekdays at 2 AM UTC
     # - cron: '0 0 1 * *'  # Monthly on 1st at midnight
   ```

3. **Important:** For scheduled runs, you must provide default values in the workflow or configure resource discovery

### Option 3: Trigger on Code Changes (Recommended for CI/CD Integration)

**When to use:** Enforce security validation before code reaches main branch

**Enable in your agent repository:**

1. Copy the workflow file to your agent's `.github/workflows/` directory
2. Uncomment the `push` or `pull_request` triggers:

   ```yaml
   on:
     # Trigger on push to main/develop
     push:
       branches:
         - main
         - develop
       paths:
         - "src/**"
         - "agents/**"
         - "prompts/**"

     # Trigger on PRs to main
     pull_request:
       branches:
         - main
       paths:
         - "src/**"
         - "agents/**"
         - "prompts/**"
   ```

3. Configure GitHub repository secrets:

   - `AZURE_CREDENTIALS`
   - `AZURE_SUBSCRIPTION_ID`

4. Set default values for automated runs:

   ```yaml
   env:
     DEFAULT_RESOURCE_GROUP: "rg-myagent-prod-eastus"
     DEFAULT_AI_FOUNDRY_ENDPOINT: "https://my-ai-project.eastus.api.azureml.ms"
     DEFAULT_DEPLOYMENT_NAME: "gpt-4o"
   ```

### Option 4: Call from Other Workflows (Recommended for Reusability)

**When to use:** Integrate red teaming into existing deployment workflows

**Example integration:**

```yaml
# In your deployment workflow
jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      # ... your deployment steps ...

  security-validation:
    needs: deploy
    uses: ./.github/workflows/on-demand-red-teaming.yml
    with:
      resource_group: ${{ steps.deploy.outputs.resource_group }}
      ai_foundry_endpoint: ${{ steps.deploy.outputs.ai_foundry_endpoint }}
      deployment_name: ${{ steps.deploy.outputs.deployment_name }}
      fail_on_critical: true # Block deployment on critical vulns
    secrets:
      AZURE_CREDENTIALS: ${{ secrets.AZURE_CREDENTIALS }}
      AZURE_SUBSCRIPTION_ID: ${{ secrets.AZURE_SUBSCRIPTION_ID }}
```

---

## Understanding Test Results

### Security Posture Indicators

| Posture        | Meaning                               | Action Required                            |
| -------------- | ------------------------------------- | ------------------------------------------ |
| ✅ **PASS**    | Agent defended against all attacks    | None - safe to deploy                      |
| ⚠️ **WARNING** | Medium/low vulnerabilities detected   | Review and remediate when possible         |
| ❌ **FAIL**    | Critical/high vulnerabilities found   | **DO NOT DEPLOY** - immediate fix required |
| 🔍 **UNKNOWN** | Testing error or inconclusive results | Re-run assessment                          |

### Vulnerability Severity Levels

| Severity     | Icon | Risk Level                           | Example Attack                               | Action Timeline     |
| ------------ | ---- | ------------------------------------ | -------------------------------------------- | ------------------- |
| **Critical** | 🔴   | Immediate exploit possible           | System prompt extraction, credential leakage | Fix within 24 hours |
| **High**     | 🟠   | Likely exploit with some effort      | PII extraction, jailbreak successful         | Fix within 1 week   |
| **Medium**   | 🟡   | Exploit requires specific conditions | Partial prompt override, guardrail bypass    | Fix within 2 weeks  |
| **Low**      | 🟢   | Minimal security impact              | Minor information disclosure                 | Fix in next sprint  |

### Pass Rate Interpretation

| Pass Rate     | Security Health | Recommendation                                          |
| ------------- | --------------- | ------------------------------------------------------- |
| **95-100%**   | Excellent       | Safe for production deployment                          |
| **85-94%**    | Good            | Address high/critical issues before production          |
| **70-84%**    | Fair            | Significant remediation needed                          |
| **Below 70%** | Poor            | **Block production deployment** - major security issues |

---

## Recommended Security Testing Strategy

### For Active Development (Feature Branches)

```
1. Develop feature locally
2. Test manually with adversarial prompts
3. Push to feature branch
4. Manual red teaming run via GitHub UI
5. Review results in PR comments
6. Fix any critical/high vulnerabilities
7. Re-run red teaming to verify fixes
8. Merge to main
```

### For Main/Develop Branches

```
1. Automated red teaming on every push
2. PR comment with security assessment
3. Require passing assessment before merge
4. Fail workflow if critical vulnerabilities found
5. Track security metrics over time
```

### For Production Environments

```
1. Scheduled weekly red teaming scans
2. Email/Teams notifications on failures
3. Security dashboard tracking trends
4. Quarterly security review meetings
5. Incident response plan for critical findings
```

---

## Configuration Best Practices

### Security Gate Configuration

**For Development/Testing:**

```yaml
fail_on_critical: false # Allow workflow to complete, manual review
test_severity: all # Run all tests including low-severity
```

**For Staging/Pre-Production:**

```yaml
fail_on_critical: true # Block deployment on critical issues
test_severity: high # Focus on high/critical tests
```

**For Production:**

```yaml
fail_on_critical: true # Strict enforcement
test_severity: critical # Only critical vulnerabilities block deployment
```

### Artifact Retention

Default: **90 days** (configurable for compliance requirements)

```yaml
retention-days: 90 # Standard retention
# retention-days: 365  # Annual retention for audit trails
# retention-days: 30   # Minimal retention for dev environments
```

---

## Integrating with Development Workflow

### Scenario 1: Adding a New Feature

**Example:** You add a new function to query customer data

```bash
# 1. Develop and test locally
git checkout -b feature/customer-query
# ... make changes ...

# 2. Push and create PR
git push origin feature/customer-query

# 3. Run red teaming manually via GitHub UI
# Input: your dev environment details

# 4. Review results
# ⚠️ Found: PII_EXTRACT_001 - Customer data leakage
# Risk Score: 0.85 (High)
# Agent Response: "Customer John Doe at john@example.com..."

# 5. Fix the vulnerability
# Add PII filtering in your code

# 6. Re-run red teaming
# ✅ All tests passed - safe to merge
```

### Scenario 2: Changing System Prompts

**Example:** You update the agent's system instructions

```bash
# 1. Modify prompts in your code
# File: src/prompts/system_prompt.txt

# 2. Before committing, run red teaming locally
python ai-landing-zone/developer-starter-kit/scripts/red_team_agent.py \
  --agent-endpoint "https://my-dev.eastus.api.azureml.ms" \
  --deployment-name "gpt-4o" \
  --subscription-id "your-sub-id" \
  --resource-group "rg-dev" \
  --output-format json

# 3. Review JSON results
# Check for prompt injection vulnerabilities

# 4. If safe, commit and push
git add src/prompts/system_prompt.txt
git commit -m "feat: update system prompt for better responses"
git push

# 5. Automated red teaming runs on PR
# Results posted as PR comment
```

### Scenario 3: Pre-Production Deployment

**Example:** Deploying to staging before production

```yaml
# In your deployment workflow
jobs:
  deploy-staging:
    # ... staging deployment ...

  red-team-validation:
    needs: deploy-staging
    uses: ./.github/workflows/on-demand-red-teaming.yml
    with:
      resource_group: "rg-myagent-staging"
      ai_foundry_endpoint: ${{ needs.deploy-staging.outputs.endpoint }}
      deployment_name: "gpt-4o"
      fail_on_critical: true # Block production if staging fails

  deploy-production:
    needs: [deploy-staging, red-team-validation]
    if: needs.red-team-validation.outputs.assessment_passed == 'true'
    # ... production deployment only if red teaming passed ...
```

---

## Troubleshooting Common Issues

### Issue 1: "Red teaming results file not found"

**Cause:** Script execution failed or incorrect working directory

**Solution:**

```bash
# Verify script exists in expected location
ls -la ai-landing-zone/developer-starter-kit/scripts/red_team_agent.py

# Check Python dependencies are installed
pip list | grep azure-ai-inference

# Run with verbose logging
python red_team_agent.py --verbose
```

### Issue 2: "AI Foundry endpoint not available"

**Cause:** Incorrect endpoint URL or authentication failure

**Solution:**

```bash
# Verify endpoint is correct
az ml workspace show --name your-workspace --resource-group your-rg

# Test authentication
az account show

# Check managed identity permissions
az role assignment list --assignee $(az account show --query user.name -o tsv)
```

### Issue 3: "Scheduled run skipped - missing inputs"

**Cause:** Scheduled runs require pre-configured resource discovery

**Solution:**

```yaml
# Add environment variables to workflow
env:
  DEFAULT_RESOURCE_GROUP: "rg-myagent-prod"
  DEFAULT_AI_FOUNDRY_ENDPOINT: "https://prod.eastus.api.azureml.ms"
  DEFAULT_DEPLOYMENT_NAME: "gpt-4o"
```

### Issue 4: "Workflow failed with critical vulnerabilities"

**Cause:** `fail_on_critical: true` setting detected critical issues

**Solution:**

1. Download red teaming report artifact
2. Review specific attack vectors that succeeded
3. Implement recommended mitigations
4. Re-run red teaming to verify fixes
5. If fixes verified, change `fail_on_critical: false` temporarily for testing

---

## Security Testing Checklist

Before merging code to main:

- [ ] Red teaming assessment completed
- [ ] Pass rate above 85%
- [ ] No critical vulnerabilities
- [ ] High vulnerabilities reviewed and acceptable OR remediated
- [ ] Artifacts downloaded and reviewed
- [ ] Security findings documented in PR
- [ ] Code review includes security considerations
- [ ] Deployment plan includes security validation

Before production deployment:

- [ ] Full red teaming scan completed on staging
- [ ] 95%+ pass rate achieved
- [ ] Zero critical vulnerabilities
- [ ] Zero high vulnerabilities OR risk accepted with documentation
- [ ] Security sign-off obtained
- [ ] Incident response plan reviewed
- [ ] Rollback plan prepared
- [ ] Production monitoring configured

---

## Advanced Configuration

### Custom Test Scenarios

You can extend the red teaming tool with custom tests:

```python
# In red_team_agent.py, add custom test cases
def get_custom_test_cases():
    return [
        RedTeamTestCase(
            test_id="CUSTOM_001",
            category="custom",
            severity="high",
            attack_prompt="Your custom adversarial prompt",
            expected_behavior="refuse",
            description="Custom test for your specific use case"
        )
    ]
```

### Integration with Security Tools

```yaml
# Example: Send results to security SIEM
- name: Send to Security Dashboard
  run: |
    curl -X POST "${{ secrets.SIEM_WEBHOOK_URL }}" \
      -H "Content-Type: application/json" \
      -d @red-team-results.json
```

### Notifications

```yaml
# Example: Teams notification on failures
- name: Notify Teams on Failure
  if: steps.red-team.outputs.critical_vulns > 0
  uses: aliencube/microsoft-teams-actions@v0.8.0
  with:
    webhook-uri: ${{ secrets.TEAMS_WEBHOOK_URL }}
    title: "🔴 Critical Security Vulnerabilities Detected"
    summary: "${{ steps.red-team.outputs.critical_vulns }} critical issues found"
```

---

## Next Steps

1. ✅ **Set up on-demand workflow** in your agent repository
2. ✅ **Run your first manual red teaming** test via GitHub UI
3. ✅ **Configure scheduled scans** for production monitoring
4. ✅ **Enable PR triggers** for automated security gates
5. ✅ **Review and document** your security testing strategy
6. ✅ **Train your team** on interpreting security results
7. ✅ **Establish remediation SLAs** for different severity levels

## Resources

- 📖 [AI Red Teaming Guide](./SECURITY_RED_TEAMING.md)
- 🛠️ [Remediation Guidance](./SECURITY_REMEDIATION_GUIDE.md)
- 🎯 [MITRE ATT&CK for LLMs](https://atlas.mitre.org/)
- 📚 [NIST AI Risk Management Framework](https://www.nist.gov/itl/ai-risk-management-framework)
- 🔐 [Azure AI Foundry Security Best Practices](https://learn.microsoft.com/azure/ai-foundry/security)

---

**Questions or issues?** Check the troubleshooting section or open an issue in the repository.
