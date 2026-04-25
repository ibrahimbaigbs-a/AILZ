---
applyTo: "**,**/*.bicep, **/*.tf, **/*.md, **/*.ps1, **/*.sh, **/*.yaml, **/*.yml, **/*.json, **/*.jsonc, **/*.ts, **/*.js, **/*.py, **/*.java, **/*.go, **/*.rb, **/*.cpp, **/*.cs, **/*.xml, **/*.ini, **/*.cfg, **/*.conf, **/*.env"
description: "Rules to follow when extending the AI Landing Zone solution with new Azure resources, services, features, properties, and capabilities."
---

## Extensibility Rules

- Respect and adhere to the existing design `ai-landing-zone` patterns.
- Keep additions of new Azure resources, services, features, properties and capabilities as non-invasive as possible so they integrate cleanly with the current code base.
- Avoid modifying existing Azure Verified Modules (AVM) and their specifications unless required to implement the requirements.
- Avoid modifying existing deployment files, modules,types, components, scripts, helpers, and wrappers unless required to implement the requirements.
- Follow the sequence and ordering already established in Bicep and Terraform files (for example numbered lists, comments, and content structure).
- Do not add inline Azure resources in Bicep main deployment files; rely on wrapper modules as already implemented.
- Add Azure Verified Modules using the existing content structure and avoid inline resources unless an AVM is unavailable for the required resource.
- For Terraform always run `terraform fmt`, `terraform init` and `terraform plan` to ensure the changes applied are valid and do not introduce any syntax or logical errors.
- The `terraform.exe` and `terraform-docs.exe` can be found under the `.tools` directory.
- For Bicep always run `bicep build` and `bicep lint` to ensure the changes applied are valid and do not introduce any syntax or logical errors.
- Ensure all new Azure resources are added to both Bicep and Terraform implementations.
- Ensure all new Azure resources are configurable via parameters and deployment toggles.
- Ensure to always commit and push changes with a comprehensive and detailed commit message explaining the changes made.

## Design Rules

- Integrate all new Azure resources via deployment toggles and parameters in line with the current design.
- Ensure deployment and configuration of existing and new Azure resources remain configurable from a central point for ease of use by non-technical users.
- Implement new Azure resources in both Azure Bicep and Terraform templates while following existing design principles.
- Verify implementation following Microsoft Official documentation when applicable to ensure the solution strictly adheres to best practices and patterns.
- Maintain strict consistency between Azure Bicep and Terraform templates for predictable deployments.
- Ensure to always update `README.md`, `how_to_use.md`, `examples.md`, `defaults.md`, `parameters.md`, and any other relevant documentation for Bicep and Terraform to cover new resources, parameters, and deployment options when applicable.
- Ensure to always update `CHANGELOG.md` for Bicep and Terraform to document new features, changes, fixes, and breaking changes when applicable.
- Ensure to always update `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` with details of the changes made, including new resources, parameters, deployment options, and any other relevant information for both Bicep and Terraform implementations.
- Ensure to always query and analyze existing implementation notes, consistency reports, changelogs, and any other relevant documentation under the `ai-landing-zone/logs` folder and the `ai-landing-zone/docs` folder to fully understand the current state of the solution before implementing any changes.

## Troubleshooting and Analysis Rules

- When the user prompt includes the keyword 'troubleshoot', 'fix', 'analyze', 'deployment errors''errors', or 'issues', get all committed changes during the day, then analyze all the changes implemented so far in any `.md` file, consistency reports and implementation notes under the `ai-landing-zone/logs` folder and in `CHANGELOG.md` to fully ground the analysis and determine root cause and remediation strategy.
- Ensure to always verify potential misconfigurations against Microsoft official documentation and best practices when applicable.
- Ensure to always provide a detailed remediation strategy and fixes for the user to implement in both Bicep and Terraform implementations.
- Ensure to always provide a comprehensive analysis of the root cause for the user to understand the rationale behind the suggested remediation strategy and fixes.
- When providing remediation strategies and fixes, ensure to always follow the Extensibility Rules and Design Rules outlined in this file.

## Daily Completion Rules

- When the user prompt includes the keyword 'done for today', make sure to get all the changes committed during the day, then execute the Design Rules as applicable, then generate a new CONSISTENCY AUDIT report under the `ai-landing-zone/logs` folder to summarize all the changes made during the day for both Bicep and Terraform implementations following the same naming convention pattern of existing reports. Then proceed to update the `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` file with the content of the CONSISTENCY AUDIT report. Finally, end the response by confirming that all changes have been committed and the implementation notes have been updated.

## Documentation Archiving Rules

