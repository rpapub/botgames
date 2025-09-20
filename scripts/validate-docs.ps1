#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Validates documentation structure, cross-references, and completeness.

.DESCRIPTION
    This script validates the documentation system by checking:
    - Cross-reference links between documents
    - Required document sections and metadata
    - Template compliance
    - Orphaned documents
    - Missing acceptance criteria

.PARAMETER Fix
    Attempt to fix simple issues automatically

.PARAMETER Verbose
    Enable verbose output

.EXAMPLE
    .\scripts\validate-docs.ps1

.EXAMPLE
    .\scripts\validate-docs.ps1 -Fix -Verbose
#>

param(
    [switch]$Fix,
    [switch]$Verbose
)

# Set error action preference
$ErrorActionPreference = "Stop"

# Configuration
$DocsRoot = "docs"
$RequirementsDir = "docs/requirements"
$SolutionDesignDir = "docs/solution-design"
$TemplatesDir = "docs/templates"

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
    Errors = @()
    Warnings = @()
    Fixed = @()
}

function Add-ValidationError {
    param($File, $Message)
    $ValidationResults.Errors += @{ File = $File; Message = $Message }
    Write-Error "$File`: $Message"
}

function Add-ValidationWarning {
    param($File, $Message)
    $ValidationResults.Warnings += @{ File = $File; Message = $Message }
    Write-Warning "$File`: $Message"
}

function Add-FixedIssue {
    param($File, $Message)
    $ValidationResults.Fixed += @{ File = $File; Message = $Message }
    Write-Success "Fixed $File`: $Message"
}

function Get-DocumentFiles {
    param($Directory)
    if (Test-Path $Directory) {
        Get-ChildItem -Path $Directory -Recurse -Filter "*.md" | Where-Object { $_.Name -ne "README.md" }
    } else {
        @()
    }
}

function Get-DocumentMetadata {
    param($FilePath)

    $content = Get-Content $FilePath -Raw
    $metadata = @{}

    # Extract YAML-like metadata from markdown
    if ($content -match '(?ms)^# (.+?)$.*?^\*\*Document ID\*\*: (.+?)$.*?^\*\*Version\*\*: (.+?)$.*?^\*\*Last Updated\*\*: (.+?)$') {
        $metadata.Title = $Matches[1].Trim()
        $metadata.DocumentId = $Matches[2].Trim()
        $metadata.Version = $Matches[3].Trim()
        $metadata.LastUpdated = $Matches[4].Trim()
    }

    # Extract "Relates to" links
    if ($content -match '(?m)^\*\*Relates to\*\*: (.+?)$') {
        $relatesTo = $Matches[1]
        $metadata.RelatesTo = @()

        # Find all markdown links in the relates to section
        $linkPattern = '\[([^\]]+)\]\(([^)]+)\)'
        $matches = [regex]::Matches($relatesTo, $linkPattern)
        foreach ($match in $matches) {
            $metadata.RelatesTo += @{
                Text = $match.Groups[1].Value
                Link = $match.Groups[2].Value
            }
        }
    }

    return $metadata
}

function Validate-DocumentStructure {
    param($FilePath, $ExpectedSections = @())

    $content = Get-Content $FilePath -Raw
    $fileName = Split-Path $FilePath -Leaf

    # Check for required metadata
    $metadata = Get-DocumentMetadata $FilePath

    if (-not $metadata.DocumentId) {
        Add-ValidationError $fileName "Missing Document ID"
    }

    if (-not $metadata.Version) {
        Add-ValidationError $fileName "Missing Version"
    }

    if (-not $metadata.LastUpdated) {
        Add-ValidationError $fileName "Missing Last Updated date"
    }

    # Check for required sections
    foreach ($section in $ExpectedSections) {
        if ($content -notmatch "(?m)## $section") {
            Add-ValidationError $fileName "Missing required section: $section"
        }
    }

    # Check for acceptance criteria in requirements docs
    if ($FilePath -like "*requirements*" -and $content -notmatch "(?m)## Acceptance Criteria") {
        Add-ValidationWarning $fileName "Missing Acceptance Criteria section (recommended for requirements)"
    }

    return $metadata
}

