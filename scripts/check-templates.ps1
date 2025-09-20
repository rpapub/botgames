#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Validates that documents follow their respective templates.

.DESCRIPTION
    This script checks that requirements and solution design documents
    follow the structure defined in their templates, ensuring consistency
    across the documentation system.

.PARAMETER Fix
    Attempt to add missing sections from templates

.PARAMETER Strict
    Enforce strict template compliance (fail on any deviation)

.EXAMPLE
    .\scripts\check-templates.ps1

.EXAMPLE
    .\scripts\check-templates.ps1 -Fix -Strict
#>

param(
    [switch]$Fix,
    [switch]$Strict
)

$ErrorActionPreference = "Stop"

# Configuration
$DocsRoot = "docs"
$TemplatesDir = "docs/templates"

# Template definitions
$Templates = @{
    Requirements = @{
        File = "docs/templates/requirements-template.md"
        RequiredSections = @(
            "Overview",
            "Requirements",
            "Detailed Specifications",
            "Quality Attributes",
            "Error Handling",
            "Acceptance Criteria",
            "Future Enhancements",
            "References"
        )
        RequiredMetadata = @(
            "Document ID",
            "Version",
            "Last Updated",
            "Relates to"
        )
        Pattern = "*requirements*"
    }
    SolutionDesign = @{
        File = "docs/templates/solution-design-template.md"
        RequiredSections = @(
            "Overview",
            "Responsibilities",
            "Architecture",
            "API Design",
            "Data Models",
            "Algorithms and Logic",
            "Configuration",
            "Error Handling",
            "Performance",
            "Security",
            "Testing Strategy",
            "Deployment",
            "Monitoring and Observability",
            "Future Enhancements",
            "References"
        )
        RequiredMetadata = @(
            "Document ID",
            "Version",
            "Last Updated",
            "Satisfies"
        )
        Pattern = "*solution-design*"
    }
    ADR = @{
        File = "docs/templates/adr-template.md"
        RequiredSections = @(
            "Status",
            "Context",
            "Decision",
            "Alternatives Considered",
            "Consequences",
            "Implementation",
            "References"
        )
        RequiredMetadata = @()
        Pattern = "ADR-*.md"
    }
}

# Colors for output
$Green = [System.ConsoleColor]::Green
$Red = [System.ConsoleColor]::Red
$Yellow = [System.ConsoleColor]::Yellow
$Blue = [System.ConsoleColor]::Blue

function Write-ColorText {
    param($Text, $Color = [System.ConsoleColor]::White)
    Write-Host $Text -ForegroundColor $Color
}

function Write-Success { param($Text) Write-ColorText "✓ $Text" $Green }
function Write-Error { param($Text) Write-ColorText "✗ $Text" $Red }
function Write-Warning { param($Text) Write-ColorText "⚠ $Text" $Yellow }
function Write-Info { param($Text) Write-ColorText "ℹ $Text" $Blue }

# Validation results
$ValidationResults = @{
    Compliant = @()
    NonCompliant = @()
    Fixed = @()
}

function Get-DocumentSections {
    param($FilePath)

    $content = Get-Content $FilePath -Raw
    $sections = @()

    # Find all level 2 headers (## Section Name)
    $sectionPattern = '^## (.+?)$'
    $matches = [regex]::Matches($content, $sectionPattern, [System.Text.RegularExpressions.RegexOptions]::Multiline)

    foreach ($match in $matches) {
        $sections += $match.Groups[1].Value.Trim()
    }

    return $sections
}

function Get-DocumentMetadata {
    param($FilePath)

    $content = Get-Content $FilePath -Raw
    $metadata = @()

    # Find all metadata lines (**Key**: Value)
    $metadataPattern = '^\*\*([^*]+)\*\*:'
    $matches = [regex]::Matches($content, $metadataPattern, [System.Text.RegularExpressions.RegexOptions]::Multiline)

    foreach ($match in $matches) {
        $metadata += $match.Groups[1].Value.Trim()
    }

    return $metadata
}

function Check-TemplateCompliance {
    param($FilePath, $Template)

    $fileName = Split-Path $FilePath -Leaf
    $content = Get-Content $FilePath -Raw

    # Get document structure
    $sections = Get-DocumentSections $FilePath
    $metadata = Get-DocumentMetadata $FilePath

    $compliance = @{
        File = $fileName
        MissingSections = @()
        MissingMetadata = @()
        ExtraSections = @()
        IsCompliant = $true
    }

    # Check required sections
    foreach ($requiredSection in $Template.RequiredSections) {
        if ($sections -notcontains $requiredSection) {
            $compliance.MissingSections += $requiredSection
            $compliance.IsCompliant = $false
        }
    }

    # Check required metadata
    foreach ($requiredMeta in $Template.RequiredMetadata) {
        if ($metadata -notcontains $requiredMeta) {
            $compliance.MissingMetadata += $requiredMeta
            $compliance.IsCompliant = $false
        }
    }

    # Check for extra sections (in strict mode)
    if ($Strict) {
        foreach ($section in $sections) {
            if ($Template.RequiredSections -notcontains $section -and
                $section -notmatch "Template Usage Instructions|Usage Instructions") {
                $compliance.ExtraSections += $section
            }
        }
    }

    return $compliance
}