- When the user prompt includes the keyword 'archive documentation', 'archive outdated docs', or 'cleanup documentation', perform a comprehensive audit of all documentation files in the `ai-landing-zone/docs` and `ai-landing-zone/logs` directories to identify outdated or redundant documents.
- Create a `DOCUMENTATION_CLEANUP_AUDIT_YYYY-MM-DD.md` report in the `ai-landing-zone/logs` folder documenting all files recommended for archiving, organized by category (deployment troubleshooting, implementation plans, consistency audits, requirements verification, etc.).
- Archive outdated documents by moving them to organized archive directories under `ai-landing-zone/docs/archive/` and `ai-landing-zone/logs/archive/` with subdirectories by category and date (e.g., `deployment-troubleshooting/2025-11/`, `implementation-plans/2025-11/`).
- NEVER delete archived files - always move them to preserve historical context and troubleshooting knowledge.
- Documents to consider for archiving include:
  - **Deployment Troubleshooting**: Resolved deployment failure analyses and fixes
  - **Implementation Plans**: Feasibility analyses and plans for features now fully implemented
  - **Consistency Audits**: Superseded versions (keep only final/end-of-day versions in active logs)
  - **Requirements Verification**: Outdated reports (keep only the latest version in active logs)
  - **Superseded Documentation**: Any document that has been replaced by newer versions or implementations
- Documents to KEEP in active directories:
  - Current user guides and troubleshooting documentation
  - Latest verification and audit reports (final/end-of-day versions only)
  - Active reference documentation (architecture, cost optimization, etc.)
  - Root cause analyses with ongoing relevance
  - Feasibility analyses containing design decisions for current implementations
- Create an `archive/README.md` file providing:
  - Archive structure and organization
  - Navigation guidance for archived files
  - Archive maintenance policy
  - Instructions for accessing and restoring archived files
- After archiving, generate a summary showing:
  - Total files archived by category
  - Archive directory structure created
  - Repository hygiene improvements (before/after file counts)
  - Documentation preservation confirmation (zero deletions)
- Commit all archiving changes with a detailed commit message documenting the archiving action, categories, and file counts.
- Update `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` with a summary of the archiving activity.

## Requirements Verification Rules

- When the user prompt includes the keyword 'verify requirements', make sure to verify that All the Requirements specified in `AI_Landing_Zone_Requirements.instructions.md` have been fully implemented in both Bicep and Terraform implementations.
- Analyze the current state of both Bicep and Terraform implementations to determine which requirements have been fully implemented, which ones are partially implemented, and which ones are not yet implemented.
- Ensure to follow the Parity Verification and Code Archaeology Rules outlined in this file to accurately assess the implementation status of each requirement.
- Analyze all existing verification reports under the `ai-landing-zone/logs` folder to determine if they are up to date and accurately reflect the current state of the implementations.
- If any verification reports are found to be outdated or inaccurate, ensure to re-verify the requirements following the Parity Verification and Code Archaeology Rules outlined in this file.
- Ensure to always generate a new `ai-landing-zone/logs/REQUIREMENTS_VERIFICATION_REPORT_YYYY-MM-DD.md` to comprehensively document the verification process, detailing which requirements have been met and which ones are still pending, along with any necessary remediation steps to achieve full compliance.

## Requirements Implementation Rules

- Before implementing any requirements, analyze all existing documentation under the `ai-landing-zone/logs` folder to determine if they are up to date and accurately reflect the current state of the implementations.
- If any implementation notes, consistency reports, verification reports, or parity reports are found to be outdated or inaccurate, ensure to re-verify the requirements following the Parity Verification and Code Archaeology Rules outlined in this file.
- Before implementing any requirements, ensure to conduct a thorough feasibility analysis to determine which requirements can be implemented within the current design and architecture constraints of both Bicep and Terraform implementations.
- To conduct the feasibility analysis, ensure to review all existing implementation notes, consistency reports, verification reports, parity reports, changelogs, and any other relevant documentation under the `ai-landing-zone/logs` folder and the `ai-landing-zone/docs` folder to fully understand the current state of the solution.
- To conduct the feasibility analysis, ensure to review Microsoft official documentation, GitHub official documentation, public GitHub repositories, and other relevant sources and best practices when applicable to determine if the requirements can be implemented within the current design and architecture constraints.
- When the user prompt includes the keyword 'implement requirements', make sure to get all the requirements specified in `AI_Landing_Zone_Requirements.instructions.md`, then proceed to implement any missing requirements in both Bicep and Terraform implementations following the Extensibility Rules and Design Rules outlined in this file.
- Ensure to always update the `ai-landing-zone/logs/REQUIREMENTS_FEASIBILITY_ANALYSIS.md` report to comprehensively document the feasibility analysis process, detailing which requirements can be implemented, which ones cannot be implemented, and the rationale behind these determinations before proceeding with the implementation.
- Ensure to always update the `ai-landing-zone/logs/IMPLEMENTATION_NOTES.md` report to comprehensively document the implementation plan, implementation process, detailing which requirements have been implemented, any challenges faced during the implementation, and how those challenges were addressed.

## Configuration Parity Enforcement Protocol (MANDATORY)

### Pre-Implementation Verification Checklist

**CRITICAL RULE: Before making ANY configuration changes to Bicep or Terraform files, ALWAYS execute this protocol:**

