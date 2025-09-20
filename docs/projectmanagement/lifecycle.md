# Project Management Lifecycle

This document describes how to maintain and evolve the GitHub-based task management system, including adding new labels, creating custom templates, and managing system evolution.

## Label Lifecycle Management

### Adding New Labels

#### 1. Define Label Requirements

Before adding a new label, consider:
- **Purpose**: What specific need does this label address?
- **Category**: Status, priority, component, type, or custom category?
- **Naming Convention**: Follow existing patterns (e.g., `category:specific-value`)
- **Color Scheme**: Use Solarized colors for consistency
- **Description**: Clear, concise explanation of usage

#### 2. Update Labels Configuration

**Edit `.projectmanagement/labels.yml`**:

```yaml
# Add to appropriate category
custom_labels:
  - name: "effort:spike"
    color: "6c71c4"  # violet
    description: "Research or investigation task with uncertain scope"

  - name: "team:frontend"
    color: "d33682"  # magenta
    description: "Tasks assigned to frontend team"

  - name: "dependency:external"
    color: "cb4b16"  # orange
    description: "Blocked by external dependencies"
```

**Color Reference (Solarized)**:
```yaml
# Available Solarized colors:
# base03: "002b36" (darkest)
# base02: "073642"
# base01: "586e75"
# base00: "657b83"
# base0:  "839496"
# base1:  "93a1a1"
# base2:  "eee8d5"
# base3:  "fdf6e3" (lightest)
# yellow: "b58900"
# orange: "cb4b16"
# red:    "dc322f"
# magenta:"d33682"
# violet: "6c71c4"
# blue:   "268bd2"
# cyan:   "2aa198"
# green:  "859900"
```

#### 3. Create Labels in GitHub

```bash
# Run setup script to create new labels
./.projectmanagement/scripts/setup-labels.sh

# Or create individual labels
gh label create "effort:spike" --color "6c71c4" --description "Research task with uncertain scope"
```

#### 4. Update Documentation

**Update `.projectmanagement/README.md`**:
```markdown
### Effort Labels
- `effort:xs` - Extra small (< 1 day)
- `effort:s` - Small (1-2 days)
- `effort:m` - Medium (3-5 days)
- `effort:l` - Large (1-2 weeks)
- `effort:xl` - Extra large (> 2 weeks)
- `effort:spike` - Research or investigation task
```

**Update scripts if needed** (e.g., `create-task.sh`, `list-tasks.sh`):
```bash
# Add spike option to create-task.sh
case "$EFFORT" in
    spike) EFFORT_LABEL="effort:spike" ;;
    # ... existing cases
esac
```

#### 5. Communicate Changes

- Update team documentation
- Announce new labels in team communication
- Provide examples of usage
- Update training materials

### Removing Obsolete Labels

#### 1. Identify Obsolete Labels

```bash
# Find labels with no usage
gh label list --json name,url | jq -r '.[] | .name' | while read label; do
    count=$(gh issue list --label "$label" --state all --json number | jq length)
    if [ "$count" -eq 0 ]; then
        echo "Unused label: $label"
    fi
done
```

#### 2. Migration Strategy

**For labels with existing usage**:
```bash
# 1. Find affected issues
gh issue list --label "old-label" --state all --json number

# 2. Migrate to new label
for issue in $(gh issue list --label "old-label" --json number --jq '.[].number'); do
    gh issue edit $issue --remove-label "old-label" --add-label "new-label"
done

# 3. Delete old label
gh label delete "old-label"
```

**For unused labels**:
```bash
# Direct deletion
gh label delete "unused-label"
```

#### 3. Update Configuration

Remove from `.projectmanagement/labels.yml` and update documentation.

### Label Naming Conventions

#### Standard Categories

1. **Status Labels**: `status:value`
   - Values: `backlog`, `ready`, `in-progress`, `review`, `testing`, `done`, `blocked`
   - Mutually exclusive (only one status per issue)
   - Required for workflow management

2. **Priority Labels**: `priority:level`
   - Values: `p0-critical`, `p1-high`, `p2-medium`, `p3-low`
   - Mutually exclusive
   - Required for triage and planning

