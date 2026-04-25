# Multi-RG Refactoring Implementation Checklist

**Status**: 🔴 Not Started | 🟡 In Progress | 🟢 Complete  
**Last Updated**: November 5, 2025  
**Execution Model**: AI-assisted with human review gates  
**Timeline**: 3-4 weeks wall-clock time

---

## Overview: AI-Assisted Execution Timeline

| Phase | AI Time | Human Time | Duration | Status |
|-------|---------|------------|----------|--------|
| 1. Analysis & Design | 2-3h | 45min | 0.5 days | 🟡 In Progress |
| 2. Networking RG | 3-4h | 45min | 0.5 days | 🔴 Not Started |
| 3. Platform RG | 3-4h | 42min | 0.5 days | 🔴 Not Started |
| 4. AI Services RG | 4-5h | 58min | 0.75 days | 🔴 Not Started |
| 5. Gateway RG | 3-4h | 45min | 0.5 days | 🔴 Not Started |
| 6. Compute RG | 3-4h | 47min | 0.5 days | 🔴 Not Started |
| Review Cycle 1 | - | 2h | 1.5 days | 🔴 Not Started |
| 7. Orchestration | 4-6h | 1h | 0.75 days | 🔴 Not Started |
| 8. Documentation | 3-4h | 30min | 0.5 days | 🔴 Not Started |
| Review Cycle 2 | - | 2h | 1.5 days | 🔴 Not Started |
| 9. E2E Testing | 2-3h | 4-6h | 1 day | 🔴 Not Started |
| 10. Migration Guides | 2-3h | 1h | 0.5 days | 🔴 Not Started |
| Stakeholder Approval | - | 1h + 3-5d wait | 1 week | 🔴 Not Started |
| 11. Pilot Deployment | 1h | 4-6h | 1 day | 🔴 Not Started |
| 12. Production Deploy | 1h | 2-4h | 0.5 days | 🔴 Not Started |
| **Total** | **30-45h** | **20-30h** | **3-4 weeks** | 🟡 |

---

## Phase 1: Analysis & Design (0.5 days)
**AI Time**: 2-3 hours | **Human Time**: 45 minutes

## Phase 1: Analysis & Design (0.5 days)
**AI Time**: 2-3 hours | **Human Time**: 45 minutes

### AI Tasks (Automated)
- [x] 🟢 Parse main.bicep to extract all 150+ module dependencies
- [x] � Generate dependency graph Mermaid diagrams (DEPENDENCY_GRAPH.md)
- [x] � Propose RG boundary options with pros/cons (REFACTORING_PLAN.md)
- [ ] 🔴 Draft parameter passing architecture (outputs → inputs)
- [ ] 🔴 Generate naming convention mappings for multi-RG resources

### Human Tasks (Review/Approval)
- [ ] 🔴 Review RG boundaries (30 minutes)
  - [ ] Networking RG scope approved
  - [ ] Platform RG scope approved
  - [ ] AI Services RG scope approved
  - [ ] Gateway RG scope approved
  - [ ] Compute RG scope approved
- [ ] 🔴 Validate dependency graph accuracy (15 minutes)
- [ ] 🔴 Approve parameter passing strategy

**Exit Criteria**: Architecture approved, dependency graph validated, ready to extract first RG

---

## Phase 2: Extract Networking RG (0.5 days)
**AI Time**: 3-4 hours | **Human Time**: 45 minutes (35min review + 10min deployment)

## Phase 2: Extract Networking RG (0.5 days)
**AI Time**: 3-4 hours | **Human Time**: 45 minutes (35min review + 10min deployment)

### AI Tasks (Code Generation)
- [ ] 🔴 Extract lines 988-2360 from main.bicep into `modules/networking/main.bicep`
- [ ] 🔴 Generate 17 module invocations:
  - [ ] 8 NSGs (hub-default, spoke-default, ai-subnet, apim-subnet, container-subnet, gateway-subnet, firewall-subnet, build-vm-subnet)
  - [ ] 2 VNets with 14 subnets
  - [ ] 14 Private DNS Zones
  - [ ] 2 Public IPs (App Gateway, Firewall)
  - [ ] VNet Peering module
