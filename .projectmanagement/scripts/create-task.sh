#!/bin/bash
# Create a new task using GitHub issues with templates and automatic project assignment

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
CONFIG_FILE=".projectmanagement/config.yml"

# Default values
DEFAULT_TEMPLATE="01-development-task.yml"
DEFAULT_PRIORITY="p2"

# Function to show usage
show_usage() {
    echo -e "${BLUE}Usage: $0 [OPTIONS]${NC}"
    echo ""
    echo "Create a new GitHub issue/task with automatic project assignment"
    echo ""
    echo "Options:"
    echo "  -t, --template TEMPLATE    Issue template (dev, bug, design, integration)"
    echo "  -c, --component COMPONENT  Component name (scheduler, solver, etc.)"
    echo "  -p, --priority PRIORITY    Priority level (p0, p1, p2, p3)"
    echo "  -T, --title TITLE         Task title"
    echo "  -a, --assignee USER       Assign to user (default: current user)"
    echo "  -l, --labels LABELS       Additional labels (comma-separated)"
    echo "  -h, --help               Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 -t dev -c solver -p p1 -T \"Implement constraint system\""
    echo "  $0 -t bug -c scheduler -T \"Fix permit timeout issue\""
    echo "  $0 -t design -T \"Document browser integration patterns\""
    echo ""
    echo "Available templates: dev, bug, design, integration"
    echo "Available components: scheduler, solver, browser-runner, runbook-api, control-panel, sdk"
    echo "Available priorities: p0, p1, p2, p3"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -t|--template)
            TEMPLATE="$2"
            shift 2
            ;;
        -c|--component)
            COMPONENT="$2"
            shift 2
            ;;
        -p|--priority)
            PRIORITY="$2"
            shift 2
            ;;
        -T|--title)
            TITLE="$2"
            shift 2
            ;;
        -a|--assignee)
            ASSIGNEE="$2"
            shift 2
            ;;
        -l|--labels)
            ADDITIONAL_LABELS="$2"
            shift 2
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            show_usage
            exit 1
            ;;
    esac
done

# Map template shortcuts to full template names
case "${TEMPLATE:-dev}" in
    dev|development)
        TEMPLATE_FILE="01-development-task.yml"
        PREFIX="[DEV]"
        ;;
    bug)
        TEMPLATE_FILE="02-bug-report.yml"
        PREFIX="[BUG]"
        ;;
    design|doc)
        TEMPLATE_FILE="03-design-document.yml"
        PREFIX="[DESIGN]"
        ;;
    integration|int)
        TEMPLATE_FILE="04-integration-task.yml"
        PREFIX="[INTEGRATION]"
        ;;
    *)
        echo -e "${RED}Unknown template: ${TEMPLATE}${NC}"
        echo "Available templates: dev, bug, design, integration"
        exit 1
        ;;
esac

# Validate component if provided
if [[ -n "$COMPONENT" ]]; then
    case "$COMPONENT" in
        scheduler|solver|browser-runner|runbook-api|control-panel|sdk|integration|infrastructure)
            COMPONENT_LABEL="component:$COMPONENT"
            ;;
        *)
            echo -e "${YELLOW}Warning: Unknown component '$COMPONENT'. Using as-is.${NC}"
            COMPONENT_LABEL="component:$COMPONENT"
            ;;
    esac
fi

# Validate priority if provided
if [[ -n "$PRIORITY" ]]; then
    case "$PRIORITY" in
        p0)
            PRIORITY_LABEL="priority:p0-critical"
            ;;
        p1)
            PRIORITY_LABEL="priority:p1-high"
            ;;
        p2)
            PRIORITY_LABEL="priority:p2-medium"
            ;;
        p3)
            PRIORITY_LABEL="priority:p3-low"
            ;;
        *)
            echo -e "${YELLOW}Warning: Unknown priority '$PRIORITY'. Using as-is.${NC}"
            PRIORITY_LABEL="priority:$PRIORITY"
            ;;
    esac
fi

# If no title provided, prompt for it
if [[ -z "$TITLE" ]]; then
    echo -e "${BLUE}Enter task title:${NC}"
    read -r TITLE
    if [[ -z "$TITLE" ]]; then
        echo -e "${RED}Error: Title is required${NC}"
        exit 1
    fi
fi

# Build the full title with prefix
FULL_TITLE="$PREFIX $TITLE"

# Build labels array
LABELS=()

# Add component label if specified
if [[ -n "$COMPONENT_LABEL" ]]; then
    LABELS+=("$COMPONENT_LABEL")
fi

# Add priority label if specified
if [[ -n "$PRIORITY_LABEL" ]]; then
    LABELS+=("$PRIORITY_LABEL")
fi

# Add additional labels if specified
if [[ -n "$ADDITIONAL_LABELS" ]]; then
    IFS=',' read -ra ADDITIONAL_ARRAY <<< "$ADDITIONAL_LABELS"
    for label in "${ADDITIONAL_ARRAY[@]}"; do
        LABELS+=("$(echo "$label" | xargs)")  # xargs trims whitespace
    done
fi

# Generate body from template since GitHub CLI requires body in non-interactive mode
TEMP_BODY_FILE=$(mktemp)
trap "rm -f '$TEMP_BODY_FILE'" EXIT

# Read template content from .github/ISSUE_TEMPLATE
TEMPLATE_PATH=".github/ISSUE_TEMPLATE/$TEMPLATE_FILE"
if [[ ! -f "$TEMPLATE_PATH" ]]; then
    echo -e "${RED}Error: Template file not found: $TEMPLATE_PATH${NC}"
    exit 1
fi

