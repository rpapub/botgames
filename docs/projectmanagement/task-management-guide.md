# Task Management Guide

## Overview

The BotGames project uses a GitHub-native task management system that provides structured task creation, label-based workflows, and CLI automation. This guide covers comprehensive usage patterns, advanced workflows, and best practices for effective task management.

## System Architecture

### Core Components

1. **GitHub Issues** - Source of truth for all tasks
2. **Issue Templates** - Structured task creation forms
3. **Label System** - Metadata and workflow management
4. **GitHub CLI Scripts** - Automation and efficiency tools
5. **Project Integration** - Automatic visibility in Project #6

### Data Flow

```mermaid
graph TB
    Template[Issue Template] --> Issue[GitHub Issue]
    Issue --> Labels[Label Assignment]
    Labels --> Project[Project #6]
    Issue --> Workflow[Status Workflow]
    Workflow --> Completion[Task Completion]

    CLI[CLI Scripts] --> Template
    CLI --> Labels
    CLI --> Workflow
```

## Issue Prefix Guidelines

### CRITICAL: Development Phase Discipline

**IMPORTANT**: The BotGames project follows a strict phase-based development approach. Issue prefixes MUST reflect the current project phase and development readiness.

#### [DESIGN] vs [DEV] Usage Rules

**[DESIGN] Prefix - When to Use**:
- ✅ **Architecture and system design**: Component architecture, service design, integration patterns
- ✅ **API specifications**: OpenAPI schemas, service contracts, data models
- ✅ **Solution documentation**: Solution design documents, technical specifications
- ✅ **Research and analysis**: Technology evaluation, pattern analysis, feasibility studies
- ✅ **Pre-implementation planning**: Before any code is written

**[DEV] Prefix - When to Use**:
- ✅ **ONLY when design is complete**: Solution design documents exist and are approved
- ✅ **Implementation tasks**: Code implementation of designed components
- ✅ **Testing implementation**: Unit tests, integration tests for implemented features
- ✅ **Refinement of existing code**: Bug fixes, performance improvements, refactoring

#### [DEV] Issue Restrictions

**CRITICAL RESTRICTIONS for [DEV] Issues**:

1. **Design Prerequisites**:
   - ✅ MUST reference existing solution design document (SOL-COMP-*, SOL-ANA-*, etc.)
   - ✅ MUST have clear technical specifications from design phase
   - ❌ CANNOT be created without corresponding [DESIGN] work completed

2. **Priority Restrictions**:
   - ❌ **P0/P1 FORBIDDEN** for backlog ideas without complete design
   - ❌ **P0/P1 FORBIDDEN** for exploratory or experimental work
   - ✅ **P0/P1 ALLOWED** only for implementation of approved, designed features
   - ✅ **P2/P3 ALLOWED** for backlog ideas but MUST be labeled "backlog-idea"

3. **Mandatory Labels for Unready [DEV] Issues**:
   - All [DEV] issues without complete design MUST include:
     - `status:backlog-idea` (not `status:backlog`)
     - `requires-design`
     - Maximum priority: `priority:p3-low`

4. **Quality Gate Enforcement**:
   - [DEV] issues claiming P0/P1 without design documentation will be:
     - Immediately downgraded to P3
     - Relabeled as `status:backlog-idea`
     - Blocked until design work is completed

#### Correct Issue Flow

```mermaid
graph TD
    Idea[Project Idea] --> Design[DESIGN Issue]
    Design --> DesignDoc[Solution Design Document]
    DesignDoc --> DevReady{Design Complete?}
    DevReady -->|Yes| DevTask[DEV Issue - P0/P1 Allowed]
    DevReady -->|No| BacklogIdea[DEV Issue - backlog-idea, P3 only]
    BacklogIdea --> Design
    DevTask --> Implementation[Code Implementation]
```

#### Examples of Correct Usage

**✅ CORRECT [DESIGN] Issue**:
```
Title: [DESIGN] Design Event-Driven Service Architecture
Priority: P1 (allowed - design work)
Labels: type:design, priority:p1-high, component:architecture
References: REQ-FUNC-100 through REQ-FUNC-110
Deliverable: docs/solution-design/components/event-architecture.md
```

**✅ CORRECT [DEV] Issue (Design Complete)**:
```
Title: [DEV] Implement TickScheduler with EventQueue Integration
Priority: P1 (allowed - design exists)
Labels: type:feature, priority:p1-high, component:scheduler
References: docs/solution-design/components/tick-scheduler.md (completed)
Dependencies: Solution design SOL-COMP-008 complete
```