**Phase 1: Complete Reference File Extraction (MANDATORY - NO EXCEPTIONS)**

When working with configuration files (`.bicepparam`, `.tfvars`):

1. **STOP - Do NOT make assumptions about ANY parameter values**
2. **READ the ENTIRE reference file** (e.g., if editing Bicep, read ALL 597 lines of `dev-full.tfvars`)
3. **EXTRACT every single parameter** into a structured comparison table:
   - Parameter name
   - Bicep value (if exists)
   - Terraform value (if exists)
   - Match status (✅ Match / ❌ Mismatch / ⚠️ Missing)
   - Line numbers for both files
4. **CREATE a verification checklist** with checkboxes for EVERY parameter
5. **VERIFY each parameter** against the reference file using exact line numbers
6. **DOCUMENT the evidence** (file path + line number) for EVERY comparison

**Phase 2: Evidence-Based Change Planning**

Before editing ANY file:

- [ ] **Step 1**: Read complete reference file (start line 1, end line EOF)
- [ ] **Step 2**: Create parameter comparison table with ALL parameters
- [ ] **Step 3**: Identify ALL mismatches with exact line number evidence
- [ ] **Step 4**: Verify NO assumptions were made (every value traced to source)
- [ ] **Step 5**: Create edit plan with old value → new value → evidence source
- [ ] **Step 6**: User approval before executing edits (show comparison table)
- [ ] **Step 7**: Execute edits with multi_replace_string_in_file
- [ ] **Step 8**: Re-verify by reading edited file and comparing to reference

**Phase 3: Post-Edit Verification**

After making changes:

- [ ] **Step 1**: Read the edited file completely
- [ ] **Step 2**: Read the reference file section again
- [ ] **Step 3**: Compare line-by-line to verify every change is correct
- [ ] **Step 4**: Document the verification in commit message
- [ ] **Step 5**: Update IMPLEMENTATION_NOTES.md with verification evidence

### Forbidden Practices That Cause Configuration Errors

**NEVER do these - they guarantee mistakes:**

1. ❌ **Assuming a parameter value** without reading the reference file
2. ❌ **Claiming parity** before reading ENTIRE reference file (all lines)
3. ❌ **Sequential verification** - read all parameters in ONE batch operation
4. ❌ **Partial file reads** - always read from line 1 to EOF for reference files
5. ❌ **Trusting memory** - always re-read the reference file for every verification
6. ❌ **Editing without evidence** - every change MUST cite exact line number from reference
7. ❌ **Batch commits** - commit immediately after each logical group of changes
8. ❌ **Skipping comparison tables** - always create visible verification tables
9. ❌ **Making edits before user sees comparison** - show evidence FIRST, edit SECOND
10. ❌ **Claiming "matches Terraform"** without showing exact Terraform line numbers

### Required Verification Output Format

Before making ANY configuration changes, present this to the user:

```markdown
## Configuration Verification Report

**Reference File**: `dev-full.tfvars` (597 lines)
**Target File**: `main.bicepparam` (170 lines)
**Verification Date**: YYYY-MM-DD

### Parameter Comparison Table

| Parameter                  | Bicep Value   | Terraform Value | Status   | Evidence                       |
| -------------------------- | ------------- | --------------- | -------- | ------------------------------ |
| environment                | 'int'         | 'int'           | ✅ Match | bicepparam:104, tfvars:44      |
| workload                   | 'ailz'        | 'ailz'          | ✅ Match | bicepparam:103, tfvars:43      |
| tags                       | {...5 fields} | {...5 fields}   | ✅ Match | bicepparam:33-39, tfvars:33-38 |
| soft_delete_suffix_version | 'v10'         | 'v10'           | ✅ Match | bicepparam:126, tfvars:29      |

### Identified Discrepancies

**NONE** - All parameters match exactly ✅

### Verification Checklist

- [x] Read entire Terraform reference file (lines 1-597)
- [x] Extracted all parameter values from reference
- [x] Compared every parameter with line number evidence
- [x] Verified no assumptions were made
- [x] Ready to proceed (or No changes needed)
```

**ONLY AFTER** the user sees and approves this verification report, proceed with edits.

## Workflow Parity Verification Protocol (MANDATORY)

### Pre-Comparison Verification Checklist

**CRITICAL RULE: Before making ANY workflow behavioral claims about Bicep vs Terraform, ALWAYS execute this protocol:**

**Phase 1: Complete Workflow File Extraction (MANDATORY - NO EXCEPTIONS)**

When comparing workflow automation files (`deploy-ailz-bicep.yml` vs `deploy-ailz-terraform.yml`):

