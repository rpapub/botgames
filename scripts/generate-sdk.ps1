#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Generate SDK from JSON schemas and OpenAPI specifications
.DESCRIPTION
    Generates Pydantic models from JSON schemas and HTTP clients from OpenAPI specs
.PARAMETER SchemaVersion
    Schema version to generate from (default: v1)
.PARAMETER SkipValidation
    Skip schema validation before generation
.PARAMETER OutputPath
    Output path for generated SDK (default: sdk/src/botgames_sdk)
.EXAMPLE
    pwsh scripts/generate-sdk.ps1
.EXAMPLE
    pwsh scripts/generate-sdk.ps1 -SchemaVersion v1 -SkipValidation
#>

param(
    [string]$SchemaVersion = "v1",
    [switch]$SkipValidation,
    [string]$OutputPath = "sdk/src/botgames_sdk"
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

Write-ColorOutput "🔧 Generating SDK from schemas..." $Cyan

# Check prerequisites
if (-not (Test-Command "python")) {
    Write-ColorOutput "❌ Python not found. Run 'make setup' first." $Red
    exit 1
}

# Check schema directories
$schemaBase = "schemas/$SchemaVersion"
$modelsPath = "$schemaBase/models"
$openApiPath = "$schemaBase/openapi"

if (-not (Test-Path $modelsPath)) {
    Write-ColorOutput "❌ Schema models directory not found: $modelsPath" $Red
    exit 1
}

if (-not (Test-Path $openApiPath)) {
    Write-ColorOutput "❌ OpenAPI directory not found: $openApiPath" $Red
    exit 1
}

# Validate schemas first
if (-not $SkipValidation) {
    Write-ColorOutput "Validating schemas..." $Yellow

    # Validate JSON schemas
    $jsonSchemas = Get-ChildItem -Path "$modelsPath/*.json" -ErrorAction SilentlyContinue
    foreach ($schema in $jsonSchemas) {
        Write-ColorOutput "  Validating $($schema.Name)..." $Yellow
        try {
            $content = Get-Content $schema.FullName -Raw | ConvertFrom-Json
            Write-ColorOutput "  ✓ $($schema.Name) is valid" $Green
        } catch {
            Write-ColorOutput "  ❌ $($schema.Name) is invalid: $_" $Red
            exit 1
        }
    }

    # Validate OpenAPI specs
    $openApiSpecs = Get-ChildItem -Path "$openApiPath/*.yaml" -ErrorAction SilentlyContinue
    foreach ($spec in $openApiSpecs) {
        Write-ColorOutput "  Validating $($spec.Name)..." $Yellow
        # Note: Full OpenAPI validation would require additional tools
        # For now, just check YAML syntax
        try {
            if (Test-Command "python") {
                python -c "import yaml; yaml.safe_load(open('$($spec.FullName)', 'r'))"
                Write-ColorOutput "  ✓ $($spec.Name) is valid YAML" $Green
            }
        } catch {
            Write-ColorOutput "  ❌ $($spec.Name) is invalid: $_" $Red
            exit 1
        }
    }
}

# Create output directories
Write-ColorOutput "Creating output directories..." $Yellow
$outputDirs = @(
    "$OutputPath/models",
    "$OutputPath/clients",
    "$OutputPath/core"
)

foreach ($dir in $outputDirs) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Write-ColorOutput "  ✓ Created $dir" $Green
    }
}

# Generate models from JSON schemas
Write-ColorOutput "Generating Pydantic models..." $Yellow

# Create models __init__.py
$modelsInit = @"
"""Generated Pydantic models from JSON schemas.

This module contains generated code. Do not edit manually.
Generated from schemas/$SchemaVersion/models/
"""

# Generated imports will be added here by the generation script
"@

$modelsInit | Out-File -FilePath "$OutputPath/models/__init__.py" -Encoding utf8