**❌ INCORRECT [DEV] Issue (No Design)**:
```
Title: [DEV] Add cool new feature for better UX
Priority: P1 (FORBIDDEN - no design)
Should be: Priority P3, status:backlog-idea, requires-design
```

**✅ CORRECTED Version**:
```
Title: [DEV] Add cool new feature for better UX
Priority: P3 (maximum for backlog ideas)
Labels: type:feature, priority:p3-low, status:backlog-idea, requires-design
Note: Requires [DESIGN] issue to specify architecture and requirements
```

#### Enforcement Actions

**For Non-Compliant [DEV] Issues**:
1. **Immediate Downgrade**: P0/P1 → P3 for issues without design backing
2. **Status Change**: `status:backlog` → `status:backlog-idea`
3. **Label Addition**: Add `requires-design` label
4. **Comment Requirement**: Explain missing design prerequisites
5. **Block Assignment**: Cannot be assigned until design work is complete

**Validation Script Integration**:
The `validate-issue.ps1` script now includes checks for:
- [DEV] issues with P0/P1 without design document references
- Missing `backlog-idea` status for unready development work
- Proper design document links in ready [DEV] issues

## Task Types and Templates

### Development Task Template

**When to Use**: Feature implementation, component development, system improvements

**Key Fields**:
- **Component/Module**: Which part of the system (required)
- **Priority**: P0 (Critical) through P3 (Low)
- **Requirements Reference**: Links to REQ-* or SOL-* documents
- **Acceptance Criteria**: Checkboxes for completion requirements
- **Technical Notes**: Implementation guidance
- **Effort Estimation**: XS through XL sizing

**Example Usage**:
```bash
./.projectmanagement/scripts/create-task.sh \
  -t dev \
  -c solver \
  -p p1 \
  -T "Implement progressive confidence tracking"
```

**Template Outputs**:
- Title: `[DEV] Implement progressive confidence tracking`
- Labels: `type:feature`, `status:backlog`, `component:solver`, `priority:p1-high`
- Auto-assigned to Project #6

**Quality Requirements**:
- Component/Module field MUST specify actual system component
- Requirements Reference MUST link to actual REQ-* or SOL-* documents
- Acceptance Criteria MUST contain specific, measurable conditions
- Technical Notes MUST provide implementation guidance or constraints
- ALL template placeholders MUST be replaced with meaningful content

### Bug Report Template

**When to Use**: System defects, unexpected behavior, error conditions

**Key Fields**:
- **Affected Component**: Component experiencing the issue
- **Severity**: Critical (system broken) through Low (cosmetic)
- **Steps to Reproduce**: Detailed reproduction steps
- **Environment**: OS, Python version, browser details
- **Expected vs Actual Behavior**: Clear problem description

**Example Usage**:
```bash
./.projectmanagement/scripts/create-task.sh \
  -t bug \
  -c scheduler \
  -T "Permit deadlines not enforced correctly"
```

**Bug Triage Process**:
1. **Quality Gate**: Verify issue contains meaningful content (not template boilerplate)
2. **Initial Assessment**: Severity and component assignment
3. **Reproduction**: Verify steps and environment
4. **Root Cause Analysis**: Investigation and diagnosis
5. **Fix Implementation**: Code changes and testing
6. **Verification**: Confirm resolution

**Bug Report Quality Requirements**:
- Steps to Reproduce MUST be specific to the actual bug (not generic examples)
- Environment details MUST reflect actual testing environment
- Expected vs Actual behavior MUST describe the specific issue
- Screenshots/logs MUST be provided when applicable

### Design Document Template

**When to Use**: Architecture decisions, component designs, API specifications

**Key Fields**:
- **Document Type**: ADR, Component Design, API Design, Requirements
- **Document ID**: SOL-COMP-003, ADR-0004, etc.
- **Scope**: What the document will cover
- **Stakeholders**: Who needs this documentation
- **Deliverables**: Specific items to include

**Example Usage**:
```bash
./.projectmanagement/scripts/create-task.sh \
  -t design \
  -T "Document browser integration patterns"
```

**Documentation Workflow**:
1. **Scope Definition**: Clear boundaries and objectives
2. **Research Phase**: Gather requirements and context
3. **Draft Creation**: Initial documentation
4. **Review Cycle**: Stakeholder feedback and iteration
5. **Finalization**: Publication and linking

### Integration Task Template