1. **STOP - Do NOT make assumptions about workflow behavior**
2. **READ the ENTIRE Bicep workflow file** (ALL lines from line 1 to EOF - typically ~1968 lines)
3. **READ the ENTIRE Terraform workflow file** (ALL lines from line 1 to EOF - typically ~3619 lines)
4. **EXTRACT behavioral sections** into structured categories:
   - Resource Group creation/validation approach
   - Pre-deployment resource cleanup steps
   - Backend state management
   - Deployment validation approach
   - Deployment execution error handling
   - Retry logic and automatic remediation
   - Private DNS management
   - Pre-remediation steps (firewall, VMSS)
   - Key Vault access management
   - Post-deployment hardening
   - Security scanning structure
   - Cost estimation approach
   - Bot Service validation
   - Resource/SKU availability checks
   - Entra ID prerequisites validation
   - Deployment toggles parsing
   - [ANY OTHER BEHAVIORAL CATEGORIES IDENTIFIED]
5. **CREATE a comprehensive behavioral comparison table** with evidence (file paths + line numbers for BOTH workflows)
6. **DOCUMENT exact line numbers** for every behavioral comparison (Bicep lines X-Y vs Terraform lines A-B)

**Phase 2: Behavioral Comparison Planning**

Before claiming ANY behavioral parity/difference:

- [ ] **Step 1**: Read complete Bicep workflow (line 1 to EOF)
- [ ] **Step 2**: Read complete Terraform workflow (line 1 to EOF)
- [ ] **Step 3**: Create behavioral comparison table with ALL categories
- [ ] **Step 4**: Document exact line numbers for BOTH workflows for each behavior
- [ ] **Step 5**: Assess Match Status (✅ Match / ❌ Mismatch / ⚠️ Different Mechanism)
- [ ] **Step 6**: Determine Functional Impact (High/Medium/Low) for each difference
- [ ] **Step 7**: Document trade-offs and rationale (e.g., Bicep fail-fast vs Terraform retry)
- [ ] **Step 8**: Present comparison table to user BEFORE making claims
- [ ] **Step 9**: User approval before proceeding with any workflow edits

**Phase 3: Post-Comparison Verification**

After completing behavioral comparison:

- [ ] **Step 1**: Re-read critical workflow sections to verify accuracy
- [ ] **Step 2**: Verify all line number citations are correct
- [ ] **Step 3**: Assess functional equivalence (different mechanisms achieving same outcome)
- [ ] **Step 4**: Document business impact (which differences matter for production)
- [ ] **Step 5**: Update IMPLEMENTATION_NOTES.md with behavioral comparison findings

### Forbidden Practices That Cause Workflow Verification Errors

**NEVER do these - they guarantee mistakes:**

1. ❌ **Claiming workflows ready for deployment** without reading both completely
2. ❌ **Assuming behavioral parity** without evidence from actual workflow code
3. ❌ **Comparing only infrastructure deployment steps** (ignoring pre-clean, post-deployment, error handling, retry logic)
4. ❌ **Trusting memory** instead of re-reading workflow sections for verification
5. ❌ **Partial workflow reads** instead of complete file extraction (line 1 to EOF for both)
6. ❌ **Skipping comparison tables** with line number evidence for each behavior
7. ❌ **Claiming "workflows match"** without showing exact line numbers for BOTH workflows
8. ❌ **Ignoring error handling and retry logic differences** (these are CRITICAL behavioral differences)
9. ❌ **Treating different mechanisms as equivalent** without documenting trade-offs (e.g., workflow automation vs resource-based automation)
10. ❌ **Batch behavioral verifications** instead of individual category-by-category comparisons

### Required Verification Output Format

Before making ANY workflow behavioral claims, present this to the user:

