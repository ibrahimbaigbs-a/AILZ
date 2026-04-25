# AI Landing Zone Documentation Archive

This directory contains archived documentation that has been superseded by newer versions or completed implementations.

**Archive Date:** December 2, 2025

---

## Archive Structure

### deployment-troubleshooting/2025-11/

Deployment failure analyses and fixes from November 2025. All issues documented here have been resolved and fixes committed to the codebase.

**Files Archived:**

- DEPLOYMENT_ERROR_RESOLUTION_SUMMARY_2025-11-28.md
- DEPLOYMENT_FAILURE_ANALYSIS_2025-11-28.md
- DEPLOYMENT_FAILURE_ANALYSIS_2025-11-27_ROUND2.md
- DEPLOYMENT_FIX_FINAL_2025-11-28.md
- DEPLOYMENT_FIX_IMPLEMENTATION.md
- DEPLOYMENT_FIX_SUMMARY.md
- DEPLOYMENT_ERROR_FIXES_2025-11-13.md
- DEPLOYMENT_ERROR_RESOLUTION.md
- DEPLOYMENT_SEQUENCING_FIX.md

**Status:** ✅ All deployment issues resolved and committed

**Current Documentation:** Fixes are now part of the live infrastructure code (main.jumpvm.tf, main.networking.tf, etc.) and documented in IMPLEMENTATION_NOTES.md

---

### implementation-plans/2025-11/

Feasibility analyses and implementation plans for features that are now fully implemented in both Bicep and Terraform.

**Files Archived:**

- BOT_SERVICE_AUTOMATION_IMPLEMENTATION_PLAN.md
- BOT_SERVICE_APP_ID_CONFLICT_FEASIBILITY.md
- AZURE_UPDATE_MANAGER_AUTOMATION_FEASIBILITY.md
- AI_FOUNDRY_RBAC_TOGGLE_FEASIBILITY.md
- BOT_SERVICE_WORKFLOW_VALIDATION.md

**Status:** ✅ All features fully implemented

**Current Documentation:**

- Bot Service: See BOT_SERVICE_USER_GUIDE.md (active documentation)
- Azure Update Manager: Implemented in both Bicep and Terraform workflows
- AI Foundry RBAC: Configurable via deploy_ai_foundry_rbac parameter
- Implementation details in IMPLEMENTATION_NOTES.md

---

## logs/archive/

### consistency-audits/2025-11/

Superseded consistency audit files. Only final/end-of-day versions are kept in the active logs directory.

**Files Archived:**

- CONSISTENCY_AUDIT_2025-11-13.md (superseded by \_FINAL version)
- CONSISTENCY_AUDIT_2025-11-13_EOD.md (superseded by \_FINAL version)
- CONSISTENCY_AUDIT_2025-11-14.md (superseded by \_FINAL version)
- CONSISTENCY_AUDIT_2025-11-17.md (superseded by \_FINAL version)
- CONSISTENCY_AUDIT_2025-11-21.md (superseded by \_EOD version)
- CONSISTENCY_AUDIT_2025-11-26-27.md (superseded by \_END_OF_DAY version)
- CONSISTENCY_AUDIT_2025-11-28.md (superseded by \_WEEK_END version)

**Current Documentation:** Final versions remain in ai-landing-zone/logs/

---

### requirements-verification/

Outdated requirements verification reports. The latest report is maintained in the logs directory.

**Files Archived:**

- REQUIREMENTS_VERIFICATION_REPORT_2025-11-28_CORRECTED.md
- REQUIREMENTS_VERIFICATION_REPORT_2025-11-26_ACCURATE.md
- REQUIREMENTS_VERIFICATION_REPORT_2025-11-26.md
- REQUIREMENTS_VERIFICATION_REPORT_2025-11-18.md
- REQUIREMENTS_VERIFICATION_REPORT.md
- REQUIREMENTS_VERIFICATION_SUMMARY_2025-11-26.md

**Current Documentation:** REQUIREMENTS_VERIFICATION_REPORT_2025-12-01.md (active)

---

## Accessing Archived Files

Archived files are retained for historical context and troubleshooting reference but are not part of the active documentation set.

### To View Archived Files:

```bash
# Navigate to docs archive
cd ai-landing-zone/docs/archive

# Navigate to logs archive
cd ai-landing-zone/logs/archive
```

### To Search Archived Files:

```bash
# Search for specific content in archived docs
grep -r "search term" ai-landing-zone/docs/archive/

# Search for specific content in archived logs
grep -r "search term" ai-landing-zone/logs/archive/
```

### To Restore Archived Files:

If you need to restore an archived file to the active documentation:

```bash
# Copy (not move) to preserve archive
cp ai-landing-zone/docs/archive/<category>/<file> ai-landing-zone/docs/

# Or for logs
cp ai-landing-zone/logs/archive/<category>/<file> ai-landing-zone/logs/
```

---

## Archive Maintenance Policy

### When to Archive:

- **Deployment Issues:** After issues are resolved and fixes committed
- **Implementation Plans:** After features are fully implemented
- **Consistency Audits:** Keep only final/end-of-day versions in active logs
- **Requirements Verification:** Keep only the latest version in active logs

### When to Keep Active:

- Current user guides and troubleshooting documentation
- Latest verification and audit reports
- Active reference documentation (Compute.md, Cost-Optimization.md, etc.)
- Root cause analyses with ongoing relevance

### Archive Retention:

- Archives are permanent (not deleted)
- Organized by category and date for easy retrieval
- Indexed via this README for navigation

---

## Questions or Issues?

If you need help locating archived documentation or have questions about the archiving process, refer to:

- **DOCUMENTATION_CLEANUP_AUDIT_2025-12-02.md** - Detailed audit explaining archiving decisions
- **IMPLEMENTATION_NOTES.md** - Master implementation log (12,069+ lines)

---

**Last Updated:** December 2, 2025  
**Archive Created By:** Documentation cleanup audit process  
**Total Files Archived:** 27 files (9 deployment + 5 implementation plans + 7 audits + 6 verification reports)