**When to Use**: Cross-service coordination, API integration, workflow implementation

**Key Fields**:
- **Services/Components**: Which services need integration
- **Integration Type**: API, Data Model, Event/Message, etc.
- **Current State**: Assessment of existing components
- **Success Criteria**: How to measure completion
- **Risk Analysis**: Potential issues and mitigations

**Example Usage**:
```bash
./.projectmanagement/scripts/create-task.sh \
  -t integration \
  -T "Connect Scheduler with Runbook API"
```

**Integration Workflow**:
1. **Contract Definition**: API and data model agreements
2. **Interface Implementation**: Code changes in both services
3. **Integration Testing**: End-to-end validation
4. **Performance Testing**: Load and stress testing
5. **Deployment Coordination**: Rollout strategy

## Label System and Workflows

### Status Workflow

The status labels represent the task lifecycle:

```
backlog → ready → in-progress → review → testing → done
   ↓         ↓         ↓                             ↑
blocked ←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←←
```

**Status Definitions**:

- **`status:backlog`** - Task identified but not yet planned
  - No assignee required
  - May lack detailed requirements
  - Periodically reviewed for prioritization

- **`status:ready`** - Task planned and ready for work
  - Clear requirements and acceptance criteria
  - Dependencies resolved
  - Can be assigned immediately

- **`status:in-progress`** - Active development
  - Assigned to developer
  - Work has started
  - Regular progress updates expected

- **`status:review`** - Implementation complete, awaiting review
  - Pull request created
  - Code review in progress
  - May require iterations

- **`status:testing`** - Review complete, testing in progress
  - Manual testing
  - Integration testing
  - Performance validation

- **`status:done`** - Task completed and verified
  - All acceptance criteria met
  - Testing passed
  - Changes deployed/merged

- **`status:blocked`** - Cannot proceed due to dependencies
  - External dependency
  - Technical blocker
  - Waiting for other tasks

### Priority System

**Priority Guidelines**:

- **P0 - Critical**: System down, data loss, blocks all other work
  - Example: "Scheduler service crashes on startup"
  - Response time: Immediate
  - Assignee: Most experienced developer

- **P1 - High**: Important for current sprint, affects key functionality
  - Example: "Solver engine gives wrong answers for complex patterns"
  - Response time: Within 1 day
  - Assignee: Component owner

- **P2 - Medium**: Normal development work, planned features
  - Example: "Add error injection to human simulation"
  - Response time: Within current sprint
  - Assignee: Available team member

- **P3 - Low**: Nice to have, future improvements
  - Example: "Improve log message formatting"
  - Response time: Future sprint
  - Assignee: Optional

### Component Organization

**Component Responsibilities**:

- **`component:scheduler`** - Session orchestration, permit management, timing coordination
- **`component:solver`** - Strategy execution, constraint reasoning, human simulation
- **`component:browser-runner`** - Browser automation, game interaction, DOM manipulation
- **`component:runbook-api`** - Runbook management, workflow orchestration
- **`component:control-panel`** - Web UI, user management, configuration
- **`component:sdk`** - Generated models, API clients, shared utilities
- **`component:integration`** - Cross-service communication, end-to-end workflows
- **`component:infrastructure`** - Build system, deployment, CI/CD

## Advanced CLI Usage

### Task Creation Patterns

**Component-Focused Development**:
```bash
# Create related tasks for a component
./scripts/create-task.sh -t dev -c solver -p p1 -T "Implement constraint system"
./scripts/create-task.sh -t dev -c solver -p p1 -T "Add strategy fusion logic"
./scripts/create-task.sh -t test -c solver -p p2 -T "Add unit tests for solver"
./scripts/create-task.sh -t doc -c solver -p p2 -T "Document solver API"
```

**Sprint Planning**:
```bash
# Create sprint tasks with consistent priority
for task in "Implement feature A" "Fix bug B" "Document API C"; do
    ./scripts/create-task.sh -t dev -p p1 -T "$task"
done
```

**Bug Triage**:
```bash
# Create bug with immediate assignment
./scripts/create-task.sh \
  -t bug \
  -c scheduler \
  -p p0 \
  -a @me \
  -T "Service crashes on invalid permit" \
  -l "severity:critical"
```

### Task Filtering and Queries

**Developer Workflows**:
```bash
# My current work
./scripts/list-tasks.sh -a @me -s in-progress

# Ready tasks for my components
./scripts/list-tasks.sh -c solver,scheduler -s ready

# Review queue
./scripts/list-tasks.sh -s review -p p0,p1
```

