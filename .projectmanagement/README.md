# Project Management System

This directory contains the GitHub-based task management system for the BotGames project. The system uses GitHub Issues with structured templates, labels, and automation scripts to provide efficient task tracking and workflow management.

## Overview

The BotGames project uses **GitHub Issues as the primary task management system**, enhanced with:

- **Structured Issue Templates** for consistent task creation
- **Label-based Workflow** for status and metadata tracking
- **GitHub CLI Automation** for common operations
- **Project Integration** (automatic addition to Project #6)
- **Component Organization** for multi-service development

## Quick Start

### 1. Setup Labels

First, create all the project labels:

```bash
# Run the label setup script
./.projectmanagement/scripts/setup-labels.sh
```

### 2. Create Your First Task

```bash
# Create a development task with assignee
./.projectmanagement/scripts/create-task.sh \
  -t dev \
  -c solver \
  -p p1 \
  -T "Implement constraint system" \
  -a "@me"

# Create a bug report
./.projectmanagement/scripts/create-task.sh \
  -t bug \
  -c scheduler \
  -p p0 \
  -T "Fix permit timeout issue"

# The script automatically:
# - Creates issue with proper template body
# - Applies component and priority labels
# - Assigns to specified user
# - Adds to BotGames Development project (#6)
```

### 3. List and Filter Tasks

```bash
# View all open tasks
./.projectmanagement/scripts/list-tasks.sh

# View in-progress tasks for solver component
./.projectmanagement/scripts/list-tasks.sh -s in-progress -c solver

# View high priority tasks
./.projectmanagement/scripts/list-tasks.sh -p p1
```

### 4. Update Task Status

```bash
# Move task to in-progress
./.projectmanagement/scripts/update-task.sh 123 -s in-progress

# Complete a task
./.projectmanagement/scripts/update-task.sh 123 -s done -c
```

## File Structure

```
.projectmanagement/
├── README.md              # This file - quick start guide
├── config.yml             # GitHub project configuration
├── labels.yml             # Label definitions with colors
└── scripts/
    ├── setup-labels.sh     # Create all labels in GitHub
    ├── create-task.sh      # Create new tasks with templates
    ├── list-tasks.sh       # List and filter existing tasks
    └── update-task.sh      # Update task status and metadata

.github/ISSUE_TEMPLATE/
├── 01-development-task.yml
├── 02-bug-report.yml
├── 03-design-document.yml
└── 04-integration-task.yml

docs/projectmanagement/
├── task-management-guide.md    # Comprehensive usage guide
├── workflow.md                 # Task lifecycle and workflows
└── lifecycle.md                # Label and template management
```

## Label System

### Status Labels (Solarized Colors)
- `status:backlog` - Task is in the backlog
- `status:ready` - Ready to be worked on
- `status:in-progress` - Currently being worked on
- `status:review` - Completed, awaiting review
- `status:testing` - In testing phase
- `status:done` - Completed and verified
- `status:blocked` - Blocked by dependencies

### Priority Labels
- `priority:p0-critical` - Critical (blocks other work)
- `priority:p1-high` - High (important for current sprint)
- `priority:p2-medium` - Medium (normal priority)
- `priority:p3-low` - Low (nice to have)

### Component Labels
- `component:scheduler` - Scheduler service tasks
- `component:solver` - Solver engine tasks
- `component:browser-runner` - Browser automation tasks
- `component:runbook-api` - Runbook API tasks
- `component:control-panel` - UI/frontend tasks
- `component:sdk` - SDK generation tasks
- `component:integration` - Cross-component integration
- `component:infrastructure` - Build/deployment tasks

### Type Labels
- `type:feature` - New feature implementation
- `type:bug` - Bug fix or issue resolution
- `type:documentation` - Documentation tasks
- `type:test` - Testing implementation
- `type:refactor` - Code refactoring
- `type:performance` - Performance optimization
- `type:security` - Security-related tasks

## Template Types

### Development Task (`01-development-task.yml`)
For implementing features, components, or improvements:
- Component/module selection
- Priority level
- Technical requirements
- Acceptance criteria
- Effort estimation

### Bug Report (`02-bug-report.yml`)
For tracking bugs and issues:
- Affected component
- Severity level
- Reproduction steps
- Environment information
- Expected vs actual behavior

### Design Document (`03-design-document.yml`)
For documentation and design tasks:
- Document type (ADR, Component Design, etc.)
- Scope and stakeholders
- Required deliverables
- Related documents

### Integration Task (`04-integration-task.yml`)
For cross-service integration:
- Services involved
- Integration type
- Current state assessment
- Success criteria
- Risk analysis

## Common Workflows

### Development Workflow
```bash
# 1. Create development task
./scripts/create-task.sh -t dev -c solver -p p1 -T "Implement constraint system"

# 2. Start work
./scripts/update-task.sh 123 -s in-progress -a @me

# 3. Submit for review
./scripts/update-task.sh 123 -s review -m "PR #456 ready for review"

# 4. Complete task
./scripts/update-task.sh 123 -s done -c
```

### Bug Fixing Workflow
```bash
# 1. Create bug report
./scripts/create-task.sh -t bug -c scheduler -T "Fix permit timeout issue"

# 2. Prioritize and assign
./scripts/update-task.sh 124 -p p0 -a @me

# 3. Start investigation
./scripts/update-task.sh 124 -s in-progress

# 4. Close when fixed
./scripts/update-task.sh 124 -s done -c -m "Fixed in commit abc123"
```

## Integration with Development

### Branch Naming
Link branches to issues for better tracking:
```bash
git checkout -b feature/123-constraint-system
git checkout -b bug/124-permit-timeout
```

### Commit Messages
Reference issues in commit messages:
```bash
git commit -m "Implement constraint validation (#123)"
git commit -m "Fix permit timeout bug

Closes #124"
```

### Pull Requests
Link PRs to issues automatically:
- Use "Closes #123" in PR description
- Reference issues with "#123" for linking without closing

## Tips and Best Practices

### Efficient Task Creation
```bash
# Use aliases for common operations
alias task-dev='./.projectmanagement/scripts/create-task.sh -t dev'
alias task-bug='./.projectmanagement/scripts/create-task.sh -t bug'
alias tasks-mine='./.projectmanagement/scripts/list-tasks.sh -a @me'
alias tasks-progress='./.projectmanagement/scripts/list-tasks.sh -s in-progress'
```

### Batch Operations
```bash
# Move multiple tasks to ready status
for issue in 123 124 125; do
    ./scripts/update-task.sh $issue -s ready
done
```

### Label Management
```bash
# Add effort estimation to existing task
./scripts/update-task.sh 123 -l "effort:l"

# Remove outdated labels
./scripts/update-task.sh 123 -r "status:blocked"
```

### Filtering and Reporting
```bash
# Sprint planning - view ready tasks
./scripts/list-tasks.sh -s ready -p p1,p2

# Component status
./scripts/list-tasks.sh -c solver -S all

# Bug triage
./scripts/list-tasks.sh -t bug -p p0,p1
```

## Configuration

### GitHub Settings
Edit `.projectmanagement/config.yml` to customize:
- GitHub organization and repository
- Project number for automatic assignment
- Default labels and component mappings
- Status workflow progression

### Label Customization
Edit `.projectmanagement/labels.yml` to:
- Add new label categories
- Modify colors (using Solarized scheme)
- Update descriptions
- Create project-specific labels

## Troubleshooting

### Common Issues

**GitHub CLI Authentication**
```bash
# Check authentication
gh auth status

# Re-authenticate if needed
gh auth login
```

**Issue Creation in Non-Interactive Mode**
The scripts handle non-interactive GitHub CLI automatically by:
- Generating issue body from templates using temporary files
- Using `--body-file` instead of `--template` flag
- Adding to project using separate `gh project item-add` command

**Label Creation Failures**
```bash
# Check existing labels
gh label list

# Delete and recreate if needed
gh label delete "label-name"
./scripts/setup-labels.sh
```

**Permission Issues**
```bash
# Verify repository access
gh repo view

# Check project permissions
gh project view 6 --owner rpapub

# Verify project assignment worked
gh issue view ISSUE_NUMBER
```

### Getting Help

```bash
# Script help
./scripts/create-task.sh --help
./scripts/list-tasks.sh --help
./scripts/update-task.sh --help

# GitHub CLI help
gh issue --help
gh project --help
```

## See Also

- [Task Management Guide](../docs/projectmanagement/task-management-guide.md) - Comprehensive usage documentation
- [Workflow Guide](../docs/projectmanagement/workflow.md) - Detailed workflow documentation
- [Lifecycle Guide](../docs/projectmanagement/lifecycle.md) - Label and template management
- [ADR-0003](../docs/adr/ADR-0003-github-task-management.md) - Architecture decision record
- [GitHub Project #6](https://github.com/orgs/rpapub/projects/6) - Project board (view only)