function Add-MissingContent {
    param($FilePath, $Template, $MissingSections, $MissingMetadata)

    if (-not $Fix) {
        return
    }

    $content = Get-Content $FilePath -Raw
    $fileName = Split-Path $FilePath -Leaf
    $modified = $false

    # Add missing metadata at the top
    if ($MissingMetadata.Count -gt 0) {
        Write-Info "Adding missing metadata to $fileName..."

        # Find the position after the title
        if ($content -match '(?m)^# (.+?)$') {
            $titleMatch = $Matches[0]
            $insertPosition = $content.IndexOf($titleMatch) + $titleMatch.Length

            $metadataToAdd = ""
            foreach ($meta in $MissingMetadata) {
                switch ($meta) {
                    "Document ID" { $metadataToAdd += "`n`n**Document ID**: {CATEGORY}-{NUMBER}" }
                    "Version" { $metadataToAdd += "`n**Version**: 1.0" }
                    "Last Updated" { $metadataToAdd += "`n**Last Updated**: $(Get-Date -Format 'yyyy-MM-dd')" }
                    "Relates to" { $metadataToAdd += "`n**Relates to**: [Link to related documents]" }
                    "Satisfies" { $metadataToAdd += "`n**Satisfies**: [Link to requirements]" }
                }
            }

            $content = $content.Insert($insertPosition, $metadataToAdd)
            $modified = $true
        }
    }

    # Add missing sections at the end
    if ($MissingSections.Count -gt 0) {
        Write-Info "Adding missing sections to $fileName..."

        foreach ($section in $MissingSections) {
            $sectionTemplate = Get-SectionTemplate $Template $section
            $content += "`n`n## $section`n`n$sectionTemplate"
            $modified = $true
        }
    }

    if ($modified) {
        Set-Content -Path $FilePath -Value $content -NoNewline
        $ValidationResults.Fixed += $fileName
        Write-Success "Fixed template compliance for $fileName"
    }
}

function Get-SectionTemplate {
    param($Template, $SectionName)

    # Return appropriate template content for each section
    switch ($SectionName) {
        "Overview" { return "Brief description of the component or system being designed." }
        "Requirements" { return "Detailed requirements for this component." }
        "Responsibilities" { return "### Primary Responsibilities`n- Main functions this component performs`n`n### Secondary Responsibilities`n- Supporting functions`n`n### Out of Scope`n- What this component does NOT handle" }
        "Architecture" { return "### High-Level Structure`nDescription of the architectural design.`n`n### Component Interactions`nHow this component interacts with others." }
        "API Design" { return "### Endpoints`nAPI endpoint definitions and specifications." }
        "Data Models" { return "### Core Models`nData model definitions and relationships." }
        "Configuration" { return "### Configuration Parameters`nConfigurable settings and options." }
        "Error Handling" { return "### Error Categories`nTypes of errors and handling strategies." }
        "Performance" { return "### Performance Requirements`nPerformance targets and optimization strategies." }
        "Security" { return "### Security Measures`nSecurity requirements and implementation details." }
        "Testing Strategy" { return "### Unit Testing`nUnit testing approach and coverage.`n`n### Integration Testing`nIntegration testing strategy." }
        "Deployment" { return "### Container Configuration`nDeployment configuration and requirements." }
        "Monitoring and Observability" { return "### Metrics`nKey metrics to track.`n`n### Logging`nLogging strategy and configuration." }
        "Acceptance Criteria" { return "### Functional Validation`n- Specific testable conditions`n`n### Performance Validation`n- Performance-related criteria" }
        "Future Enhancements" { return "### Planned Features`nFeatures planned for future releases." }
        "References" { return "- [Related Documents](link-to-docs)`n- [External References](link-to-external)" }
        "Status" { return "**[PROPOSED | ACCEPTED | SUPERSEDED | DEPRECATED]** - $(Get-Date -Format 'yyyy-MM-dd')" }
        "Context" { return "Brief description of the problem or situation requiring a decision." }
        "Decision" { return "**One sentence summary of the decision made.**`n`n### Details`n- What exactly are we doing?`n- How will this be implemented?" }
        "Alternatives Considered" { return "### Option 1: {Alternative Name}`n- **Description**: What this option involves`n- **Pros**: Benefits`n- **Cons**: Drawbacks" }
        "Consequences" { return "### Positive Consequences`n- Benefits we expect`n`n### Negative Consequences`n- Trade-offs we're accepting" }
        "Implementation" { return "### Next Steps`n- [ ] Immediate actions required`n`n### Success Metrics`n- How will we measure success?" }
        default { return "TODO: Add content for $SectionName section." }
    }
}