**Manager Workflows**:
```bash
# Sprint overview
./scripts/list-tasks.sh -p p1,p2 -S open -l 50

# Blocked tasks requiring attention
./scripts/list-tasks.sh -s blocked -f table

# Component health check
for component in scheduler solver browser-runner; do
    echo "=== $component ==="
    ./scripts/list-tasks.sh -c $component -s in-progress,review
done
```

**Quality Assurance**:
```bash
# Testing queue
./scripts/list-tasks.sh -s testing

# Bug status
./scripts/list-tasks.sh -t bug -S all -f csv > bug-report.csv

# Critical issues
./scripts/list-tasks.sh -p p0 -S open
```

### Batch Operations

**Status Updates**:
```bash
# Move sprint tasks to ready
for issue in 123 124 125 126; do
    ./scripts/update-task.sh $issue -s ready
done

# Complete related tasks
for issue in 127 128 129; do
    ./scripts/update-task.sh $issue -s done -c -m "Completed as part of feature X"
done
```

**Label Management**:
```bash
# Add effort estimates
./scripts/update-task.sh 123 -l "effort:l"
./scripts/update-task.sh 124 -l "effort:m"

# Mark as phase 1 tasks
for issue in 123 124 125; do
    ./scripts/update-task.sh $issue -l "phase:1-core"
done
```

## Workflow Integration

### Git Integration

**Branch Naming Convention**:
```bash
# Feature branches
git checkout -b feature/123-constraint-system
git checkout -b feature/124-solver-integration

# Bug fix branches
git checkout -b fix/125-permit-timeout
git checkout -b hotfix/126-scheduler-crash

# Documentation branches
git checkout -b docs/127-api-documentation
```

**Commit Message Patterns**:
```bash
# Reference issues
git commit -m "Add constraint validation logic (#123)"

# Close issues
git commit -m "Fix permit timeout bug

- Increase default timeout from 5s to 10s
- Add retry logic for network delays
- Improve error messages

Closes #125"

# Multiple issues
git commit -m "Implement solver integration (#123, #124)

- Add constraint system
- Integrate with strategy engine
- Update documentation

Addresses #123, closes #124"
```

### Pull Request Integration

**PR Templates** (`.github/pull_request_template.md`):
```markdown
## Description
Brief description of changes

## Related Issues
- Closes #123
- Addresses #124
- Related to #125

## Changes
- [ ] Implementation complete
- [ ] Tests added/updated
- [ ] Documentation updated
- [ ] Breaking changes documented

## Testing
- [ ] Unit tests pass
- [ ] Integration tests pass
- [ ] Manual testing completed

## Review Checklist
- [ ] Code follows project standards
- [ ] All acceptance criteria met
- [ ] No security issues introduced
```

**Automated Issue Updates**:
- PR creation → Issue moves to `status:review`
- PR merge → Issue moves to `status:testing`
- Deployment → Issue moves to `status:done`

### CI/CD Integration

**GitHub Actions Integration**:
```yaml
# .github/workflows/task-automation.yml
name: Task Automation

on:
  pull_request:
    types: [opened, merged]
  issue_comment:
    types: [created]

jobs:
  update-task-status:
    if: github.event.action == 'opened'
    runs-on: ubuntu-latest
    steps:
      - name: Move linked issues to review
        uses: actions/github-script@v6
        with:
          script: |
            // Find linked issues and update status
            const { data: linkedIssues } = await github.rest.issues.listForRepo({
              owner: context.repo.owner,
              repo: context.repo.repo,
              state: 'open'
            });

            // Update status labels for linked issues
            for (const issue of linkedIssues) {
              if (context.payload.pull_request.body.includes(`#${issue.number}`)) {
                await github.rest.issues.removeLabel({
                  owner: context.repo.owner,
                  repo: context.repo.repo,
                  issue_number: issue.number,
                  name: 'status:in-progress'
                });

                await github.rest.issues.addLabels({
                  owner: context.repo.owner,
                  repo: context.repo.repo,
                  issue_number: issue.number,
                  labels: ['status:review']
                });
              }
            }
```

## Reporting and Analytics

### Sprint Reports

**Sprint Planning Report**:
```bash
#!/bin/bash
# Generate sprint planning report

echo "# Sprint Planning Report"
echo "Generated: $(date)"
echo ""

echo "## Ready Tasks (by Priority)"
for priority in p0 p1 p2 p3; do
    echo "### Priority $priority"
    ./scripts/list-tasks.sh -s ready -p $priority -f table
    echo ""
