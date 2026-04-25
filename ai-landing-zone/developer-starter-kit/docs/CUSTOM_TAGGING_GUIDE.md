# Custom Tagging Guide for GitHub Actions Workflows

**Version:** 1.0  
**Last Updated:** December 2, 2025  
**Estimated Reading Time:** 10-12 minutes  
**Difficulty Level:** ⭐ Beginner

---

## 📚 Table of Contents

- [What is Custom Tagging?](#what-is-custom-tagging)
- [Glossary of Terms](#glossary-of-terms)
- [Why Use Custom Tags?](#why-use-custom-tags)
- [Default Tags (Always Applied)](#default-tags-always-applied)
- [JSON Format Requirements](#json-format-requirements)
- [Azure Tag Restrictions](#azure-tag-restrictions)
- [Common Use Cases](#common-use-cases)
- [Examples](#examples)
- [Validation and Error Handling](#validation-and-error-handling)
- [Best Practices](#best-practices)
- [Troubleshooting](#troubleshooting)
- [Resources](#resources)

---

## What is Custom Tagging?

**Custom Tagging** allows you to add organizational metadata (key-value pairs) to all Azure resources deployed by the GitHub Actions workflows. Think of tags as sticky notes you attach to your Azure resources to help with:

- 💰 **Cost Tracking** - "Which department is using this resource?"
- 📊 **Reporting** - "Show me all resources for Project X"
- 🏢 **Governance** - "Is this resource compliant with our policies?"
- 👥 **Ownership** - "Who is responsible for managing this?"

**In Simple Terms:** Tags are like labels on file folders - they help you organize, find, and track resources without changing how they work.

---

## 📚 Glossary of Terms

| Term             | Definition                                                                                    |
| ---------------- | --------------------------------------------------------------------------------------------- |
| **Tag**          | A key-value pair of metadata attached to an Azure resource (e.g., `"CostCenter": "CC-12345"`) |
| **Tag Name/Key** | The identifier for the metadata (e.g., `CostCenter`, `Owner`, `Department`)                   |
| **Tag Value**    | The data associated with the tag name (e.g., `"CC-12345"`, `"TeamAlpha"`, `"Engineering"`)    |
| **Default Tags** | Tags automatically applied by the workflow (Environment, Project, ManagedBy, CreatedDate)     |
| **Custom Tags**  | User-defined tags passed via the `custom_tags` workflow parameter                             |
| **JSON Format**  | JavaScript Object Notation - structured data format `{"key": "value"}`                        |
| **Tag Limit**    | Azure maximum of 50 tags per resource (including default tags)                                |

---

## Why Use Custom Tags?

### 1. **Cost Management and Chargeback** 💰

**Scenario:** Your finance team needs to allocate Azure costs to different cost centers.

**Without Custom Tags:**

```bash
# Manual effort to track which resources belong to which cost center
# Error-prone spreadsheets
# Difficult to generate accurate reports
```

**With Custom Tags:**

```json
{ "CostCenter": "CC-12345", "BillingCode": "PROJ-2025-AI" }
```

**Result:** Azure Cost Management can automatically group costs by tag, generating reports like:

- "Cost Center CC-12345 spent $5,240 in November"
- "Project PROJ-2025-AI total cost: $12,850"

### 2. **Compliance and Auditing** 🛡️

**Scenario:** Your organization requires PCI-DSS compliance tagging for audit trails.

**With Custom Tags:**

```json
{
  "Compliance": "PCI-DSS",
  "DataClassification": "Confidential",
  "AuditRequired": "Yes"
}
```

**Result:** Security auditors can quickly filter resources:

```bash
az resource list --tag Compliance=PCI-DSS --query "[].{Name:name,Type:type}"
```

### 3. **Team Ownership and Accountability** 👥

**Scenario:** Multiple teams deploy resources, and you need to know who owns what.

**With Custom Tags:**

```json
{
  "Owner": "TeamAlpha",
  "ContactEmail": "alpha@company.com",
  "OnCallTeam": "CloudOps"
}
```

**Result:** When issues arise, you immediately know who to contact.

### 4. **Environment and Lifecycle Management** 🔄

**Scenario:** You want to auto-delete dev resources after 30 days to save costs.

**With Custom Tags:**

```json
{ "Environment": "dev", "AutoDelete": "30days", "ExpirationDate": "2025-12-31" }
```

**Result:** Azure Automation can identify and delete resources based on tags.

### 5. **Project and Application Tracking** 📊

**Scenario:** Track all resources related to a specific business initiative.

**With Custom Tags:**

```json
{
  "BusinessUnit": "CloudMigration",
  "Initiative": "AI-First-2025",
  "Phase": "Pilot"
}
```

**Result:** Generate reports showing all resources for the AI-First-2025 initiative across subscriptions.

---

## Default Tags (Always Applied)

The workflows automatically apply these 4 tags to **all resources**:

| Tag Name      | Description                                   | Example Value                    |
| ------------- | --------------------------------------------- | -------------------------------- |
| `Environment` | Deployment environment from workflow input    | `dev`, `test`, `prod`            |
| `Project`     | Project name extracted from project path      | `hello-world-python`, `my-agent` |
| `ManagedBy`   | Indicates resource was deployed by automation | `GitHubActions`                  |
| `CreatedDate` | ISO 8601 timestamp when resource was created  | `2025-12-02T10:30:00Z`           |

**Why Default Tags?**

- ✅ **Consistent baseline** - Every resource has minimum required metadata
- ✅ **Audit trail** - Know when and how resources were created
- ✅ **Automation friendly** - Filter resources by environment or project
- ✅ **No manual effort** - Applied automatically without user input

---

## JSON Format Requirements

Custom tags must be provided as a **valid JSON object** with string key-value pairs.

### ✅ Valid JSON Examples

```json
{ "CostCenter": "CC-12345" }
```

```json
{ "CostCenter": "CC-12345", "Owner": "TeamAlpha" }
```

```json
{
  "CostCenter": "CC-12345",
  "Owner": "TeamAlpha",
  "Department": "Engineering",
  "BusinessUnit": "CloudOps",
  "Compliance": "SOC2"
}
```

### ❌ Invalid JSON Examples

**Missing quotes around keys:**

```json
{CostCenter: "CC-12345"}  ❌
```

**Single quotes instead of double quotes:**

```json
{'CostCenter': 'CC-12345'}  ❌
```

**Trailing comma:**

```json
{"CostCenter": "CC-12345",}  ❌
```

**Unquoted values:**

```json
{"CostCenter": CC-12345}  ❌
```

### 🔧 JSON Syntax Rules

1. **Use double quotes** - Both keys and values must use `"` not `'`
2. **No trailing commas** - Last key-value pair has no comma
3. **Valid characters** - Letters, numbers, spaces, hyphens, underscores
4. **Case sensitive** - `CostCenter` ≠ `costcenter` ≠ `COSTCENTER`

### 🛠️ Testing Your JSON

Before using in the workflow, validate your JSON:

**Option 1: Online Validator**

- Visit [jsonlint.com](https://jsonlint.com/)
- Paste your JSON
- Click "Validate JSON"

**Option 2: Command Line**

```bash
echo '{"CostCenter":"CC-12345","Owner":"TeamAlpha"}' | jq empty
# No output = valid JSON
# Error message = invalid JSON
```

**Option 3: PowerShell**

```powershell
'{"CostCenter":"CC-12345","Owner":"TeamAlpha"}' | ConvertFrom-Json
# Outputs parsed object = valid JSON
# Error = invalid JSON
```

---

## Azure Tag Restrictions

Azure enforces these limits on tags:

| Restriction           | Limit                                 | Notes                                                 |
| --------------------- | ------------------------------------- | ----------------------------------------------------- |
| **Tag name length**   | 1-512 characters                      | Minimum 1 character, maximum 512                      |
| **Tag value length**  | 1-256 characters                      | Minimum 1 character, maximum 256                      |
| **Tags per resource** | 50 tags                               | Includes default tags (4) + custom tags (max 46)      |
| **Reserved prefixes** | `microsoft.*`, `azure.*`, `windows.*` | Cannot use these prefixes in tag names                |
| **Case sensitivity**  | Case-insensitive for lookup           | `CostCenter` and `costcenter` are treated as same tag |

### Tag Name Restrictions

**Valid Characters:**

- Letters (a-z, A-Z)
- Numbers (0-9)
- Special characters: `_`, `-`, `.`, `:`

**Invalid Characters:**

- `<`, `>`, `%`, `&`, `\`, `?`, `/`

**Examples:**

```json
{"Cost-Center": "CC-12345"}         ✅ Valid
{"Cost_Center": "CC-12345"}         ✅ Valid
{"Cost.Center": "CC-12345"}         ✅ Valid
{"Cost/Center": "CC-12345"}         ❌ Invalid (/)
{"microsoft.internal": "value"}     ❌ Invalid (reserved prefix)
```

### Tag Value Restrictions

**Valid Values:**

- Any UTF-8 string up to 256 characters
- Spaces allowed
- Empty values **not allowed**

**Examples:**

```json
{"Owner": "Team Alpha (Cloud Ops)"}     ✅ Valid
{"CostCenter": ""}                      ❌ Invalid (empty)
{"Description": "AI agent for customer support automation"}  ✅ Valid
```

---

## Common Use Cases

### Use Case 1: Financial Cost Allocation

**Organization Requirement:** Track Azure costs by cost center and charge back to departments.

**Tags Needed:**

```json
{
  "CostCenter": "CC-12345",
  "Department": "Engineering",
  "BillingCode": "PROJ-2025-AI",
  "BudgetOwner": "john.doe@company.com"
}
```

**Azure Cost Management Query:**

```kusto
// Group costs by CostCenter tag
Cost
| where TimeGenerated >= ago(30d)
| extend CostCenter = tostring(Tags["CostCenter"])
| summarize TotalCost = sum(Cost) by CostCenter
| order by TotalCost desc
```

### Use Case 2: Compliance and Security

**Organization Requirement:** Tag resources with compliance classifications for auditing.

**Tags Needed:**

```json
{
  "Compliance": "PCI-DSS",
  "DataClassification": "Confidential",
  "EncryptionRequired": "Yes",
  "AuditRetention": "7years"
}
```

**Azure Policy Check:**

```bash
# Find all PCI-DSS resources without encryption
az resource list \
  --tag Compliance=PCI-DSS \
  --query "[?tags.EncryptionRequired=='Yes' && properties.encryption==null]"
```

### Use Case 3: Environment Lifecycle Management

**Organization Requirement:** Automatically delete dev/test resources older than 30 days.

**Tags Needed:**

```json
{
  "Environment": "dev",
  "AutoDelete": "30days",
  "ExpirationDate": "2025-12-31",
  "PreserveAfterExpiration": "No"
}
```

**Azure Automation Runbook:**

```python
# Pseudocode for cleanup automation
resources = az.resources.list(tag_filter={"AutoDelete": "30days"})
for resource in resources:
    if resource.created_date < (now() - 30days):
        az.resource.delete(resource.id)
```

### Use Case 4: Multi-Team Ownership

**Organization Requirement:** Identify resource owners for incident response.

**Tags Needed:**

```json
{
  "Owner": "TeamAlpha",
  "ContactEmail": "alpha@company.com",
  "OnCallTeam": "CloudOps",
  "EscalationTeam": "PlatformEngineering"
}
```

**Incident Response Query:**

```bash
# Find owner contact for failing resource
az resource show --ids $RESOURCE_ID \
  --query "tags.{Owner:Owner,Contact:ContactEmail,OnCall:OnCallTeam}"
```

### Use Case 5: Project Portfolio Management

**Organization Requirement:** Track all resources for specific business initiatives.

**Tags Needed:**

```json
{
  "BusinessUnit": "CloudMigration",
  "Initiative": "AI-First-2025",
  "Phase": "Pilot",
  "ProjectManager": "jane.smith@company.com",
  "StartDate": "2025-01-01"
}
```

**Portfolio Report:**

```bash
# Get all resources for AI-First-2025 initiative across subscription
az resource list \
  --tag Initiative=AI-First-2025 \
  --query "[].{Name:name,Type:type,Phase:tags.Phase,Cost:properties.cost}"
```

---

## Examples

### Example 1: Minimal Custom Tags

**Scenario:** Just need cost center tracking.

**Workflow Input:**

```yaml
custom_tags: { "CostCenter": "CC-12345" }
```

**Result (Total 5 tags):**

```json
{
  "Environment": "dev", // Default
  "Project": "hello-world-python", // Default
  "ManagedBy": "GitHubActions", // Default
  "CreatedDate": "2025-12-02T10:30:00Z", // Default
  "CostCenter": "CC-12345" // Custom
}
```

### Example 2: Standard Enterprise Tags

**Scenario:** Full enterprise governance tagging policy.

**Workflow Input:**

```yaml
custom_tags:
  {
    "CostCenter": "CC-12345",
    "Owner": "TeamAlpha",
    "Department": "Engineering",
    "BusinessUnit": "CloudOps",
    "Compliance": "SOC2",
    "DataClassification": "Internal",
  }
```

**Result (Total 10 tags):**

```json
{
  "Environment": "dev",
  "Project": "customer-support-agent",
  "ManagedBy": "GitHubActions",
  "CreatedDate": "2025-12-02T10:30:00Z",
  "CostCenter": "CC-12345",
  "Owner": "TeamAlpha",
  "Department": "Engineering",
  "BusinessUnit": "CloudOps",
  "Compliance": "SOC2",
  "DataClassification": "Internal"
}
```

### Example 3: Maximum Custom Tags

**Scenario:** Comprehensive tagging for complex organization.

**Workflow Input:**

```yaml
custom_tags:
  {
    "CostCenter": "CC-12345",
    "Owner": "TeamAlpha",
    "Department": "Engineering",
    "BusinessUnit": "CloudOps",
    "Compliance": "PCI-DSS",
    "DataClassification": "Confidential",
    "BillingCode": "PROJ-2025-AI",
    "ContactEmail": "alpha@company.com",
    "OnCallTeam": "CloudOps",
    "EscalationTeam": "PlatformEngineering",
    "ProjectManager": "jane.smith@company.com",
    "Initiative": "AI-First-2025",
    "Phase": "Pilot",
    "StartDate": "2025-01-01",
    "EndDate": "2025-12-31",
    "AutoDelete": "No",
    "BackupRequired": "Yes",
    "DRTier": "Tier2",
    "MaintenanceWindow": "Sunday-2AM-6AM",
    "SLA": "99.9%",
    "CriticalityLevel": "High",
    "ApplicationID": "APP-5678",
    "ServiceOwner": "CloudTeam",
    "TechnicalOwner": "john.doe@company.com",
    "Approver": "director@company.com",
    "ChangeRequest": "CHG-2025-1234",
    "ConfigItem": "CI-2025-5678",
    "AssetID": "ASSET-98765",
    "PurchaseOrder": "PO-2025-4321",
    "Vendor": "Microsoft",
    "LicenseType": "Enterprise",
    "SecurityZone": "DMZ",
    "NetworkSegment": "VLAN-100",
    "FirewallRule": "FW-RULE-456",
    "BackupRetention": "30days",
    "LogRetention": "90days",
    "MonitoringEnabled": "Yes",
    "AlertingEnabled": "Yes",
    "PatchingSchedule": "Monthly",
    "VulnerabilityScanEnabled": "Yes",
    "PenetrationTestDate": "2025-06-01",
    "ComplianceAuditDate": "2025-11-15",
    "LastReviewDate": "2025-12-01",
    "NextReviewDate": "2026-01-01",
    "DecommissionDate": "2027-12-31",
    "Notes": "Production AI agent for customer support automation",
  }
```

**Result (Total 50 tags - Azure maximum):**

- 4 default tags
- 46 custom tags

---

## Validation and Error Handling

### Automatic Validation

The workflows include comprehensive validation that checks:

✅ **JSON Syntax** - Valid JSON format  
✅ **Tag Name Length** - 1-512 characters  
✅ **Tag Value Length** - 1-256 characters  
✅ **Total Tag Count** - Maximum 50 tags (including 4 defaults)  
✅ **Empty Values** - No empty strings allowed

### Validation Examples

**Valid:**

```json
{ "CostCenter": "CC-12345", "Owner": "TeamAlpha" }
```

✅ Passes all validation checks

**Invalid - Bad JSON:**

```json
{ "CostCenter": "CC-12345" }
```

❌ Error: Invalid JSON format in custom_tags parameter  
Expected format: {"Key1":"Value1","Key2":"Value2"}

**Invalid - Tag Name Too Long:**

```json
{
  "ThisIsAnExtremelyLongTagNameThatExceedsFiveHundredAndTwelveCharacters...": "Value"
}
```

❌ Error: Tag names must be 1-512 characters

**Invalid - Empty Value:**

```json
{ "CostCenter": "" }
```

❌ Error: Tag values must be 1-256 characters

**Invalid - Too Many Tags:**

```json
{"Tag1":"Value1","Tag2":"Value2",...,"Tag47":"Value47"}
```

❌ Error: Maximum 50 tags allowed (including 4 default tags)  
Custom tags: 47, Total: 51

### Error Messages and Remediation

| Error                                 | Cause                       | Fix                                                        |
| ------------------------------------- | --------------------------- | ---------------------------------------------------------- |
| "Invalid JSON format"                 | Syntax error in JSON        | Use online validator, check quotes and commas              |
| "Tag names must be 1-512 characters"  | Tag name too long or empty  | Shorten tag name to 512 characters or less                 |
| "Tag values must be 1-256 characters" | Tag value too long or empty | Shorten value to 256 characters or provide non-empty value |
| "Maximum 50 tags allowed"             | Too many custom tags        | Remove tags or combine related tags                        |

---

## Best Practices

### 1. **Use Consistent Naming Conventions** 📝

**Good:**

```json
{
  "CostCenter": "CC-12345",
  "BusinessUnit": "CloudOps",
  "ProjectCode": "PROJ-2025"
}
```

- PascalCase for tag names
- Prefix codes (CC-, PROJ-, etc.)
- Consistent date formats

**Bad:**

```json
{ "cost_center": "12345", "BU": "cloud ops", "project": "ai first 2025" }
```

- Mixed conventions
- No prefixes
- Inconsistent formatting

### 2. **Plan for Searchability** 🔍

**Good:**

```json
{ "Environment": "dev", "CostCenter": "CC-12345", "Owner": "TeamAlpha" }
```

- Short, predictable values
- Easy to filter and query

**Bad:**

```json
{ "Environment": "Development Environment for Team Alpha (Dec 2025)" }
```

- Long descriptions
- Hard to query consistently

### 3. **Document Your Tagging Strategy** 📖

Create a tagging policy document:

```markdown
## Company Tagging Policy

### Required Tags (All Resources)

- CostCenter: Format CC-XXXXX
- Owner: Team name (no spaces)
- Environment: dev | test | prod

### Optional Tags

- Compliance: PCI-DSS | SOC2 | HIPAA
- DataClassification: Public | Internal | Confidential
```

### 4. **Use Tag Inheritance Wisely** 🏗️

Tags applied to the resource group are inherited by child resources:

- Apply broad organizational tags at RG level
- Apply specific technical tags at resource level

### 5. **Automate Tag Governance** 🤖

Use Azure Policy to enforce tagging:

```json
{
  "policyRule": {
    "if": {
      "field": "tags['CostCenter']",
      "exists": "false"
    },
    "then": {
      "effect": "deny"
    }
  }
}
```

### 6. **Review Tags Regularly** 🔄

- Quarterly review of tag usage
- Remove obsolete tags
- Update tag values as needed
- Archive historical tag data

---

## Troubleshooting

### Problem: Tags not appearing in Azure Portal

**Check 1: Workflow Completed Successfully**

```bash
# Verify workflow ran without errors
gh run list --workflow "Deploy New Agent Project"
```

**Check 2: Tags on Resource Group**

```bash
az group show --name "rg-hello-world-python-dev" --query tags
```

**Check 3: Tags on Individual Resources**

```bash
az resource list --resource-group "rg-hello-world-python-dev" \
  --query "[].{Name:name,Tags:tags}"
```

### Problem: Custom tags validation failing

**Solution:** Test JSON locally first:

```bash
echo '{"CostCenter":"CC-12345"}' | jq empty && echo "Valid" || echo "Invalid"
```

### Problem: Reaching 50 tag limit

**Solution:** Consolidate tags or use tag values for categories:

```json
// Instead of:
{"Backup":"Yes","Monitoring":"Yes","Patching":"Yes","Logging":"Yes"}

// Use:
{"Automation":"Backup,Monitoring,Patching,Logging"}
```

---

## Resources

### Azure Documentation

- [Azure Resource Tagging](https://learn.microsoft.com/azure/azure-resource-manager/management/tag-resources)
- [Azure Policy for Tags](https://learn.microsoft.com/azure/governance/policy/samples/built-in-policies#tags)
- [Azure Cost Management Tags](https://learn.microsoft.com/azure/cost-management-billing/costs/enable-tag-inheritance)

### Internal Guides

- [Workflow Usage Guide](WORKFLOW_USAGE_GUIDE.md)
- [RBAC Configuration Guide](RBAC_CONFIGURATION_GUIDE.md)
- [Workflow Parameters Reference](WORKFLOW_PARAMETERS_REFERENCE.md)

### Tools

- [JSONLint Validator](https://jsonlint.com/)
- [Azure Resource Graph Explorer](https://portal.azure.com/#view/HubsExtension/ArgQueryBlade)
- [Azure Cost Management](https://portal.azure.com/#view/Microsoft_Azure_CostManagement/Menu/~/overview)

---

**Questions or Issues?**

- 📧 Email: ai-landing-zone-support@example.com
- 💬 Teams: AI Landing Zone Support Channel
- 🐛 GitHub Issues: [Create Issue](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues/new)