3. **Component Labels**: `component:name`
   - Values: `scheduler`, `solver`, `browser-runner`, etc.
   - Multiple allowed (for cross-component tasks)
   - Required for team organization

4. **Type Labels**: `type:category`
   - Values: `feature`, `bug`, `documentation`, `test`, `refactor`
   - Mutually exclusive
   - Required for categorization

5. **Effort Labels**: `effort:size`
   - Values: `xs`, `s`, `m`, `l`, `xl`, `spike`
   - Mutually exclusive
   - Optional but recommended

#### Custom Categories

**Team Labels**: `team:name`
```yaml
- name: "team:backend"
  color: "268bd2"  # blue
  description: "Backend development team"

- name: "team:frontend"
  color: "d33682"  # magenta
  description: "Frontend development team"
```

**Dependency Labels**: `dependency:type`
```yaml
- name: "dependency:external"
  color: "cb4b16"  # orange
  description: "Depends on external services or teams"

- name: "dependency:upstream"
  color: "b58900"  # yellow
  description: "Depends on other project tasks"
```

**Environment Labels**: `env:name`
```yaml
- name: "env:dev"
  color: "2aa198"  # cyan
  description: "Development environment specific"

- name: "env:prod"
  color: "dc322f"  # red
  description: "Production environment specific"
```

## Template Lifecycle Management

### Creating New Templates

#### 1. Template Design Process

**Identify Need**:
- What type of work isn't covered by existing templates?
- What specific information needs to be collected?
- Who will use this template?
- What workflow does it support?

**Example: Performance Issue Template**

Need: Performance bugs require different information than functional bugs
- Performance metrics and benchmarks
- System configuration details
- Profiling data
- Performance targets

#### 2. Template Structure

**Create template file**: `.github/ISSUE_TEMPLATE/05-performance-issue.yml`

```yaml
name: Performance Issue
description: Report performance problems or optimization opportunities
title: "[PERF] "
labels: ["type:performance", "status:backlog", "priority:p2-medium"]
projects: ["rpapub/6"]
body:
  - type: input
    id: component
    attributes:
      label: Affected Component
      placeholder: e.g., solver-engine, scheduler-service
    validations:
      required: true

  - type: dropdown
    id: performance_type
    attributes:
      label: Performance Issue Type
      options:
        - Slow Response Time
        - High Memory Usage
        - High CPU Usage
        - Resource Leak
        - Scaling Issue
        - Other
    validations:
      required: true

  - type: textarea
    id: current_performance
    attributes:
      label: Current Performance
      description: What is the current performance (with metrics)?
      placeholder: |
        - Response time: 5.2 seconds
        - Memory usage: 2.1 GB
        - CPU usage: 85%
        - Requests/second: 12
    validations:
      required: true

  - type: textarea
    id: expected_performance
    attributes:
      label: Expected Performance
      description: What should the performance be?
      placeholder: |
        - Response time: < 1 second
        - Memory usage: < 500 MB
        - CPU usage: < 50%
        - Requests/second: > 100
    validations:
      required: true

  - type: textarea
    id: reproduction_steps
    attributes:
      label: Steps to Reproduce
      description: How to reproduce the performance issue
      placeholder: |
        1. Start service with configuration X
        2. Send Y requests per second
        3. Monitor for Z minutes
        4. Observe performance degradation
    validations:
      required: true

  - type: textarea
    id: environment
    attributes:
      label: Environment Details
      description: System configuration and environment
      placeholder: |
        - OS: Windows 11
        - Python version: 3.12
        - Memory: 16 GB
        - CPU: Intel i7-12700K
        - Load: 1000 concurrent users
    validations:
      required: false

  - type: textarea
    id: profiling_data
    attributes:
      label: Profiling Data
      description: Any profiling or monitoring data available
      placeholder: |
        - Attach profiler output
        - Memory dumps
        - CPU flame graphs
        - Network traces
    validations:
      required: false

  - type: checkboxes
    id: optimization_areas
    attributes:
      label: Potential Optimization Areas
      description: Areas that might need optimization
      options:
        - label: Algorithm efficiency
        - label: Database queries
        - label: Network communication
        - label: Memory management
        - label: Caching strategy
        - label: Parallel processing
        - label: Resource pooling
```

