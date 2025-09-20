#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Run linting and formatting for BotGames
.DESCRIPTION
    Runs ruff for linting, mypy for type checking, and optionally fixes issues
.PARAMETER Fix
    Automatically fix linting issues where possible
.PARAMETER Check
    Only check, don't fix (default)
.PARAMETER Service
    Specific service to lint
.PARAMETER SkipTypeCheck
    Skip mypy type checking
.EXAMPLE
    pwsh scripts/lint.ps1
.EXAMPLE
    pwsh scripts/lint.ps1 -Fix -Service scheduler
#>

param(
    [switch]$Fix,
    [switch]$Check,
    [ValidateSet("scheduler", "runbook_api", "browser_runner", "controlpanel", "sdk")]
    [string]$Service,
    [switch]$SkipTypeCheck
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

function Run-Command {
    param($Command, $Args, $Description, $CanFail = $false)

    Write-ColorOutput "  $Description..." $Yellow
    try {
        if ($Args) {
            & $Command @Args
        } else {
            & $Command
        }

        $exitCode = $LASTEXITCODE
        if ($exitCode -eq 0) {
            Write-ColorOutput "  ✓ $Description completed" $Green
            return $true
        } else {
            Write-ColorOutput "  ❌ $Description failed (exit code: $exitCode)" $Red
            if (-not $CanFail) {
                return $false
            }
        }
    } catch {
        Write-ColorOutput "  ❌ $Description failed: $_" $Red
        if (-not $CanFail) {
            return $false
        }
    }
    return $true
}

Write-ColorOutput "🔍 Running linting and code quality checks..." $Cyan

# Check prerequisites
$tools = @("ruff")
if (-not $SkipTypeCheck) {
    $tools += "mypy"
}

foreach ($tool in $tools) {
    if (-not (Test-Command $tool)) {
        Write-ColorOutput "❌ $tool not found. Run 'make setup' first." $Red
        exit 1
    }
}

# Determine target paths
$targetPaths = @()
if ($Service) {
    switch ($Service) {
        "sdk" { $targetPaths += "sdk/src/botgames_sdk" }
        default { $targetPaths += "src/$Service" }
    }
} else {
    $targetPaths += "src/", "sdk/src/", "tests/"
}

Write-ColorOutput "Target paths: $($targetPaths -join ', ')" $Blue

# Set mode
$mode = if ($Fix) { "fix" } else { "check" }
Write-ColorOutput "Mode: $mode" $Blue

$allPassed = $true

# Run ruff linting
Write-ColorOutput "`n🦀 Running ruff..." $Cyan

if ($Fix) {
    # Format with ruff
    $ruffFormatArgs = @("format") + $targetPaths
    if (-not (Run-Command "ruff" $ruffFormatArgs "Formatting with ruff")) {
        $allPassed = $false
    }

    # Fix linting issues
    $ruffFixArgs = @("check", "--fix") + $targetPaths
    if (-not (Run-Command "ruff" $ruffFixArgs "Fixing linting issues with ruff" $true)) {
        $allPassed = $false
    }
} else {
    # Check formatting
    $ruffFormatArgs = @("format", "--check") + $targetPaths
    if (-not (Run-Command "ruff" $ruffFormatArgs "Checking format with ruff" $true)) {
        $allPassed = $false
    }

    # Check linting
    $ruffCheckArgs = @("check") + $targetPaths
    if (-not (Run-Command "ruff" $ruffCheckArgs "Checking linting with ruff" $true)) {
        $allPassed = $false
    }
}

# Run mypy type checking
if (-not $SkipTypeCheck) {
    Write-ColorOutput "`n🐍 Running mypy type checking..." $Cyan

    foreach ($path in $targetPaths) {
        if (Test-Path $path) {
            $mypyArgs = @("--strict", "--show-error-codes", $path)
            if (-not (Run-Command "mypy" $mypyArgs "Type checking $path with mypy" $true)) {
                $allPassed = $false
            }
        }
    }
}

# Create or update tool configuration files
Write-ColorOutput "`n⚙️  Checking configuration files..." $Cyan

# Create ruff configuration in pyproject.toml section if it doesn't exist
if (-not (Test-Path "pyproject.toml")) {
    Write-ColorOutput "  Creating pyproject.toml with tool configurations..." $Yellow

    $pyprojectContent = @"
[build-system]
requires = ["setuptools>=64", "setuptools-scm>=8"]
build-backend = "setuptools.build_meta"

[project]
name = "botgames"
version = "0.1.0"
description = "BotGames - Automated gameplay orchestration system"
readme = "README.md"
requires-python = ">=3.12"
dependencies = [
    "fastapi>=0.104.0",
    "uvicorn[standard]>=0.24.0",
    "httpx>=0.25.0",
    "pydantic>=2.5.0",
    "pydantic-settings>=2.1.0",
    "playwright>=1.40.0",
]

[project.optional-dependencies]
dev = [
    "pytest>=7.4.0",
    "pytest-asyncio>=0.21.0",
    "pytest-cov>=4.1.0",
    "pytest-xdist>=3.3.0",
    "pytest-playwright>=0.4.0",
]
lint = [
    "ruff>=0.1.0",
    "mypy>=1.7.0",
    "pre-commit>=3.5.0",
]
test = [
    "schemathesis>=3.19.0",
    "httpx>=0.25.0",
    "pytest-mock>=3.12.0",
]

[tool.ruff]
target-version = "py312"
line-length = 100
select = [
    "E",  # pycodestyle errors
    "W",  # pycodestyle warnings
    "F",  # pyflakes
    "I",  # isort
    "B",  # flake8-bugbear
    "C4", # flake8-comprehensions
    "UP", # pyupgrade
    "ARG", # flake8-unused-arguments
    "SIM", # flake8-simplify
    "Q",  # flake8-quotes
]
ignore = [
    "E501",  # line too long (handled by formatter)
    "B008",  # do not perform function calls in argument defaults
    "ARG001", # unused function argument
]

[tool.ruff.format]
quote-style = "double"
indent-style = "space"
skip-magic-trailing-comma = false
line-ending = "auto"

[tool.ruff.isort]
known-first-party = ["botgames_sdk"]

[tool.mypy]
python_version = "3.12"
strict = true
warn_return_any = true
warn_unused_configs = true
disallow_untyped_defs = true
disallow_incomplete_defs = true
check_untyped_defs = true
disallow_untyped_decorators = true
no_implicit_optional = true
warn_redundant_casts = true
warn_unused_ignores = true
warn_no_return = true
warn_unreachable = true
strict_equality = true

[[tool.mypy.overrides]]
module = "playwright.*"
ignore_missing_imports = true

[[tool.mypy.overrides]]
module = "tests.*"
disallow_untyped_defs = false

[tool.pytest.ini_options]
testpaths = ["src", "tests"]
python_files = "test_*.py"
python_classes = "Test*"
python_functions = "test_*"
markers = [
    "unit: Unit tests",
    "integration: Integration tests",
    "acceptance: Acceptance tests",
    "contract: Contract tests",
    "slow: Slow running tests",
    "playwright: Tests that use Playwright",
]
addopts = [
    "--strict-markers",
    "--strict-config",
    "-ra",
]
filterwarnings = [
    "ignore::DeprecationWarning",
    "ignore::PendingDeprecationWarning",
]

[tool.coverage.run]
source = ["src"]
omit = [
    "*/tests/*",
    "*/test_*.py",
    "*/__pycache__/*",
]

[tool.coverage.report]
exclude_lines = [
    "pragma: no cover",
    "def __repr__",
    "raise AssertionError",
    "raise NotImplementedError",
    "if __name__ == .__main__.:",
]
"@

    $pyprojectContent | Out-File -FilePath "pyproject.toml" -Encoding utf8
    Write-ColorOutput "  ✓ Created pyproject.toml" $Green
}

# Check for .pre-commit-config.yaml
if (-not (Test-Path ".pre-commit-config.yaml")) {
    Write-ColorOutput "  Creating .pre-commit-config.yaml..." $Yellow

    $precommitContent = @"
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v4.5.0
    hooks:
      - id: trailing-whitespace
      - id: end-of-file-fixer
      - id: check-yaml
      - id: check-added-large-files
      - id: check-toml
      - id: check-json

  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.1.6
    hooks:
      - id: ruff
        args: [--fix, --exit-non-zero-on-fix]
      - id: ruff-format

  - repo: https://github.com/pre-commit/mirrors-mypy
    rev: v1.7.1
    hooks:
      - id: mypy
        additional_dependencies: [pydantic>=2.5.0, fastapi>=0.104.0]
        args: [--strict, --show-error-codes]
"@

    $precommitContent | Out-File -FilePath ".pre-commit-config.yaml" -Encoding utf8
    Write-ColorOutput "  ✓ Created .pre-commit-config.yaml" $Green
}

# Summary
Write-ColorOutput "`n" + "="*50 $Cyan
if ($allPassed) {
    Write-ColorOutput "✅ All linting checks passed!" $Green
    if ($Fix) {
        Write-ColorOutput "Code has been automatically formatted and fixed where possible." $Green
    }
} else {
    Write-ColorOutput "❌ Some linting checks failed." $Red
    if (-not $Fix) {
        Write-ColorOutput "Run with -Fix to automatically fix issues where possible." $Yellow
    }
}

Write-ColorOutput "`nNext steps:" $Cyan
if (-not $Fix -and -not $allPassed) {
    Write-ColorOutput "  • Run 'make lint-fix' to automatically fix issues" $Yellow
}
Write-ColorOutput "  • Run 'make test' to run tests" $Yellow
Write-ColorOutput "  • Review any remaining manual fixes needed" $Yellow

if (-not $allPassed) {
    exit 1
}