#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Automatically fixes common cross-reference issues in documentation.

.DESCRIPTION
    This script attempts to fix common documentation issues:
    - Updates broken relative file paths
    - Fixes document ID references
    - Updates "Last Updated" timestamps
    - Standardizes metadata format

.PARAMETER DryRun
    Show what would be changed without making actual changes

.PARAMETER UpdateTimestamps
    Update "Last Updated" timestamps to current date

.EXAMPLE
    .\scripts\fix-cross-references.ps1 -DryRun

.EXAMPLE
    .\scripts\fix-cross-references.ps1 -UpdateTimestamps
#>

param(
    [switch]$DryRun,
    [switch]$UpdateTimestamps
)

$ErrorActionPreference = "Stop"

# Configuration
$DocsRoot = "docs"
$Today = Get-Date -Format "yyyy-MM-dd"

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

# Track changes
$ChangesScheduled = @()

function Schedule-Change {
    param($FilePath, $Description, $OldContent, $NewContent)

    $ChangesScheduled += @{
        FilePath = $FilePath
        Description = $Description
        OldContent = $OldContent
        NewContent = $NewContent
    }

    if ($DryRun) {
        Write-Info "[DRY RUN] Would fix: $FilePath - $Description"
    } else {
        Write-Info "Scheduled: $FilePath - $Description"
    }
}