- [ ] 🔴 Create `modules/networking/main.bicepparam` with environment-specific values
- [ ] 🔴 Define 12 output declarations (vnetIds, subnetIds, dnsZoneIds, publicIpIds, peerId)
- [ ] 🔴 Update CAF naming module references for networking resources
- [ ] 🔴 Generate unit test template (Pester/BATS)

### Human Tasks (Review/Deploy)
- [ ] 🔴 Code review (20 minutes): Verify subnet CIDRs, DNS zone names, output schema
- [ ] 🔴 Approve dev deployment (5 minutes)
- [ ] 🔴 Monitor deployment (10 minutes): Validate 15-minute Azure deployment completes
- [ ] 🔴 Spot-check outputs (10 minutes): Verify VNet ID, subnet IDs accessible

**Exit Criteria**: Networking RG deployed successfully, outputs validated

---

## Phase 3: Extract Platform RG (0.5 days)
**AI Time**: 3-4 hours | **Human Time**: 42 minutes (30min review + 12min deployment)

### AI Tasks (Code Generation)
- [ ] 🔴 Extract platform services: Log Analytics, App Insights, Key Vault, Storage, ACR, ACA Environment
- [ ] 🔴 Parameterize inputs from Networking RG (vnetId, peSubnetId, dnsZoneIds)
- [ ] 🔴 Generate 8 private endpoint modules with DNS integration
- [ ] 🔴 Create dependency chains (observability → storage → container platform)
- [ ] 🔴 Generate integration tests for cross-RG references

### Human Tasks (Review/Deploy)
- [ ] 🔴 Code review (20 minutes): Verify private endpoint configuration, DNS links
- [ ] 🔴 Approve dev deployment (5 minutes)
- [ ] 🔴 Monitor deployment (12 minutes): Validate 8-12 minute deployment
- [ ] 🔴 Test connectivity (5 minutes): Verify private endpoint DNS resolution

**Exit Criteria**: Platform RG deployed, cross-RG private endpoints working

---

## Phase 4: Extract AI Services RG (0.75 days)
**AI Time**: 4-5 hours | **Human Time**: 58 minutes (40min review + 18min deployment)

### AI Tasks (Code Generation)
- [ ] 🔴 Extract AI services: AI Foundry, Azure OpenAI, AI Search, Cosmos DB, App Configuration, Fabric, Bot Service
- [ ] 🔴 Configure private endpoints for all AI services
- [ ] 🔴 Reference Platform RG outputs (Key Vault for secrets, Log Analytics for diagnostics)
- [ ] 🔴 Generate AI-specific RBAC assignments (Cognitive Services Contributor, Search Service Contributor)
- [ ] 🔴 Create E2E test for AI Foundry → OpenAI → Search pipeline

### Human Tasks (Review/Deploy)
- [ ] 🔴 Code review (30 minutes): Verify AI service configurations, model deployments, RBAC
- [ ] 🔴 Approve dev deployment (5 minutes)
- [ ] 🔴 Monitor deployment (18 minutes): Validate 15-20 minute deployment
- [ ] 🔴 Functional test (5 minutes): Run sample AI query through pipeline

**Exit Criteria**: AI Services RG deployed, AI pipeline functional

---

## Phase 5: Extract Gateway RG (0.5 days)
**AI Time**: 3-4 hours | **Human Time**: 45 minutes (30min review + 15min deployment)

### AI Tasks (Code Generation)
- [ ] 🔴 Extract security gateways: Application Gateway, Azure Firewall, WAF policies, Firewall policies
- [ ] 🔴 Reference Networking RG outputs (public IPs, gateway subnet, firewall subnet)
- [ ] 🔴 Configure backend pools pointing to Platform/AI RGs
- [ ] 🔴 Generate security rule templates (WAF rules, firewall DNAT/network rules)
- [ ] 🔴 Create traffic flow tests (HTTP/HTTPS through App Gateway, outbound through Firewall)

