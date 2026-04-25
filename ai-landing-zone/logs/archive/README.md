# Archive Directory

## Purpose

This directory contains historical documentation that has been superseded by newer versions or completed implementations. All archived files are preserved for reference and historical context—**no files are deleted**.

## Archive Structure

```
archive/
├── consistency-audits/      # Superseded consistency verification reports
│   ├── 2025-11/             # November 2025 audits
│   ├── 2025-12/             # December 2025 audits
│   └── 2026-01/             # January 2026 audits (superseded only)
├── deployment-troubleshooting/  # Resolved deployment failure analyses
│   ├── 2025-11/             # November 2025 troubleshooting
│   └── 2025-12/             # December 2025 troubleshooting
├── parity-verification/     # Historical Bicep-Terraform parity reports
│   ├── 2025-11/             # November 2025 parity checks
│   └── 2025-12/             # December 2025 parity checks
├── requirements-verification/  # Outdated requirements verification reports
│   ├── 2025-11/             # November 2025 verification
│   └── 2025-12/             # December 2025 verification
└── root-cause-analyses/     # Resolved root cause investigations
    ├── 2025-11/             # November 2025 analyses
    ├── 2025-12/             # December 2025 analyses
    └── 2026-01/             # January 2026 analyses
```

## Navigation Guidance

### Finding Archived Files

1. **By Category**: Navigate to the appropriate category directory based on the type of documentation you need
2. **By Date**: Within each category, files are organized by month (YYYY-MM format)
3. **By Filename**: All original filenames are preserved with their date stamps

### Common Archive Categories

- **Consistency Audits**: Find historical Bicep-Terraform consistency verification reports. The latest end-of-day audits remain in the active `logs/` directory.
- **Deployment Troubleshooting**: Access resolved deployment failure analyses and fixes that are no longer relevant for current deployments.
- **Parity Verification**: Review past Bicep-Terraform parity assessments and comparisons.
- **Requirements Verification**: Reference historical requirements verification reports that have been superseded by newer versions.
- **Root Cause Analyses**: Examine resolved root cause investigations for issues that have been permanently fixed.

## Archive Maintenance Policy

### Archiving Criteria

Documents are archived when they meet one or more of the following criteria:

1. **Superseded by Newer Versions**: The document has been replaced by a more recent version
2. **Resolved Issues**: The document describes an issue that has been permanently resolved
3. **Completed Features**: The document plans a feature that has been fully implemented
4. **Historical Reference Only**: The document is useful for historical context but not for current operations

### Retention Policy

- **Keep Latest Only**: For recurring reports (consistency audits, parity checks), keep only the latest 2-3 versions in active directories
- **Preserve History**: All superseded versions are moved to archive, never deleted
- **Monthly Organization**: Archive files are organized by month to facilitate chronological navigation
- **Original Filenames**: All filenames are preserved to maintain searchability and references

### What Stays Active

The following types of documentation remain in active directories (`logs/` and `docs/`):

- Current user guides and troubleshooting documentation
- Latest verification and audit reports (final/end-of-day versions only)
- Active reference documentation (architecture, cost optimization, deployment guides)
- Root cause analyses with ongoing relevance
- Feasibility analyses containing design decisions for current implementations
- Implementation notes and changelogs

## Accessing Archived Files

### For Reference

1. Navigate to the appropriate category directory
2. Identify the relevant month (YYYY-MM)
3. Open the file to review historical context

### For Restoration

If an archived file needs to be restored to active directories:

1. Copy (not move) the file from the archive directory
2. Place the copy in the appropriate active directory (`logs/` or `docs/`)
3. Update the file as needed for current context
4. Document the restoration in `IMPLEMENTATION_NOTES.md`

**Important**: Never move files out of the archive. Always copy to preserve the historical record.

## Archive History

### January 26, 2026 - Initial Archive Creation

- **Total Files Archived**: 82 files
- **Active Files Retained**: 45 files
- **Repository Hygiene Improvement**: 64% reduction in active documentation files
- **Categories Created**: 6 categories with monthly subdirectories
- **Archive Audit Report**: `DOCUMENTATION_CLEANUP_AUDIT_2026-01-26.md`

#### Archived File Breakdown:
- Consistency Audits: 36 files (Nov 2025: 19, Dec 2025: 12, Jan 2026: 5 superseded)
- Deployment Troubleshooting: 13 files (Nov 2025: 6, Dec 2025: 7)
- Parity Verification: 6 files (Nov 2025: 2, Dec 2025: 4)
- Requirements Verification: 4 files (Nov 2025: 2, general: 2)
- Implementation Plans: 5 files (Nov 2025: 5)
- Root Cause Analyses: 6 files (Nov 2025: 3, Dec 2025: 2, Jan 2026: 1)

## Contact and Questions

For questions about archived files or to request restoration of specific documents, refer to the latest `IMPLEMENTATION_NOTES.md` in the active `logs/` directory or contact the repository maintainers.

---

**Archive Principle**: Preserve complete history, improve active navigation. Zero deletions, maximum organization.
