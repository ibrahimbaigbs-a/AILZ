# Phase 1 CAF Naming and Tagging Implementation

**Version**: 1.0  
**Last Updated**: December 27, 2024  
**Status**: ✅ Implemented and Ready for Testing

## Overview

Phase 1 deployment now includes **full Cloud Adoption Framework (CAF) naming and tagging compliance**, addressing the architectural requirements while maintaining the minimal template approach that avoids the 174 MB compilation issue.

## What's New

### 1. **CAF-Compliant Resource Naming**

All Phase 1 resources now use CAF naming conventions via the `helpers/caf-naming` module:

- **Virtual Network**: `vnet-ailz-int-1-9-3-eus2-001`
- **Log Analytics**: `log-ailz-int-1-9-3-eus2-001`
- **Key Vault**: `kv-ailz-int-1-9-3-eus2-001-<random-suffix>`
- **Storage Account**: `stailzint193eus2001` (alphanumeric only)
- **AI Search**: `srch-ailz-int-1-9-3-eus2-001`

**Naming Components**:

- `prefix`: Global prefix (optional)
- `abbreviation`: Resource type (vnet, log, kv, st, srch)
- `workload`: Application workload (`ailz`)
- `environment`: Deployment environment (`int`, `dev`, `stg`, `prod`)
- `version`: Version identifier (`1-9-3`)
- `locationCode`: Azure region code (`eus2` for eastus2)
- `instance`: Instance number (`001`)
- `suffix`: Global suffix (optional)
- `separator`: Character separator (`-`)

### 2. **Global Resource Tagging**

All Phase 1 resources receive consistent tags from the parameter file:

```bicep
tags = {
  Environment: 'Integration'
  Agent: 'All'
  Owner: 'POD 4'
  Workstream: 'All'
  Version: '1.9.3'
  DeploymentMethod: 'Bicep'
  Phase: 'Phase 1 - Core Infrastructure'
}
```

Tags are automatically applied to:

- Virtual Network
- Log Analytics Workspace
- Key Vault
- Storage Account
- AI Search Service

### 3. **Bicepparam Configuration**

Migrated from JSON parameters to Bicep parameter file (`phase-1.bicepparam`):

**Benefits**:

- Strongly typed parameters (compile-time validation)
- IntelliSense support in VS Code
- Better integration with Bicep tooling
- Easier to maintain and version control
- Consistent with AI Landing Zone architecture

**Parameter Structure**:

```bicep
param deployToggles = { ... }       // Per-service toggles
param location = 'eastus2'          // Deployment region
param namingConfiguration = { ... } // CAF naming config
param tags = { ... }                // Global tags
```

### 4. **Location Code Mapping**

Automatic mapping of Azure regions to CAF location codes:

| Azure Region     | CAF Code                              |
| ---------------- | ------------------------------------- |
| eastus2          | eus2                                  |
| westus           | wus                                   |
| centralus        | cus                                   |
| northeurope      | neu                                   |
| westeurope       | weu                                   |
| southeastasia    | sea                                   |
| _(and 30+ more)_ | _(see helpers/caf-naming/main.bicep)_ |

## Implementation Details

### Template Architecture

**phase-1-minimal-v2.bicep** (182 lines):

1. **Imports**: CAF types from `common/types.bicep`
2. **Parameters**: `namingConfiguration`, `tags`, `deployToggles`, `location`
3. **CAF Naming Module**: Calls `helpers/caf-naming/main.bicep` with resource descriptors
4. **Variables**: Extracts CAF-generated names from naming module outputs
5. **Resource Modules**: Deploys VNet, Log Analytics, Key Vault, Storage, AI Search with CAF names/tags
6. **Outputs**: Resource IDs and names for downstream phases

### CAF Naming Integration

```bicep
// Define resource descriptors for CAF naming
var phase1NamingDescriptors = [
  { alias: 'virtualNetwork', abbreviation: 'vnet', fallback: '...' }
  { alias: 'logAnalytics', abbreviation: 'log', fallback: '...' }
  { alias: 'keyVault', abbreviation: 'kv', fallback: '...' }
  { alias: 'storageAccount', abbreviation: 'st', fallback: '...' }
  { alias: 'searchService', abbreviation: 'srch', fallback: '...' }
]

// Call CAF naming helper
module cafNaming './helpers/caf-naming/main.bicep' = {
  params: {
    baseName: namingConfiguration.?global.?workload ?? 'ailz'
    location: location
    namingConfiguration: namingConfiguration
    resourceDescriptors: phase1NamingDescriptors
    defaultTags: tags
  }
}

// Extract generated names
var vnetName = networkNameList[networkAliasIndex.virtualNetwork]
var kvName = networkNameList[networkAliasIndex.keyVault]
// ... (and so on)
```