function Get-DocumentIndex {
    # Build index of all documents with their IDs and paths
    $index = @{}

    $allDocs = Get-ChildItem -Path $DocsRoot -Recurse -Filter "*.md"

    foreach ($doc in $allDocs) {
        $content = Get-Content $doc.FullName -Raw

        # Extract document ID
        if ($content -match '(?m)^\*\*Document ID\*\*: (.+?)$') {
            $docId = $Matches[1].Trim()
            $relativePath = $doc.FullName -replace [regex]::Escape((Get-Location).Path + "\"), ""
            $relativePath = $relativePath -replace "\\", "/"

            $index[$docId] = @{
                FilePath = $doc.FullName
                RelativePath = $relativePath
                Title = ""
            }

            # Extract title
            if ($content -match '(?m)^# (.+?)$') {
                $index[$docId].Title = $Matches[1].Trim()
            }
        }
    }

    return $index
}

function Fix-CrossReferences {
    param($FilePath, $DocumentIndex)

    $content = Get-Content $FilePath -Raw
    $fileName = Split-Path $FilePath -Leaf
    $originalContent = $content

    # Fix broken document ID references
    $linkPattern = '\[([^\]]+)\]\(([^)]+)\)'
    $matches = [regex]::Matches($content, $linkPattern)

    foreach ($match in $matches) {
        $linkText = $match.Groups[1].Value
        $linkTarget = $match.Groups[2].Value
        $fullMatch = $match.Groups[0].Value

        # Skip external links
        if ($linkTarget -like "http*") {
            continue
        }

        # Fix document ID references
        if ($linkText -match '^REQ-|^SOL-|^ADR-') {
            if ($DocumentIndex.ContainsKey($linkText)) {
                $targetDoc = $DocumentIndex[$linkText]
                $currentDir = Split-Path $FilePath

                # Calculate relative path
                $relativePath = [System.IO.Path]::GetRelativePath($currentDir, $targetDoc.FilePath)
                $relativePath = $relativePath -replace "\\", "/"

                $newLink = "[$linkText]($relativePath)"
                if ($fullMatch -ne $newLink) {
                    $content = $content -replace [regex]::Escape($fullMatch), $newLink
                    Write-Info "Fixed cross-reference in $fileName`: $linkText"
                }
            }
        }

        # Fix relative file paths
        if ($linkTarget -like "*.md" -and -not $linkTarget.StartsWith("http")) {
            $currentDir = Split-Path $FilePath
            $targetPath = Join-Path $currentDir $linkTarget

            if (-not (Test-Path $targetPath)) {
                # Try to find the file in the document index
                $targetFileName = Split-Path $linkTarget -Leaf
                $foundDocs = $DocumentIndex.Values | Where-Object {
                    (Split-Path $_.FilePath -Leaf) -eq $targetFileName
                }

                if ($foundDocs.Count -eq 1) {
                    $foundDoc = $foundDocs[0]
                    $correctRelativePath = [System.IO.Path]::GetRelativePath($currentDir, $foundDoc.FilePath)
                    $correctRelativePath = $correctRelativePath -replace "\\", "/"

                    $newLink = "[$linkText]($correctRelativePath)"
                    $content = $content -replace [regex]::Escape($fullMatch), $newLink
                    Write-Info "Fixed broken file link in $fileName`: $linkTarget -> $correctRelativePath"
                }
            }
        }
    }

    if ($content -ne $originalContent) {
        Schedule-Change $FilePath "Fixed cross-references" $originalContent $content
    }

    return $content
}

function Fix-Metadata {
    param($FilePath, $Content)

    $fileName = Split-Path $FilePath -Leaf
    $originalContent = $Content

    # Update timestamp if requested
    if ($UpdateTimestamps) {
        if ($Content -match '(?m)^\*\*Last Updated\*\*: (.+?)$') {
            $oldDate = $Matches[1].Trim()
            if ($oldDate -ne $Today) {
                $Content = $Content -replace '^\*\*Last Updated\*\*: .+?$', "**Last Updated**: $Today"
                Write-Info "Updated timestamp in $fileName`: $oldDate -> $Today"
            }
        }
    }

    # Standardize metadata format
    $metadataPatterns = @{
        'Document ID' = '^\*\*Document ID\*\*:'
        'Version' = '^\*\*Version\*\*:'
        'Last Updated' = '^\*\*Last Updated\*\*:'
        'Relates to' = '^\*\*Relates to\*\*:'
        'Satisfies' = '^\*\*Satisfies\*\*:'
    }

    foreach ($label in $metadataPatterns.Keys) {
        $pattern = $metadataPatterns[$label]
        if ($Content -match "$pattern(.+?)$") {
            $line = $Matches[0]
            $value = $Matches[1].Trim()

            # Standardize format
            $standardLine = "**$label**: $value"
            if ($line -ne $standardLine) {
                $Content = $Content -replace [regex]::Escape($line), $standardLine
                Write-Info "Standardized metadata format in $fileName`: $label"
            }
        }
    }

    if ($Content -ne $originalContent) {
        Schedule-Change $FilePath "Fixed metadata format" $originalContent $Content
        return $Content
    }

    return $originalContent
}

function Apply-Changes {
    if ($DryRun) {
        Write-Info "`nDry run completed. $($ChangesScheduled.Count) changes would be applied."
        return
    }

    Write-Info "`nApplying $($ChangesScheduled.Count) changes..."

    foreach ($change in $ChangesScheduled) {
        try {
            Set-Content -Path $change.FilePath -Value $change.NewContent -NoNewline
            Write-Success "Applied: $($change.Description) to $(Split-Path $change.FilePath -Leaf)"
        }
        catch {
            Write-Error "Failed to apply change to $($change.FilePath): $($_.Exception.Message)"
        }
    }

    Write-Success "All changes applied successfully!"
}

function Main {
    Write-Info "Starting cross-reference fixing..."

    if ($DryRun) {
        Write-Warning "DRY RUN MODE - No changes will be made"
    }

    if (-not (Test-Path $DocsRoot)) {
        Write-Error "Documentation directory not found: $DocsRoot"
        exit 1
    }

    # Build document index
    Write-Info "Building document index..."
    $documentIndex = Get-DocumentIndex
    Write-Info "Found $($documentIndex.Count) documents with IDs"

    # Process all markdown files
    $allDocs = Get-ChildItem -Path $DocsRoot -Recurse -Filter "*.md"

    foreach ($doc in $allDocs) {
        Write-Info "Processing $($doc.Name)..."

        $content = Get-Content $doc.FullName -Raw

        # Fix cross-references
        $content = Fix-CrossReferences $doc.FullName $documentIndex

        # Fix metadata
        $content = Fix-Metadata $doc.FullName $content
    }

    # Apply all scheduled changes
    Apply-Changes

    Write-Info "`nCross-reference fixing completed!"
}

# Run main function
Main