# Generate individual model files
$jsonSchemas = Get-ChildItem -Path "$modelsPath/*.json" -ErrorAction SilentlyContinue
foreach ($schema in $jsonSchemas) {
    $modelName = $schema.BaseName
    $className = (Get-Culture).TextInfo.ToTitleCase($modelName.ToLower())

    Write-ColorOutput "  Generating $className model..." $Yellow

    # Read schema
    $schemaContent = Get-Content $schema.FullName -Raw | ConvertFrom-Json

    # Generate basic Pydantic model (simplified generation)
    $modelCode = @"
"""Generated model for $className.

Generated from: $($schema.Name)
Do not edit manually.
"""

from datetime import datetime
from typing import Any, Dict, List, Optional, Union
from pydantic import BaseModel, Field


class $className(BaseModel):
    """$className model generated from JSON schema."""

    # TODO: Implement proper datamodel-codegen integration
    # For now, this is a placeholder that needs proper schema parsing

    class Config:
        extra = "forbid"
        validate_assignment = True
"@

    $modelCode | Out-File -FilePath "$OutputPath/models/$($modelName.ToLower()).py" -Encoding utf8
    Write-ColorOutput "  ✓ Generated $className model" $Green
}

# Generate clients from OpenAPI specs
Write-ColorOutput "Generating API clients..." $Yellow

# Create clients __init__.py
$clientsInit = @"
"""Generated API clients from OpenAPI specifications.

This module contains generated code. Do not edit manually.
Generated from schemas/$SchemaVersion/openapi/
"""

# Generated imports will be added here by the generation script
"@

$clientsInit | Out-File -FilePath "$OutputPath/clients/__init__.py" -Encoding utf8

# Generate individual client files
$openApiSpecs = Get-ChildItem -Path "$openApiPath/*.yaml" -ErrorAction SilentlyContinue
foreach ($spec in $openApiSpecs) {
    $serviceName = $spec.BaseName
    $className = (Get-Culture).TextInfo.ToTitleCase($serviceName.Replace("-", "_").Replace("_", " ")).Replace(" ", "") + "Client"

    Write-ColorOutput "  Generating $className..." $Yellow

    # Generate basic HTTP client (simplified generation)
    $clientCode = @"
"""Generated client for $serviceName.

Generated from: $($spec.Name)
Do not edit manually.
"""

from typing import Any, Dict, Optional
import httpx
from pydantic import BaseModel


class $className:
    """HTTP client for $serviceName API."""

    def __init__(self, base_url: str, token: Optional[str] = None, timeout: float = 30.0):
        self.base_url = base_url.rstrip('/')
        self.timeout = timeout
        self.headers = {"Content-Type": "application/json"}
        if token:
            self.headers["X-Token"] = token

    async def __aenter__(self):
        self.client = httpx.AsyncClient(
            base_url=self.base_url,
            headers=self.headers,
            timeout=self.timeout
        )
        return self

    async def __aexit__(self, exc_type, exc_val, exc_tb):
        await self.client.aclose()

    # TODO: Implement proper OpenAPI client generation
    # For now, this is a placeholder that needs proper spec parsing
"@

    $clientCode | Out-File -FilePath "$OutputPath/clients/$($serviceName.Replace('-', '_')).py" -Encoding utf8
    Write-ColorOutput "  ✓ Generated $className" $Green
}

# Generate or update core utilities
Write-ColorOutput "Setting up core utilities..." $Yellow

# Create core __init__.py
$coreInit = @"
"""Core utilities for BotGames SDK.

This module contains hand-written utilities and constants.
"""

from .constants import *
from .timing import *
from .permits import *
"@

$coreInit | Out-File -FilePath "$OutputPath/core/__init__.py" -Encoding utf8

# Create constants.py if it doesn't exist
if (-not (Test-Path "$OutputPath/core/constants.py")) {
    $constants = @"
"""Core constants for BotGames."""

# Timing constants
TICK_TOLERANCE_MS = 10
DEFAULT_TIMEOUT_MS = 120000
MAX_TIMEOUT_MS = 600000

# Service defaults
DEFAULT_SCHEDULER_PORT = 8001
DEFAULT_RUNBOOK_API_PORT = 8002
DEFAULT_BROWSER_RUNNER_PORT = 8003
DEFAULT_CONTROL_PANEL_PORT = 8000

# API versions
API_VERSION = "v1"
SDK_VERSION = "1.0.0"
"@

    $constants | Out-File -FilePath "$OutputPath/core/constants.py" -Encoding utf8
    Write-ColorOutput "  ✓ Created constants.py" $Green
}