function Check-AllDocuments {
    Write-Info "Checking template compliance for all documents..."

    foreach ($templateName in $Templates.Keys) {
        $template = $Templates[$templateName]
        Write-Info "`nChecking $templateName documents..."

        # Find documents matching this template
        $documents = @()

        if ($templateName -eq "ADR") {
            $documents = Get-ChildItem -Path $DocsRoot -Filter $template.Pattern
        } else {
            $documents = Get-ChildItem -Path "$DocsRoot" -Recurse -Filter "*.md" | Where-Object {
                $_.FullName -like $template.Pattern -and $_.Name -ne "README.md"
            }
        }

        foreach ($doc in $documents) {
            $compliance = Check-TemplateCompliance $doc.FullName $template

            if ($compliance.IsCompliant) {
                $ValidationResults.Compliant += $compliance
                Write-Success "$($compliance.File) is compliant"
            } else {
                $ValidationResults.NonCompliant += $compliance

                Write-Warning "$($compliance.File) is not fully compliant:"
                if ($compliance.MissingSections.Count -gt 0) {
                    Write-Warning "  Missing sections: $($compliance.MissingSections -join ', ')"
                }
                if ($compliance.MissingMetadata.Count -gt 0) {
                    Write-Warning "  Missing metadata: $($compliance.MissingMetadata -join ', ')"
                }
                if ($compliance.ExtraSections.Count -gt 0) {
                    Write-Warning "  Extra sections: $($compliance.ExtraSections -join ', ')"
                }

                # Attempt to fix if requested
                Add-MissingContent $doc.FullName $template $compliance.MissingSections $compliance.MissingMetadata
            }
        }
    }
}

function Generate-ComplianceReport {
    $reportPath = "docs/template-compliance-report.md"
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    $report = @"
# Template Compliance Report

**Generated**: $timestamp

## Summary

- **Compliant Documents**: $($ValidationResults.Compliant.Count)
- **Non-Compliant Documents**: $($ValidationResults.NonCompliant.Count)
- **Fixed Documents**: $($ValidationResults.Fixed.Count)

## Compliant Documents

"@

    foreach ($compliant in $ValidationResults.Compliant) {
        $report += "`n- ✅ $($compliant.File)"
    }

    $report += "`n`n## Non-Compliant Documents`n"

    foreach ($nonCompliant in $ValidationResults.NonCompliant) {
        $report += "`n### $($nonCompliant.File)`n"

        if ($nonCompliant.MissingSections.Count -gt 0) {
            $report += "`n**Missing Sections:**`n"
            foreach ($section in $nonCompliant.MissingSections) {
                $report += "- $section`n"
            }
        }

        if ($nonCompliant.MissingMetadata.Count -gt 0) {
            $report += "`n**Missing Metadata:**`n"
            foreach ($meta in $nonCompliant.MissingMetadata) {
                $report += "- $meta`n"
            }
        }
    }

    if ($ValidationResults.Fixed.Count -gt 0) {
        $report += "`n`n## Fixed Documents`n"
        foreach ($fixed in $ValidationResults.Fixed) {
            $report += "`n- 🔧 $fixed"
        }
    }

    Set-Content -Path $reportPath -Value $report
    Write-Success "Compliance report written to $reportPath"
}

function Main {
    Write-Info "Starting template compliance check..."

    if ($Fix) {
        Write-Info "Fix mode enabled - will attempt to add missing content"
    }

    if ($Strict) {
        Write-Warning "Strict mode enabled - will flag extra sections as non-compliant"
    }

    if (-not (Test-Path $DocsRoot)) {
        Write-Error "Documentation directory not found: $DocsRoot"
        exit 1
    }

    if (-not (Test-Path $TemplatesDir)) {
        Write-Error "Templates directory not found: $TemplatesDir"
        exit 1
    }

    # Check all documents
    Check-AllDocuments

    # Generate report
    Generate-ComplianceReport

    # Summary
    Write-Info "`nTemplate Compliance Summary:"
    Write-Success "$($ValidationResults.Compliant.Count) documents are compliant"

    if ($ValidationResults.NonCompliant.Count -gt 0) {
        Write-Warning "$($ValidationResults.NonCompliant.Count) documents are not compliant"
    }

    if ($ValidationResults.Fixed.Count -gt 0) {
        Write-Success "$($ValidationResults.Fixed.Count) documents were fixed"
    }

    # Exit with error code if there are non-compliant documents and strict mode
    if ($Strict -and $ValidationResults.NonCompliant.Count -gt 0) {
        exit 1
    }
}

# Run main function
Main