done

echo "## In Progress Tasks"
./scripts/list-tasks.sh -s in-progress -f table

echo "## Blocked Tasks"
./scripts/list-tasks.sh -s blocked -f table
```

**Sprint Retrospective Report**:
```bash
#!/bin/bash
# Generate retrospective metrics

echo "# Sprint Retrospective"
echo ""

echo "## Completed Tasks (Last 2 Weeks)"
gh issue list --state closed --limit 50 --json number,title,closedAt,labels \
  --jq '.[] | select(.closedAt > (now - 14*24*3600 | todate)) | [.number, .title, .closedAt] | @tsv'

echo ""
echo "## Cycle Time Analysis"
# Custom script to analyze issue lifecycle times
```

### Component Health Reports

**Component Status Dashboard**:
```bash
#!/bin/bash
# Component health dashboard

components=("scheduler" "solver" "browser-runner" "runbook-api" "control-panel" "sdk")

echo "# Component Status Dashboard"
echo "Generated: $(date)"
echo ""

for component in "${components[@]}"; do
    echo "## $component"
    echo ""

    echo "### Active Tasks"
    active=$(gh issue list --label "component:$component" --state open --json number | jq length)
    echo "Total open: $active"

    echo ""
    echo "### By Status"
    for status in backlog ready in-progress review testing blocked; do
        count=$(gh issue list --label "component:$component,status:$status" --json number | jq length)
        echo "- $status: $count"
    done

    echo ""
    echo "### Recent Activity"
    gh issue list --label "component:$component" --limit 5 --json number,title,updatedAt \
      --jq '.[] | [.number, .title, .updatedAt] | @tsv'

    echo ""
done
```

### Performance Metrics

**Task Velocity Tracking**:
```bash
#!/bin/bash
# Calculate team velocity

# Tasks completed per week
for week in {0..3}; do
    start_date=$(date -d "-$((week+1)) weeks" +%Y-%m-%d)
    end_date=$(date -d "-$week weeks" +%Y-%m-%d)

    completed=$(gh issue list --state closed --json closedAt \
      --jq ".[] | select(.closedAt >= \"$start_date\" and .closedAt < \"$end_date\")" | jq length)

    echo "Week ending $end_date: $completed tasks completed"
done

# Average cycle time
gh issue list --state closed --limit 100 --json number,createdAt,closedAt \
  --jq '.[] | [.number, (.closedAt | fromdateiso8601) - (.createdAt | fromdateiso8601)] | @csv'
```

## Issue Quality Standards

### Mandatory Requirements

**CRITICAL**: All issues MUST contain meaningful, specific content. Issues with template boilerplate text will be immediately closed.

#### Unacceptable Issue Bodies
- Verbatim template text without customization
- Generic placeholder content like "Add description here"
- Copy-pasted examples without adaptation
- Empty or minimal descriptions
- Template checkboxes left unchecked without explanation

#### Required Content Standards

1. **Specific Problem/Goal Statement**
   - What exactly needs to be done?
   - Why is this work necessary?
   - What problem does it solve?

2. **Detailed Context**
   - Background information
   - Related system components
   - Dependencies and constraints
   - Links to relevant documentation

3. **Clear Acceptance Criteria**
   - Specific, measurable outcomes
   - Definition of "done"
   - Testing requirements
   - Documentation requirements

4. **Technical Implementation Notes**
   - Suggested approach or architecture
   - Known constraints or considerations
   - Integration points
   - Performance requirements

### Issue Review Process

#### Pre-Creation Checklist
Before creating an issue, verify:
- [ ] Title is specific and descriptive
- [ ] Problem/goal is clearly stated
- [ ] All template fields are filled with meaningful content
- [ ] Acceptance criteria are detailed and testable
- [ ] Component and priority are correctly assigned
- [ ] Related issues/documentation are referenced

#### Quality Gate Enforcement

**Immediate Actions for Low-Quality Issues**:
1. Close issue with "insufficient detail" label
2. Comment with specific improvement requirements
3. Remove from project boards
4. Do not assign to developers

**Quality Gate Script**:
```bash
# Check for template boilerplate in recent issues
./scripts/validate-issue-quality.sh --recent 10