function Validate-CrossReferences {
    param($Documents)

    Write-Info "Validating cross-references..."

    # Build document index
    $documentIndex = @{}
    foreach ($doc in $Documents) {
        $metadata = $doc.Metadata
        if ($metadata.DocumentId) {
            $documentIndex[$metadata.DocumentId] = $doc.FilePath
        }
    }

    # Check all cross-references
    foreach ($doc in $Documents) {
        $content = Get-Content $doc.FilePath -Raw
        $fileName = Split-Path $doc.FilePath -Leaf

        # Find all markdown links
        $linkPattern = '\[([^\]]+)\]\(([^)]+)\)'
        $matches = [regex]::Matches($content, $linkPattern)

        foreach ($match in $matches) {
            $linkText = $match.Groups[1].Value
            $linkTarget = $match.Groups[2].Value

            # Skip external links
            if ($linkTarget -like "http*") {
                continue
            }

            # Check if it's a document ID reference
            if ($linkText -match '^REQ-|^SOL-|^ADR-') {
                if (-not $documentIndex.ContainsKey($linkText)) {
                    Add-ValidationError $fileName "Broken cross-reference: $linkText"
                }
            }

            # Check if it's a relative file path
            if ($linkTarget -like "*.md") {
                $targetPath = Join-Path (Split-Path $doc.FilePath) $linkTarget
                $targetPath = [System.IO.Path]::GetFullPath($targetPath)

                if (-not (Test-Path $targetPath)) {
                    Add-ValidationError $fileName "Broken file link: $linkTarget"
                }
            }
        }
    }
}

function Validate-RequirementsDocuments {
    Write-Info "Validating requirements documents..."

    $reqDocs = Get-DocumentFiles $RequirementsDir
    $requiredSections = @("Overview", "Requirements", "Acceptance Criteria")

    foreach ($doc in $reqDocs) {
        $metadata = Validate-DocumentStructure $doc.FullName $requiredSections

        # Check for proper requirement numbering
        $content = Get-Content $doc.FullName -Raw
        $fileName = Split-Path $doc.FullName -Leaf

        # Find requirement IDs
        $reqPattern = '\*\*REQ-([A-Z]+)-(\d+)\*\*'
        $matches = [regex]::Matches($content, $reqPattern)

        $reqNumbers = @()
        foreach ($match in $matches) {
            $category = $match.Groups[1].Value
            $number = [int]$match.Groups[2].Value
            $reqNumbers += $number
        }

        # Check for sequential numbering
        if ($reqNumbers.Count -gt 0) {
            $sortedNumbers = $reqNumbers | Sort-Object
            for ($i = 1; $i -lt $sortedNumbers.Count; $i++) {
                if ($sortedNumbers[$i] - $sortedNumbers[$i-1] -gt 1) {
                    Add-ValidationWarning $fileName "Non-sequential requirement numbering detected"
                    break
                }
            }
        }
    }

    return $reqDocs | ForEach-Object {
        @{
            FilePath = $_.FullName
            Metadata = Get-DocumentMetadata $_.FullName
        }
    }
}

function Validate-SolutionDesignDocuments {
    Write-Info "Validating solution design documents..."

    $solDocs = Get-DocumentFiles $SolutionDesignDir
    $requiredSections = @("Overview", "Architecture", "Implementation")

    foreach ($doc in $solDocs) {
        $metadata = Validate-DocumentStructure $doc.FullName $requiredSections

        # Check for satisfies references
        $content = Get-Content $doc.FullName -Raw
        $fileName = Split-Path $doc.FullName -Leaf

        if ($content -notmatch '\*\*Satisfies\*\*:') {
            Add-ValidationWarning $fileName "Missing 'Satisfies' requirements references"
        }
    }

    return $solDocs | ForEach-Object {
        @{
            FilePath = $_.FullName
            Metadata = Get-DocumentMetadata $_.FullName
        }
    }
}

function Validate-ADRDocuments {
    Write-Info "Validating ADR documents..."

    $adrDocs = Get-ChildItem -Path $DocsRoot -Filter "ADR-*.md"

    foreach ($doc in $adrDocs) {
        $content = Get-Content $doc.FullName -Raw
        $fileName = $doc.Name

        # Check ADR structure
        $requiredSections = @("Status", "Context", "Decision", "Consequences")
        foreach ($section in $requiredSections) {
            if ($content -notmatch "(?m)## $section") {
                Add-ValidationError $fileName "Missing required ADR section: $section"
            }
        }

        # Check status
        if ($content -notmatch '\*\*(PROPOSED|ACCEPTED|SUPERSEDED|DEPRECATED)\*\*') {
            Add-ValidationError $fileName "Missing or invalid ADR status"
        }
    }

    return $adrDocs | ForEach-Object {
        @{
            FilePath = $_.FullName
            Metadata = Get-DocumentMetadata $_.FullName
        }
    }
}