```markdown
## Workflow Behavioral Comparison Report

**Bicep Workflow**: `deploy-ailz-bicep.yml` (1968 lines total)
**Terraform Workflow**: `deploy-ailz-terraform.yml` (3619 lines total)
**Verification Date**: YYYY-MM-DD

### Workflow Behavioral Comparison Table

| Behavior Category                        | Bicep Implementation (Lines)                                          | Terraform Implementation (Lines)                                                                                                                                                                             | Match Status           | Functional Impact | Notes                                                            |
| ---------------------------------------- | --------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------- | ----------------- | ---------------------------------------------------------------- |
| **Resource Group Creation**              | Lines 576-580: `exit 1` if RG doesn't exist (deployment FAILS)        | Lines 1784-1786: `exit 0` if RG missing (deployment CONTINUES, creates RG)                                                                                                                                   | ❌ MISMATCH            | **HIGH**          | Bicep requires manual RG pre-creation, Terraform fully automated |
| **Pre-Deployment Cleanup**               | NO pre-clean steps (relies on Azure ARM idempotency)                  | Lines 1794-2834: 7 extensive pre-clean steps (uppercase resources, Cognitive Services purge, CosmosDB conflicts, Logic App diagnostics, NSG import, pre-remediation script, stale diagnostics)               | ❌ MISMATCH            | **MEDIUM**        | Terraform defensive, Bicep simple                                |
| **Deployment Execution Error Handling**  | Lines 1454-1730: Simple fail-fast, NO retry logic                     | Lines 2993-3188: Extensive retry (4 error types: CustomDomainInUse, RetryableError, OperationNotAllowed, PublicIPAddressCannotBeDeleted, max 3 retries each, automatic remediation)                          | ❌ MISMATCH            | **HIGH**          | Terraform more resilient to transient failures                   |
| **Backend State Management**             | NO backend (uses Azure ARM deployment, state managed by Azure)        | Lines 764-861: Complex Azure Storage backend with RBAC (Storage Blob Data Contributor role, RBAC propagation wait 60s, network access temporarily enabled, state file key: `${RESOURCE_GROUP_NAME}.tfstate`) | ⚠️ Different Mechanism | **MEDIUM**        | Both functional, different approaches                            |
| **Security Scanning**                    | Lines 96-476: Checkov, secret detection, security summary             | Lines 109-484: Checkov, secret detection, security summary                                                                                                                                                   | ✅ MATCH               | **LOW**           | Identical structure                                              |
| **Cost Estimation**                      | Lines 477-503: Parse deployment toggles, run `estimate-azure-cost.sh` | Lines 485-636: Parse deployment toggles with python-hcl2, run `estimate-azure-cost.sh`                                                                                                                       | ✅ MATCH               | **LOW**           | Same script, different parsers                                   |
| **[Continue for all 17+ categories...]** | ...                                                                   | ...                                                                                                                                                                                                          | ...                    | ...               | ...                                                              |

### Behavioral Inconsistencies Summary

**CRITICAL INCONSISTENCIES (Require User Decision - Fix vs Document):**

1. **Resource Group Creation** (Behavioral Inconsistency #7):

   - **Bicep** (lines 576-580): Deployment FAILS if RG doesn't exist (`exit 1`), requires manual pre-creation
   - **Terraform** (lines 1784-1786): Deployment CONTINUES if RG missing (`exit 0`), creates RG automatically as managed resource
   - **Impact**: HIGH - Bicep requires extra manual step, Terraform fully automated
   - **User Decision Needed**: Fix Bicep to match Terraform (add RG creation) OR Document this behavioral difference

2. **Pre-Deployment Resource Cleanup**:

   - **Bicep**: NO pre-clean steps (relies on Azure ARM deployment idempotency)
   - **Terraform**: 7 extensive pre-clean steps (lines 1794-2834)
   - **Impact**: MEDIUM - Terraform more defensive, Bicep simpler
   - **Assessment**: This is a DESIGN PHILOSOPHY difference, NOT necessarily a bug

3. **Deployment Error Handling & Retry Logic**:
   - **Bicep**: Simple fail-fast, NO retry logic
   - **Terraform**: Extensive retry (lines 2993-3188) with 4 error types, automatic remediation
   - **Impact**: HIGH - Terraform more resilient to transient Azure API failures
   - **Assessment**: This is a DESIGN PHILOSOPHY difference, reflects different automation strategies

### Verification Checklist

- [x] Read entire Bicep workflow (lines 1-1968)
- [x] Read entire Terraform workflow (lines 1-3619)
- [x] Extracted all behavioral categories with line number evidence
- [x] Compared workflows category-by-category
- [x] Verified no assumptions were made
- [x] Documented functional impact for each difference
- [x] Ready for user decision on fix vs documentation
```

**ONLY AFTER** the user sees this behavioral comparison report and approves next steps, proceed with workflow edits or documentation updates.

## Parity Verification and Code Archaeology Rules

### Critical Verification Methodology (Based on Session 2 Key Learnings)

**NEVER trust verification reports at face value - always verify against actual code:**

1. **Git Commit History Analysis (HIGHEST PRIORITY)**

   - Before claiming something is not implemented, ALWAYS search git commit history using `git log --grep="<feature>" --oneline --since="<date>"`
   - Check commit timestamps with `git log --format="%H|%ai|%s"` to understand implementation timeline
   - Verification reports can become outdated within HOURS if active development is ongoing
   - Same-day commits can invalidate verification report assessments before the report is even reviewed
   - Example: Azure Update Manager was implemented same day (commit 5324ac2 at 13:28) but hours before Session 2 started

2. **Code-Level Comparison (MANDATORY FOR PARITY CLAIMS)**

   - For any claimed Bicep-Terraform parity gap, perform line-by-line code comparison using `grep_search` and `read_file`
   - Bicep and Terraform may use different implementation approaches but achieve functional equivalence:
     - Bicep: Workflow-based automation (GitHub Actions post-deployment steps)
     - Terraform: Resource-based automation (azurerm\_\* resources)
     - Both approaches can be 100% functionally equivalent
   - Always examine BOTH the infrastructure code AND the workflow files (.github/workflows/\*.yml)
   - Example: Embedding model validation was identical in both workflows (lines 454-465 vs 1030-1041) but report claimed 75% parity

