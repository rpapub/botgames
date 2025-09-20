# enforce-dev-issue-compliance.ps1
# Enforces [DEV] issue compliance for phase-based development

param(
    [Parameter(Mandatory=$false)]
    [switch]$DryRun,

    [Parameter(Mandatory=$false)]
    [switch]$AutoFix,

    [Parameter(Mandatory=$false)]
    [int]$Limit = 50,

    [Parameter(Mandatory=$false)]
    [switch]$Verbose
)

function Write-ComplianceResult {
    param([string]$Message, [string]$Type = "INFO")

    $color = switch($Type) {
        "ERROR" { "Red" }
        "WARNING" { "Yellow" }
        "SUCCESS" { "Green" }
        "ACTION" { "Cyan" }
        default { "White" }
    }
    Write-Host "[$Type] $Message" -ForegroundColor $color
}

function Test-DevIssueCompliance {
    param(
        [string]$IssueNumber,
        [string]$Title,
        [string]$Body,
        [array]$Labels
    )

    $issues = @()
    $actions = @()

    # Check if this is a [DEV] issue
    if ($Title -notmatch "\[DEV\]") {
        return @{ Issues = @(); Actions = @(); IsDevIssue = $false }
    }

    $labelNames = $Labels | ForEach-Object { $_.name }
    $isHighPriority = $labelNames -match "(priority:p0|priority:p1)" -or $Title -match "(P0|P1)"
    $hasDesignRef = $Body -match "(SOL-COMP-|SOL-ANA-|docs/solution-design/)"
    $hasBacklogIdea = $labelNames -contains "status:backlog-idea"
    $hasRequiresDesign = $labelNames -contains "requires-design"

    # Issue 1: High priority without design documentation
    if ($isHighPriority -and -not $hasDesignRef) {
        $issues += "High priority [DEV] issue #$IssueNumber lacks design documentation reference"
        $actions += @{
            Type = "DowngradePriority"
            Issue = $IssueNumber
            CurrentPriority = ($labelNames | Where-Object { $_ -match "priority:" } | Select-Object -First 1)
            NewPriority = "priority:p3-low"
        }
        $actions += @{
            Type = "AddLabel"
            Issue = $IssueNumber
            Label = "requires-design"
        }
        $actions += @{
            Type = "ChangeStatus"
            Issue = $IssueNumber
            NewStatus = "status:backlog-idea"
        }
    }

    # Issue 2: No design reference but not labeled as backlog-idea
    if (-not $hasDesignRef -and -not $hasBacklogIdea) {
        $issues += "[DEV] issue #$IssueNumber without design should be labeled 'status:backlog-idea'"
        $actions += @{
            Type = "ChangeStatus"
            Issue = $IssueNumber
            NewStatus = "status:backlog-idea"
        }
        $actions += @{
            Type = "AddLabel"
            Issue = $IssueNumber
            Label = "requires-design"
        }
    }

    # Issue 3: High priority backlog idea (contradictory)
    if ($hasBacklogIdea -and $isHighPriority) {
        $issues += "[DEV] issue #$IssueNumber is marked as backlog-idea but has high priority"
        $actions += @{
            Type = "DowngradePriority"
            Issue = $IssueNumber
            CurrentPriority = ($labelNames | Where-Object { $_ -match "priority:" } | Select-Object -First 1)
            NewPriority = "priority:p3-low"
        }
    }

    return @{
        Issues = $issues
        Actions = $actions
        IsDevIssue = $true
        HasDesignRef = $hasDesignRef
        IsHighPriority = $isHighPriority
        HasBacklogIdea = $hasBacklogIdea
    }
}

function Invoke-ComplianceAction {
    param([hashtable]$Action)

    if ($DryRun) {
        Write-ComplianceResult "DRY RUN: Would execute $($Action.Type) for issue #$($Action.Issue)" "ACTION"
        return
    }

    if (-not $AutoFix) {
        Write-ComplianceResult "Manual action required: $($Action.Type) for issue #$($Action.Issue)" "WARNING"
        return
    }

    try {
        switch ($Action.Type) {
            "DowngradePriority" {
                if ($Action.CurrentPriority) {
                    gh issue edit $Action.Issue --remove-label $Action.CurrentPriority --add-label $Action.NewPriority
                    Write-ComplianceResult "Downgraded issue #$($Action.Issue) from $($Action.CurrentPriority) to $($Action.NewPriority)" "SUCCESS"
                } else {
                    gh issue edit $Action.Issue --add-label $Action.NewPriority
                    Write-ComplianceResult "Added priority $($Action.NewPriority) to issue #$($Action.Issue)" "SUCCESS"
                }
            }
            "AddLabel" {
                gh issue edit $Action.Issue --add-label $Action.Label
                Write-ComplianceResult "Added label '$($Action.Label)' to issue #$($Action.Issue)" "SUCCESS"
            }
            "ChangeStatus" {
                # Remove existing status labels first
                $existingStatuses = @("status:backlog", "status:ready", "status:in-progress", "status:review", "status:testing", "status:done", "status:blocked")
                foreach ($status in $existingStatuses) {
                    try {
                        gh issue edit $Action.Issue --remove-label $status 2>$null
                    } catch {
                        # Ignore errors for labels that don't exist
                    }
                }
                gh issue edit $Action.Issue --add-label $Action.NewStatus
                Write-ComplianceResult "Changed status of issue #$($Action.Issue) to $($Action.NewStatus)" "SUCCESS"
            }
        }
    }
    catch {
        Write-ComplianceResult "Failed to execute $($Action.Type) for issue #$($Action.Issue): $($_.Exception.Message)" "ERROR"
    }
}