### Workflow Updates

**deploy-ailz-bicep-phased.yml** changes:

1. **Template File**: `phase-1-minimal-v2.bicep` (CAF-compliant version)
2. **Parameters**: `phase-1.bicepparam` (bicepparam format)
3. **Deployment Command**:
   ```bash
   az deployment group create \
     --template-file ai-landing-zone/bicep/infra/phase-1-minimal-v2.bicep \
     --parameters ai-landing-zone/bicep/infra/phase-1.bicepparam \
     --parameters location="${LOCATION}"
   ```

## Template Size Verification

✅ **Compiled template size: 867 KB** (well under 4 MB Azure limit)

```powershell
# Compilation test
az bicep build --file phase-1-minimal-v2.bicep

# Size check
(Get-Item phase-1-minimal-v2.json).Length / 1KB
# Result: 867.54 KB
```

**Comparison**:

- ❌ `main.bicep`: 174 MB (exceeds all Azure limits)
- ✅ `phase-1-minimal.bicep`: 50 KB (basic, no CAF)
- ✅ `phase-1-minimal-v2.bicep`: 867 KB (CAF-compliant, still under limits)

## Configuration Customization

### Changing Workload Name

**File**: `phase-1.bicepparam`

```bicep
param namingConfiguration = {
  global: {
    workload: 'myapp' // Change from 'ailz' to 'myapp'
    // ...
  }
}
```

**Result**: `vnet-myapp-int-1-9-3-eus2-001`

### Changing Environment

```bicep
param namingConfiguration = {
  global: {
    environment: 'prod' // Change from 'int' to 'prod'
    // ...
  }
}
```

**Result**: `vnet-ailz-prod-1-9-3-eus2-001`

### Per-Resource Naming Override

```bicep
param namingConfiguration = {
  global: { ... }
  resources: {
    virtualNetwork: {
      component: 'hub' // Add component identifier
    }
  }
}
```

**Result**: `vnet-hub-ailz-int-1-9-3-eus2-001`

### Adding Custom Tags

```bicep
param tags = {
  Environment: 'Production'
  CostCenter: 'CC-12345'
  Project: 'AI Platform'
  ManagedBy: 'Platform Team'
  Compliance: 'PCI-DSS'
}
```

All Phase 1 resources will receive these tags.

## Testing Phase 1 Deployment

### 1. Validate Template Locally

```bash
cd ai-landing-zone/bicep/infra

# Compile template
az bicep build --file phase-1-minimal-v2.bicep

# Check for errors (BCP318 warnings are expected and safe)
az bicep build --file phase-1-minimal-v2.bicep 2>&1 | Select-String "Error"
```

### 2. Test Deployment via GitHub Actions

**Navigate to**:

```
https://github.com/mcaps-microsoft/ai-first-migrate-ailz/actions/workflows/deploy-ailz-bicep-phased.yml
```

**Click**: "Run workflow"

**Configure**:

- **environment**: `dev`
- **resource-group**: `rg-ailz-phase1-test`
- **location**: `eastus2`
- **deploy-phase-1**: ✅ Enabled
- **deploy-phase-2**: ❌ Disabled
- **deploy-phase-3**: ❌ Disabled
- _(disable all other phases)_

**Expected Results**:

- ✅ Resource group created
- ✅ CAF naming applied to all resources
- ✅ Tags applied to all resources
- ✅ Deployment completes successfully
- ✅ Resource names match CAF pattern

### 3. Verify CAF Naming

After deployment, check Azure Portal:

```bash
az resource list --resource-group rg-ailz-phase1-test --output table
```

**Expected Output**:

```
Name                                 ResourceGroup         Type
-----------------------------------  --------------------  ------------------------------
vnet-ailz-int-1-9-3-eus2-001        rg-ailz-phase1-test   Microsoft.Network/virtualNetworks
log-ailz-int-1-9-3-eus2-001         rg-ailz-phase1-test   Microsoft.OperationalInsights/workspaces
kv-ailz-int-1-9-3-eus2-001-abc123   rg-ailz-phase1-test   Microsoft.KeyVault/vaults
stailzint193eus2001                  rg-ailz-phase1-test   Microsoft.Storage/storageAccounts
srch-ailz-int-1-9-3-eus2-001        rg-ailz-phase1-test   Microsoft.Search/searchServices
```

### 4. Verify Tags

```bash
az resource show \
  --resource-group rg-ailz-phase1-test \
  --name vnet-ailz-int-1-9-3-eus2-001 \
  --resource-type Microsoft.Network/virtualNetworks \
  --query tags
```

**Expected Output**:

```json
{
  "Agent": "All",
  "DeploymentMethod": "Bicep",
  "Environment": "Integration",
  "Owner": "POD 4",
  "Phase": "Phase 1 - Core Infrastructure",
  "Version": "1.9.3",
  "Workstream": "All"
}
```

## Known Issues and Warnings

### BCP318 Warnings (Expected and Safe)

When compiling `phase-1-minimal-v2.bicep`, you'll see BCP318 warnings:

```
Warning BCP318: The value of type "module | null" may be null at the start of the deployment
```

**Why this happens**: Bicep's compile-time analysis can't verify that modules are deployed before outputs are accessed, even though the `deployToggles` ensure they exist.

**Is it a problem?**: ❌ No, these warnings are **safe to ignore** because:

1. Deployment toggles ensure modules exist before outputs are accessed
2. The `!= null` checks provide runtime safety
3. This is a known limitation of Bicep's static analysis
4. Deployment will succeed without errors

**Example**:

```bicep
// This pattern triggers BCP318 warnings but is functionally correct:
output vnetId string = deployToggles.virtualNetwork && vnet != null
  ? vnet.outputs.resourceId
  : ''
```

### Template Size Monitoring

While 867 KB is well under the 4 MB limit, monitor template size as you add features:

```powershell
# After making changes, recompile and check size
az bicep build --file phase-1-minimal-v2.bicep
(Get-Item phase-1-minimal-v2.json).Length / 1KB
```

**Size thresholds**:

- ✅ **< 1 MB**: Excellent (current: 867 KB)
- ⚠️ **1-2 MB**: Good, but monitor growth
- ⚠️ **2-3 MB**: Approaching limits, optimize if possible
- ❌ **> 3 MB**: Risk of hitting Azure limits

## Next Steps

### Phase 2-6 CAF Implementation

Replicate this CAF architecture for remaining phases:

1. **Phase 2**: Cosmos DB, Container Apps, App Insights, NSGs
2. **Phase 3**: JumpVM, Bastion, Management services
3. **Phase 4**: Firewall, Network Security
4. **Phase 5**: Application Gateway, WAF
5. **Phase 6**: Bot Service, Power Platform, API Management

Each phase will follow the same pattern:

- Create `phase-N-minimal-v2.bicep` with CAF naming
- Create `phase-N.bicepparam` with configuration
- Update workflow to use CAF templates
- Verify template size < 4 MB

### Documentation Updates

- [ ] Update main README.md with CAF naming examples
- [ ] Create CAF naming quick reference guide
- [ ] Document tag strategy and governance
- [ ] Add troubleshooting guide for BCP318 warnings

### Testing Strategy

1. **Unit Testing**: Validate each phase template compiles successfully
2. **Integration Testing**: Deploy Phase 1 → 2 → 3 sequentially
3. **Naming Validation**: Verify all resources follow CAF conventions
4. **Tag Validation**: Confirm tags applied consistently
5. **Rollback Testing**: Test idempotent re-deployment

## Conclusion

Phase 1 now provides:

✅ **CAF naming compliance** - All resources follow Azure naming conventions  
✅ **Global tagging** - Consistent tags across all resources  
✅ **Bicepparam configuration** - Strongly typed, maintainable parameters  
✅ **Minimal template size** - 867 KB (vs 174 MB)  
✅ **Architectural alignment** - Matches main.bicep patterns  
✅ **Deployment automation** - GitHub Actions workflow ready

**Status**: Ready for Phase 1 deployment testing.

**Next Action**: Trigger GitHub Actions workflow with Phase 1 enabled to validate CAF naming and tagging in live deployment.