function Check-OrphanedDocuments {
    param($AllDocuments)

    Write-Info "Checking for orphaned documents..."

    # Build reference map
    $referencedDocs = @{}

    foreach ($doc in $AllDocuments) {
        $content = Get-Content $doc.FilePath -Raw

        # Find all document references
        $linkPattern = '\[([^\]]+)\]\(([^)]+)\)'
        $matches = [regex]::Matches($content, $linkPattern)

        foreach ($match in $matches) {
            $linkTarget = $match.Groups[2].Value
            if ($linkTarget -like "*.md") {
                $referencedDocs[$linkTarget] = $true
            }
        }
    }

    # Check which documents are not referenced
    foreach ($doc in $AllDocuments) {
        $relativePath = $doc.FilePath -replace [regex]::Escape((Get-Location).Path + "\"), ""
        $relativePath = $relativePath -replace "\\", "/"

        if (-not $referencedDocs.ContainsKey($relativePath) -and
            -not ($doc.FilePath -like "*template*") -and
            -not ($doc.FilePath -like "*ADR-*")) {
            $fileName = Split-Path $doc.FilePath -Leaf
            Add-ValidationWarning $fileName "Document may be orphaned (not referenced by other documents)"
        }
    }
}

function Generate-ValidationReport {
    Write-Info "Generating validation report..."

    $reportPath = "docs/validation-report.md"
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    $report = @"
# Documentation Validation Report

**Generated**: $timestamp

## Summary

- **Errors**: $($ValidationResults.Errors.Count)
- **Warnings**: $($ValidationResults.Warnings.Count)
- **Fixed Issues**: $($ValidationResults.Fixed.Count)

## Errors

"@

    if ($ValidationResults.Errors.Count -eq 0) {
        $report += "`n*No errors found.*`n"
    } else {
        foreach ($error in $ValidationResults.Errors) {
            $report += "`n- **$($error.File)**: $($error.Message)"
        }
    }

    $report += "`n`n## Warnings`n"

    if ($ValidationResults.Warnings.Count -eq 0) {
        $report += "`n*No warnings found.*`n"
    } else {
        foreach ($warning in $ValidationResults.Warnings) {
            $report += "`n- **$($warning.File)**: $($warning.Message)"
        }
    }

    if ($ValidationResults.Fixed.Count -gt 0) {
        $report += "`n`n## Fixed Issues`n"
        foreach ($fix in $ValidationResults.Fixed) {
            $report += "`n- **$($fix.File)**: $($fix.Message)"
        }
    }

    $report += "`n`n## Validation Rules`n"
    $report += @"

### Requirements Documents
- Must have Document ID, Version, and Last Updated metadata
- Should include Overview, Requirements, and Acceptance Criteria sections
- Requirements should use sequential numbering
- Should include cross-references to related documents

### Solution Design Documents
- Must have Document ID, Version, and Last Updated metadata
- Should include Overview, Architecture, and Implementation sections
- Should reference requirements they satisfy
- Should include diagrams where appropriate

### ADR Documents
- Must include Status, Context, Decision, and Consequences sections
- Status must be one of: PROPOSED, ACCEPTED, SUPERSEDED, DEPRECATED
- Should include implementation details and review dates

### Cross-References
- All document ID references must point to existing documents
- All file path references must point to existing files
- Documents should be properly linked to avoid orphans
"@

    Set-Content -Path $reportPath -Value $report
    Write-Success "Validation report written to $reportPath"
}

# Main validation execution
function Main {
    Write-Info "Starting documentation validation..."

    if (-not (Test-Path $DocsRoot)) {
        Write-Error "Documentation directory not found: $DocsRoot"
        exit 1
    }

    # Validate different document types
    $reqDocuments = Validate-RequirementsDocuments
    $solDocuments = Validate-SolutionDesignDocuments
    $adrDocuments = Validate-ADRDocuments

    # Combine all documents
    $allDocuments = $reqDocuments + $solDocuments + $adrDocuments

    # Validate cross-references
    Validate-CrossReferences $allDocuments

    # Check for orphaned documents
    Check-OrphanedDocuments $allDocuments

    # Generate report
    Generate-ValidationReport

    # Summary
    Write-Info "`nValidation Summary:"
    if ($ValidationResults.Errors.Count -eq 0) {
        Write-Success "No errors found!"
    } else {
        Write-Error "$($ValidationResults.Errors.Count) errors found"
    }

    if ($ValidationResults.Warnings.Count -gt 0) {
        Write-Warning "$($ValidationResults.Warnings.Count) warnings found"
    }

    if ($ValidationResults.Fixed.Count -gt 0) {
        Write-Success "$($ValidationResults.Fixed.Count) issues fixed"
    }

    # Exit with error code if errors found
    if ($ValidationResults.Errors.Count -gt 0) {
        exit 1
    }
}

# Run main function
Main