function Add-ComplianceComment {
    param(
        [string]$IssueNumber,
        [array]$Issues,
        [bool]$WasFixed
    )

    if ($DryRun) {
        Write-ComplianceResult "DRY RUN: Would add compliance comment to issue #$IssueNumber" "ACTION"
        return
    }

    $commentBody = @"
## 🚨 [DEV] Issue Compliance Enforcement

This issue has been flagged for non-compliance with BotGames development phase requirements:

### Issues Found:
$(foreach ($issue in $Issues) { "- $issue" })

### Project Phase Requirements:
- **[DEV] issues with P0/P1 priority** MUST reference completed solution design documentation
- **[DEV] issues without design backing** MUST be labeled as `status:backlog-idea` with maximum `priority:p3-low`
- **Design-first approach**: Implementation follows design, not the reverse

### Actions $(if ($WasFixed) { "Taken" } else { "Required" }):
$(if ($WasFixed) {
"✅ Issue has been automatically adjusted to comply with project standards."
} else {
"⚠️ Manual review required. Please:"
"- Add references to solution design documents (SOL-COMP-*, SOL-ANA-*)"
"- Or downgrade priority to P3 and add 'backlog-idea' status"
"- Create corresponding [DESIGN] issue if needed"
})

### References:
- [Task Management Guide - Issue Prefix Guidelines](docs/projectmanagement/task-management-guide.md#issue-prefix-guidelines)
- [Development Phase Documentation](docs/solution-design/)

*This enforcement ensures project quality and maintains clear separation between design and implementation phases.*
"@

    try {
        gh issue comment $IssueNumber --body $commentBody
        Write-ComplianceResult "Added compliance comment to issue #$IssueNumber" "SUCCESS"
    }
    catch {
        Write-ComplianceResult "Failed to add comment to issue #$IssueNumber: $($_.Exception.Message)" "ERROR"
    }
}

# Main execution
try {
    Write-ComplianceResult "Starting [DEV] issue compliance enforcement..." "INFO"
    Write-ComplianceResult "Mode: $(if ($DryRun) { "DRY RUN" } elseif ($AutoFix) { "AUTO-FIX" } else { "ANALYSIS ONLY" })" "INFO"

    # Get all open issues with [DEV] prefix
    $issues = gh issue list --limit $Limit --json number,title,body,labels --jq '.[] | select(.title | test("\\[DEV\\]"))'

    if (-not $issues) {
        Write-ComplianceResult "No [DEV] issues found" "INFO"
        exit 0
    }

    $issueList = $issues | ConvertFrom-Json
    $totalIssues = $issueList.Count
    $nonCompliantIssues = 0
    $actionsPerformed = 0

    Write-ComplianceResult "Found $totalIssues [DEV] issues to check" "INFO"
    Write-ComplianceResult "=" * 50 "INFO"

    foreach ($issue in $issueList) {
        $compliance = Test-DevIssueCompliance -IssueNumber $issue.number -Title $issue.title -Body $issue.body -Labels $issue.labels

        if ($compliance.Issues.Count -gt 0) {
            $nonCompliantIssues++
            Write-ComplianceResult "Issue #$($issue.number): $($issue.title)" "WARNING"

            foreach ($complianceIssue in $compliance.Issues) {
                Write-ComplianceResult "  - $complianceIssue" "ERROR"
            }

            # Execute actions
            $actionsTaken = $false
            foreach ($action in $compliance.Actions) {
                Invoke-ComplianceAction -Action $action
                $actionsPerformed++
                $actionsTaken = $true
            }

            # Add compliance comment
            Add-ComplianceComment -IssueNumber $issue.number -Issues $compliance.Issues -WasFixed $actionsTaken

            Write-ComplianceResult "  Actions: $($compliance.Actions.Count)" "ACTION"
            Write-ComplianceResult "" "INFO"
        }
        elseif ($Verbose) {
            Write-ComplianceResult "Issue #$($issue.number): COMPLIANT ✅" "SUCCESS"
        }
    }

    Write-ComplianceResult "=" * 50 "INFO"
    Write-ComplianceResult "Compliance Enforcement Summary:" "INFO"
    Write-ComplianceResult "  Total [DEV] issues checked: $totalIssues" "INFO"
    Write-ComplianceResult "  Non-compliant issues: $nonCompliantIssues" "WARNING"
    Write-ComplianceResult "  Actions performed: $actionsPerformed" "ACTION"

    if ($nonCompliantIssues -gt 0) {
        if ($DryRun) {
            Write-ComplianceResult "Re-run with -AutoFix to automatically correct issues" "INFO"
        }
        elseif (-not $AutoFix) {
            Write-ComplianceResult "Re-run with -AutoFix to automatically correct issues" "INFO"
        }
    }
    else {
        Write-ComplianceResult "All [DEV] issues are compliant! 🎉" "SUCCESS"
    }
}
catch {
    Write-ComplianceResult "Enforcement script error: $($_.Exception.Message)" "ERROR"
    exit 1
}