### Human Tasks (Review/Deploy)
- [ ] 🔴 Code review (20 minutes): Verify WAF rules, firewall policies, routing configuration
- [ ] 🔴 Approve dev deployment (5 minutes)
- [ ] 🔴 Monitor deployment (15 minutes): Validate 12-18 minute deployment
- [ ] 🔴 Traffic test (5 minutes): Verify routing through App Gateway + Firewall

**Exit Criteria**: Gateway RG deployed, traffic routing validated

---

## Phase 6: Extract Compute RG (0.5 days)
**AI Time**: 3-4 hours | **Human Time**: 47 minutes (35min review + 12min deployment)

### AI Tasks (Code Generation)
- [ ] 🔴 Extract compute resources: Build VM, Jump VM, API Management, Power Platform, Logic Apps
- [ ] 🔴 Reference all previous RG outputs (networking, platform, AI, gateway)
- [ ] 🔴 Configure VM extensions (monitoring agent, Azure AD login, custom script extension)
- [ ] 🔴 Configure APIM backends pointing to AI services
- [ ] 🔴 Configure Logic App connectors (Cosmos DB, Storage, AI services)
- [ ] 🔴 Generate smoke tests for compute resources

### Human Tasks (Review/Deploy)
- [ ] 🔴 Code review (25 minutes): Verify VM configurations, APIM policies, integration points
- [ ] 🔴 Approve dev deployment (5 minutes)
- [ ] 🔴 Monitor deployment (12 minutes): Validate 10-15 minute deployment
- [ ] 🔴 Access test (5 minutes): SSH to Jump VM, verify APIM endpoints

**Exit Criteria**: Compute RG deployed, full stack integration validated

---

## Review Cycle 1 (1.5 days)
**Wait Time**: 1-2 days | **Human Time**: 2 hours

### Human Tasks (Architecture Review)
- [ ] 🔴 Architecture review meeting (60 minutes): Walk through all 5 RGs, validate boundaries
- [ ] 🔴 Security review (30 minutes): RBAC, private endpoints, network isolation
- [ ] 🔴 Performance review (30 minutes): Deployment times, resource health, cost analysis

**Exit Criteria**: Approval to proceed with orchestration implementation

---

## Phase 7: Orchestration Implementation (0.75 days)
**AI Time**: 4-6 hours | **Human Time**: 1 hour

### AI Tasks (Script Generation)
- [ ] 🔴 Generate Bash orchestration script (`scripts/deploy-ailz-multi-rg.sh`)
- [ ] 🔴 Generate PowerShell orchestration script (`scripts/deploy-ailz-multi-rg.ps1`)
- [ ] 🔴 Generate GitHub Actions workflow (`workflows/deploy-ailz-multi-rg-bicep.yml`)
- [ ] 🔴 Implement output passing mechanism (file-based or Key Vault)
- [ ] 🔴 Add error handling, rollback logic, validation checks
- [ ] 🔴 Generate orchestration tests (dry-run mode, failure injection)

### Human Tasks (Review/Test)
- [ ] 🔴 Code review (40 minutes): Verify deployment order, error handling, rollback procedures
- [ ] 🔴 Test dry-run mode (20 minutes): Execute orchestration without actual deployment

**Exit Criteria**: Orchestration scripts validated in dry-run mode

---

## Phase 8: Documentation (0.5 days)
**AI Time**: 3-4 hours | **Human Time**: 30 minutes

### AI Tasks (Documentation Generation)
- [ ] 🔴 Update `README.md` with multi-RG quickstart
- [ ] 🔴 Create `docs/ARCHITECTURE.md` with RG boundaries and dependencies
- [ ] 🔴 Create `docs/HOW_TO_DEPLOY.md` with step-by-step instructions
- [ ] 🔴 Create `docs/TROUBLESHOOTING.md` with common issues and solutions
- [ ] 🔴 Update parameter examples (`.bicepparam` files for each RG)
- [ ] 🔴 Generate FAQ document

### Human Tasks (Review)
- [ ] 🔴 Review documentation (20 minutes): Verify accuracy, completeness
- [ ] 🔴 Approve publication (10 minutes)

**Exit Criteria**: Comprehensive documentation set complete

---

## Review Cycle 2 (1.5 days)
**Wait Time**: 1-2 days | **Human Time**: 2 hours