# Extract body content from YAML template (everything after the second ---)
awk '/^---$/{count++; if(count==2) {flag=1; next}} flag' "$TEMPLATE_PATH" > "$TEMP_BODY_FILE"

# Validate issue body before creating
echo -e "${BLUE}Validating issue body content...${NC}"
if command -v pwsh >/dev/null 2>&1; then
    # Use PowerShell Core if available
    if ! pwsh -File "./scripts/validate-issue.ps1" -IssueBody "$(cat "$TEMP_BODY_FILE")" -Verbose; then
        echo -e "${RED}✗ Issue body validation failed${NC}"
        echo -e "${YELLOW}Please ensure the issue body:${NC}"
        echo -e "  - Contains substantial description (>100 characters)"
        echo -e "  - Has meaningful acceptance criteria"
        echo -e "  - Does not contain template placeholders"
        echo -e "  - Provides specific technical details"
        exit 1
    fi
elif command -v powershell >/dev/null 2>&1; then
    # Fallback to Windows PowerShell
    if ! powershell -File "./scripts/validate-issue.ps1" -IssueBody "$(cat "$TEMP_BODY_FILE")" -Verbose; then
        echo -e "${RED}✗ Issue body validation failed${NC}"
        echo -e "${YELLOW}Please ensure the issue body:${NC}"
        echo -e "  - Contains substantial description (>100 characters)"
        echo -e "  - Has meaningful acceptance criteria"
        echo -e "  - Does not contain template placeholders"
        echo -e "  - Provides specific technical details"
        exit 1
    fi
else
    echo -e "${YELLOW}⚠ PowerShell not found, skipping validation${NC}"
fi

# If template body is empty, add default content
if [[ ! -s "$TEMP_BODY_FILE" ]]; then
    case "${TEMPLATE:-dev}" in
        dev)
            echo "## Description
Please provide a clear description of the task or feature to be implemented.

## Acceptance Criteria
- [ ] Task criterion 1
- [ ] Task criterion 2

## Technical Notes
Any technical considerations or requirements." > "$TEMP_BODY_FILE"
            echo -e "${RED}ERROR: Default template content detected${NC}"
            echo -e "${YELLOW}Template bodies are not allowed. Please provide specific content.${NC}"
            exit 1
            ;;
        bug)
            echo "## Bug Description
Please describe the bug you encountered.

## Steps to Reproduce
1. Step 1
2. Step 2

## Expected Behavior
What you expected to happen.

## Actual Behavior
What actually happened." > "$TEMP_BODY_FILE"
            echo -e "${RED}ERROR: Default template content detected${NC}"
            echo -e "${YELLOW}Template bodies are not allowed. Please provide specific content.${NC}"
            exit 1
            ;;
        design)
            echo "## Document Scope
Description of the document to be created.

## Requirements
- [ ] Requirement 1
- [ ] Requirement 2

## Deliverables
List the expected deliverables." > "$TEMP_BODY_FILE"
            echo -e "${RED}ERROR: Default template content detected${NC}"
            echo -e "${YELLOW}Template bodies are not allowed. Please provide specific content.${NC}"
            exit 1
            ;;
        integration)
            echo "## Integration Scope
Description of the integration task.

## Services Involved
- Service 1
- Service 2

## Success Criteria
- [ ] Criterion 1
- [ ] Criterion 2" > "$TEMP_BODY_FILE"
            echo -e "${RED}ERROR: Default template content detected${NC}"
            echo -e "${YELLOW}Template bodies are not allowed. Please provide specific content.${NC}"
            exit 1
            ;;
    esac
fi

# Build gh command with body file
GH_COMMAND="gh issue create --body-file \"$TEMP_BODY_FILE\" --title \"$FULL_TITLE\""

# Note: Project assignment will be done after issue creation since
# --project flag doesn't work reliably in create command

# Add assignee if specified
if [[ -n "$ASSIGNEE" ]]; then
    GH_COMMAND="$GH_COMMAND --assignee \"$ASSIGNEE\""
fi

# Add labels if any
if [[ ${#LABELS[@]} -gt 0 ]]; then
    LABELS_STRING=$(IFS=','; echo "${LABELS[*]}")
    GH_COMMAND="$GH_COMMAND --label \"$LABELS_STRING\""
fi

echo -e "${BLUE}Creating issue...${NC}"
echo -e "${YELLOW}Template: $TEMPLATE_FILE${NC}"
echo -e "${YELLOW}Title: $FULL_TITLE${NC}"
if [[ ${#LABELS[@]} -gt 0 ]]; then
    echo -e "${YELLOW}Labels: ${LABELS[*]}${NC}"
fi
echo ""

# Execute the command and capture issue URL
ISSUE_URL=$(eval "$GH_COMMAND")
if [[ $? -eq 0 && -n "$ISSUE_URL" ]]; then
    echo ""
    echo -e "${GREEN}✓ Issue created successfully: ${ISSUE_URL}${NC}"

    # Add to project #6
    echo -e "${BLUE}Adding to BotGames Development project...${NC}"
    if gh project item-add 6 --owner rpapub --url "$ISSUE_URL" 2>/dev/null; then
        echo -e "${GREEN}✓ Added to project successfully${NC}"
    else
        echo -e "${YELLOW}⚠ Could not add to project (manual assignment may be needed)${NC}"
    fi

    echo ""
    echo -e "${BLUE}To view all issues:${NC}"
    echo -e "  gh issue list"
    echo ""
    echo -e "${BLUE}To view issues for this component:${NC}"
    if [[ -n "$COMPONENT_LABEL" ]]; then
        echo -e "  gh issue list --label \"$COMPONENT_LABEL\""
    fi
else
    echo -e "${RED}✗ Failed to create issue${NC}"
    exit 1
fi