#### 3. Template Integration

**Update `.projectmanagement/config.yml`**:
```yaml
templates:
  development: "01-development-task.yml"
  bug: "02-bug-report.yml"
  design: "03-design-document.yml"
  integration: "04-integration-task.yml"
  performance: "05-performance-issue.yml"  # Add new template
```

**Update scripts**:
```bash
# Update create-task.sh
case "${TEMPLATE:-dev}" in
    # ... existing cases
    perf|performance)
        TEMPLATE_FILE="05-performance-issue.yml"
        PREFIX="[PERF]"
        ;;
    # ... rest of cases
esac
```

#### 4. Template Testing

```bash
# Test template creation
gh issue create \
  --template "05-performance-issue.yml" \
  --title "[PERF] Test Performance Template" \
  --body "Testing the new performance template"

# Test with script
./.projectmanagement/scripts/create-task.sh \
  -t perf \
  -c solver \
  -T "Slow constraint solving performance"
```

#### 5. Documentation Updates

**Update `.projectmanagement/README.md`**:
```markdown
### Performance Issue (`05-performance-issue.yml`)
For performance problems and optimization opportunities:
- Performance metrics and targets
- Environment configuration
- Profiling data
- Optimization areas
```

**Update `docs/projectmanagement/task-management-guide.md`**:
```markdown
### Performance Issue Template

**When to Use**: Performance bottlenecks, resource usage issues, scaling problems

**Key Fields**:
- **Performance Type**: Slow response, high memory, CPU usage, etc.
- **Current vs Expected Performance**: Quantified metrics
- **Environment Details**: System configuration
- **Profiling Data**: Supporting analysis data
```

### Modifying Existing Templates

#### 1. Template Evolution Strategy

**Backward Compatibility**:
- Add optional fields rather than removing required ones
- Provide default values for new required fields
- Use conditional logic where possible

**Version Control**:
- Keep template changes in version control
- Document changes in commit messages
- Consider template versioning for major changes

#### 2. Field Addition

**Adding Optional Fields**:
```yaml
# Add new optional field
- type: dropdown
  id: new_field
  attributes:
    label: New Classification
    options:
      - Option A
      - Option B
      - Option C
  validations:
    required: false  # Keep optional for compatibility
```

**Adding Required Fields** (breaking change):
```yaml
# When adding required fields, provide migration path
- type: input
  id: required_new_field
  attributes:
    label: New Required Field
    placeholder: "Enter value here"
  validations:
    required: true
```

#### 3. Field Modification

**Changing Field Types**:
```yaml
# Old version
- type: input
  id: priority
  attributes:
    label: Priority Level

# New version
- type: dropdown
  id: priority
  attributes:
    label: Priority Level
    options:
      - P0 - Critical
      - P1 - High
      - P2 - Medium
      - P3 - Low
```

**Updating Validation Rules**:
```yaml
# More restrictive validation
- type: input
  id: component
  attributes:
    label: Component
    placeholder: "scheduler, solver, browser-runner, etc."
  validations:
    required: true
    # Add pattern validation
    pattern: "^(scheduler|solver|browser-runner|runbook-api|control-panel|sdk)$"
```

### Template Naming and Organization

#### File Naming Convention

```
.github/ISSUE_TEMPLATE/
├── 01-development-task.yml      # Primary development template
├── 02-bug-report.yml           # Bug tracking
├── 03-design-document.yml      # Documentation tasks
├── 04-integration-task.yml     # Cross-service work
├── 05-performance-issue.yml    # Performance problems
├── 06-security-issue.yml       # Security-related tasks
├── 07-research-spike.yml       # Investigation tasks
└── 99-custom-request.yml       # Catch-all template
```

#### Template Categories

**Core Templates** (01-04): Essential for daily development
**Specialized Templates** (05-89): Specific use cases
**Fallback Templates** (90-99): Edge cases and custom requests

