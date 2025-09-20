#!/bin/bash
# List and filter GitHub issues/tasks with various options

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
DEFAULT_STATE="open"
DEFAULT_LIMIT="20"

# Function to show usage
show_usage() {
    echo -e "${BLUE}Usage: $0 [OPTIONS]${NC}"
    echo ""
    echo "List and filter GitHub issues/tasks"
    echo ""
    echo "Options:"
    echo "  -s, --status STATUS       Filter by status (backlog, ready, in-progress, etc.)"
    echo "  -c, --component COMPONENT Filter by component (scheduler, solver, etc.)"
    echo "  -p, --priority PRIORITY   Filter by priority (p0, p1, p2, p3)"
    echo "  -t, --type TYPE          Filter by type (feature, bug, documentation, etc.)"
    echo "  -a, --assignee USER      Filter by assignee"
    echo "  -S, --state STATE        Filter by state (open, closed, all) [default: open]"
    echo "  -l, --limit LIMIT        Maximum number of issues to show [default: 20]"
    echo "  -f, --format FORMAT      Output format (table, json, csv) [default: table]"
    echo "  -v, --verbose            Show detailed information"
    echo "  -h, --help              Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 -s in-progress              # Show in-progress tasks"
    echo "  $0 -c solver -p p1             # Show high priority solver tasks"
    echo "  $0 -t bug -S all               # Show all bugs (open and closed)"
    echo "  $0 -a @me                      # Show tasks assigned to me"
    echo "  $0 -v                          # Show all tasks with details"
    echo ""
    echo "Quick filters:"
    echo "  $0 --backlog                   # Same as -s backlog"
    echo "  $0 --ready                     # Same as -s ready"
    echo "  $0 --blocked                   # Same as -s blocked"
    echo "  $0 --bugs                      # Same as -t bug"
}

# Parse command line arguments
LABELS=()
while [[ $# -gt 0 ]]; do
    case $1 in
        -s|--status)
            LABELS+=("status:$2")
            shift 2
            ;;
        -c|--component)
            LABELS+=("component:$2")
            shift 2
            ;;
        -p|--priority)
            case "$2" in
                p0) LABELS+=("priority:p0-critical") ;;
                p1) LABELS+=("priority:p1-high") ;;
                p2) LABELS+=("priority:p2-medium") ;;
                p3) LABELS+=("priority:p3-low") ;;
                *) LABELS+=("priority:$2") ;;
            esac
            shift 2
            ;;
        -t|--type)
            LABELS+=("type:$2")
            shift 2
            ;;
        -a|--assignee)
            ASSIGNEE="$2"
            shift 2
            ;;
        -S|--state)
            STATE="$2"
            shift 2
            ;;
        -l|--limit)
            LIMIT="$2"
            shift 2
            ;;
        -f|--format)
            FORMAT="$2"
            shift 2
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        --backlog)
            LABELS+=("status:backlog")
            shift
            ;;
        --ready)
            LABELS+=("status:ready")
            shift
            ;;
        --blocked)
            LABELS+=("status:blocked")
            shift
            ;;
        --bugs)
            LABELS+=("type:bug")
            shift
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

# Set defaults
STATE="${STATE:-$DEFAULT_STATE}"
LIMIT="${LIMIT:-$DEFAULT_LIMIT}"
FORMAT="${FORMAT:-table}"

# Build gh command
GH_COMMAND="gh issue list"

# Add state filter
GH_COMMAND="$GH_COMMAND --state \"$STATE\""

# Add limit
GH_COMMAND="$GH_COMMAND --limit \"$LIMIT\""

# Add labels if any
if [[ ${#LABELS[@]} -gt 0 ]]; then
    LABELS_STRING=$(IFS=','; echo "${LABELS[*]}")
    GH_COMMAND="$GH_COMMAND --label \"$LABELS_STRING\""
fi

# Add assignee if specified
if [[ -n "$ASSIGNEE" ]]; then
    GH_COMMAND="$GH_COMMAND --assignee \"$ASSIGNEE\""
fi

# Set output format
case "$FORMAT" in
    json)
        if [[ "$VERBOSE" == "true" ]]; then
            GH_COMMAND="$GH_COMMAND --json number,title,state,labels,assignees,createdAt,updatedAt,url"
        else
            GH_COMMAND="$GH_COMMAND --json number,title,state,labels,assignees"
        fi
        ;;
    csv)
        echo "number,title,state,labels,assignee,created,updated"
        if [[ "$VERBOSE" == "true" ]]; then
            GH_COMMAND="$GH_COMMAND --json number,title,state,labels,assignees,createdAt,updatedAt --jq '.[] | [.number, .title, .state, (.labels | map(.name) | join(\";\")), (.assignees | map(.login) | join(\";\")), .createdAt, .updatedAt] | @csv'"
        else
            GH_COMMAND="$GH_COMMAND --json number,title,state,labels,assignees --jq '.[] | [.number, .title, .state, (.labels | map(.name) | join(\";\")), (.assignees | map(.login) | join(\";\")), \"\", \"\"] | @csv'"
        fi
        ;;
    table|*)
        # Default table format - no additional options needed
        ;;
esac

# Show filter information
if [[ ${#LABELS[@]} -gt 0 || -n "$ASSIGNEE" || "$STATE" != "open" ]]; then
    echo -e "${BLUE}Filters applied:${NC}"
    if [[ ${#LABELS[@]} -gt 0 ]]; then
        echo -e "  Labels: ${YELLOW}${LABELS[*]}${NC}"
    fi
    if [[ -n "$ASSIGNEE" ]]; then
        echo -e "  Assignee: ${YELLOW}$ASSIGNEE${NC}"
    fi
    if [[ "$STATE" != "open" ]]; then
        echo -e "  State: ${YELLOW}$STATE${NC}"
    fi
    echo ""
fi

# Execute the command
echo -e "${BLUE}Issues/Tasks:${NC}"
eval "$GH_COMMAND"

# Show additional commands
echo ""
echo -e "${BLUE}Additional commands:${NC}"
echo -e "  View issue details: ${YELLOW}gh issue view <number>${NC}"
echo -e "  Edit issue: ${YELLOW}gh issue edit <number>${NC}"
echo -e "  Close issue: ${YELLOW}gh issue close <number>${NC}"
if [[ ${#LABELS[@]} -gt 0 ]]; then
    echo -e "  Create similar task: ${YELLOW}./.projectmanagement/scripts/create-task.sh -l \"${LABELS_STRING}\"${NC}"
fi