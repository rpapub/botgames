# Makefile - Cross-platform wrapper for PowerShell Core scripts
# Requires PowerShell Core (pwsh) to be installed and in PATH

.PHONY: help setup sdk validate lint test build run-scheduler run-runbook run-runner run-panel clean validate-docs fix-docs check-templates

# Default target
help:
	@pwsh -NoProfile -Command "Write-Host 'BotGames Development Commands' -ForegroundColor Cyan; Write-Host ''; Write-Host 'Setup:'; Write-Host '  make setup          - Setup development environment'; Write-Host '  make sdk            - Generate SDK from schemas'; Write-Host ''; Write-Host 'Development:'; Write-Host '  make validate       - Validate contracts and schemas'; Write-Host '  make lint           - Run linting and formatting'; Write-Host '  make test           - Run all tests'; Write-Host '  make test-unit      - Run unit tests only'; Write-Host '  make test-integration - Run integration tests'; Write-Host '  make test-acceptance - Run acceptance tests'; Write-Host ''; Write-Host 'Documentation:'; Write-Host '  make validate-docs  - Validate documentation structure'; Write-Host '  make fix-docs       - Fix cross-references and timestamps'; Write-Host '  make check-templates - Check template compliance'; Write-Host ''; Write-Host 'Services:'; Write-Host '  make run-scheduler  - Run Scheduler service'; Write-Host '  make run-runbook    - Run Runbook API service'; Write-Host '  make run-runner     - Run Browser Runner service'; Write-Host '  make run-panel      - Run Control Panel UI'; Write-Host '  make run-all        - Run all services'; Write-Host ''; Write-Host 'Utilities:'; Write-Host '  make build          - Build all packages'; Write-Host '  make clean          - Clean cache and temp files'; Write-Host '  make help           - Show this help'; Write-Host ''"

# Environment setup
setup:
	@pwsh -NoProfile -File ./scripts/setup.ps1

# SDK generation
sdk:
	@pwsh -NoProfile -File ./scripts/generate-sdk.ps1

# Contract validation
validate:
	@pwsh -NoProfile -File ./scripts/validate-contracts.ps1

# Linting and formatting
lint:
	@pwsh -NoProfile -File ./scripts/lint.ps1

lint-fix:
	@pwsh -NoProfile -File ./scripts/lint.ps1 -Fix

# Testing
test:
	@pwsh -NoProfile -File ./scripts/test.ps1

test-unit:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Type unit

test-integration:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Type integration

test-acceptance:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Type acceptance

test-contract:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Type contract

test-coverage:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Coverage

# Build
build:
	@pwsh -NoProfile -File ./scripts/build.ps1

# Service runners
run-scheduler:
	@pwsh -NoProfile -File ./scripts/run-service.ps1 -Service scheduler

run-runbook:
	@pwsh -NoProfile -File ./scripts/run-service.ps1 -Service runbook_api

run-runner:
	@pwsh -NoProfile -File ./scripts/run-service.ps1 -Service browser_runner

run-panel:
	@pwsh -NoProfile -File ./scripts/run-service.ps1 -Service controlpanel

# Run all services (development mode)
run-all:
	@pwsh -NoProfile -Command "Write-Host 'Starting all services...' -ForegroundColor Green; Start-Process pwsh -ArgumentList '-NoProfile','-File','./scripts/run-service.ps1','-Service','scheduler','-Port','8001'; Start-Sleep 2; Start-Process pwsh -ArgumentList '-NoProfile','-File','./scripts/run-service.ps1','-Service','runbook_api','-Port','8002'; Start-Sleep 2; Start-Process pwsh -ArgumentList '-NoProfile','-File','./scripts/run-service.ps1','-Service','browser_runner','-Port','8003'; Start-Sleep 2; Start-Process pwsh -ArgumentList '-NoProfile','-File','./scripts/run-service.ps1','-Service','controlpanel','-Port','8000'; Write-Host 'All services starting... Check individual windows for status.' -ForegroundColor Green"

