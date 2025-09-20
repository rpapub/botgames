# Documentation Validation Report

**Generated**: 2025-09-20 22.07.45

## Summary

- **Errors**: 25
- **Warnings**: 17
- **Fixed Issues**: 0

## Errors

- **overview.md**: Missing required section: Overview
- **overview.md**: Missing required section: Requirements
- **overview.md**: Missing required section: Acceptance Criteria
- **system-overview.md**: Missing required section: Overview
- **system-overview.md**: Missing required section: Requirements
- **performance.md**: Missing required section: Overview
- **performance.md**: Missing required section: Requirements
- **security.md**: Missing required section: Overview
- **security.md**: Missing required section: Requirements
- **botdle-architecture-analysis.md**: Missing required section: Overview
- **botdle-architecture-analysis.md**: Missing required section: Architecture
- **overview.md**: Missing required section: Overview
- **overview.md**: Missing required section: Implementation
- **scheduler.md**: Missing required section: Overview
- **scheduler.md**: Missing required section: Implementation
- **system-overview.md**: Broken file link: ../acceptance/functional-acceptance.md
- **data-models.md**: Broken cross-reference: REQ-FUNC-004
- **data-models.md**: Broken cross-reference: REQ-FUNC-208
- **data-models.md**: Broken cross-reference: REQ-FUNC-301
- **schemas-index.md**: Broken cross-reference: ADR-0002
- **overview.md**: Broken cross-reference: REQ-PERF-001
- **scheduler.md**: Broken cross-reference: REQ-PERF-001
- **solver-engine.md**: Broken cross-reference: REQ-FUNC-208
- **solver-engine.md**: Broken cross-reference: REQ-FUNC-301
- **solver-engine.md**: Broken cross-reference: REQ-FUNC-310

## Warnings

- **overview.md**: Missing Acceptance Criteria section (recommended for requirements)
- **botdle-architecture-analysis.md**: Missing 'Satisfies' requirements references
- **overview.md**: Document may be orphaned (not referenced by other documents)
- **gaming.md**: Document may be orphaned (not referenced by other documents)
- **personas.md**: Document may be orphaned (not referenced by other documents)
- **system-overview.md**: Document may be orphaned (not referenced by other documents)
- **timing.md**: Document may be orphaned (not referenced by other documents)
- **performance.md**: Document may be orphaned (not referenced by other documents)
- **security.md**: Document may be orphaned (not referenced by other documents)
- **botdle-architecture-analysis.md**: Document may be orphaned (not referenced by other documents)
- **data-models.md**: Document may be orphaned (not referenced by other documents)
- **schemas-index.md**: Document may be orphaned (not referenced by other documents)
- **overview.md**: Document may be orphaned (not referenced by other documents)
- **actor-persona-system.md**: Document may be orphaned (not referenced by other documents)
- **scheduler.md**: Document may be orphaned (not referenced by other documents)
- **solver-engine.md**: Document may be orphaned (not referenced by other documents)
- **timing-coordination-system.md**: Document may be orphaned (not referenced by other documents)

## Validation Rules

### Requirements Documents
- Must have Document ID, Version, and Last Updated metadata
- Should include Overview, Requirements, and Acceptance Criteria sections
- Requirements should use sequential numbering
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
