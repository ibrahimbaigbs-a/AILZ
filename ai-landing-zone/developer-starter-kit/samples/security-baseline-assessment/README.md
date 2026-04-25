# Security Baseline Assessment Sample

**Version:** 1.0  
**Last Updated:** December 1, 2025  
**Estimated Setup Time:** 15-20 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Glossary of Terms

- **Security Baseline**: Minimum security configuration standards that all resources must meet
- **Microsoft Defender for Cloud**: Azure security posture management and threat protection service
- **CSPM**: Cloud Security Posture Management - continuous monitoring of security configurations
- **CIS Benchmark**: Center for Internet Security standards for secure configuration
- **Security Score**: Numerical representation (0-100%) of your security posture
- **Recommendation**: Defender for Cloud suggestion to improve security
- **Compliance Assessment**: Evaluation of resources against regulatory standards (GDPR, HIPAA, etc.)

---

## What is Security Baseline Assessment?

**In Simple Terms:** This sample automatically checks if your AI agent deployment meets minimum security requirements using Microsoft Defender for Cloud. Think of it like a security inspection that runs automatically after every deployment to catch misconfigurations before they become vulnerabilities.

**Real-World Example:**

- **Without Baseline Assessment**: Deploy agent → Discover weeks later that storage accounts allow public access → Data breach
- **With Baseline Assessment**: Deploy agent → Assessment runs automatically → Alert generated → Fix storage access within minutes

---

## Table of Contents

