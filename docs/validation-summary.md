# Documentation Validation System

## Overview

The BotGames project now includes comprehensive documentation validation scripts that ensure consistency, completeness, and proper cross-referencing across all documentation.

## Validation Scripts

### 1. `scripts/validate-docs.ps1`
**Purpose**: Comprehensive documentation structure and cross-reference validation

**Features**:
- Validates document metadata (Document ID, Version, Last Updated)
- Checks for required sections based on document type
- Validates cross-references between documents
- Identifies broken file links
- Detects orphaned documents
- Generates detailed validation reports

**Usage**:
```bash
# Basic validation
make validate-docs
pwsh ./scripts/validate-docs.ps1

# Verbose output
pwsh ./scripts/validate-docs.ps1 -Verbose
```

### 2. `scripts/fix-cross-references.ps1`
**Purpose**: Automatically fixes common cross-reference and metadata issues

**Features**:
- Fixes broken document ID references
- Updates relative file paths
- Standardizes metadata format
- Updates timestamps
- Dry-run mode for safe testing

**Usage**:
```bash
# Dry run to see what would be changed
make fix-docs-dry
pwsh ./scripts/fix-cross-references.ps1 -DryRun

# Apply fixes
make fix-docs
pwsh ./scripts/fix-cross-references.ps1

# Update timestamps
pwsh ./scripts/fix-cross-references.ps1 -UpdateTimestamps
```

### 3. `scripts/check-templates.ps1`
**Purpose**: Validates that documents follow their respective templates

**Features**:
- Checks requirements documents against requirements template
- Validates solution design documents against design template
- Verifies ADR documents follow ADR template
- Can automatically add missing sections
- Generates compliance reports

**Usage**:
```bash
# Check compliance
make check-templates
pwsh ./scripts/check-templates.ps1

# Strict mode (fails on any deviation)
pwsh ./scripts/check-templates.ps1 -Strict

# Auto-fix missing sections
pwsh ./scripts/check-templates.ps1 -Fix
```

## Makefile Integration

All validation scripts are integrated into the Makefile for easy execution:

```bash
# Documentation validation commands
make validate-docs        # Run full documentation validation
make fix-docs             # Fix cross-references automatically
make check-templates      # Check template compliance

# Advanced options
make validate-docs-verbose # Detailed validation output
make fix-docs-dry         # Preview fixes without applying
make check-templates-strict # Strict template compliance
make check-templates-fix  # Auto-fix template issues

# Combined workflows
make docs-validate        # Run validation + template check
make docs-fix            # Run fixes + template auto-fix
```

## Validation Rules

### Requirements Documents
- Must have Document ID, Version, and Last Updated metadata
- Should include Overview, Requirements, and Acceptance Criteria sections
- Requirements should use sequential numbering (REQ-CATEGORY-001, etc.)
- Should include cross-references to related documents

### Solution Design Documents
- Must have Document ID, Version, and Last Updated metadata
- Should include Overview, Architecture, and Implementation sections
- Should reference requirements they satisfy
- Should include diagrams where appropriate

### ADR Documents
- Must include Status, Context, Decision, and Consequences sections
- Status must be one of: PROPOSED, ACCEPTED, SUPERSEDED, DEPRECATED
- Should include implementation details and review dates

### Cross-References
- All document ID references must point to existing documents
- All file path references must point to existing files
- Documents should be properly linked to avoid orphans

## Current Validation Status

The validation system has identified areas for improvement in our documentation:

### Key Issues Found
- Some documents missing required template sections
- Several broken cross-references to non-existent documents
- Some documents may be orphaned (not referenced by others)
- Inconsistent metadata formatting

### Recommended Actions
1. Run `make check-templates-fix` to auto-add missing sections
2. Run `make fix-docs` to fix cross-reference issues
3. Review and update broken links manually
4. Add cross-references to reduce orphaned documents

## Integration with Development Workflow

The validation scripts are designed to integrate with your development workflow:

1. **Pre-commit**: Run `make docs-validate` before committing changes
2. **CI/CD**: Include validation in your CI pipeline
3. **Regular maintenance**: Run validation weekly to catch issues early
4. **New documents**: Use templates and run validation immediately

## Future Enhancements

Planned improvements to the validation system:

- **Auto-generation**: Generate document stubs from templates
- **Link validation**: Validate external URLs and references
- **Content validation**: Check for required content patterns
- **Integration tests**: Validate document/code consistency
- **Metrics dashboard**: Track documentation quality over time