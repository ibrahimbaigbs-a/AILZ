# AI Landing Zone - Consistency Audit Report

**Date**: November 14, 2025  
**Branch**: `feature/maestra/ai-lz`  
**Commits Reviewed**: f4a186d, 8328a32, 2c2a659, 8101e55, 0fac94a  
**Terraform Profile**: `dev-full.tfvars` (plan only)

---

## Executive Summary

- Hardened Terraform networking locals so private DNS reuse now tolerates null/empty resource group IDs without tripping `coalesce`/`trimspace` errors.
- Added lifecycle preconditions to every AI Search ↔ AI Foundry role assignment, producing actionable guidance whenever Azure AD propagation lags.
- Reconfirmed CAF naming and DNS validation pipelines via fresh `terraform fmt → init → plan`, producing a clean plan (`139 add / 3 change / 2 destroy`) with no runtime errors.

---

## Change Highlights

### 1. Private DNS Guard Rails (f4a186d, 2c2a659, 8101e55, 0fac94a)

- `variables.networking.tf` now rejects deployments that attempt to reuse centralized Private DNS zones without providing a trimmed resource group ID when `flag_platform_landing_zone = false`.
- `locals.networking.tf` introduced `local.private_dns_existing_rg_resource_id_raw` and layered `trimspace`/`trimsuffix` protection so null inputs no longer crash Terraform when switching between managed and pre-existing DNS topologies.
- Existing DNS zone map reuses CAF naming while ensuring resource IDs never end with trailing `/`, preventing malformed ARM calls in future plans.

### 2. RBAC Preconditions & Documentation (8328a32)

- `main.rbac.tf` role assignments now include lifecycle preconditions that check both managed identity presence (`local.ks_ai_search_principal_id`, `local.ai_foundry_principal_id`) and storage scope availability before Terraform touches RBAC.
- `Rules_To_Extend_AI_Landing_Zone.instructions.md`, `terraform/CHANGELOG.md`, and `IMPLEMENTATION_NOTES.md` document the new guard rails plus remind contributors that the supported `terraform.exe` lives under `ai-landing-zone/.tools`.

### 3. CAF Naming & Workflow Hygiene (f4a186d)

- `locals.genai_services.tf` sanitizes CAF-derived storage and ACR names so they respect Azure’s character limits even when CAF emits hyphenated tokens.
- `deploy-ailz-terraform.yml` picked up minor logging fixes around CAF naming enforcement to help operators understand why plan/apply flips resources to CAF-compliant names.

---

## Validation Evidence

- `..\.tools\terraform.exe fmt -recursive` (rooted at `ai-landing-zone/terraform`) → no deltas.
- `..\.tools\terraform.exe init` → backend/modules/providers hydrate successfully (azurerm 4.52.0, azapi 2.7.0, modtm 0.3.5).
- `..\.tools\terraform.exe plan -var-file="dev-full.tfvars"` → `Plan: 139 to add, 3 to change, 2 to destroy.`
  - Confirms private DNS toggles, RBAC lifecycle checks, and CAF naming logic all evaluate cleanly.
  - Only warnings are upstream AzAPI notices about the deprecated `multiplier` attribute inside the AVM subnet module; no action taken today.

---

## Bicep ↔ Terraform Consistency

- No Bicep files changed on Nov 14; the new DNS/RBAC guard rails currently exist only in Terraform.
- Parity Impact: **Low** – the Bicep deployment already enforces CAF naming and does not yet expose the "reuse external DNS" path that triggered today’s Terraform fixes.
- Follow-up: if/when the Bicep stack adds the same DNS reuse toggle, mirror the null-safe trimming pattern to maintain cross-stack behavior.

---

## Outstanding Risks & Next Steps

- **AzAPI `multiplier` deprecation**: warning emitted during plan; track upstream AVM module release that removes the deprecated retry field.
- **Power Platform AVM disabled**: plan currently destroys Power Platform resources because `dev-full.tfvars` keeps the enterprise policy toggle off; re-enable after pairing strategy is finalized.
- **CI/CD**: GitHub Actions workflow `deploy-ailz-terraform.yml` not run today; next operator task is to execute a workflow_dispatch plan using today’s validated commit set.