3. **Output and Variable Inspection**

   - Check for outputs in Bicep files (look for `output <name>` declarations) that indicate automation hooks
   - Output descriptions often contain hints like "Used by workflow automation" or "For post-deployment configuration"
   - Missing resources in Bicep templates may be compensated by workflow automation steps
   - Example: jumpVmResourceId and jumpVmMaintenanceConfigId outputs existed with descriptions mentioning "workflow automation"

4. **Workflow File Deep Dive**

   - GitHub Actions workflows (.github/workflows/deploy-ailz-\*.yml) are PART of the implementation, not separate
   - Search workflows for automation steps that compensate for resource limitations (e.g., Bicep maintenance assignment)
   - Look for post-deployment steps with names like "Configure", "Assign", "Setup" that may implement features
   - Idempotent automation with error handling can be as robust as resource-based approaches
   - Example: Lines 988-1157 in deploy-ailz-bicep.yml contained full Azure Update Manager automation

5. **Evidence-Based Assessment**

   - Document SPECIFIC evidence for parity claims:
     - File paths and line numbers for compared code
     - Commit hashes and timestamps for implementation dates
     - Exact Azure CLI commands or resource configurations being compared
   - Never assess parity based on assumptions or partial code review
   - If code looks similar, read it completely to confirm functional equivalence
   - Example: Both workflows used identical `az cognitiveservices account list-models --query "[?name=='text-embedding-3-large'].name"` command

6. **Verification Report Maintenance**

   - Verification reports are POINT-IN-TIME assessments that decay rapidly during active development
   - Before using a verification report to plan work, verify the assessment date against recent commit history
   - If commits exist after the report date that touch related features, re-verify before proceeding
   - Update verification reports IMMEDIATELY after discovering outdated assessments
   - Add "Last Updated" timestamps and "Session X Discoveries" sections to track corrections
   - Example: Session 2 discovered 2 of 3 claimed gaps were already complete, requiring full report correction

7. **Functional Equivalence Over Implementation Similarity**
   - Bicep and Terraform may achieve the same outcome through different mechanisms - this is STILL 100% parity
   - Focus on whether both implementations provide the same capabilities to users, not whether they use the same approach
   - Workflow-based automation (Bicep) can be BETTER than resource-based (Terraform) due to idempotency and error handling
   - Example: Bicep's workflow automation for Update Manager includes existing assignment checks and graceful degradation

### Parity Verification Checklist (Execute in Order)

Before claiming ANY parity gap exists, complete these steps:

- [ ] **Step 1: Git History Search** - Search commits for feature keywords from the last 30 days
- [ ] **Step 2: Workflow File Search** - Search both Bicep and Terraform workflow files for automation steps
- [ ] **Step 3: Infrastructure Code Search** - Search Bicep and Terraform templates for resource definitions
- [ ] **Step 4: Output Inspection** - Check Bicep outputs for automation hooks or integration points
- [ ] **Step 5: Line-by-Line Comparison** - Read actual code from both implementations side-by-side
- [ ] **Step 6: Functional Testing** - Verify both implementations achieve the same user-facing outcome
- [ ] **Step 7: Evidence Documentation** - Document file paths, line numbers, commit hashes, and exact code snippets
- [ ] **Step 8: Report Update** - Update verification report with findings and evidence

### Common Parity Verification Mistakes to Avoid

1. ❌ **Assuming Bicep lacks a feature because it's not in the template** → ✅ Check the workflow file for post-deployment automation
2. ❌ **Trusting outdated verification reports** → ✅ Always verify against current git history and actual code
3. ❌ **Comparing only infrastructure code** → ✅ Compare entire deployment system (templates + workflows + scripts)
4. ❌ **Claiming gaps based on different implementation patterns** → ✅ Assess functional equivalence, not code similarity
5. ❌ **Ignoring output descriptions and comments** → ✅ Read all hints about automation and integration points
6. ❌ **Partial code reads** → ✅ Read complete implementation blocks including error handling and edge cases
7. ❌ **Sequential verification** → ✅ Batch parallel reads when gathering evidence for multiple features

### Session 2 Key Learnings (Permanent Reference)

**Context:** Session 2 began with implementing 3 perceived parity gaps but discovered that 2 of 3 were already complete through comprehensive code archaeology.

**Discoveries:**

1. **Embedding Model Validation:** Report claimed 75% parity (Bicep "manual", Terraform "automated") but both had identical automation (same Azure CLI command in workflows)
2. **Azure Update Manager:** Report claimed 50% parity (Bicep "not implemented", Terraform "implemented") but Bicep had full workflow automation implemented hours before Session 2 began
3. **Verification Report Accuracy:** Report was outdated within hours due to active development, requiring immediate correction

**Outcome:** Bicep-Terraform parity was actually 100%, not the reported 90%. Proper verification methodology prevented unnecessary duplicate work.

**Lesson:** Always verify verification reports against current code before planning implementation work. Git history and code comparison are the SOURCE OF TRUTH, not documentation.

## Security Compliance Rules