# Create timing.py if it doesn't exist
if (-not (Test-Path "$OutputPath/core/timing.py")) {
    $timing = @"
"""Timing utilities for BotGames."""

import time
from typing import Optional
from .constants import TICK_TOLERANCE_MS


def monotonic_time() -> float:
    """Get monotonic time in seconds."""
    return time.monotonic()


def monotonic_time_ms() -> int:
    """Get monotonic time in milliseconds."""
    return int(time.monotonic() * 1000)


def align_to_tick(tick_ms: int, tolerance_ms: int = TICK_TOLERANCE_MS) -> float:
    """Align current time to next tick boundary."""
    now_ms = monotonic_time_ms()
    next_tick = ((now_ms // tick_ms) + 1) * tick_ms
    return next_tick / 1000.0


def is_past_deadline(deadline_ts: float, tolerance_ms: int = TICK_TOLERANCE_MS) -> bool:
    """Check if current time is past the deadline."""
    now = monotonic_time()
    tolerance_s = tolerance_ms / 1000.0
    return now > (deadline_ts + tolerance_s)


def time_until_deadline(deadline_ts: float) -> float:
    """Get time remaining until deadline in seconds."""
    now = monotonic_time()
    return max(0.0, deadline_ts - now)
"@

    $timing | Out-File -FilePath "$OutputPath/core/timing.py" -Encoding utf8
    Write-ColorOutput "  ✓ Created timing.py" $Green
}

# Create permits.py if it doesn't exist
if (-not (Test-Path "$OutputPath/core/permits.py")) {
    $permits = @"
"""Permit utilities for BotGames."""

from enum import Enum
from typing import Dict, Any


class PermitStatus(Enum):
    """Permit status enumeration."""
    PENDING = "pending"
    ACTIVE = "active"
    COMPLETED = "completed"
    TIMEOUT = "timeout"
    ERROR = "error"


class LaneType(Enum):
    """Lane type enumeration."""
    MAIN = "main"
    AUX = "aux"


def validate_permit_data(permit_data: Dict[str, Any]) -> bool:
    """Validate permit data structure."""
    required_fields = {
        "permit", "session", "runbook", "play", "turn",
        "lane", "due_ts", "deadline_ts", "payload"
    }

    return all(field in permit_data for field in required_fields)


def is_main_lane(lane: str) -> bool:
    """Check if lane is main lane."""
    return lane == LaneType.MAIN.value


def is_aux_lane(lane: str) -> bool:
    """Check if lane is aux lane."""
    return lane == LaneType.AUX.value
"@

    $permits | Out-File -FilePath "$OutputPath/core/permits.py" -Encoding utf8
    Write-ColorOutput "  ✓ Created permits.py" $Green
}

# Update SDK package __init__.py
$sdkInit = @"
"""BotGames SDK - Generated models and clients.

This package provides:
- Generated Pydantic models from JSON schemas
- Generated HTTP clients from OpenAPI specifications
- Core utilities and constants

Usage:
    from botgames_sdk.models import Permit, Session, Runbook
    from botgames_sdk.clients.scheduler import SchedulerClient
    from botgames_sdk.core import align_to_tick, TICK_TOLERANCE_MS
"""

__version__ = "1.0.0"

# Import core utilities
from .core import *
"@

$sdkInit | Out-File -FilePath "$OutputPath/__init__.py" -Encoding utf8

Write-ColorOutput "`n🎉 SDK generation completed!" $Green
Write-ColorOutput "`nGenerated:" $Cyan
Write-ColorOutput "  • Pydantic models in $OutputPath/models/" $Yellow
Write-ColorOutput "  • HTTP clients in $OutputPath/clients/" $Yellow
Write-ColorOutput "  • Core utilities in $OutputPath/core/" $Yellow
Write-ColorOutput "`nNext steps:" $Cyan
Write-ColorOutput "  1. Review generated code" $Yellow
Write-ColorOutput "  2. Run 'make validate' to check contracts" $Yellow
Write-ColorOutput "  3. Run 'make test' to test integration" $Yellow

# TODO: Integrate with datamodel-codegen and openapi-generator for proper generation
Write-ColorOutput "`n⚠️  Note: This is a simplified generation script." $Yellow
Write-ColorOutput "   Production version should use datamodel-codegen and openapi-generator." $Yellow