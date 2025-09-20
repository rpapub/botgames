#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Setup development environment for BotGames
.DESCRIPTION
    Sets up Python virtual environment, installs dependencies, and configures pre-commit hooks
.PARAMETER SkipVenv
    Skip virtual environment creation (use existing)
.PARAMETER Dev
    Install development dependencies
.PARAMETER Force
    Force recreate virtual environment
.EXAMPLE
    pwsh scripts/setup.ps1
.EXAMPLE
    pwsh scripts/setup.ps1 -Dev -Force
#>

param(
    [switch]$SkipVenv,
    [switch]$Dev = $true,
    [switch]$Force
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

Write-ColorOutput "🚀 Setting up BotGames development environment..." $Cyan

# Check prerequisites
Write-ColorOutput "Checking prerequisites..." $Yellow

if (-not (Test-Command "python")) {
    Write-ColorOutput "❌ Python not found. Please install Python 3.12+ and add to PATH." $Red
    exit 1
}

$pythonVersion = python --version 2>&1
Write-ColorOutput "✓ Found: $pythonVersion" $Green

if (-not (Test-Command "uv")) {
    Write-ColorOutput "Installing uv..." $Yellow
    if ($IsWindows) {
        Invoke-RestMethod https://astral.sh/uv/install.ps1 | Invoke-Expression
    } else {
        curl -LsSf https://astral.sh/uv/install.sh | sh
    }

    # Refresh PATH
    $env:PATH = [System.Environment]::GetEnvironmentVariable("PATH", "User") + ";" + [System.Environment]::GetEnvironmentVariable("PATH", "Machine")
}

$uvVersion = uv --version 2>&1
Write-ColorOutput "✓ Found: $uvVersion" $Green

# Setup virtual environment
if (-not $SkipVenv) {
    if ($Force -and (Test-Path ".venv")) {
        Write-ColorOutput "Removing existing virtual environment..." $Yellow
        Remove-Item -Recurse -Force ".venv"
    }

    if (-not (Test-Path ".venv")) {
        Write-ColorOutput "Creating virtual environment..." $Yellow
        uv venv --python 3.12
        Write-ColorOutput "✓ Virtual environment created" $Green
    } else {
        Write-ColorOutput "✓ Virtual environment already exists" $Green
    }

    # Activate virtual environment
    if ($IsWindows) {
        & ".venv\Scripts\Activate.ps1"
    } else {
        & source .venv/bin/activate
    }
}

# Install base dependencies
Write-ColorOutput "Installing base dependencies..." $Yellow
if (Test-Path "pyproject.toml") {
    if ($Dev) {
        uv pip install -e ".[dev,test,lint]"
    } else {
        uv pip install -e .
    }
    Write-ColorOutput "✓ Dependencies installed" $Green
} else {
    Write-ColorOutput "⚠️  pyproject.toml not found, skipping dependency installation" $Yellow
}

# Setup pre-commit hooks
if ($Dev -and (Test-Command "pre-commit")) {
    Write-ColorOutput "Setting up pre-commit hooks..." $Yellow
    try {
        pre-commit install
        Write-ColorOutput "✓ Pre-commit hooks installed" $Green
    } catch {
        Write-ColorOutput "⚠️  Failed to install pre-commit hooks: $_" $Yellow
    }
}

# Create necessary directories
Write-ColorOutput "Creating project directories..." $Yellow
$directories = @(
    "schemas/v1/models",
    "schemas/v1/openapi",
    "sdk/src/botgames_sdk",
    "src/scheduler/tests",
    "src/runbook_api/tests",
    "src/browser_runner/tests",
    "src/controlpanel/tests",
    "tests/contracts",
    "tests/e2e",
    "tests/performance"
)

foreach ($dir in $directories) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Write-ColorOutput "✓ Created directory: $dir" $Green
    }
}

# Generate initial schemas if they don't exist
Write-ColorOutput "Setting up initial project structure..." $Yellow

# Create .gitignore if it doesn't exist
if (-not (Test-Path ".gitignore")) {
    @"
# Python
__pycache__/
*.py[cod]
*${'$'}py.class
*.so
.Python
build/
develop-eggs/
dist/
downloads/
eggs/
.eggs/
lib/
lib64/
parts/
sdist/
var/
wheels/
*.egg-info/
.installed.cfg
*.egg

# Virtual environments
.venv/
env/
venv/
ENV/

# IDE
.vscode/
.idea/
*.swp
*.swo
*~

# Testing
.pytest_cache/
.coverage
htmlcov/
.tox/

# Type checking
.mypy_cache/
.dmypy.json
dmypy.json

# Linting
.ruff_cache/

# Generated SDK
sdk/src/botgames_sdk/models/*.py
sdk/src/botgames_sdk/clients/*.py
!sdk/src/botgames_sdk/models/__init__.py
!sdk/src/botgames_sdk/clients/__init__.py

# Logs
*.log
logs/

# OS
.DS_Store
Thumbs.db

# Playwright
test-results/
playwright-report/
playwright/.cache/
"@ | Out-File -FilePath ".gitignore" -Encoding utf8
    Write-ColorOutput "✓ Created .gitignore" $Green
}

# Display next steps
Write-ColorOutput "`n🎉 Setup completed successfully!" $Green
Write-ColorOutput "`nNext steps:" $Cyan
Write-ColorOutput "1. Run 'make sdk' to generate the SDK from schemas" $Yellow
Write-ColorOutput "2. Run 'make validate' to check contracts" $Yellow
Write-ColorOutput "3. Run 'make test' to run tests" $Yellow
Write-ColorOutput "4. Run 'make run-all' to start all services" $Yellow
Write-ColorOutput "`nFor help: make help" $Cyan