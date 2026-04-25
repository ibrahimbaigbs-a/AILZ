# CAF Governance Audit (Phase 1)

## Scope
- **Deployment Artifacts**: `bicep/infra/main.bicep`, Terraform equivalent in `terraform/*.tf`, shared parameter files, and documentation under `bicep/docs`.
- **Controls Reviewed**: CAF naming and tagging, secondary virtual network additions, Power Platform and Microsoft Fabric connectivity, policy enforcement, platform services (Fabric Capacity, Azure Bot Service, Logic Apps Standard), and CI readiness.
- **Assessment Window**: Changes merged or staged during Phase 1 execution (October 2025).

## Control Summary
| Requirement | Status | Evidence |
| --- | --- | --- |
| CAF-compliant naming and tagging available for all modules | ✅ Complete | `bicep/infra/helpers/caf-naming/main.bicep`, `terraform/locals.*.tf` and shared `variables*.tf` expose CAF overrides and tag maps |
| Toggle-driven deployment for added Azure resources | ✅ Complete | `bicep/infra/main.bicep` `deployToggles` block and Terraform `locals.*` files include `fabricCapacity`, `secondaryVirtualNetwork`, `azureBotService`, and `logicAppsStandard` aliases |
| Secondary virtual network aligned to paired-region guidance | ✅ Complete | `bicep/docs/how_to_use.md` paired-region section, `bicep/infra/main.bicep` `secondaryVNetDefinition`, Terraform `locals.networking.tf` |
| Dedicated subnets for Power Platform, Fabric, and Logic Apps in both VNets | ✅ Complete | `bicep/docs/defaults.md` subnet tables, `bicep/infra/main.bicep` subnet descriptors, Terraform `locals.networking.tf` subnet maps |
| Enterprise policy enforcing Power Platform network injection | ⚠️ In Progress | AVM wiring still pending; track under networking backlog |
| Microsoft Fabric Capacity AVM integration | ✅ Complete | `bicep/infra/main.bicep` `fabricCapacityDefinition`, Terraform `main.foundry.tf` module block |
| Azure Bot Service AVM integration | ⚠️ In Progress | Module scaffolding required in both IaC stacks |
| Logic Apps Standard plan AVM integration | ⚠️ In Progress | Module scaffolding required in both IaC stacks |
| Documentation updated for new configuration surfaces | ✅ Complete | `bicep/docs/how_to_use.md`, `bicep/docs/defaults.md`, `bicep/docs/examples.md`, `bicep/docs/parameters.md`, `terraform/README.md` |
| CI/CD automation coverage (validation workflows) | ⚠️ In Progress | GitHub workflows pending addition (`.github/workflows`)

## Detailed Notes
- **Naming and Tagging**: The CAF helper (`bicep/infra/helpers/caf-naming/main.bicep`) accepts global overrides, per-resource alias tuning, and merges platform-specific tags. Terraform locals mirror these maps ensuring symmetrical behavior across both IaC stacks.
- **Paired-Region Networking**: `secondaryVNetDefinition` mirrors primary VNet subnets, honoring CAF aliases for `secondaryVirtualNetwork`, `powerPlatformDrSubnet`, and `fabricIntegrationDrSubnet`. Terraform locals expose identical CIDR and subnet metadata, preserving parity.
- **Policy Enforcement**: Power Platform network injection policy integration remains outstanding; allocate engineering time to introduce the AVM wrapper and subnet association logic.
- **Platform Services**: Fabric Capacity module inherits CAF naming, tagging, and location settings. Azure Bot Service and Logic Apps Standard integrations remain TODOs and should reuse the CAF helper plumbing established for other platform services once implemented.
- **Documentation**: User guides now document paired-region guidance, toggle parity, parameter defaults, and CAF alias updates, easing adoption for non-technical operators.

## Outstanding Work
- **CI/CD Automation**: Add Bicep and Terraform GitHub Actions workflows to `.github/workflows` to deliver lint/build/validate coverage, with optional plan execution gated behind environment secrets.
- **Operational Runbooks** *(recommended)*: Produce follow-up runbooks detailing manual policy remediation steps and guidance for monitoring Fabric capacity and Bot Service deployments.

## Recommendations
- Establish a quarterly review cadence to re-validate CAF alignment as Azure services evolve.
- Monitor deprecation notices (for example Terraform `metric` → `enabled_metric`) and update modules before breaking changes reach GA.
- Extend CI to include security scanning (PSRule for Azure, Terraform compliance checks) once the validation workflows are in place.