1. [Features](#features)
2. [Prerequisites](#prerequisites)
3. [Quick Start](#quick-start)
4. [Architecture](#architecture)
5. [Assessment Checks](#assessment-checks)
6. [Usage Examples](#usage-examples)
7. [Customization](#customization)
8. [Troubleshooting](#troubleshooting)
9. [Next Steps](#next-steps)

---

## Features

✅ **Automated Security Scanning** - Runs after every deployment  
✅ **Microsoft Defender for Cloud Integration** - Leverages Azure's built-in security platform  
✅ **CIS Benchmark Compliance** - Validates against industry standards  
✅ **Regulatory Compliance Checks** - GDPR, HIPAA, CCPA assessments  
✅ **Detailed Remediation Guidance** - Step-by-step fix instructions  
✅ **Exportable Reports** - JSON, CSV, and HTML formats  
✅ **GitHub Actions Integration** - Fails deployment on critical findings  
✅ **Slack/Teams Notifications** - Real-time security alerts

---

## Prerequisites

**Required:**

- Azure subscription with Defender for Cloud enabled
- Azure CLI installed and authenticated
- Python 3.11+
- Contributor or Security Admin role on target resource group

**Optional:**

- GitHub repository for CI/CD integration
- Slack/Teams webhook for notifications

---

## Quick Start

### 1️⃣ Enable Microsoft Defender for Cloud

```bash
# Enable Defender for Cloud on your subscription
az security pricing create \
  --name VirtualMachines \
  --tier Standard

az security pricing create \
  --name StorageAccounts \
  --tier Standard

az security pricing create \
  --name KeyVaults \
  --tier Standard

az security pricing create \
  --name AppServices \
  --tier Standard
```

### 2️⃣ Install Dependencies

```bash
cd ai-landing-zone/developer-starter-kit/samples/security-baseline-assessment
pip install -r requirements.txt
```

### 3️⃣ Run Assessment

```bash
# Basic assessment
python assess_security_baseline.py \
  --subscription-id "<your-subscription-id>" \
  --resource-group "<your-resource-group>"

# With email notifications
python assess_security_baseline.py \
  --subscription-id "<your-subscription-id>" \
  --resource-group "<your-resource-group>" \
  --email "security-team@company.com"

# Export detailed report
python assess_security_baseline.py \
  --subscription-id "<your-subscription-id>" \
  --resource-group "<your-resource-group>" \
  --export-format html \
  --output-file "security-report.html"
```

✅ **Success Check:** You should see a security score and list of recommendations printed to console.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    AI Landing Zone Deployment                │
└────────────────────┬────────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────────┐
│           Security Baseline Assessment (This Sample)         │
│  ┌─────────────────────────────────────────────────────┐   │
│  │  1. Query Defender for Cloud Recommendations        │   │
│  │  2. Evaluate Against Security Baseline              │   │
│  │  3. Check Compliance (CIS, GDPR, HIPAA)             │   │
│  │  4. Generate Remediation Steps                      │   │
│  │  5. Export Report                                   │   │
│  └─────────────────────────────────────────────────────┘   │
└────────────────────┬────────────────────────────────────────┘
                     │
     ┌───────────────┼───────────────┐
     ▼               ▼               ▼
┌─────────┐   ┌──────────┐   ┌──────────┐
│ Console │   │   Email  │   │  GitHub  │
│  Output │   │  Alert   │   │   Check  │
└─────────┘   └──────────┘   └──────────┘
```

---

## Assessment Checks

### Critical Checks (Fail Deployment)

| Check                 | Description                                        | CIS Benchmark | Impact   |
| --------------------- | -------------------------------------------------- | ------------- | -------- |
| Public Storage Access | Storage accounts must not allow public blob access | 3.7           | HIGH     |
| TLS Version           | TLS 1.2+ required for all services                 | 9.4           | HIGH     |
| Network Isolation     | All services must use private endpoints            | 6.5           | HIGH     |
| Managed Identity      | Resources must use managed identity (no keys)      | 1.23          | HIGH     |
| Key Vault Logging     | Diagnostic logs enabled for Key Vault              | 8.5           | CRITICAL |

### High Severity Checks (Warn)

| Check                   | Description                                | CIS Benchmark | Impact |
| ----------------------- | ------------------------------------------ | ------------- | ------ |
| MFA for Admins          | Admin accounts must have MFA enabled       | 1.2           | HIGH   |
| Soft Delete Enabled     | Key Vault and Storage soft delete required | 8.4           | MEDIUM |
| Encryption at Rest      | All data stores must use encryption        | 3.1           | HIGH   |
| Network Security Groups | NSGs must have deny-all default rule       | 6.1           | MEDIUM |

### Medium Severity Checks (Info)

| Check               | Description                                     | CIS Benchmark | Impact |
| ------------------- | ----------------------------------------------- | ------------- | ------ |
| Resource Locks      | Production resources should have delete locks   | N/A           | MEDIUM |
| Azure Policy        | Compliance policies should be assigned          | 1.22          | LOW    |
| Diagnostic Settings | All resources should send logs to Log Analytics | 5.1.1         | MEDIUM |

---

## Usage Examples

### Example 1: Basic Security Assessment

```python
from assess_security_baseline import SecurityBaselineAssessor

# Initialize assessor
assessor = SecurityBaselineAssessor(
    subscription_id="12345678-1234-1234-1234-123456789abc",
    resource_group="rg-ai-foundry-dev"
)

# Run assessment
results = assessor.assess()

# Print summary
print(f"Security Score: {results.security_score}/100")
print(f"Critical Issues: {results.critical_count}")
print(f"High Severity: {results.high_count}")
print(f"Compliance: {results.compliance_status}")
```

**Output:**

```
Security Score: 87/100
Critical Issues: 0
High Severity: 3
Compliance: COMPLIANT (GDPR), PARTIAL (HIPAA), COMPLIANT (CIS)

High Severity Recommendations:
1. Enable soft delete on Key Vault 'kv-ai-foundry-dev'
2. Configure network restrictions for Storage Account 'staidev001'
3. Enable Microsoft Defender for Storage
```

### Example 2: GitHub Actions Integration

```yaml
name: Security Baseline Assessment

on:
  workflow_dispatch:
  workflow_call:
    inputs:
      resource_group:
        required: true
        type: string

jobs:
  security-assessment:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Azure Login
        uses: azure/login@v2
        with:
          creds: ${{ secrets.AZURE_CREDENTIALS }}

      - name: Setup Python
        uses: actions/setup-python@v5
        with:
          python-version: "3.11"

      - name: Install Dependencies
        run: |
          cd ai-landing-zone/developer-starter-kit/samples/security-baseline-assessment
          pip install -r requirements.txt

      - name: Run Security Assessment
        id: assessment
        run: |
          python assess_security_baseline.py \
            --subscription-id "${{ secrets.AZURE_SUBSCRIPTION_ID }}" \
            --resource-group "${{ inputs.resource_group }}" \
            --export-format json \
            --output-file assessment-results.json

      - name: Check for Critical Issues
        run: |
          critical_count=$(jq '.critical_count' assessment-results.json)
          if [ "$critical_count" -gt 0 ]; then
            echo "::error::Security assessment failed with $critical_count critical issues"
            exit 1
          fi

      - name: Upload Assessment Report
        uses: actions/upload-artifact@v4
        with:
          name: security-assessment-report
          path: assessment-results.json

      - name: Comment on PR
        if: github.event_name == 'pull_request'
        uses: actions/github-script@v7
        with:
          script: |
            const fs = require('fs');
            const results = JSON.parse(fs.readFileSync('assessment-results.json', 'utf8'));

            const comment = `## 🔒 Security Baseline Assessment

            **Security Score:** ${results.security_score}/100
            **Status:** ${results.critical_count === 0 ? '✅ PASS' : '❌ FAIL'}

            ### Findings
            - Critical: ${results.critical_count}
            - High: ${results.high_count}
            - Medium: ${results.medium_count}

            ${results.critical_count > 0 ? '⚠️ Deployment blocked due to critical security issues. Please review and remediate.' : '✅ No critical security issues found. Deployment approved.'}
            `;

            github.rest.issues.createComment({
              issue_number: context.issue.number,
              owner: context.repo.owner,
              repo: context.repo.repo,
              body: comment
            });
```

### Example 3: Continuous Monitoring with Azure Logic Apps

```python
from assess_security_baseline import SecurityBaselineAssessor
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient
import requests

def send_teams_notification(webhook_url: str, assessment_results: dict):
    """Send security assessment results to Microsoft Teams"""

    status_color = "00FF00" if assessment_results["critical_count"] == 0 else "FF0000"

    card = {
        "@type": "MessageCard",
        "@context": "https://schema.org/extensions",
        "summary": "Security Baseline Assessment",
        "themeColor": status_color,
        "title": "🔒 Security Baseline Assessment Results",
        "sections": [
            {
                "activityTitle": f"Resource Group: {assessment_results['resource_group']}",
                "activitySubtitle": f"Security Score: {assessment_results['security_score']}/100",
                "facts": [
                    {"name": "Critical Issues:", "value": str(assessment_results["critical_count"])},
                    {"name": "High Severity:", "value": str(assessment_results["high_count"])},
                    {"name": "Medium Severity:", "value": str(assessment_results["medium_count"])},
                    {"name": "Compliance Status:", "value": assessment_results["compliance_status"]}
                ]
            }
        ],
        "potentialAction": [
            {
                "@type": "OpenUri",
                "name": "View Full Report",
                "targets": [
                    {"os": "default", "uri": assessment_results["report_url"]}
                ]
            }
        ]
    }

    response = requests.post(webhook_url, json=card)
    return response.status_code == 200

# Usage
assessor = SecurityBaselineAssessor(
    subscription_id="12345678-1234-1234-1234-123456789abc",
    resource_group="rg-ai-foundry-prod"
)

results = assessor.assess()

# Get Teams webhook from Key Vault
credential = DefaultAzureCredential()
secret_client = SecretClient(vault_url="https://kv-ai-foundry.vault.azure.net/", credential=credential)
teams_webhook = secret_client.get_secret("teams-security-webhook").value

# Send notification
send_teams_notification(teams_webhook, results.to_dict())
```

---

## Customization

### Custom Security Baseline

Create `custom_baseline.yaml` to define your organization's security requirements:

```yaml
baseline:
  name: "AI Landing Zone Security Baseline v1.0"
  version: "1.0"

critical_checks:
  - id: "AILZ-001"
    name: "Private Endpoints Required"
    description: "All Azure AI services must use private endpoints"
    resource_types: ["Microsoft.CognitiveServices/accounts"]
    validation: "properties.publicNetworkAccess == 'Disabled'"
    remediation: "Configure private endpoint for Azure AI Foundry"

  - id: "AILZ-002"
    name: "Managed Identity Authentication"
    description: "Resources must use managed identity, no API keys"
    resource_types: ["Microsoft.Storage/storageAccounts"]
    validation: "properties.allowSharedKeyAccess == false"
    remediation: "Disable shared key access and configure managed identity RBAC"

high_checks:
  - id: "AILZ-003"
    name: "Soft Delete Protection"
    description: "Key Vault and Storage must have soft delete enabled"
    resource_types:
      - "Microsoft.KeyVault/vaults"
      - "Microsoft.Storage/storageAccounts"
    validation: "properties.enableSoftDelete == true"
    remediation: "Enable soft delete with 90 day retention period"

compliance_mappings:
  GDPR:
    - check_id: "AILZ-001"
      article: "Article 32 - Security of Processing"
    - check_id: "AILZ-002"
      article: "Article 25 - Data Protection by Design"

  HIPAA:
    - check_id: "AILZ-001"
      section: "§164.312(e) - Transmission Security"
    - check_id: "AILZ-003"
      section: "§164.308(a)(7) - Contingency Plan"
```

Load custom baseline:

```python
assessor = SecurityBaselineAssessor(
    subscription_id="12345678-1234-1234-1234-123456789abc",
    resource_group="rg-ai-foundry-dev",
    custom_baseline="custom_baseline.yaml"
)

results = assessor.assess()
```

---

## Troubleshooting

### Issue: "InsufficientPermissions" Error

**Symptom:**

```
ERROR: (InsufficientPermissions) The client does not have authorization to perform action 'Microsoft.Security/assessments/read'
```

**Solution:**

```bash
# Grant Security Reader role
az role assignment create \
  --assignee "<your-user-or-service-principal>" \
  --role "Security Reader" \
  --scope "/subscriptions/<subscription-id>"

# Or use Security Admin for remediation capabilities
az role assignment create \
  --assignee "<your-user-or-service-principal>" \
  --role "Security Admin" \
  --scope "/subscriptions/<subscription-id>"
```

### Issue: Defender for Cloud Not Enabled

**Symptom:**

```
WARNING: Microsoft Defender for Cloud is not enabled. Assessment results may be incomplete.
```

**Solution:**

```bash
# Enable Defender for all resource types
az security pricing create --name VirtualMachines --tier Standard
az security pricing create --name SqlServers --tier Standard
az security pricing create --name AppServices --tier Standard
az security pricing create --name StorageAccounts --tier Standard
az security pricing create --name SqlServerVirtualMachines --tier Standard
az security pricing create --name KubernetesService --tier Standard
az security pricing create --name ContainerRegistry --tier Standard
az security pricing create --name KeyVaults --tier Standard
az security pricing create --name Dns --tier Standard
az security pricing create --name Arm --tier Standard
```

### Issue: Assessment Takes Too Long

**Symptom:** Assessment runs for 5+ minutes without completing

**Solution:**

```python
# Use parallel processing for large resource groups
assessor = SecurityBaselineAssessor(
    subscription_id="12345678-1234-1234-1234-123456789abc",
    resource_group="rg-ai-foundry-dev",
    parallel_checks=True,  # Enable parallel assessment
    max_workers=10         # Increase worker threads
)

results = assessor.assess()
```

### Issue: False Positives

**Symptom:** Assessment reports issues that are actually compliant

**Solution:**

```python
# Suppress specific recommendations
assessor = SecurityBaselineAssessor(
    subscription_id="12345678-1234-1234-1234-123456789abc",
    resource_group="rg-ai-foundry-dev",
    suppressed_checks=[
        "b0f4d0d1-87e8-4b7e-8b1a-1234567890ab",  # Specific recommendation ID
        "Azure_Storage_DP_Use_Secure_TLS_Version"  # Built-in policy
    ]
)

results = assessor.assess()
```

---

## Next Steps

1. **[Security Red Teaming Guide](../../docs/SECURITY_RED_TEAMING.md)** - Test AI agent security
2. **[Compliance Framework](../../docs/COMPLIANCE_FRAMEWORK.md)** - GDPR, HIPAA, CCPA compliance
3. **[MCP Security Hardening](../../docs/MCP_SECURITY_HARDENING.md)** - Secure MCP servers
4. **[Observability Guide](../../docs/microsoft-agent-framework/OBSERVABILITY.md)** - Monitoring setup

---

## Resources

- [Microsoft Defender for Cloud Documentation](https://learn.microsoft.com/azure/defender-for-cloud/)
- [CIS Azure Foundations Benchmark](https://www.cisecurity.org/benchmark/azure)
- [Azure Security Baseline](https://learn.microsoft.com/security/benchmark/azure/)
- [NIST Cybersecurity Framework](https://www.nist.gov/cyberframework)

---

**Sample Version:** 1.0  
**Last Updated:** December 1, 2025  
**Maintained By:** AI Landing Zone Security Team
