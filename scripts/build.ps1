#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Build BotGames packages and artifacts
.DESCRIPTION
    Builds SDK package, validates all services, and creates distribution artifacts
.PARAMETER SkipTests
    Skip running tests during build
.PARAMETER SkipLint
    Skip linting checks
.PARAMETER Distribution
    Create distribution packages
.PARAMETER Clean
    Clean build artifacts before building
.EXAMPLE
    pwsh scripts/build.ps1
.EXAMPLE
    pwsh scripts/build.ps1 -Distribution -Clean
#>

param(
    [switch]$SkipTests,
    [switch]$SkipLint,
    [switch]$Distribution,
    [switch]$Clean
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Colors for output
$Green = "`e[32m"
$Yellow = "`e[33m"
$Red = "`e[31m"
$Cyan = "`e[36m"
$Blue = "`e[34m"
$Reset = "`e[0m"

function Write-ColorOutput {
    param($Message, $Color = $Reset)
    Write-Host "${Color}${Message}${Reset}"
}

function Test-Command {
    param($Command)
    try {
        Get-Command $Command -ErrorAction Stop | Out-Null
        return $true
    } catch {
        return $false
    }
}

function Invoke-BuildStep {
    param($Name, $ScriptBlock, $CanFail = $false)

    Write-ColorOutput "`n🔨 $Name..." $Blue
    try {
        & $ScriptBlock
        if ($LASTEXITCODE -ne 0 -and -not $CanFail) {
            throw "Build step failed with exit code $LASTEXITCODE"
        }
        Write-ColorOutput "✓ $Name completed successfully" $Green
        return $true
    } catch {
        Write-ColorOutput "❌ $Name failed: $_" $Red
        if (-not $CanFail) {
            throw
        }
        return $false
    }
}

Write-ColorOutput "🏗️  Building BotGames..." $Cyan

# Check prerequisites
$requiredTools = @("python", "uv")
foreach ($tool in $requiredTools) {
    if (-not (Test-Command $tool)) {
        Write-ColorOutput "❌ $tool not found. Run 'make setup' first." $Red
        exit 1
    }
}

$buildFailed = $false

# Clean build artifacts
if ($Clean) {
    Invoke-BuildStep "Cleaning build artifacts" {
        # Remove Python cache
        Get-ChildItem -Recurse -Include "__pycache__","*.pyc",".pytest_cache",".mypy_cache",".ruff_cache" -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force

        # Remove build directories
        @("build", "dist", "*.egg-info", "sdk/build", "sdk/dist", "sdk/*.egg-info") | ForEach-Object {
            Get-ChildItem -Path $_ -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force
        }

        Write-ColorOutput "Clean completed" $Green
    } $true
}

# Validate contracts and schemas
Invoke-BuildStep "Validating contracts" {
    & pwsh -NoProfile -File "./scripts/validate-contracts.ps1"
} | Out-Null

# Generate SDK
Invoke-BuildStep "Generating SDK" {
    & pwsh -NoProfile -File "./scripts/generate-sdk.ps1"
} | Out-Null

# Linting and formatting
if (-not $SkipLint) {
    try {
        Invoke-BuildStep "Running linting checks" {
            & pwsh -NoProfile -File "./scripts/lint.ps1" -Check
        } | Out-Null
    } catch {
        $buildFailed = $true
        Write-ColorOutput "⚠️  Linting failed - continuing build" $Yellow
    }
}

# Run tests
if (-not $SkipTests) {
    try {
        Invoke-BuildStep "Running tests" {
            & pwsh -NoProfile -File "./scripts/test.ps1" -Type unit
        } | Out-Null
    } catch {
        $buildFailed = $true
        Write-ColorOutput "⚠️  Tests failed - continuing build" $Yellow
    }
}

# Build SDK package
Invoke-BuildStep "Building SDK package" {
    Push-Location "sdk"
    try {
        # Install build dependencies
        python -m pip install build twine

        # Build the package
        python -m build

        Write-ColorOutput "SDK package built successfully" $Green
    } finally {
        Pop-Location
    }
} | Out-Null

# Validate service imports
Invoke-BuildStep "Validating service imports" {
    $services = @("scheduler", "runbook_api", "browser_runner", "controlpanel")

    foreach ($service in $services) {
        $servicePath = "src/$service"
        if (Test-Path "$servicePath/main.py") {
            Write-ColorOutput "  Checking $service imports..." $Yellow
            try {
                # Check if main.py can be imported without errors
                python -c "
import sys
sys.path.insert(0, '.')
try:
    import src.$($service.Replace('-', '_')).main
    print('✓ $service imports successfully')
except ImportError as e:
    print('⚠ $service has import issues:', e)
except Exception as e:
    print('⚠ $service has other issues:', e)
"
            } catch {
                Write-ColorOutput "    ⚠️  $service validation skipped: $_" $Yellow
            }
        } else {
            Write-ColorOutput "    ⚠️  $service not implemented yet" $Yellow
        }
    }
} $true

# Create distribution artifacts
if ($Distribution) {
    Invoke-BuildStep "Creating distribution artifacts" {
        $distDir = "dist"
        if (-not (Test-Path $distDir)) {
            New-Item -ItemType Directory -Path $distDir -Force | Out-Null
        }

        # Copy SDK distribution
        if (Test-Path "sdk/dist") {
            Copy-Item "sdk/dist/*" "$distDir/" -Force
            Write-ColorOutput "✓ SDK distribution copied" $Green
        }

        # Create service archives (placeholder for future packaging)
        $services = @("scheduler", "runbook_api", "browser_runner", "controlpanel")
        foreach ($service in $services) {
            if (Test-Path "src/$service") {
                # Create a simple archive for each service
                $archiveName = "$distDir/$service-$(Get-Date -Format 'yyyyMMdd-HHmmss').zip"
                Compress-Archive -Path "src/$service" -DestinationPath $archiveName -Force
                Write-ColorOutput "✓ Created $service archive" $Green
            }
        }

        # Create deployment manifest
        $manifest = @{
            version = "1.0.0"
            build_time = Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"
            services = @()
            sdk_version = "1.0.0"
        }

        foreach ($service in $services) {
            if (Test-Path "src/$service") {
                $manifest.services += @{
                    name = $service
                    path = "src/$service"
                    port = switch ($service) {
                        "scheduler" { 8001 }
                        "runbook_api" { 8002 }
                        "browser_runner" { 8003 }
                        "controlpanel" { 8000 }
                        default { 8080 }
                    }
                }
            }
        }

        $manifest | ConvertTo-Json -Depth 10 | Out-File -FilePath "$distDir/manifest.json" -Encoding utf8
        Write-ColorOutput "✓ Created deployment manifest" $Green

    } $true
}

# Build summary
Write-ColorOutput "`n" + "="*60 $Cyan
if ($buildFailed) {
    Write-ColorOutput "⚠️  Build completed with warnings" $Yellow
    Write-ColorOutput "Some non-critical steps failed but build artifacts were created." $Yellow
} else {
    Write-ColorOutput "✅ Build completed successfully!" $Green
}

Write-ColorOutput "`nBuild artifacts:" $Blue
if (Test-Path "sdk/dist") {
    $sdkArtifacts = Get-ChildItem "sdk/dist"
    Write-ColorOutput "  SDK packages:" $Yellow
    foreach ($artifact in $sdkArtifacts) {
        Write-ColorOutput "    • $($artifact.Name)" $Green
    }
}

if ($Distribution -and (Test-Path "dist")) {
    $distArtifacts = Get-ChildItem "dist"
    Write-ColorOutput "  Distribution artifacts:" $Yellow
    foreach ($artifact in $distArtifacts) {
        Write-ColorOutput "    • $($artifact.Name)" $Green
    }
}

Write-ColorOutput "`nNext steps:" $Cyan
Write-ColorOutput "  • Review build artifacts in sdk/dist/ and dist/" $Yellow
Write-ColorOutput "  • Run 'make run-all' to test services" $Yellow
Write-ColorOutput "  • Deploy using artifacts in dist/" $Yellow

if ($buildFailed) {
    Write-ColorOutput "`n⚠️  Note: Address warnings for production builds" $Yellow
    exit 1
}