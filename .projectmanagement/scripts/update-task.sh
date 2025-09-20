#!/bin/bash
# Update GitHub issue/task status, labels, and metadata

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to show usage
show_usage() {
    echo -e "${BLUE}Usage: $0 ISSUE_NUMBER [OPTIONS]${NC}"
    echo ""
    echo "Update GitHub issue/task status, labels, and metadata"
    echo ""
    echo "Arguments:"
    echo "  ISSUE_NUMBER              Issue number to update"
    echo ""
    echo "Options:"
    echo "  -s, --status STATUS       Update status (backlog, ready, in-progress, review, testing, done, blocked)"
    echo "  -p, --priority PRIORITY   Update priority (p0, p1, p2, p3)"
    echo "  -a, --assignee USER       Assign to user (use 'unassign' to remove)"
    echo "  -l, --add-label LABEL     Add a label"
    echo "  -r, --remove-label LABEL  Remove a label"
    echo "  -c, --close              Close the issue"
    echo "  -o, --reopen             Reopen the issue"
    echo "  -m, --comment COMMENT    Add a comment"
    echo "  -t, --title TITLE        Update the title"
    echo "  -h, --help               Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 123 -s in-progress    # Move task to in-progress"
    echo "  $0 123 -s done -c        # Mark task as done and close"
    echo "  $0 123 -p p1 -a @me      # Set high priority and assign to me"
    echo "  $0 123 -l \"effort:l\"     # Add large effort label"
    echo "  $0 123 -m \"Work completed\" -c  # Add comment and close"
    echo ""
    echo "Status workflow: backlog → ready → in-progress → review → testing → done"
    echo "Alternative: backlog → ready → in-progress → blocked → ready"
}

# Check if issue number is provided
if [[ $# -eq 0 || "$1" == "-h" || "$1" == "--help" ]]; then
    show_usage
    exit 0
fi

ISSUE_NUMBER="$1"
shift

# Validate issue number
if ! [[ "$ISSUE_NUMBER" =~ ^[0-9]+$ ]]; then
    echo -e "${RED}Error: Invalid issue number '$ISSUE_NUMBER'${NC}"
    exit 1
fi

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -s|--status)
            NEW_STATUS="$2"
            shift 2
            ;;
        -p|--priority)
            NEW_PRIORITY="$2"
            shift 2
            ;;
        -a|--assignee)
            ASSIGNEE="$2"
            shift 2
            ;;
        -l|--add-label)
            ADD_LABELS+=("$2")
            shift 2
            ;;
        -r|--remove-label)
            REMOVE_LABELS+=("$2")
            shift 2
            ;;
        -c|--close)
            CLOSE_ISSUE=true
            shift
            ;;
        -o|--reopen)
            REOPEN_ISSUE=true
            shift
            ;;
        -m|--comment)
            COMMENT="$2"
            shift 2
            ;;
        -t|--title)
            NEW_TITLE="$2"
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

echo -e "${BLUE}Updating issue #$ISSUE_NUMBER...${NC}"

# Function to update status (remove old status, add new status)
update_status() {
    local new_status="$1"

    echo -e "  Setting status to: ${YELLOW}$new_status${NC}"

    # Remove all existing status labels
    local status_labels=("status:backlog" "status:ready" "status:in-progress" "status:review" "status:testing" "status:done" "status:blocked")

    for label in "${status_labels[@]}"; do
        gh issue edit "$ISSUE_NUMBER" --remove-label "$label" 2>/dev/null || true
    done

    # Add the new status label
    gh issue edit "$ISSUE_NUMBER" --add-label "status:$new_status"
}

# Function to update priority (remove old priority, add new priority)
update_priority() {
    local new_priority="$1"

    # Map priority shortcuts to full labels
    case "$new_priority" in
        p0) priority_label="priority:p0-critical" ;;
        p1) priority_label="priority:p1-high" ;;
        p2) priority_label="priority:p2-medium" ;;
        p3) priority_label="priority:p3-low" ;;
        *) priority_label="priority:$new_priority" ;;
    esac

    echo -e "  Setting priority to: ${YELLOW}$priority_label${NC}"

    # Remove all existing priority labels
    local priority_labels=("priority:p0-critical" "priority:p1-high" "priority:p2-medium" "priority:p3-low")

    for label in "${priority_labels[@]}"; do
        gh issue edit "$ISSUE_NUMBER" --remove-label "$label" 2>/dev/null || true
    done

    # Add the new priority label
    gh issue edit "$ISSUE_NUMBER" --add-label "$priority_label"
}

# Update status if provided
if [[ -n "$NEW_STATUS" ]]; then
    case "$NEW_STATUS" in
        backlog|ready|in-progress|review|testing|done|blocked)
            update_status "$NEW_STATUS"
            ;;
        *)
            echo -e "${RED}Error: Invalid status '$NEW_STATUS'${NC}"
            echo "Valid statuses: backlog, ready, in-progress, review, testing, done, blocked"
            exit 1
            ;;
    esac
fi

# Update priority if provided
if [[ -n "$NEW_PRIORITY" ]]; then
    update_priority "$NEW_PRIORITY"
fi

# Update assignee if provided
if [[ -n "$ASSIGNEE" ]]; then
    if [[ "$ASSIGNEE" == "unassign" ]]; then
        echo -e "  Removing assignee"
        gh issue edit "$ISSUE_NUMBER" --assignee ""
    else
        echo -e "  Assigning to: ${YELLOW}$ASSIGNEE${NC}"
        gh issue edit "$ISSUE_NUMBER" --assignee "$ASSIGNEE"
    fi
fi

# Add labels if provided
if [[ ${#ADD_LABELS[@]} -gt 0 ]]; then
    for label in "${ADD_LABELS[@]}"; do
        echo -e "  Adding label: ${YELLOW}$label${NC}"
        gh issue edit "$ISSUE_NUMBER" --add-label "$label"
    done
fi

# Remove labels if provided
if [[ ${#REMOVE_LABELS[@]} -gt 0 ]]; then
    for label in "${REMOVE_LABELS[@]}"; do
        echo -e "  Removing label: ${YELLOW}$label${NC}"
        gh issue edit "$ISSUE_NUMBER" --remove-label "$label"
    done
fi

# Update title if provided
if [[ -n "$NEW_TITLE" ]]; then
    echo -e "  Updating title to: ${YELLOW}$NEW_TITLE${NC}"
    gh issue edit "$ISSUE_NUMBER" --title "$NEW_TITLE"
fi

# Add comment if provided
if [[ -n "$COMMENT" ]]; then
    echo -e "  Adding comment: ${YELLOW}$COMMENT${NC}"
    gh issue comment "$ISSUE_NUMBER" --body "$COMMENT"
fi

# Close issue if requested
if [[ "$CLOSE_ISSUE" == "true" ]]; then
    echo -e "  ${RED}Closing issue${NC}"
    gh issue close "$ISSUE_NUMBER"
fi

# Reopen issue if requested
if [[ "$REOPEN_ISSUE" == "true" ]]; then
    echo -e "  ${GREEN}Reopening issue${NC}"
    gh issue reopen "$ISSUE_NUMBER"
fi

echo ""
echo -e "${GREEN}✓ Issue #$ISSUE_NUMBER updated successfully!${NC}"
echo ""
echo -e "${BLUE}To view the updated issue:${NC}"
echo -e "  gh issue view $ISSUE_NUMBER"