- Ensure all existing and new Azure resources comply with the CIS Microsoft Azure Foundations Benchmark 2.0.0 regulatory compliance initiative and policies.
- Ensure all existing and new Azure resources comply with the Microsoft Cloud Security Benchmark regulatory compliance initiative and policies.
- Ensure all existing and new Azure resources follow Microsoft Secure Future Initiative (SFI) patterns and practices.

## Documentation and Guide Creation Rules

### Beginner-Friendly Documentation Standards

When creating or enhancing documentation, guides, tutorials, or developer resources, ensure ALL of the following beginner-friendly features are consistently applied:

**Mandatory Metadata Headers:**

- **Version**: Document version number (e.g., "1.0")
- **Last Updated**: Date in format "Month Day, Year" (e.g., "November 26, 2025")
- **Estimated Setup Time**: Realistic time range (e.g., "25-35 minutes", "5-10 minutes")
- **Difficulty Level**: Use star ratings - ⭐ Beginner, ⭐⭐ Intermediate, ⭐⭐⭐ Advanced

**Comprehensive Glossaries:**

- Include "📚 Glossary of Terms" section near the beginning of every guide
- Define 6-8 technical terms relevant to the topic
- Use plain language explanations accessible to non-technical readers
- Place glossary BEFORE technical content begins

**Plain Language Explanations:**

- Start guides with "What is..." sections explaining concepts in simple terms
- Include "In Simple Terms:" subsections for complex topics
- Use real-world analogies (e.g., "think of it like...", "similar to...")
- Avoid jargon unless defined in the glossary

**Real-World Examples:**

- Provide concrete, practical examples showing "before" and "after" scenarios
- Use relatable use cases (e-commerce, customer support, document processing)
- Show both "Without X" and "With X" comparisons
- Include expected outputs and results

**Step-by-Step Instructions:**

- Number all steps clearly (1, 2, 3...)
- Use action verbs at the start of each step (Install, Create, Configure, Run)
- Include ✅ success checks after major steps
- Add "💡 Behind the scenes" explanations where helpful

**Visual Hierarchy with Emojis:**

- 📥 Install - for installation steps
- ✏️ Code - for coding sections
- 🚀 Run - for execution commands
- 🔧 Configure - for configuration steps
- ✅ Success - for confirmation/validation
- ❌ Error - for troubleshooting
- ⚠️ Warning - for important cautions
- 💡 Tip - for helpful insights
- 📊 Results - for output/metrics
- 🔍 Analysis - for inspection/review

**Comprehensive Troubleshooting:**

- Include dedicated "Troubleshooting" or "Common Issues" section
- List 3-5 most common problems with solutions
- Provide clear error messages and remediation steps
- Include links to relevant documentation

**Code Example Standards:**

- Provide COMPLETE, runnable code examples (not snippets)
- Include docstrings and comments explaining logic
- Show both basic and advanced patterns
- Use realistic variable names and scenarios
- Include error handling in production examples

**Cross-References:**

- Link to related guides using relative paths
- Include "Next Steps" section with 2-4 recommended guides
- Add "Resources" section with official Microsoft documentation links
- Create logical learning paths between guides

### Advanced Documentation Features

**Production-Ready Code Examples:**

When providing code examples for production scenarios, include:

1. **Error Handling Patterns:**

   ```python
   # Good: Graceful degradation
   try:
       result = function()
   except Exception as e:
       return {"success": False, "error": str(e)}
   ```

2. **Performance Optimization:**

   - Rate limiting decorators (`@rate_limit(max_calls, period)`)
   - Caching mechanisms with expiration (`timedelta`)
   - Logging decorators for debugging (`@logged_function`)

3. **Production Features:**

   - Retry logic with exponential backoff (`tenacity` library)
   - Parallel processing (`ThreadPoolExecutor`, `concurrent.futures`)
   - State management and persistence
   - Idempotent operations

4. **Cost Optimization:**

   - Token calculation formulas
   - Pricing comparison tables
   - Caching strategies for API calls
   - Model selection guidance

5. **Monitoring and Observability:**
   - OpenTelemetry integration examples
   - Application Insights telemetry
   - Custom metrics and logging
   - Health checks and diagnostics

**Advanced Class Implementations:**

For complex patterns, provide complete class implementations with:

- Dataclasses for structured data (`@dataclass`)
- Type hints for all parameters and returns
- Comprehensive docstrings (Google or NumPy style)
- Error handling and validation
- Usage examples demonstrating the class

Example structure:

```python
from dataclasses import dataclass
from typing import Dict, Any, Optional

@dataclass
class ExampleClass:
    """Brief description.

    Attributes:
        field1: Description
        field2: Description
    """
    field1: str
    field2: int

    def method(self, param: str) -> Dict[str, Any]:
        """Method description.

        Args:
            param: Parameter description

        Returns:
            Description of return value
        """
        # Implementation
        pass
```

**Documentation Content Structure:**

Organize guides with these sections in order:

1. **Overview** (Metadata + Glossary + Plain language explanation)
2. **Table of Contents** (Linked sections)
3. **Why Use This** (Benefits, use cases, decision criteria)
4. **Basic Tutorial** (Step-by-step quickstart)
5. **Detailed Concepts** (In-depth explanations)
6. **Advanced Patterns** (Multiple sophisticated examples)
7. **Best Practices** (Dos and don'ts)
8. **Production Considerations** (Monitoring, security, performance)
9. **Troubleshooting** (Common issues and solutions)
10. **Next Steps** (Related guides and resources)

**Code Example Progression:**

Structure code examples from simple to complex:

- **Basic**: Minimal working example (10-20 lines)
- **Intermediate**: Added features and error handling (30-50 lines)
- **Advanced**: Production-ready with all features (100+ lines)
- **Complete Classes**: Full implementations with multiple methods

**Comparison Tables:**

Use tables for comparing options:

| Feature     | Option A | Option B | When to Use    |
| ----------- | -------- | -------- | -------------- |
| Description | Details  | Details  | Recommendation |

**Evaluation Metrics:**

When documenting AI/agent features, include:

- Accuracy measurements
- Performance benchmarks
- Cost estimates
- Quality metrics (groundedness, relevance, coherence)

### Documentation Consistency Rules

**Cross-Guide Consistency:**

- Use identical metadata format across all guides
- Maintain consistent glossary term definitions
- Apply same emoji indicators throughout
- Use uniform code style and formatting

**Terminology Standardization:**

- Define technical terms once, use consistently
- Avoid synonyms for the same concept
- Maintain consistent capitalization (e.g., "Azure AI Foundry" not "azure ai foundry")

**File Naming Conventions:**

- Use SCREAMING_SNAKE_CASE for guide filenames (e.g., `FUNCTION_CALLING.md`)
- Use descriptive names reflecting content (e.g., `MULTI_MODAL.md` not `VISION.md`)
- Group related guides in appropriate subdirectories

**Version Control for Documentation:**

- Update "Last Updated" date when making changes
- Increment version numbers for major updates (1.0 → 1.1)
- Document changes in commit messages
- Track documentation updates in IMPLEMENTATION_NOTES.md

### Quality Assurance Checklist

Before finalizing any documentation, verify:

- [ ] Metadata header is complete (version, date, time, difficulty)
- [ ] Glossary has 6-8 relevant technical terms
- [ ] "What is..." section uses plain language
- [ ] Real-world examples are included
- [ ] Step-by-step instructions have numbered steps
- [ ] Success checks (✅) follow major steps
- [ ] Emoji indicators are used appropriately
- [ ] Code examples are complete and runnable
- [ ] Troubleshooting section lists 3-5 common issues
- [ ] Cross-references to related guides are included
- [ ] "Next Steps" section has 2-4 recommendations
- [ ] Resources section links to official documentation
- [ ] All code includes error handling (for advanced examples)
- [ ] Production examples include logging/monitoring
- [ ] Advanced classes have type hints and docstrings
- [ ] Tables use consistent formatting
- [ ] Technical terms are used consistently

### Documentation Enhancement Process

When enhancing existing documentation:

1. **Read Existing Content**: Understand current structure and tone
2. **Identify Gaps**: Check for missing beginner-friendly features
3. **Add Metadata**: Insert version, date, time, difficulty at top
4. **Create Glossary**: Define technical terms used in the guide
5. **Add Examples**: Include real-world scenarios and use cases
6. **Insert Success Checks**: Add ✅ after validation steps
7. **Enhance Code**: Ensure examples are complete and production-ready
8. **Add Troubleshooting**: Include common issues section
9. **Cross-Reference**: Link to related guides
10. **Quality Check**: Verify against checklist above

### Model Catalog Documentation Standards

When documenting AI models, include:

**Model Specifications:**

- Model name and family (e.g., GPT-5.1 Series)
- Context window size (e.g., 400K tokens)
- Capabilities (text, vision, code, reasoning)
- Availability (regions, preview vs GA)

**Selection Guidance:**

- Use case recommendations (production vs testing)
- Performance characteristics
- Cost considerations
- Regional availability

**Pricing Information:**

- Cost per token/request
- Comparison tables
- Cost optimization strategies

Example format:

```markdown
**GPT-5.1 Series (Recommended for Production):**

- `gpt-5.1`: 400K context, best reasoning ($5.00 per 1M tokens)
- `gpt-5.1-chat`: 128K context, conversational ($3.00 per 1M tokens)
- `gpt-5.1-codex`: Code specialized ($4.00 per 1M tokens)

**When to use**: Production applications requiring high accuracy and large context
```

### Learning from User Feedback

When users request documentation improvements:

- Analyze existing developer starter kit examples for patterns
- Compare current documentation against beginner-friendly standards
- Apply enhancements consistently across ALL related guides
- Update this rules file with new patterns discovered
- Document lessons learned in IMPLEMENTATION_NOTES.md
