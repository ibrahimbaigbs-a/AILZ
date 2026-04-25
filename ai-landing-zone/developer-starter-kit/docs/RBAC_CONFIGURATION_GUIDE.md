# RBAC Configuration Guide for GitHub Actions Workflows

**Version:** 1.0  
**Last Updated:** December 2, 2025  
**Estimated Reading Time:** 15-18 minutes  
**Difficulty Level:** ⭐⭐ Intermediate

---

## 📚 Table of Contents

- [What is RBAC?](#what-is-rbac)
- [Glossary of Terms](#glossary-of-terms)
- [Why Automatic RBAC Assignment?](#why-automatic-rbac-assignment)
- [Owner Role Assignment Overview](#owner-role-assignment-overview)
- [Security Group Requirements](#security-group-requirements)
- [How RBAC Assignment Works](#how-rbac-assignment-works)
- [Verification Steps](#verification-steps)
- [Troubleshooting](#troubleshooting)
- [Manual RBAC Configuration](#manual-rbac-configuration)
- [Security Best Practices](#security-best-practices)
- [Advanced RBAC Scenarios](#advanced-rbac-scenarios)
- [Resources](#resources)

---

## What is RBAC?

**Role-Based Access Control (RBAC)** is Azure's authorization system that controls who can access Azure resources and what they can do with those resources.

**In Simple Terms:** RBAC is like giving someone a key to a building with specific permissions:

- 🔑 **Reader** - Can look but not touch (read-only)
- 🔧 **Contributor** - Can use and modify but can't give access to others
- 👑 **Owner** - Full control including giving access to others

The workflows automatically assign the **Owner** role to your security group on the resource group, giving your team full control over all deployed resources.

---

## 📚 Glossary of Terms

| Term                  | Definition                                                                             |
| --------------------- | -------------------------------------------------------------------------------------- |
| **RBAC**              | Role-Based Access Control - Azure's permission system for resource access              |
| **Owner Role**        | Built-in Azure role with full permissions including granting access to others          |
| **Security Group**    | Azure AD (Entra ID) group containing users who need access to resources                |
| **Object ID**         | Unique identifier (GUID) for Azure AD users, groups, or service principals             |
| **Service Principal** | Identity used by workflows/automation to authenticate with Azure                       |
| **Role Assignment**   | Link between an identity (who), a role (what), and a scope (where)                     |
| **Scope**             | The level at which permissions apply (subscription, resource group, resource)          |
| **Propagation Delay** | Time for Azure to fully apply permissions across all services (typically 5-10 seconds) |

---

## Why Automatic RBAC Assignment?

### Problem Without RBAC

**Scenario:** Workflow deploys resources, but your team can't access them.

```bash
# Team member tries to access Storage Account
az storage account show --name stmyprojectdev --resource-group rg-myproject-dev

# Error: Principal does not have authorization to perform action
```

**Impact:**

- ❌ Manual RBAC assignment needed after every deployment
- ❌ Deployment delays while waiting for access
- ❌ Security risk if permissions forgotten
- ❌ Inconsistent access across teams

### Solution With Automatic RBAC

**Scenario:** Workflow deploys resources AND grants Owner role to your security group.

```bash
# Workflow automatically assigns:
az role assignment create \
  --assignee "12345678-1234-1234-1234-123456789abc" \
  --role "Owner" \
  --scope "/subscriptions/.../resourceGroups/rg-myproject-dev"
```

**Benefits:**

- ✅ **Immediate Access** - Team can access resources as soon as deployment completes
- ✅ **Consistent Permissions** - Same access for all team members in the group
- ✅ **Audit Trail** - Clear record of who granted access and when
- ✅ **Automation** - No manual steps after deployment

---

## Owner Role Assignment Overview

### What is the Owner Role?

The **Owner** role is the highest built-in Azure role with these permissions:

| Permission                 | Owner | Contributor | Reader |
| -------------------------- | ----- | ----------- | ------ |
| Read resources             | ✅    | ✅          | ✅     |
| Create/modify resources    | ✅    | ✅          | ❌     |
| Delete resources           | ✅    | ✅          | ❌     |
| Manage RBAC (grant access) | ✅    | ❌          | ❌     |
| Assign Azure policies      | ✅    | ❌          | ❌     |
| Create resource locks      | ✅    | ❌          | ❌     |

**Why Owner Instead of Contributor?**

For AI agent projects, teams need to:

- Grant access to new team members (requires Owner)
- Assign managed identities to resources (requires Owner)
- Configure private endpoints with DNS (requires Owner)
- Set up service-to-service authentication (requires Owner)

### Scope of Assignment

The Owner role is assigned at the **resource group** level, meaning:

✅ **Full control over:**

- Resource group itself
- All resources inside the resource group
- Tags, policies, and locks on the resource group
- RBAC assignments within the resource group

❌ **No control over:**

- Other resource groups in the subscription
- Subscription-level settings
- Other subscriptions

**Example:**

```
Subscription: prod-sub-12345
  ├─ Resource Group: rg-myproject-dev  ← Owner role HERE
  │  ├─ Storage Account: stmyprojectdev
  │  ├─ AI Foundry: aif-myproject-dev
  │  └─ Cosmos DB: cosmos-myproject-dev
  └─ Resource Group: rg-otherproject-dev  ← No access
```

---

## Security Group Requirements

### What is a Security Group?

A **Security Group** (Azure AD group) is a collection of users who need access to resources.

**Example:**

```
Security Group: "AI-Landing-Zone-Developers"
  ├─ alice@company.com
  ├─ bob@company.com
  └─ charlie@company.com
```

When the Owner role is assigned to this group, **all members** get Owner permissions.

### Creating a Security Group

**Option 1: Azure Portal**

1. Navigate to [Azure Active Directory](https://portal.azure.com/#view/Microsoft_AAD_IAM/ActiveDirectoryMenuBlade/~/Overview)
2. Click **Groups** > **New group**
3. Select **Security** as group type
4. Enter group name (e.g., `AI-Landing-Zone-Developers`)
5. Add members
6. Click **Create**
7. Copy the **Object ID** (GUID format)

**Option 2: Azure CLI**

```bash
# Create security group
az ad group create \
  --display-name "AI-Landing-Zone-Developers" \
  --mail-nickname "ai-devs" \
  --description "Developers with access to AI Landing Zone projects"

# Add members
az ad group member add \
  --group "AI-Landing-Zone-Developers" \
  --member-id "user-object-id"

# Get Object ID for workflow parameter
az ad group show \
  --group "AI-Landing-Zone-Developers" \
  --query "id" -o tsv
```

**Output:**

```
12345678-1234-1234-1234-123456789abc
```

### Best Practices for Security Groups

1. **Use Descriptive Names**

   - ✅ `AI-Landing-Zone-Developers-Prod`
   - ❌ `Group1`

2. **Separate by Environment**

   - `AI-Landing-Zone-Developers-Dev`
   - `AI-Landing-Zone-Developers-Test`
   - `AI-Landing-Zone-Developers-Prod`

3. **Document Group Purpose**

   - Add description in Azure AD
   - Document in team wiki/docs

4. **Regular Access Reviews**

   - Quarterly review of group members
   - Remove members who left team/company
   - Use Azure AD Access Reviews feature

5. **Use Nested Groups (Optional)**
   ```
   AI-Landing-Zone-Prod-Owners
     ├─ Team-Alpha-Members (nested group)
     ├─ Team-Beta-Members (nested group)
     └─ Platform-Team-Members (nested group)
   ```

---

## How RBAC Assignment Works

### Workflow Automation Flow

```mermaid
graph TD
    A[Workflow starts] --> B[Deploy resource group]
    B --> C[Assign Owner role to security group]
    C --> D[Wait 5 seconds for propagation]
    D --> E[Verify role assignment]
    E --> F{Verification successful?}
    F -->|Yes| G[Continue deployment]
    F -->|No| H[Log warning, continue anyway]
    G --> I[Deploy resources]
    H --> I
```

### Step-by-Step Process

**Step 1: Resource Group Creation**

```bash
az group create \
  --name "rg-myproject-dev" \
  --location "westus" \
  --tags "Environment=dev" "Project=myproject" "ManagedBy=GitHubActions"
```

**Step 2: Owner Role Assignment**

```bash
az role assignment create \
  --assignee "12345678-1234-1234-1234-123456789abc" \
  --role "Owner" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-dev"
```

**Step 3: Propagation Delay**

```bash
sleep 5  # Wait for Azure RBAC propagation
```

**Step 4: Verification**

```bash
az role assignment list \
  --assignee "12345678-1234-1234-1234-123456789abc" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-dev" \
  --role "Owner"
```

**Step 5: Continue Deployment**

- If verification succeeds: ✅ Continue normally
- If verification fails: ⚠️ Log warning, continue (graceful degradation)

### Error Handling

The workflows include robust error handling:

**Scenario 1: RBAC Assignment Fails**

```bash
# Workflow logs:
WARNING: Failed to assign Owner role to security group
ERROR: Insufficient privileges to assign roles
NOTICE: Resources will be deployed but manual RBAC assignment required
```

**Scenario 2: Verification Fails (Propagation Delay)**

```bash
# Workflow logs:
WARNING: Could not verify Owner role assignment
NOTICE: Role may not have propagated yet (can take up to 30 seconds)
NOTICE: Continuing deployment - verify access manually after deployment
```

**Scenario 3: Invalid Object ID**

```bash
# Workflow logs:
ERROR: Security Group Object ID not found
ERROR: Verify that '12345678-...' exists in Azure AD
NOTICE: Deployment will continue but RBAC assignment skipped
```

---

## Verification Steps

### Verify RBAC Assignment After Deployment

**Option 1: Azure Portal**

1. Navigate to [Resource Groups](https://portal.azure.com/#view/HubsExtension/BrowseResourceGroups)
2. Find your resource group (e.g., `rg-myproject-dev`)
3. Click **Access control (IAM)**
4. Click **Role assignments** tab
5. Search for your security group
6. Verify **Owner** role is listed

**Option 2: Azure CLI**

```bash
# List all role assignments for the resource group
az role assignment list \
  --resource-group "rg-myproject-dev" \
  --query "[?roleDefinitionName=='Owner'].{Principal:principalName,Role:roleDefinitionName}"
```

**Expected Output:**

```json
[
  {
    "Principal": "AI-Landing-Zone-Developers",
    "Role": "Owner"
  }
]
```

**Option 3: Verify User Access**

```bash
# Test as a user in the security group
az resource list --resource-group "rg-myproject-dev"

# Should list all resources without permission errors
```

### Verify Security Group Membership

**Check who has access:**

```bash
# List all members of security group
az ad group member list \
  --group "AI-Landing-Zone-Developers" \
  --query "[].{Name:displayName,Email:userPrincipalName}"
```

**Expected Output:**

```json
[
  { "Name": "Alice Smith", "Email": "alice@company.com" },
  { "Name": "Bob Jones", "Email": "bob@company.com" },
  { "Name": "Charlie Brown", "Email": "charlie@company.com" }
]
```

---

## Troubleshooting

### Problem 1: "Insufficient privileges to assign roles"

**Cause:** Service principal used by workflow lacks RBAC admin permissions.

**Solution:** Grant "User Access Administrator" role to service principal at subscription level.

```bash
# Get service principal Object ID from GitHub secret
# Then grant User Access Administrator role
az role assignment create \
  --assignee "<service-principal-object-id>" \
  --role "User Access Administrator" \
  --scope "/subscriptions/<subscription-id>"
```

**Verify:**

```bash
az role assignment list \
  --assignee "<service-principal-object-id>" \
  --scope "/subscriptions/<subscription-id>" \
  --query "[?roleDefinitionName=='User Access Administrator']"
```

### Problem 2: "Principal not found"

**Cause:** Security Group Object ID is incorrect or group doesn't exist.

**Solution:** Verify Object ID in Azure AD.

```bash
# Search for group by name
az ad group list --filter "displayName eq 'AI-Landing-Zone-Developers'" \
  --query "[].{Name:displayName,ObjectId:id}"
```

**Copy correct Object ID and update workflow parameter.**

### Problem 3: Role assignment succeeds but user can't access

**Cause 1:** User not in security group.

**Solution:**

```bash
# Add user to group
az ad group member add \
  --group "AI-Landing-Zone-Developers" \
  --member-id "<user-object-id>"

# Verify membership
az ad group member list \
  --group "AI-Landing-Zone-Developers" \
  --query "[?userPrincipalName=='alice@company.com']"
```

**Cause 2:** Propagation delay (Azure caching).

**Solution:** Wait 5-10 minutes, then refresh Azure Portal or re-authenticate.

```bash
# Clear Azure CLI cache
az account clear
az login

# Try accessing resource again
az resource list --resource-group "rg-myproject-dev"
```

**Cause 3:** User needs to re-authenticate.

**Solution:**

1. Sign out of Azure Portal
2. Sign back in
3. Retry accessing resource group

### Problem 4: "Authorization failed" when deploying resources

**Cause:** Owner role assigned but not yet propagated to all Azure services.

**Solution:** Wait 30 seconds and retry deployment.

```bash
# Manually retry resource deployment
az deployment group create \
  --resource-group "rg-myproject-dev" \
  --template-file "main.bicep" \
  --parameters "@parameters.json"
```

---

## Manual RBAC Configuration

### When Manual Configuration is Needed

1. **Service principal lacks RBAC permissions** - Can't automatically assign Owner role
2. **Custom role requirements** - Need specific permissions instead of Owner
3. **Compliance requirements** - Manual approval process for role assignments
4. **Multi-team scenarios** - Different teams need different permission levels

### Manual Owner Role Assignment

**Option 1: Azure Portal**

1. Go to [Resource Groups](https://portal.azure.com/#view/HubsExtension/BrowseResourceGroups)
2. Select resource group (e.g., `rg-myproject-dev`)
3. Click **Access control (IAM)**
4. Click **+ Add** > **Add role assignment**
5. Select **Owner** role
6. Click **Next**
7. Select **User, group, or service principal**
8. Click **+ Select members**
9. Search for your security group
10. Click **Select**
11. Click **Review + assign**

**Option 2: Azure CLI**

```bash
# Assign Owner role
az role assignment create \
  --assignee "12345678-1234-1234-1234-123456789abc" \
  --role "Owner" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-dev"

# Verify assignment
az role assignment list \
  --assignee "12345678-1234-1234-1234-123456789abc" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-dev"
```

**Option 3: PowerShell**

```powershell
# Assign Owner role
New-AzRoleAssignment `
  -ObjectId "12345678-1234-1234-1234-123456789abc" `
  -RoleDefinitionName "Owner" `
  -ResourceGroupName "rg-myproject-dev"

# Verify assignment
Get-AzRoleAssignment `
  -ObjectId "12345678-1234-1234-1234-123456789abc" `
  -ResourceGroupName "rg-myproject-dev"
```

---

## Security Best Practices

### Principle of Least Privilege

**❌ Don't:** Assign Owner to everyone

```bash
# Bad: Giving Owner to individual users
az role assignment create --assignee "alice@company.com" --role "Owner"
az role assignment create --assignee "bob@company.com" --role "Owner"
az role assignment create --assignee "charlie@company.com" --role "Owner"
```

**✅ Do:** Assign Owner to security group, control membership

```bash
# Good: One Owner assignment to security group
az role assignment create \
  --assignee "AI-Landing-Zone-Developers" \
  --role "Owner"

# Control access via group membership
az ad group member add --group "AI-Landing-Zone-Developers" --member-id "alice-object-id"
```

### Separation of Environments

**Best Practice:** Different security groups for different environments.

```bash
# Production environment - restricted access
az role assignment create \
  --assignee "AI-Landing-Zone-Prod-Owners" \
  --role "Owner" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-prod"

# Development environment - broader access
az role assignment create \
  --assignee "AI-Landing-Zone-Dev-Contributors" \
  --role "Contributor" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-dev"
```

### Regular Access Reviews

**Use Azure AD Access Reviews:**

1. Navigate to [Identity Governance](https://portal.azure.com/#view/Microsoft_AAD_ERM/DashboardBlade/~/Controls)
2. Click **Access reviews** > **+ New access review**
3. Select **Teams + Groups** > Select your security group
4. Configure review frequency (quarterly recommended)
5. Assign reviewers (team leads/managers)
6. Click **Start**

**Manual Review (Alternative):**

```bash
# Export current group members
az ad group member list \
  --group "AI-Landing-Zone-Developers" \
  --query "[].{Name:displayName,Email:userPrincipalName,ObjectId:id}" \
  -o table > access-review-2025-12.txt

# Review and remove inactive users
az ad group member remove \
  --group "AI-Landing-Zone-Developers" \
  --member-id "<user-object-id>"
```

### Monitor RBAC Changes

**Enable Activity Logs:**

```bash
# Query recent role assignments
az monitor activity-log list \
  --resource-group "rg-myproject-dev" \
  --start-time "2025-12-01T00:00:00Z" \
  --query "[?contains(operationName.value, 'Microsoft.Authorization/roleAssignments')]"
```

**Set Up Alerts:**

```bash
# Create alert for role assignment changes
az monitor metrics alert create \
  --name "RBAC-Changes-Alert" \
  --resource-group "rg-myproject-dev" \
  --condition "count Microsoft.Authorization/roleAssignments/write > 0" \
  --action email "security-team@company.com"
```

---

## Advanced RBAC Scenarios

### Scenario 1: Multi-Team Access with Different Permissions

**Requirement:** Team A needs Owner, Team B needs Contributor.

```bash
# Team A: Full Owner access
az role assignment create \
  --assignee "Team-A-Security-Group" \
  --role "Owner" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-dev"

# Team B: Contributor (can't manage RBAC)
az role assignment create \
  --assignee "Team-B-Security-Group" \
  --role "Contributor" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-dev"
```

### Scenario 2: Resource-Level Permissions

**Requirement:** Developers have Owner on resource group, but Read-only on production Storage Account.

```bash
# Owner on resource group
az role assignment create \
  --assignee "AI-Developers" \
  --role "Owner" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-prod"

# Reader on specific Storage Account (overrides Owner)
az role assignment create \
  --assignee "AI-Developers" \
  --role "Reader" \
  --scope "/subscriptions/sub-id/resourceGroups/rg-myproject-prod/providers/Microsoft.Storage/storageAccounts/stprod"
```

### Scenario 3: Time-Limited Access

**Requirement:** Grant temporary Owner access for 7 days using Privileged Identity Management (PIM).

```bash
# Requires Azure AD Premium P2

# Create eligible assignment (user must activate)
az rest --method PUT \
  --url "https://management.azure.com/subscriptions/sub-id/resourceGroups/rg-myproject-dev/providers/Microsoft.Authorization/roleEligibilityScheduleRequests/{guid}?api-version=2020-10-01" \
  --body '{
    "properties": {
      "roleDefinitionId": "/subscriptions/sub-id/providers/Microsoft.Authorization/roleDefinitions/Owner",
      "principalId": "user-object-id",
      "requestType": "AdminAssign",
      "scheduleInfo": {
        "expiration": {
          "type": "AfterDuration",
          "duration": "P7D"
        }
      }
    }
  }'
```

### Scenario 4: Service Principal with Custom Permissions

**Requirement:** Workflow needs RBAC admin but not resource deployment permissions.

```bash
# Create custom role
az role definition create --role-definition '{
  "Name": "RBAC Administrator",
  "Description": "Can assign roles but not deploy resources",
  "Actions": [
    "Microsoft.Authorization/roleAssignments/read",
    "Microsoft.Authorization/roleAssignments/write",
    "Microsoft.Authorization/roleAssignments/delete"
  ],
  "NotActions": [],
  "AssignableScopes": ["/subscriptions/sub-id"]
}'

# Assign custom role to service principal
az role assignment create \
  --assignee "<service-principal-object-id>" \
  --role "RBAC Administrator" \
  --scope "/subscriptions/sub-id"
```

---

## Resources

### Azure Documentation

- [Azure RBAC Overview](https://learn.microsoft.com/azure/role-based-access-control/overview)
- [Azure Built-in Roles](https://learn.microsoft.com/azure/role-based-access-control/built-in-roles)
- [Assign Azure Roles](https://learn.microsoft.com/azure/role-based-access-control/role-assignments-portal)
- [Troubleshoot Azure RBAC](https://learn.microsoft.com/azure/role-based-access-control/troubleshooting)
- [Azure AD Security Groups](https://learn.microsoft.com/azure/active-directory/fundamentals/how-to-manage-groups)
- [Privileged Identity Management](https://learn.microsoft.com/azure/active-directory/privileged-identity-management/pim-configure)

### Internal Guides

- [Workflow Usage Guide](WORKFLOW_USAGE_GUIDE.md)
- [Custom Tagging Guide](CUSTOM_TAGGING_GUIDE.md)
- [Workflow Parameters Reference](WORKFLOW_PARAMETERS_REFERENCE.md)

### Tools

- [Azure Portal - Access Control (IAM)](https://portal.azure.com/#view/HubsExtension/BrowseResourceGroups)
- [Azure AD Admin Center](https://aad.portal.azure.com/)
- [Azure Resource Graph Explorer](https://portal.azure.com/#view/HubsExtension/ArgQueryBlade)

---

**Questions or Issues?**

- 📧 Email: ai-landing-zone-support@example.com
- 💬 Teams: AI Landing Zone Support Channel
- 🐛 GitHub Issues: [Create Issue](https://github.com/mcaps-microsoft/ai-first-migrate-ailz/issues/new)