# Auto-close issues with insufficient detail
./scripts/auto-close-insufficient-issues.sh
```

## Best Practices

### Task Creation

1. **Use Descriptive Titles**
   - Good: "Implement progressive confidence tracking in solver engine"
   - Bad: "Fix solver"
   - Good: "Add permit timeout handling to scheduler service"
   - Bad: "Scheduler issue"

2. **Include Context**
   - Link to requirements: "REQ-FUNC-310"
   - Reference design docs: "SOL-COMP-002"
   - Mention related issues: "#123, #124"
   - Explain business value or user impact

3. **Define Clear Acceptance Criteria**
   - Specific, testable conditions
   - Include performance requirements
   - Specify documentation needs
   - List integration testing requirements

4. **Estimate Effort Appropriately**
   - XS: < 1 day (simple fixes, small changes)
   - S: 1-2 days (single feature, straightforward implementation)
   - M: 3-5 days (complex feature, multiple files)
   - L: 1-2 weeks (major component, significant design)
   - XL: > 2 weeks (should be broken down)

5. **Mandatory Content Validation**
   - Replace ALL template placeholders with actual content
   - Customize examples to match specific requirements
   - Fill out all required template sections
   - Provide concrete implementation guidance

### Task Management

1. **Regular Status Updates**
   - Update status when work begins
   - Comment on progress and blockers
   - Move to review when ready

2. **Effective Labeling**
   - Always include component label
   - Set appropriate priority
   - Add effort estimate
   - Use type labels consistently

3. **Dependency Management**
   - Identify dependencies early
   - Use "blocked" status appropriately
   - Link related issues
   - Communicate blockers clearly

### Team Coordination

1. **Daily Standups**
   ```bash
   # My current work
   ./scripts/list-tasks.sh -a @me -s in-progress

   # What I'm planning to work on
   ./scripts/list-tasks.sh -a @me -s ready -l 3

   # My blockers
   ./scripts/list-tasks.sh -a @me -s blocked
   ```

2. **Sprint Planning**
   ```bash
   # Sprint capacity
   ./scripts/list-tasks.sh -s ready -p p1,p2

   # Component balance
   for component in scheduler solver browser-runner; do
       ./scripts/list-tasks.sh -c $component -s ready
   done
   ```

3. **Code Review Workflow**
   ```bash
   # Review queue
   ./scripts/list-tasks.sh -s review -p p0,p1

   # Update after review
   ./scripts/update-task.sh 123 -s testing -m "PR approved, moving to testing"
   ```

## Troubleshooting

### Common Issues

**Label Conflicts**:
```bash
# Remove conflicting status labels
./scripts/update-task.sh 123 -r "status:backlog" -r "status:ready" -l "status:in-progress"

# Reset to clean state
gh issue edit 123 --remove-label "status:backlog,status:ready,status:in-progress"
./scripts/update-task.sh 123 -s in-progress
```

**Project Assignment Failures**:
```bash
# Manual project assignment
gh project item-add 6 --owner rpapub --url "https://github.com/rpapub/botgames/issues/123"

# Verify project assignment
gh project item-list 6 --owner rpapub --format json | jq '.[] | select(.content.number == 123)'
```

**Template Issues**:
```bash
# List available templates
ls .github/ISSUE_TEMPLATE/

# Test template creation
gh issue create --template 01-development-task.yml --title "Test Issue" --body ""
```

### Recovery Procedures

**Bulk Label Updates**:
```bash
# Find issues with old labels
gh issue list --label "old-label" --json number --jq '.[].number'

# Update in batch
for issue in $(gh issue list --label "old-label" --json number --jq '.[].number'); do
    ./scripts/update-task.sh $issue -r "old-label" -l "new-label"
done
```

**Data Migration**:
```bash
# Export current state
gh issue list --state all --json number,title,state,labels,assignees,createdAt,closedAt > backup.json

# Migrate old tasks
for issue in $(jq -r '.[] | select(.labels | map(.name) | contains(["old-status"])) | .number' backup.json); do
    ./scripts/update-task.sh $issue -s new-status
done
```

### Performance Optimization

**Efficient Querying**:
```bash
# Use specific filters to reduce API calls
./scripts/list-tasks.sh -c solver -s in-progress,review  # Better than multiple calls

# Cache frequent queries
./scripts/list-tasks.sh -s ready > ready-tasks.txt  # Use file for repeated access
```

**Rate Limiting**:
```bash
# Add delays for bulk operations
for issue in 123 124 125; do
    ./scripts/update-task.sh $issue -s ready
    sleep 1  # Avoid rate limiting
done
```

This comprehensive guide provides the foundation for effective task management in the BotGames project. For specific implementation details, see the related documentation files and script help commands.