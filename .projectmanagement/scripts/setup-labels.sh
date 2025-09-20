#!/bin/bash
# Setup GitHub labels from labels.yml configuration
# This script creates all labels defined in the labels.yml file

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Load configuration
CONFIG_FILE=".projectmanagement/config.yml"
LABELS_FILE=".projectmanagement/labels.yml"

echo -e "${BLUE}Setting up GitHub labels for BotGames project...${NC}"

# Check if gh CLI is available
if ! command -v gh &> /dev/null; then
    echo -e "${RED}Error: GitHub CLI (gh) is not installed or not in PATH${NC}"
    exit 1
fi

# Check if we're in a git repository
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    echo -e "${RED}Error: Not in a git repository${NC}"
    exit 1
fi

# Check if yq is available for YAML parsing
if ! command -v yq &> /dev/null; then
    echo -e "${YELLOW}Warning: yq not found, using basic parsing${NC}"
    USE_YQ=false
else
    USE_YQ=true
fi

# Function to create a label
create_label() {
    local name="$1"
    local color="$2"
    local description="$3"

    echo -e "  Creating label: ${BLUE}$name${NC}"

    if gh label create "$name" --color "$color" --description "$description" 2>/dev/null; then
        echo -e "    ${GREEN}✓ Created successfully${NC}"
    else
        # Try to update if it already exists
        if gh label edit "$name" --color "$color" --description "$description" 2>/dev/null; then
            echo -e "    ${YELLOW}⚠ Updated existing label${NC}"
        else
            echo -e "    ${RED}✗ Failed to create/update${NC}"
        fi
    fi
}

# Function to parse YAML without yq (basic parsing)
parse_labels_basic() {
    local section="$1"
    local in_section=false

    while IFS= read -r line; do
        # Check if we're entering the target section
        if [[ "$line" =~ ^${section}: ]]; then
            in_section=true
            continue
        fi

        # Check if we're entering a different section
        if [[ "$line" =~ ^[a-z_]+_labels: ]] && [[ "$line" != "${section}:" ]]; then
            in_section=false
            continue
        fi

        # If we're in the target section, parse labels
        if [ "$in_section" = true ]; then
            if [[ "$line" =~ ^[[:space:]]*-[[:space:]]*name:[[:space:]]*\"(.+)\" ]]; then
                current_name="${BASH_REMATCH[1]}"
            elif [[ "$line" =~ ^[[:space:]]*color:[[:space:]]*\"(.+)\" ]]; then
                current_color="${BASH_REMATCH[1]}"
            elif [[ "$line" =~ ^[[:space:]]*description:[[:space:]]*\"(.+)\" ]]; then
                current_description="${BASH_REMATCH[1]}"
                # When we have all three, create the label
                if [[ -n "$current_name" && -n "$current_color" && -n "$current_description" ]]; then
                    create_label "$current_name" "$current_color" "$current_description"
                    unset current_name current_color current_description
                fi
            fi
        fi
    done < "$LABELS_FILE"
}

# Function to parse YAML with yq
parse_labels_yq() {
    local section="$1"

    # Get the number of labels in this section
    local count=$(yq eval ".${section} | length" "$LABELS_FILE")

    for ((i=0; i<count; i++)); do
        local name=$(yq eval ".${section}[$i].name" "$LABELS_FILE")
        local color=$(yq eval ".${section}[$i].color" "$LABELS_FILE")
        local description=$(yq eval ".${section}[$i].description" "$LABELS_FILE")

        create_label "$name" "$color" "$description"
    done
}

# Function to create labels for a section
create_labels_section() {
    local section="$1"
    local display_name="$2"

    echo -e "${YELLOW}Creating $display_name labels...${NC}"

    if [ "$USE_YQ" = true ]; then
        parse_labels_yq "$section"
    else
        parse_labels_basic "$section"
    fi
}

# Create all label categories
create_labels_section "status_labels" "Status"
create_labels_section "priority_labels" "Priority"
create_labels_section "component_labels" "Component"
create_labels_section "type_labels" "Type"
create_labels_section "effort_labels" "Effort"
create_labels_section "phase_labels" "Phase"

echo ""
echo -e "${GREEN}✓ Label setup completed!${NC}"
echo ""
echo -e "${BLUE}To verify labels were created:${NC}"
echo -e "  gh label list"
echo ""
echo -e "${BLUE}To create a test issue:${NC}"
echo -e "  gh issue create --template 01-development-task.yml"