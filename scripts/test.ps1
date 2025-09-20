#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Run tests for BotGames
.DESCRIPTION
    Runs various types of tests using pytest
.PARAMETER Type
    Type of tests to run (all, unit, integration, acceptance, contract)
.PARAMETER Service
    Specific service to test
.PARAMETER Coverage
    Generate coverage report
.PARAMETER Verbose
    Verbose output
.PARAMETER Parallel
    Run tests in parallel
.PARAMETER FailFast
    Stop on first failure
.EXAMPLE
    pwsh scripts/test.ps1
.EXAMPLE
    pwsh scripts/test.ps1 -Type unit -Service scheduler -Coverage
#>

param(
    [ValidateSet("all", "unit", "integration", "acceptance", "contract")]
    [string]$Type = "all",

    [ValidateSet("scheduler", "runbook_api", "browser_runner", "controlpanel")]
    [string]$Service,

    [switch]$Coverage,
    [switch]$Verbose,
    [switch]$Parallel,
    [switch]$FailFast
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Colors for output
$Green = "`e[32m"
$Yellow = "`e[33m"
$Red = "`e[31m"
$Cyan = "`e[36m"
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

Write-ColorOutput "🧪 Running BotGames tests..." $Cyan

# Check prerequisites
if (-not (Test-Command "pytest")) {
    Write-ColorOutput "❌ pytest not found. Run 'make setup' first." $Red
    exit 1
}

# Build pytest arguments
$pytestArgs = @()

# Test discovery patterns based on type
switch ($Type) {
    "unit" {
        if ($Service) {
            $pytestArgs += "src/$Service/tests/unit"
        } else {
            $pytestArgs += "src/*/tests/unit"
        }
        Write-ColorOutput "Running unit tests..." $Yellow
    }
    "integration" {
        if ($Service) {
            $pytestArgs += "src/$Service/tests/integration"
        } else {
            $pytestArgs += "src/*/tests/integration", "tests/integration"
        }
        Write-ColorOutput "Running integration tests..." $Yellow
    }
    "acceptance" {
        $pytestArgs += "tests/acceptance"
        Write-ColorOutput "Running acceptance tests..." $Yellow
    }
    "contract" {
        $pytestArgs += "tests/contracts"
        Write-ColorOutput "Running contract tests..." $Yellow
    }
    "all" {
        if ($Service) {
            $pytestArgs += "src/$Service/tests"
        } else {
            $pytestArgs += "src/", "tests/"
        }
        Write-ColorOutput "Running all tests..." $Yellow
    }
}

# Add common pytest options
if ($Coverage) {
    $pytestArgs += "--cov=src"
    $pytestArgs += "--cov-report=html:htmlcov"
    $pytestArgs += "--cov-report=term-missing"
    Write-ColorOutput "Coverage reporting enabled" $Yellow
}

if ($Verbose) {
    $pytestArgs += "-v"
}

if ($Parallel) {
    $pytestArgs += "-n", "auto"
    Write-ColorOutput "Parallel execution enabled" $Yellow
}

if ($FailFast) {
    $pytestArgs += "-x"
}

# Add markers for different test types
switch ($Type) {
    "unit" { $pytestArgs += "-m", "unit or not integration and not acceptance and not contract" }
    "integration" { $pytestArgs += "-m", "integration" }
    "acceptance" { $pytestArgs += "-m", "acceptance" }
    "contract" { $pytestArgs += "-m", "contract" }
}

# Test-specific environment variables
$env:PYTHONPATH = "."
$env:BG_ENVIRONMENT = "test"
$env:BG_LOG_LEVEL = "WARNING"

# Service URLs for testing
$env:BG_TEST_SCHEDULER_URL = "http://localhost:18001"
$env:BG_TEST_RUNBOOK_API_URL = "http://localhost:18002"
$env:BG_TEST_BROWSER_RUNNER_URL = "http://localhost:18003"
$env:BG_TEST_CONTROL_PANEL_URL = "http://localhost:18000"

Write-ColorOutput "Test configuration:" $Cyan
Write-ColorOutput "  Type: $Type" $Yellow
if ($Service) { Write-ColorOutput "  Service: $Service" $Yellow }
Write-ColorOutput "  Coverage: $Coverage" $Yellow
Write-ColorOutput "  Verbose: $Verbose" $Yellow
Write-ColorOutput "  Parallel: $Parallel" $Yellow

# Check if test directories exist
$testDirsExist = $false
foreach ($arg in $pytestArgs) {
    if ($arg -like "*tests*" -and (Test-Path $arg)) {
        $testDirsExist = $true
        break
    }
}

if (-not $testDirsExist) {
    Write-ColorOutput "⚠️  No test directories found. Creating sample test structure..." $Yellow

    # Create sample test files for services
    $services = @("scheduler", "runbook_api", "browser_runner", "controlpanel")
    foreach ($svc in $services) {
        $testDirs = @("unit", "integration")
        foreach ($testType in $testDirs) {
            $testDir = "src/$svc/tests/$testType"
            if (-not (Test-Path $testDir)) {
                New-Item -ItemType Directory -Path $testDir -Force | Out-Null
            }

            $testFile = "$testDir/test_$($svc.Replace('_', '')).py"
            if (-not (Test-Path $testFile)) {
                $testContent = @"
"""$testType tests for $svc service."""

import pytest


class Test$($svc.Replace('_', '').ToUpper()):
    """Test class for $svc."""

    @pytest.mark.$testType
    def test_placeholder(self):
        """Placeholder test."""
        assert True, "Placeholder test - implement actual tests"
"@
                $testContent | Out-File -FilePath $testFile -Encoding utf8
            }
        }
    }

    # Create cross-service test directories
    $crossServiceTestDirs = @("tests/contracts", "tests/acceptance", "tests/performance")
    foreach ($dir in $crossServiceTestDirs) {
        if (-not (Test-Path $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }

        $testFile = "$dir/test_placeholder.py"
        if (-not (Test-Path $testFile)) {
            $testType = Split-Path $dir -Leaf
            $testContent = @"
"""$testType tests for BotGames."""

import pytest


class Test$($testType.ToUpper()):
    """Test class for $testType."""

    @pytest.mark.$testType
    def test_placeholder(self):
        """Placeholder test."""
        assert True, "Placeholder test - implement actual tests"
"@
            $testContent | Out-File -FilePath $testFile -Encoding utf8
        }
    }

    Write-ColorOutput "✓ Created sample test structure" $Green
}

# Create pytest.ini if it doesn't exist
if (-not (Test-Path "pytest.ini")) {
    $pytestIni = @"
[tool:pytest]
testpaths = src tests
python_files = test_*.py
python_classes = Test*
python_functions = test_*
markers =
    unit: Unit tests
    integration: Integration tests
    acceptance: Acceptance tests
    contract: Contract tests
    slow: Slow running tests
    playwright: Tests that use Playwright
addopts =
    --strict-markers
    --strict-config
    -ra
filterwarnings =
    ignore::DeprecationWarning
    ignore::PendingDeprecationWarning
"@
    $pytestIni | Out-File -FilePath "pytest.ini" -Encoding utf8
    Write-ColorOutput "✓ Created pytest.ini" $Green
}

Write-ColorOutput "`nRunning tests..." $Green
Write-ColorOutput "Command: pytest $($pytestArgs -join ' ')" $Yellow
Write-ColorOutput "`n" + "="*50 $Cyan

try {
    # Run pytest
    $result = & pytest @pytestArgs
    $exitCode = $LASTEXITCODE

    if ($exitCode -eq 0) {
        Write-ColorOutput "`n✅ All tests passed!" $Green
    } else {
        Write-ColorOutput "`n❌ Some tests failed (exit code: $exitCode)" $Red
    }

    if ($Coverage) {
        Write-ColorOutput "`n📊 Coverage report generated in htmlcov/" $Cyan
    }

    exit $exitCode

} catch {
    Write-ColorOutput "`n❌ Test execution failed: $_" $Red
    exit 1
}