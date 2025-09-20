#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Run a specific BotGames service
.DESCRIPTION
    Starts a service with uvicorn and appropriate configuration
.PARAMETER Service
    Service to run (scheduler, runbook_api, browser_runner, controlpanel)
.PARAMETER Port
    Port to run the service on (defaults per service)
.PARAMETER Host
    Host to bind to (default: 127.0.0.1)
.PARAMETER Reload
    Enable auto-reload for development
.PARAMETER Environment
    Environment to run in (dev, prod)
.EXAMPLE
    pwsh scripts/run-service.ps1 -Service scheduler
.EXAMPLE
    pwsh scripts/run-service.ps1 -Service runbook_api -Port 8080 -Reload
#>

param(
    [Parameter(Mandatory)]
    [ValidateSet("scheduler", "runbook_api", "browser_runner", "controlpanel")]
    [string]$Service,

    [int]$Port,
    [string]$Host = "127.0.0.1",
    [switch]$Reload,
    [ValidateSet("dev", "prod")]
    [string]$Environment = "dev"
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

# Service configuration
$serviceConfig = @{
    "scheduler" = @{
        "module" = "src.scheduler.main:app"
        "default_port" = 8001
        "env_prefix" = "BG_SCHED_"
        "description" = "Scheduler Service"
    }
    "runbook_api" = @{
        "module" = "src.runbook_api.main:app"
        "default_port" = 8002
        "env_prefix" = "BG_RBAPI_"
        "description" = "Runbook API Service"
    }
    "browser_runner" = @{
        "module" = "src.browser_runner.main:app"
        "default_port" = 8003
        "env_prefix" = "BG_RUNNER_"
        "description" = "Browser Runner Service"
    }
    "controlpanel" = @{
        "module" = "src.controlpanel.main:app"
        "default_port" = 8000
        "env_prefix" = "BG_PANEL_"
        "description" = "Control Panel UI"
    }
}

$config = $serviceConfig[$Service]
$servicePort = if ($Port) { $Port } else { $config.default_port }

Write-ColorOutput "🚀 Starting $($config.description)..." $Cyan
Write-ColorOutput "   Service: $Service" $Yellow
Write-ColorOutput "   Module: $($config.module)" $Yellow
Write-ColorOutput "   Host: $Host" $Yellow
Write-ColorOutput "   Port: $servicePort" $Yellow
Write-ColorOutput "   Environment: $Environment" $Yellow

# Check prerequisites
if (-not (Test-Command "uvicorn")) {
    Write-ColorOutput "❌ uvicorn not found. Run 'make setup' first." $Red
    exit 1
}

# Check if service module exists
$servicePath = "src/$Service"
if (-not (Test-Path $servicePath)) {
    Write-ColorOutput "❌ Service directory not found: $servicePath" $Red
    Write-ColorOutput "   Run scaffolding commands first." $Yellow
    exit 1
}

$mainFile = "$servicePath/main.py"
if (-not (Test-Path $mainFile)) {
    Write-ColorOutput "❌ Service main file not found: $mainFile" $Red
    Write-ColorOutput "   Service needs to be implemented." $Yellow
    exit 1
}

# Set environment variables
$env:PYTHONPATH = "."
$env:BG_ENVIRONMENT = $Environment

# Service-specific environment variables
switch ($Service) {
    "scheduler" {
        $env:BG_SCHED_HOST = $Host
        $env:BG_SCHED_PORT = $servicePort
        $env:BG_SCHED_TICK_MS = 1000
        $env:BG_SCHED_LOG_LEVEL = if ($Environment -eq "dev") { "DEBUG" } else { "INFO" }
    }
    "runbook_api" {
        $env:BG_RBAPI_HOST = $Host
        $env:BG_RBAPI_PORT = $servicePort
        $env:BG_RBAPI_SCHEDULER_URL = "http://127.0.0.1:8001"
        $env:BG_RBAPI_LOG_LEVEL = if ($Environment -eq "dev") { "DEBUG" } else { "INFO" }
    }
    "browser_runner" {
        $env:BG_RUNNER_HOST = $Host
        $env:BG_RUNNER_PORT = $servicePort
        $env:BG_RUNNER_RUNBOOK_API_URL = "http://127.0.0.1:8002"
        $env:BG_RUNNER_HEADLESS = if ($Environment -eq "dev") { "false" } else { "true" }
        $env:BG_RUNNER_LOG_LEVEL = if ($Environment -eq "dev") { "DEBUG" } else { "INFO" }
    }
    "controlpanel" {
        $env:BG_PANEL_HOST = $Host
        $env:BG_PANEL_PORT = $servicePort
        $env:BG_PANEL_RUNBOOK_API_URL = "http://127.0.0.1:8002"
        $env:BG_PANEL_SCHEDULER_URL = "http://127.0.0.1:8001"
        $env:BG_PANEL_LOG_LEVEL = if ($Environment -eq "dev") { "DEBUG" } else { "INFO" }
    }
}

# Build uvicorn command
$uvicornArgs = @(
    $config.module,
    "--host", $Host,
    "--port", $servicePort
)

if ($Reload -or $Environment -eq "dev") {
    $uvicornArgs += "--reload"
}

if ($Environment -eq "dev") {
    $uvicornArgs += "--log-level", "debug"
} else {
    $uvicornArgs += "--log-level", "info"
}

Write-ColorOutput "`nStarting service..." $Green
Write-ColorOutput "Command: uvicorn $($uvicornArgs -join ' ')" $Yellow
Write-ColorOutput "Press Ctrl+C to stop" $Yellow
Write-ColorOutput "`n" + "="*50 $Cyan

try {
    # Start the service
    & uvicorn @uvicornArgs
} catch {
    Write-ColorOutput "`n❌ Service failed to start: $_" $Red
    exit 1
} finally {
    Write-ColorOutput "`n🛑 Service stopped" $Yellow
}