### Human Tasks (Stakeholder Demo)
- [ ] 🔴 Demo meeting (60 minutes): Walk through end-to-end deployment
- [ ] 🔴 Q&A session (30 minutes): Address stakeholder concerns
- [ ] 🔴 Documentation review (30 minutes): Verify operator-facing clarity

**Exit Criteria**: Approval for testing phase

---

## Phase 9: End-to-End Testing (1 day)
**AI Time**: 2-3 hours | **Human Time**: 4-6 hours

### AI Tasks (Test Generation/Execution)
- [ ] 🔴 Generate test suite (unit tests per RG, integration tests cross-RG, E2E test full stack)
- [ ] 🔴 Execute automated tests
- [ ] 🔴 Generate test report with coverage metrics

### Human Tasks (Manual Validation)
- [ ] 🔴 Review test results (1 hour): Analyze failures, validate coverage
- [ ] 🔴 Manual validation (2-3 hours): Deploy to test environment, run functional tests
- [ ] 🔴 Performance validation (1-2 hours): Measure deployment times, resource health
- [ ] 🔴 Security validation (30 minutes): Verify RBAC, network isolation, compliance

**Exit Criteria**: Test-passing multi-RG deployment in test environment

---

## Phase 10: Migration Guides (0.5 days)
**AI Time**: 2-3 hours | **Human Time**: 1 hour

### AI Tasks (Migration Documentation)
- [ ] 🔴 Create `docs/MIGRATION_GUIDE.md` with 3 migration paths
- [ ] 🔴 Generate migration scripts (fresh deployment, resource move, hybrid)
- [ ] 🔴 Create rollback procedures
- [ ] 🔴 Generate compatibility matrix

### Human Tasks (Review/Approval)
- [ ] 🔴 Review migration strategy (40 minutes): Validate feasibility
- [ ] 🔴 Approve migration path (20 minutes): Choose recommended approach

**Exit Criteria**: Production-ready migration plan

---

## Stakeholder Approval Gate (1 week)
**Wait Time**: 3-5 days | **Human Time**: 1 hour

### Human Tasks (Executive Review)
- [ ] 🔴 Presentation to leadership (30 minutes): Demo, metrics, risks
- [ ] 🔴 Q&A (20 minutes): Address executive concerns
- [ ] 🔴 Formal approval (10 minutes): Sign-off for production deployment

**Exit Criteria**: Production deployment authorization received

---

## Phase 11: Pilot Deployment (1 day)
**AI Time**: 1 hour | **Human Time**: 4-6 hours

### AI Tasks (Deployment Execution)
- [ ] 🔴 Execute orchestration script in pilot environment
- [ ] 🔴 Monitor deployment logs
- [ ] 🔴 Generate deployment report

### Human Tasks (Monitoring/Validation)
- [ ] 🔴 Pre-deployment checklist (30 minutes): Verify prerequisites
- [ ] 🔴 Monitor deployment (1 hour): Watch each RG deploy, validate outputs
- [ ] 🔴 Functional testing (2-3 hours): Run smoke tests, validate integrations
- [ ] 🔴 Performance analysis (1 hour): Compare with baseline metrics
- [ ] 🔴 Documentation updates (30 minutes): Capture lessons learned

**Exit Criteria**: Successful pilot deployment with validated functionality

---

## Phase 12: Production Deployment (0.5 days)
**AI Time**: 1 hour | **Human Time**: 2-4 hours

### AI Tasks (Production Execution)
- [ ] 🔴 Execute production orchestration
- [ ] 🔴 Monitor deployment progress
- [ ] 🔴 Generate production deployment report

### Human Tasks (Change Management)
- [ ] 🔴 Change management approval (30 minutes): Final sign-off
- [ ] 🔴 Execute deployment (30 minutes): Trigger orchestration, monitor start
- [ ] 🔴 Real-time monitoring (1-2 hours): Validate each RG deployment
- [ ] 🔴 Post-deployment validation (30 minutes): Run health checks, verify functionality
- [ ] 🔴 Handoff to operations (30 minutes): Knowledge transfer, runbook review

**Exit Criteria**: Production AI Landing Zone deployed successfully via multi-RG architecture