# Service management
stop-all:
	@pwsh -NoProfile -Command "Get-Process -Name 'uvicorn' -ErrorAction SilentlyContinue | Stop-Process -Force; Write-Host 'Stopped all uvicorn processes' -ForegroundColor Yellow"

# Utilities
clean:
	@pwsh -NoProfile -Command "Write-Host 'Cleaning cache and temporary files...' -ForegroundColor Yellow; Get-ChildItem -Recurse -Include '__pycache__','*.pyc','.pytest_cache','.mypy_cache','.ruff_cache','dist','build','*.egg-info' | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; Write-Host 'Clean completed' -ForegroundColor Green"

# Development workflow shortcuts
dev-setup: setup sdk
	@pwsh -NoProfile -Command "Write-Host 'Development environment ready!' -ForegroundColor Green"

dev-check: validate lint test-unit
	@pwsh -NoProfile -Command "Write-Host 'Development checks passed!' -ForegroundColor Green"

dev-full: validate lint test build
	@pwsh -NoProfile -Command "Write-Host 'Full development cycle completed!' -ForegroundColor Green"

# CI/CD targets
ci-test: validate lint test-unit test-integration test-contract
	@pwsh -NoProfile -Command "Write-Host 'CI test pipeline completed!' -ForegroundColor Green"

ci-build: ci-test build
	@pwsh -NoProfile -Command "Write-Host 'CI build pipeline completed!' -ForegroundColor Green"

# Service-specific operations
scheduler-test:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Service scheduler

runbook-test:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Service runbook_api

runner-test:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Service browser_runner

panel-test:
	@pwsh -NoProfile -File ./scripts/test.ps1 -Service controlpanel

# Database/migration helpers (for future use)
db-reset:
	@pwsh -NoProfile -Command "Write-Host 'Database reset not implemented yet' -ForegroundColor Yellow"

migrate:
	@pwsh -NoProfile -Command "Write-Host 'Migrations not implemented yet' -ForegroundColor Yellow"

# Documentation validation
validate-docs:
	@pwsh -NoProfile -File ./scripts/validate-docs.ps1

validate-docs-verbose:
	@pwsh -NoProfile -File ./scripts/validate-docs.ps1 -Verbose

fix-docs:
	@pwsh -NoProfile -File ./scripts/fix-cross-references.ps1

fix-docs-dry:
	@pwsh -NoProfile -File ./scripts/fix-cross-references.ps1 -DryRun

fix-docs-timestamps:
	@pwsh -NoProfile -File ./scripts/fix-cross-references.ps1 -UpdateTimestamps

check-templates:
	@pwsh -NoProfile -File ./scripts/check-templates.ps1

check-templates-strict:
	@pwsh -NoProfile -File ./scripts/check-templates.ps1 -Strict

check-templates-fix:
	@pwsh -NoProfile -File ./scripts/check-templates.ps1 -Fix

# Documentation workflow
docs-validate: validate-docs check-templates
	@pwsh -NoProfile -Command "Write-Host 'Documentation validation completed!' -ForegroundColor Green"

docs-fix: fix-docs check-templates-fix
	@pwsh -NoProfile -Command "Write-Host 'Documentation fixes applied!' -ForegroundColor Green"

# Documentation generation
docs:
	@pwsh -NoProfile -Command "Write-Host 'Documentation generation not implemented yet' -ForegroundColor Yellow"

# Show environment info
info:
	@pwsh -NoProfile -Command "Write-Host 'Environment Information:' -ForegroundColor Cyan; Write-Host 'PowerShell Version:' -NoNewline; $$PSVersionTable.PSVersion; Write-Host 'Python Version:' -NoNewline; python --version 2>$$null; Write-Host 'UV Version:' -NoNewline; uv --version 2>$$null; Write-Host 'Working Directory:' (Get-Location).Path"