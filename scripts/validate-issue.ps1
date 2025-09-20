# validate-issue.ps1
# Validates GitHub issue body content to prevent template/placeholder submissions

param(
    [Parameter(Mandatory=$true)]
    [string]$IssueBody,

    [Parameter(Mandatory=$false)]
    [int]$MinLength = 100,

    [Parameter(Mandatory=$false)]
    [switch]$Verbose
)

# Template phrases that indicate unmodified template content
$TemplatePhrases = @(
    "Please provide a clear description of the task or feature to be implemented",
    "Task criterion 1",
    "Task criterion 2",
    "Any technical considerations or requirements",
    "Description of the document to be created",
    "Requirement 1",
    "Requirement 2",
    "List the expected deliverables"
)

# [DEV] issue validation patterns
$DevIssuePatterns = @{
    "HighPriorityWithoutDesign" = @{
        "Pattern" = "\[DEV\].*"
        "PriorityPattern" = "(priority:p0|priority:p1|p0|p1)"
        "DesignRefPattern" = "(SOL-COMP-|SOL-ANA-|docs/solution-design/)"
        "ErrorMessage" = "[DEV] issues with P0/P1 priority require existing solution design documentation"
    }
    "MissingBacklogIdea" = @{
        "Pattern" = "\[DEV\].*"
        "NoDesignPattern" = "^(?!.*SOL-COMP-)(?!.*SOL-ANA-)(?!.*docs/solution-design/).*$"
        "BacklogIdeaPattern" = "backlog-idea"
        "ErrorMessage" = "[DEV] issues without design documentation must be labeled as 'backlog-idea'"
    }
}

# Placeholder patterns that indicate incomplete content
$PlaceholderPatterns = @(
    "\[TODO\]",
    "\[PLACEHOLDER\]",
    "\[INSERT .*\]",
    "TODO:",
    "TBD",
    "Fill in.*",
    "Replace this.*"
)

function Write-ValidationResult {
    param([string]$Message, [string]$Type = "INFO")

    if ($Verbose -or $Type -eq "ERROR") {
        $color = switch($Type) {
            "ERROR" { "Red" }
            "WARNING" { "Yellow" }
            "SUCCESS" { "Green" }
            default { "White" }
        }
        Write-Host "[$Type] $Message" -ForegroundColor $color
    }
}

function Test-IssueBodyValidation {
    param([string]$Body)

    $validationErrors = @()
    $warnings = @()

    # Check minimum length
    if ($Body.Length -lt $MinLength) {
        $validationErrors += "Issue body is too short ($($Body.Length) characters). Minimum required: $MinLength characters."
    }

    # Check for template phrases
    foreach ($phrase in $TemplatePhrases) {
        if ($Body -match [regex]::Escape($phrase)) {
            $validationErrors += "Found unmodified template text: '$phrase'"
        }
    }

    # Check for placeholder patterns
    foreach ($pattern in $PlaceholderPatterns) {
        if ($Body -match $pattern) {
            $validationErrors += "Found placeholder text matching pattern: '$pattern'"
        }
    }

    # Check for common template structure without content
    if ($Body -match "## Description\s*\n\s*\n" -and $Body -match "## Acceptance Criteria\s*\n\s*- \[ \]\s*\n") {
        $warnings += "Issue appears to have template structure with minimal customization"
    }

    # Check for excessive empty sections
    $emptySections = [regex]::Matches($Body, "##[^#\n]*\n\s*\n").Count
    if ($emptySections -gt 2) {
        $warnings += "Issue has $emptySections empty sections, consider adding more detail"
    }

    # Check for basic content requirements
    $hasDescription = $Body -match "(?i)##\s*Description" -and $Body -match "(?i)##\s*Description[^#]*[a-zA-Z]{20,}"
    $hasAcceptanceCriteria = $Body -match "(?i)##\s*Acceptance\s*Criteria" -and $Body -match "- \[ \] [a-zA-Z]"

    if (-not $hasDescription) {
        $validationErrors += "Issue lacks a substantial description section"
    }

    if (-not $hasAcceptanceCriteria) {
        $validationErrors += "Issue lacks proper acceptance criteria with meaningful items"
    }

    # Check [DEV] issue compliance
    if ($Body -match $DevIssuePatterns["HighPriorityWithoutDesign"]["Pattern"]) {
        $isHighPriority = $Body -match $DevIssuePatterns["HighPriorityWithoutDesign"]["PriorityPattern"]
        $hasDesignRef = $Body -match $DevIssuePatterns["HighPriorityWithoutDesign"]["DesignRefPattern"]

        if ($isHighPriority -and -not $hasDesignRef) {
            $validationErrors += $DevIssuePatterns["HighPriorityWithoutDesign"]["ErrorMessage"]
        }

        # Check for backlog-idea requirement when no design exists
        if (-not $hasDesignRef) {
            $hasBacklogIdea = $Body -match $DevIssuePatterns["MissingBacklogIdea"]["BacklogIdeaPattern"]
            if (-not $hasBacklogIdea) {
                $validationErrors += $DevIssuePatterns["MissingBacklogIdea"]["ErrorMessage"]
            }
        }
    }

    return @{
        Errors = $validationErrors
        Warnings = $warnings
        IsValid = $validationErrors.Count -eq 0
    }
}

# Main validation logic
try {
    Write-ValidationResult "Validating issue body content..." "INFO"
    Write-ValidationResult "Body length: $($IssueBody.Length) characters" "INFO"

    $result = Test-IssueBodyValidation -Body $IssueBody

    # Report warnings
    foreach ($warning in $result.Warnings) {
        Write-ValidationResult $warning "WARNING"
    }

    # Report errors
    foreach ($error in $result.Errors) {
        Write-ValidationResult $error "ERROR"
    }

    if ($result.IsValid) {
        Write-ValidationResult "Issue body validation PASSED ✅" "SUCCESS"
        exit 0
    } else {
        Write-ValidationResult "Issue body validation FAILED ❌" "ERROR"
        Write-ValidationResult "Found $($result.Errors.Count) validation errors" "ERROR"
        exit 1
    }
}
catch {
    Write-ValidationResult "Validation script error: $($_.Exception.Message)" "ERROR"
    exit 2
}