---
  └── compute/
  ```

### Networking RG Module (Week 3)
- [ ] 🔴 Extract NSG definitions (8 modules)
- [ ] 🔴 Extract VNet definitions (2 modules)
- [ ] 🔴 Extract Private DNS Zones (14 modules)
- [ ] 🔴 Extract Public IPs (2 modules)
- [ ] 🔴 Extract VNet Peering (3 modules)
- [ ] 🔴 Define outputs: vnetId, subnetIds, dnsZones, pipIds
- [ ] 🔴 Create parameter file: `params/networking-dev.bicepparam`
- [ ] 🔴 Test deployment in isolated subscription
- [ ] 🔴 Validate outputs with schema tests

### Platform RG Module (Week 3-4)
- [ ] 🔴 Extract Log Analytics module
- [ ] 🔴 Extract Application Insights module
- [ ] 🔴 Extract Container Apps Environment module
- [ ] 🔴 Extract Container Registry module
- [ ] 🔴 Extract Storage Account module
- [ ] 🔴 Extract Key Vault module
- [ ] 🔴 Add input parameters from Networking RG
- [ ] 🔴 Define outputs: logAnalyticsId, keyVaultId, storageId, etc.
- [ ] 🔴 Create parameter file: `params/platform-dev.bicepparam`
- [ ] 🔴 Test with mock networking inputs
- [ ] 🔴 Validate private endpoints connectivity

### AI Services RG Module (Week 4-5)
- [ ] 🔴 Extract App Configuration module
- [ ] 🔴 Extract Cosmos DB module
- [ ] 🔴 Extract AI Search module
- [ ] 🔴 Extract AI Foundry module
- [ ] 🔴 Extract Fabric Capacity module
- [ ] 🔴 Extract Bot Service module
- [ ] 🔴 Extract Bing Grounding configuration
- [ ] 🔴 Add input parameters from Networking + Platform RGs
- [ ] 🔴 Define outputs: aiFoundryId, searchId, cosmosId, etc.
- [ ] 🔴 Create parameter file: `params/ai-services-dev.bicepparam`
- [ ] 🔴 Test with Networking + Platform dependencies

### Gateway RG Module (Week 5)
- [ ] 🔴 Extract WAF Policy module
- [ ] 🔴 Extract Application Gateway module
- [ ] 🔴 Extract Firewall Policy module
- [ ] 🔴 Extract Azure Firewall module
- [ ] 🔴 Add input parameters from Networking + Platform RGs
- [ ] 🔴 Define outputs: agwId, firewallId
- [ ] 🔴 Create parameter file: `params/gateway-dev.bicepparam`
- [ ] 🔴 Test with Networking + Platform dependencies

### Compute RG Module (Week 5)
- [ ] 🔴 Extract Build VM module
- [ ] 🔴 Extract Jump VM module
- [ ] 🔴 Extract API Management module
- [ ] 🔴 Extract Power Platform Enterprise Policy module
- [ ] 🔴 Extract Logic Apps Standard Plan module
- [ ] 🔴 Add input parameters from all upstream RGs
- [ ] 🔴 Define outputs: apimId, vmIds, etc.
- [ ] 🔴 Create parameter file: `params/compute-dev.bicepparam`
- [ ] 🔴 Test with full dependency chain

### CAF Naming Updates
- [ ] 🔴 Add resource group prefix support
- [ ] 🔴 Test multi-RG naming patterns
- [ ] 🔴 Validate backward compatibility with single-RG

**Exit Criteria**: All 5 Bicep modules deploy independently, outputs validated

---

## Phase 3: Terraform Refactoring (Weeks 6-8)

### Module Reorganization
- [ ] 🔴 Create `terraform/modules/` structure
- [ ] 🔴 Create `terraform/environments/` structure with dev/test/prod

### Networking Module (Week 6)
- [ ] 🔴 Consolidate main.networking.tf into `modules/networking/`
- [ ] 🔴 Split into logical sub-modules (nsgs, vnets, dns, etc.)
- [ ] 🔴 Define outputs matching Bicep structure
- [ ] 🔴 Create `environments/dev/networking/main.tf`
- [ ] 🔴 Configure remote state backend
- [ ] 🔴 Test with `terraform plan`

### Platform Module (Week 6-7)
- [ ] 🔴 Consolidate main.monitoring.tf + main.telemetry.tf
- [ ] 🔴 Move to `modules/platform/`
- [ ] 🔴 Add data sources for networking resources
- [ ] 🔴 Define outputs for downstream consumption
- [ ] 🔴 Create `environments/dev/platform/main.tf`
- [ ] 🔴 Test with networking data sources

### AI Services Module (Week 7)
- [ ] 🔴 Consolidate main.genai_services.tf + main.foundry.tf
- [ ] 🔴 Move to `modules/ai-services/`
- [ ] 🔴 Add data sources for platform resources
- [ ] 🔴 Create `environments/dev/ai-services/main.tf`
- [ ] 🔴 Test with full dependency chain

### Gateway Module (Week 7-8)
- [ ] 🔴 Extract firewall resources from main.networking.tf
- [ ] 🔴 Consolidate with main.apim.tf gateway pieces
- [ ] �4 Move to `modules/gateway/`
- [ ] 🔴 Create `environments/dev/gateway/main.tf`
- [ ] 🔴 Test parallel deployment with AI services

### Compute Module (Week 8)
- [ ] 🔴 Consolidate main.compute.tf + main.power_platform.tf
- [ ] 🔴 Add main.apim.tf (APIM service)
- [ ] 🔴 Move to `modules/compute/`
- [ ] 🔴 Create `environments/dev/compute/main.tf`
- [ ] 🔴 Test final integration

### State Management
- [ ] 🔴 Configure remote backend for all workspaces
- [ ] 🔴 Enable state locking (Azure Storage)
- [ ] 🔴 Document state recovery procedures

**Exit Criteria**: All 5 Terraform workspaces operational, parity with Bicep

---

## Phase 4: Orchestration Implementation (Weeks 9-10)

### Bash Script (MVP)
- [ ] 🔴 Create `scripts/deploy-ailz-multi-rg.sh`
- [ ] 🔴 Implement sequential deployment logic
- [ ] 🔴 Add output extraction with `jq`
- [ ] 🔴 Implement parameter passing between RGs
- [ ] 🔴 Add error handling and rollback
- [ ] 🔴 Test end-to-end deployment
- [ ] 🔴 Add dry-run mode (`--what-if`)

### PowerShell Script
- [ ] 🔴 Create `scripts/deploy-ailz-multi-rg.ps1`
- [ ] 🔴 Mirror Bash script functionality
- [ ] 🔴 Add Windows-specific error handling
- [ ] 🔴 Test on Windows 11 + PowerShell 7

### GitHub Actions Workflow (Bicep)
- [ ] 🔴 Create `workflows/deploy-ailz-multi-rg-bicep.yml`
- [ ] 🔴 Define 5 jobs (networking, platform, ai-services, gateway, compute)
- [ ] 🔴 Configure `needs:` dependencies
- [ ] 🔴 Implement output passing via `$GITHUB_OUTPUT`
- [ ] 🔴 Add approval gates for production
- [ ] 🔴 Test in dev environment
- [ ] 🔴 Create job summary with deployment status

### GitHub Actions Workflow (Terraform)
- [ ] 🔴 Create `workflows/deploy-ailz-multi-rg-terraform.yml`
- [ ] 🔴 Implement workspace switching logic
- [ ] 🔴 Add state management
- [ ] 🔴 Configure plan artifact uploads
- [ ] 🔴 Test parallel AI services + gateway deployment

### Validation Logic
- [ ] 🔴 Add pre-deployment checks
- [ ] 🔴 Validate outputs before proceeding to next RG
- [ ] 🔴 Implement fail-fast on dependency errors
- [ ] 🔴 Add retry logic for transient failures

**Exit Criteria**: Automated deployment works in GitHub Actions, <60 min total time

---

## Phase 5: Documentation & Migration (Weeks 11-12)

### Core Documentation
- [ ] 🔴 Update `docs/how_to_use.md` with multi-RG instructions
- [ ] 🔴 Update `docs/architecture.md` with new RG boundaries
- [ ] 🔴 Create `docs/migration-guide.md` (fresh/move/hybrid options)
- [ ] 🔴 Update `README.md` quick start
- [ ] 🔴 Add troubleshooting section for cross-RG issues

### Operator Guides
- [ ] 🔴 Create deployment walkthrough with screenshots
- [ ] 🔴 Document rollback procedures
- [ ] 🔴 Create RBAC setup guide (per-RG permissions)
- [ ] 🔴 Document cost tracking strategies

### Migration Support
- [ ] 🔴 Test fresh deployment path
- [ ] 🔴 Document `az resource move` approach (if feasible)
- [ ] 🔴 Create hybrid migration example
- [ ] 🔴 Test data migration scenarios (Storage, Cosmos DB)

### Training Materials
- [ ] 🔴 Record video walkthrough (15-20 minutes)
- [ ] 🔴 Create FAQ document
- [ ] 🔴 Prepare presentation for internal teams
- [ ] 🔴 Schedule training sessions

### Deprecation Plan
- [ ] 🔴 Add deprecation warning to main.bicep
- [ ] 🔴 Update GitHub Actions workflows with migration notice
- [ ] 🔴 Set sunset date (recommend: 6 months from GA)
- [ ] 🔴 Communicate timeline to stakeholders

**Exit Criteria**: Complete documentation, migration path validated, training delivered

---

## Phase 6: Validation & Optimization (Weeks 13-14)

### Unit Testing
- [ ] 🔴 Test each RG deploys in isolation
- [ ] 🔴 Validate parameter schemas with Pester/BATS
- [ ] 🔴 Test with various toggle combinations

### Integration Testing
- [ ] 🔴 End-to-end deployment (all 5 RGs)
- [ ] 🔴 Validate private endpoint connectivity
- [ ] 🔴 Test cross-RG DNS resolution
- [ ] 🔴 Validate monitoring data flows to Log Analytics
- [ ] 🔴 Test AI services can access Key Vault secrets

### Performance Testing
- [ ] 🔴 Measure sequential deployment time
- [ ] 🔴 Measure parallel deployment time
- [ ] 🔴 Compare with baseline (current fails)
- [ ] 🔴 Optimize bottlenecks (target: <60 min)

### Security Testing
- [ ] 🔴 Validate RBAC per RG
- [ ] 🔴 Test least-privilege service principal
- [ ] 🔴 Verify private endpoints block public access
- [ ] 🔴 Test NSG rules effective across RGs

### Disaster Recovery Testing
- [ ] 🔴 Test single RG deletion and redeploy
- [ ] 🔴 Test complete environment rollback
- [ ] 🔴 Simulate regional outage (redeploy to secondary region)
- [ ] 🔴 Validate backup/restore procedures

### Cost Validation
- [ ] 🔴 Compare infrastructure costs (should be identical)
- [ ] 🔴 Measure operational overhead (CI/CD minutes)
- [ ] 🔴 Validate cost allocation tags per RG

**Exit Criteria**: All tests pass, performance meets targets, security validated

---

## Phase 7: Production Rollout (Weeks 15+)

### Pilot Program
- [ ] 🔴 Deploy to test environment
- [ ] 🔴 Onboard 2-3 internal pilot teams
- [ ] 🔴 Collect feedback and iterate
- [ ] 🔴 Document lessons learned

### Production Readiness
- [ ] 🔴 Security sign-off
- [ ] 🔴 Architecture review approval
- [ ] 🔴 Operations team training
- [ ] 🔴 Runbook finalized

### GA Release
- [ ] 🔴 Update default workflows to multi-RG
- [ ] 🔴 Announce to all teams via email/Slack
- [ ] 🔴 Provide migration support (office hours)
- [ ] 🔴 Monitor first 5 production deployments

### Migration Support (Months 1-3)
- [ ] 🔴 Assist existing teams with migration
- [ ] 🔴 Update documentation based on feedback
- [ ] 🔴 Address edge cases and issues
- [ ] 🔴 Track adoption metrics

### Legacy Deprecation (Months 4-6)
- [ ] 🔴 Send final deprecation notice (3 months out)
- [ ] 🔴 Update workflows to show migration reminder
- [ ] 🔴 Migrate remaining teams
- [ ] 🔴 Archive single-RG template (keep for reference)

**Exit Criteria**: 90%+ teams migrated, single-RG template deprecated

---

## Success Metrics Tracking

### Deployment Metrics
- [ ] 🔴 Template size reduction: Target < 2MB per RG (Currently: fails at ~5MB)
- [ ] 🔴 GitHub Actions success rate: Target >95% (Currently: ~60% due to HTTP 413)
- [ ] 🔴 Total deployment time: Target <60 min (Currently: fails/timeout)
- [ ] 🔴 Parallel deployment efficiency: Target >30% time savings

### Operational Metrics
- [ ] 🔴 MTTR (Mean Time To Repair): Target <30 min per RG
- [ ] 🔴 Failed deployment recovery: Target <15 min (delete RG + retry)
- [ ] 🔴 Deployment frequency: Increase from quarterly to weekly

### Developer Experience Metrics
- [ ] 🔴 Onboarding time: Target <2 hours with documentation
- [ ] 🔴 Troubleshooting time: Target 50% reduction
- [ ] 🔴 Documentation satisfaction: Target >4/5 rating

---

## Risk Register

| Risk | Status | Mitigation | Owner |
|------|--------|------------|-------|
| Circular dependencies discovered | 🟡 Monitoring | Dependency graph validation in Phase 1 | Architect |
| Cross-RG PE connectivity fails | 🔴 Open | Test in Phase 6, fallback to same-RG PEs | Network Eng |
| Migration path too complex | 🔴 Open | Create 3 options (fresh/move/hybrid) | DevOps Lead |
| Orchestration script failures | 🔴 Open | Dry-run mode, comprehensive error handling | DevOps Eng |
| RBAC permission gaps in CI/CD | 🔴 Open | Test with least-privilege SP before prod | Security |
| Backward compatibility broken | 🔴 Open | Keep single-RG option for 6 months | PM |

---

## Team Assignments

| Phase | Lead Engineer | Support | Estimated Hours |
|-------|--------------|---------|-----------------|
| Analysis & Design | Architect | All | 40h |
| Bicep Refactoring | Bicep Specialist | DevOps Eng | 120h |
| Terraform Refactoring | Terraform Specialist | DevOps Eng | 100h |
| Orchestration | DevOps Lead | Both Specialists | 60h |
| Documentation | Technical Writer | All | 40h |
| Testing | QA Engineer | All | 60h |
| **Total** | | | **420h (~11 weeks for 1 FTE)** |

**Recommended**: 2 FTEs × 6 weeks = 480h (includes 60h buffer)

---

## Decision Log

| Date | Decision | Rationale | Stakeholders |
|------|----------|-----------|--------------|
| 2025-11-05 | 5 RG structure proposed | Logical separation, manageable dependencies | Architecture Team |
| TBD | Orchestration method chosen | | DevOps Team |
| TBD | Private endpoint placement decided | | Network Team |
| TBD | Migration path finalized | | Operations Team |

---

## Next Steps (This Week)

1. **Schedule architecture review** (90 minutes)
   - Attendees: Architect, Lead Engineers, Product Manager
   - Agenda: Review refactoring plan, validate RG boundaries, discuss risks

2. **Finalize orchestration approach** (decision needed)
   - Evaluate 4 options (Bash, Bicep, GitHub Actions, Terraform)
   - Consider: Team skills, maintenance burden, existing patterns

3. **Begin dependency mapping** (hands-on)
   - Extract all module references from main.bicep (4,513 lines)
   - Create detailed dependency matrix in Mermaid
   - Identify any circular dependencies

4. **Allocate team resources** (planning)
   - Assign leads for Bicep and Terraform refactoring
   - Schedule sprint planning for Phase 2 kickoff
   - Set up project tracking (GitHub Projects/Azure DevOps)

---

**Document Owner**: AI Landing Zone Team  
**Review Frequency**: Weekly during active phases  
**Feedback**: Open issue in GitHub repository with label `refactoring`