## System Evolution and Maintenance

### Regular Maintenance Tasks

#### Weekly Maintenance

```bash
#!/bin/bash
# Weekly maintenance script

echo "=== Weekly Project Management Maintenance ==="

# 1. Check for orphaned labels
echo "Checking for unused labels..."
./.projectmanagement/scripts/check-unused-labels.sh

# 2. Validate template functionality
echo "Testing templates..."
for template in .github/ISSUE_TEMPLATE/*.yml; do
    echo "Testing $(basename "$template")..."
    # Test template syntax
    yq eval . "$template" > /dev/null || echo "ERROR: Invalid YAML in $template"
done

# 3. Check project assignment
echo "Verifying project assignment..."
recent_issues=$(gh issue list --limit 10 --json number --jq '.[].number')
for issue in $recent_issues; do
    project_count=$(gh project item-list 6 --owner rpapub --format json | jq ".[] | select(.content.number == $issue)" | jq length)
    if [ "$project_count" -eq 0 ]; then
        echo "WARNING: Issue #$issue not in project"
    fi
done

# 4. Label consistency check
echo "Checking label consistency..."
./.projectmanagement/scripts/validate-labels.sh

echo "Weekly maintenance complete"
```

#### Monthly Review

```bash
#!/bin/bash
# Monthly review script

echo "=== Monthly Project Management Review ==="

# 1. Issue quality trend analysis
echo "Issue Quality Trends (last 30 days):"
total_month=$(gh issue list --json createdAt | jq '.[] | select(.createdAt > (now - 30*24*3600 | todate))' | jq length)
insufficient_month=$(gh issue list --label "insufficient-detail" --json createdAt | jq '.[] | select(.createdAt > (now - 30*24*3600 | todate))' | jq length)
closed_insufficient_month=$(gh issue list --state closed --label "insufficient-detail" --json createdAt,closedAt | jq '.[] | select(.createdAt > (now - 30*24*3600 | todate))' | jq length)

echo "  Total issues: $total_month"
echo "  Insufficient detail: $insufficient_month"
echo "  Auto-closed for quality: $closed_insufficient_month"

if [ "$total_month" -gt 0 ]; then
    quality_rate=$(echo "scale=1; (($total_month - $insufficient_month) * 100) / $total_month" | bc)
    echo "  Overall quality rate: $quality_rate%"
fi

# 2. Template usage and quality analysis
echo ""
echo "Template usage and quality over last 30 days:"
for template in dev bug design integration; do
    template_upper=$(echo $template | tr '[:lower:]' '[:upper:]')
    total_count=$(gh issue list --state all --json title,createdAt | jq ".[] | select(.createdAt > (now - 30*24*3600 | todate)) | select(.title | startswith(\"[$template_upper]\"))" | jq length)
    insufficient_count=$(gh issue list --label "insufficient-detail" --json title,createdAt | jq ".[] | select(.createdAt > (now - 30*24*3600 | todate)) | select(.title | startswith(\"[$template_upper]\"))" | jq length)

    if [ "$total_count" -gt 0 ]; then
        template_quality=$(echo "scale=1; (($total_count - $insufficient_count) * 100) / $total_count" | bc)
        echo "  $template: $total_count issues, $template_quality% quality"
    else
        echo "  $template: 0 issues"
    fi
done

# 3. Quality improvement recommendations
echo ""
echo "Quality Improvement Analysis:"
if [ "$insufficient_month" -gt 0 ]; then
    echo "  - $insufficient_month issues required quality intervention"
    echo "  - Review template guidance and examples"
    echo "  - Consider additional validation requirements"
    echo "  - Analyze common quality failure patterns"
else
    echo "  - Excellent quality maintenance this month"
fi

# 2. Label distribution
echo ""
echo "Label usage distribution:"
for label in $(gh label list --json name --jq '.[].name' | grep -E '^(status|priority|component|type):'); do
    count=$(gh issue list --state all --label "$label" --json number | jq length)
    echo "  $label: $count issues"
done

# 3. Workflow efficiency
echo ""
echo "Workflow metrics:"
avg_cycle_time=$(gh issue list --state closed --limit 100 --json createdAt,closedAt | jq '[.[] | ((.closedAt | fromdateiso8601) - (.createdAt | fromdateiso8601)) / 86400] | add / length')
echo "  Average cycle time: $avg_cycle_time days"

# 4. Component health
echo ""
echo "Component task distribution:"
for component in scheduler solver browser-runner runbook-api control-panel sdk; do
    open_count=$(gh issue list --label "component:$component" --json number | jq length)
    echo "  $component: $open_count open tasks"
done

# 4. Generate monthly quality report
echo ""
echo "Generating comprehensive monthly quality report..."
./.projectmanagement/scripts/monthly-quality-report.sh > "reports/quality-$(date +%Y-%m).md"
echo "Monthly quality report saved to reports/quality-$(date +%Y-%m).md"

echo "Monthly review complete"
```

### Performance Monitoring

#### API Rate Limiting

```bash
# Monitor GitHub API rate limits
gh api rate_limit --jq '.resources.core | {limit, remaining, reset: (.reset | strftime("%Y-%m-%d %H:%M:%S"))}'
```

#### Script Performance

```bash
# Time script operations
time ./.projectmanagement/scripts/list-tasks.sh -s in-progress

# Profile label operations
time ./.projectmanagement/scripts/setup-labels.sh
```

### Backup and Recovery

#### Configuration Backup

```bash
#!/bin/bash
# Backup project management configuration

backup_dir="backups/$(date +%Y%m%d)"
mkdir -p "$backup_dir"

# Backup configuration files
cp -r .projectmanagement "$backup_dir/"
cp -r .github/ISSUE_TEMPLATE "$backup_dir/"

# Export current labels
gh label list --json name,color,description > "$backup_dir/current-labels.json"

# Export current issues (metadata only)
gh issue list --state all --limit 1000 --json number,title,state,labels,assignees,createdAt,closedAt > "$backup_dir/issues-metadata.json"

echo "Backup completed: $backup_dir"
```

#### Recovery Procedures

```bash
#!/bin/bash
# Restore from backup

backup_dir="$1"
if [ -z "$backup_dir" ]; then
    echo "Usage: $0 <backup_directory>"
    exit 1
fi

# Restore configuration
cp -r "$backup_dir/.projectmanagement" ./
cp -r "$backup_dir/.github/ISSUE_TEMPLATE" ./.github/

# Restore labels
jq -r '.[] | [.name, .color, .description] | @csv' "$backup_dir/current-labels.json" | while IFS=, read -r name color description; do
    gh label create "$name" --color "$color" --description "$description" 2>/dev/null || true
done

echo "Recovery completed from: $backup_dir"
```

### Migration and Upgrades

#### GitHub Features Migration

When GitHub introduces new features:

1. **Evaluate Impact**: How does the new feature affect our workflow?
2. **Plan Migration**: What changes are needed to templates/scripts?
3. **Test Changes**: Validate in a test repository first
4. **Gradual Rollout**: Implement changes incrementally
5. **Document Changes**: Update documentation and training

#### Template Format Changes

When GitHub changes template formats:

1. **Version Detection**: Check current template syntax
2. **Compatibility Testing**: Ensure templates still work
3. **Format Migration**: Update to new syntax if needed
4. **Validation**: Test all templates thoroughly

#### Script Dependencies

Monitor external dependencies:

- **GitHub CLI**: Keep `gh` updated
- **jq**: JSON processing tool
- **yq**: YAML processing tool
- **PowerShell Core**: Cross-platform scripting

```bash
# Dependency check script
check_dependencies() {
    for cmd in gh jq yq pwsh; do
        if command -v "$cmd" &> /dev/null; then
            version=$($cmd --version 2>/dev/null | head -1)
            echo "✓ $cmd: $version"
        else
            echo "✗ $cmd: Not installed"
        fi
    done
}
```

This lifecycle documentation ensures the project management system remains maintainable and can evolve with changing needs while preserving consistency and reliability.