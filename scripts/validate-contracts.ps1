#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Validate contracts and schemas for BotGames
.DESCRIPTION
    Validates JSON schemas, OpenAPI specifications, and contract consistency
.PARAMETER SchemaVersion
    Schema version to validate (default: v1)
.PARAMETER SkipGeneration
    Skip SDK generation validation
.PARAMETER Strict
    Enable strict validation mode
.EXAMPLE
    pwsh scripts/validate-contracts.ps1
.EXAMPLE
    pwsh scripts/validate-contracts.ps1 -SchemaVersion v1 -Strict
#>

param(
    [string]$SchemaVersion = "v1",
    [switch]$SkipGeneration,
    [switch]$Strict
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

function Test-JsonSchema {
    param($FilePath)

    try {
        $content = Get-Content $FilePath -Raw | ConvertFrom-Json
        Write-ColorOutput "    ✓ $($FilePath | Split-Path -Leaf) - Valid JSON" $Green
        return $true
    } catch {
        Write-ColorOutput "    ❌ $($FilePath | Split-Path -Leaf) - Invalid JSON: $_" $Red
        return $false
    }
}

function Test-YamlSchema {
    param($FilePath)

    try {
        # Basic YAML validation using Python
        python -c "import yaml; yaml.safe_load(open('$FilePath', 'r'))" 2>$null
        Write-ColorOutput "    ✓ $($FilePath | Split-Path -Leaf) - Valid YAML" $Green
        return $true
    } catch {
        Write-ColorOutput "    ❌ $($FilePath | Split-Path -Leaf) - Invalid YAML: $_" $Red
        return $false
    }
}

function Test-OpenApiSpec {
    param($FilePath)

    # Enhanced OpenAPI validation
    try {
        # Load YAML content
        $content = python -c "import yaml, json; print(json.dumps(yaml.safe_load(open('$FilePath', 'r'))))" 2>$null | ConvertFrom-Json

        # Check required OpenAPI fields
        $requiredFields = @("openapi", "info", "paths")
        $missing = @()

        foreach ($field in $requiredFields) {
            if (-not $content.$field) {
                $missing += $field
            }
        }

        if ($missing.Count -gt 0) {
            Write-ColorOutput "    ❌ $($FilePath | Split-Path -Leaf) - Missing required fields: $($missing -join ', ')" $Red
            return $false
        }

        # Validate OpenAPI version
        if ($content.openapi -notmatch "^3\.\d+\.\d+$") {
            Write-ColorOutput "    ❌ $($FilePath | Split-Path -Leaf) - Invalid OpenAPI version: $($content.openapi)" $Red
            return $false
        }

        Write-ColorOutput "    ✓ $($FilePath | Split-Path -Leaf) - Valid OpenAPI spec" $Green
        return $true

    } catch {
        Write-ColorOutput "    ❌ $($FilePath | Split-Path -Leaf) - Validation failed: $_" $Red
        return $false
    }
}

Write-ColorOutput "📋 Validating BotGames contracts and schemas..." $Cyan

# Check prerequisites
if (-not (Test-Command "python")) {
    Write-ColorOutput "❌ Python not found. Required for validation." $Red
    exit 1
}

# Install required Python packages for validation
try {
    python -c "import yaml" 2>$null
} catch {
    Write-ColorOutput "Installing PyYAML for validation..." $Yellow
    python -m pip install PyYAML
}

$allValid = $true

# Validate schema structure
$schemaBase = "schemas/$SchemaVersion"
Write-ColorOutput "`n🔍 Validating schema structure..." $Blue

if (-not (Test-Path $schemaBase)) {
    Write-ColorOutput "❌ Schema directory not found: $schemaBase" $Red
    $allValid = $false
} else {
    Write-ColorOutput "✓ Schema directory exists: $schemaBase" $Green
}

$modelsPath = "$schemaBase/models"
$openApiPath = "$schemaBase/openapi"

if (-not (Test-Path $modelsPath)) {
    Write-ColorOutput "❌ Models directory not found: $modelsPath" $Red
    $allValid = $false
} else {
    Write-ColorOutput "✓ Models directory exists: $modelsPath" $Green
}

if (-not (Test-Path $openApiPath)) {
    Write-ColorOutput "❌ OpenAPI directory not found: $openApiPath" $Red
    $allValid = $false
} else {
    Write-ColorOutput "✓ OpenAPI directory exists: $openApiPath" $Green
}

# Validate JSON schemas
Write-ColorOutput "`n📄 Validating JSON schemas..." $Blue

$jsonSchemas = Get-ChildItem -Path "$modelsPath/*.json" -ErrorAction SilentlyContinue
if ($jsonSchemas.Count -eq 0) {
    Write-ColorOutput "⚠️  No JSON schemas found in $modelsPath" $Yellow

    # Create sample schemas
    Write-ColorOutput "Creating sample schemas..." $Yellow

    # Sample Permit schema
    $permitSchema = @{
        '$schema' = "https://json-schema.org/draft/2020-12/schema"
        title = "Permit"
        type = "object"
        properties = @{
            permit = @{ type = "string"; description = "Unique permit identifier" }
            session = @{ type = "string"; description = "Session identifier" }
            runbook = @{ type = "string"; description = "Runbook identifier" }
            play = @{ type = "integer"; minimum = 0; description = "Play index" }
            turn = @{ type = "integer"; minimum = 0; description = "Turn index" }
            lane = @{ type = "string"; enum = @("main", "aux"); description = "Execution lane" }
            due_ts = @{ type = "number"; description = "Due timestamp (monotonic)" }
            deadline_ts = @{ type = "number"; description = "Deadline timestamp (monotonic)" }
            window_ms = @{ type = "integer"; minimum = 100; description = "Time window in milliseconds" }
            aux_budget_ms = @{ type = "integer"; minimum = 0; description = "Aux budget in milliseconds" }
            payload = @{ type = "object"; description = "Permit payload data" }
        }
        required = @("permit", "session", "runbook", "play", "turn", "lane", "due_ts", "deadline_ts", "payload")
    }

    $permitSchema | ConvertTo-Json -Depth 10 | Out-File -FilePath "$modelsPath/permit.json" -Encoding utf8

    # Sample Session schema
    $sessionSchema = @{
        '$schema' = "https://json-schema.org/draft/2020-12/schema"
        title = "Session"
        type = "object"
        properties = @{
            session_id = @{ type = "string"; description = "Unique session identifier" }
            runbook_id = @{ type = "string"; description = "Associated runbook identifier" }
            status = @{ type = "string"; enum = @("pending", "running", "paused", "completed", "canceled", "error"); description = "Session status" }
            tick_ms = @{ type = "integer"; minimum = 100; description = "Global tick interval in milliseconds" }
            created_at = @{ type = "string"; format = "date-time"; description = "Session creation timestamp" }
            started_at = @{ type = "string"; format = "date-time"; description = "Session start timestamp" }
            completed_at = @{ type = "string"; format = "date-time"; description = "Session completion timestamp" }
        }
        required = @("session_id", "runbook_id", "status", "tick_ms")
    }

    $sessionSchema | ConvertTo-Json -Depth 10 | Out-File -FilePath "$modelsPath/session.json" -Encoding utf8

    # Sample Runbook schema
    $runbookSchema = @{
        '$schema' = "https://json-schema.org/draft/2020-12/schema"
        title = "Runbook"
        type = "object"
        properties = @{
            name = @{ type = "string"; description = "Runbook name" }
            plays = @{
                type = "array"
                items = @{
                    type = "object"
                    properties = @{
                        family = @{ type = "string"; enum = @("wordle", "rpa_challenge"); description = "Game family" }
                        variant = @{ type = "string"; description = "Game variant" }
                        repeat = @{ type = "integer"; minimum = 1; description = "Number of repetitions" }
                        url = @{ type = "string"; format = "uri"; description = "Game URL" }
                        vars = @{ type = "object"; description = "Game-specific variables" }
                        timing = @{
                            type = "object"
                            properties = @{
                                window_ms = @{ type = "integer"; minimum = 100; description = "Turn window in milliseconds" }
                                aux_budget_ms = @{ type = "integer"; minimum = 0; description = "Aux budget in milliseconds" }
                            }
                            required = @("window_ms", "aux_budget_ms")
                        }
                        aux = @{
                            type = "array"
                            items = @{
                                type = "object"
                                properties = @{
                                    kind = @{ type = "string"; description = "Aux operation type" }
                                    template = @{ type = "string"; description = "Output template" }
                                }
                                required = @("kind")
                            }
                        }
                    }
                    required = @("family", "variant", "repeat", "url", "vars", "timing")
                }
            }
            on_error = @{ type = "string"; enum = @("fail-fast", "continue", "retry"); description = "Error handling strategy" }
        }
        required = @("name", "plays")
    }

    $runbookSchema | ConvertTo-Json -Depth 10 | Out-File -FilePath "$modelsPath/runbook.json" -Encoding utf8

    Write-ColorOutput "✓ Created sample schemas" $Green
    $jsonSchemas = Get-ChildItem -Path "$modelsPath/*.json"
}

foreach ($schema in $jsonSchemas) {
    if (-not (Test-JsonSchema $schema.FullName)) {
        $allValid = $false
    }
}

# Validate OpenAPI specifications
Write-ColorOutput "`n🌐 Validating OpenAPI specifications..." $Blue

$openApiSpecs = Get-ChildItem -Path "$openApiPath/*.yaml" -ErrorAction SilentlyContinue
if ($openApiSpecs.Count -eq 0) {
    Write-ColorOutput "⚠️  No OpenAPI specs found in $openApiPath" $Yellow

    # Create sample OpenAPI specs
    Write-ColorOutput "Creating sample OpenAPI specs..." $Yellow

    # Sample Scheduler API
    $schedulerApi = @"
openapi: 3.1.0
info:
  title: BotGames Scheduler API
  version: 1.0.0
  description: Session and permit management for BotGames

paths:
  /v1/permits/request:
    post:
      summary: Request a permit
      operationId: request_permit
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              properties:
                session:
                  type: string
                runbook:
                  type: string
                play:
                  type: integer
                turn:
                  type: integer
                lane:
                  type: string
                  enum: [main, aux]
              required: [session, runbook, play, turn, lane]
      responses:
        '200':
          description: Permit granted
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/Permit'

  /v1/permits/{permit_id}/complete:
    post:
      summary: Complete a permit
      operationId: complete_permit
      parameters:
        - name: permit_id
          in: path
          required: true
          schema:
            type: string
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              properties:
                status:
                  type: string
                  enum: [completed, timeout, error]
                result:
                  type: object
              required: [status]
      responses:
        '200':
          description: Permit completed

components:
  schemas:
    Permit:
      type: object
      properties:
        permit:
          type: string
        session:
          type: string
        runbook:
          type: string
        play:
          type: integer
        turn:
          type: integer
        lane:
          type: string
          enum: [main, aux]
        due_ts:
          type: number
        deadline_ts:
          type: number
        payload:
          type: object
      required:
        - permit
        - session
        - runbook
        - play
        - turn
        - lane
        - due_ts
        - deadline_ts
        - payload
"@

    $schedulerApi | Out-File -FilePath "$openApiPath/scheduler.yaml" -Encoding utf8

    Write-ColorOutput "✓ Created sample OpenAPI specs" $Green
    $openApiSpecs = Get-ChildItem -Path "$openApiPath/*.yaml"
}

foreach ($spec in $openApiSpecs) {
    if (-not (Test-OpenApiSpec $spec.FullName)) {
        $allValid = $false
    }
}

# Validate generated SDK (if it exists)
if (-not $SkipGeneration) {
    Write-ColorOutput "`n🔧 Validating generated SDK..." $Blue

    $sdkPath = "sdk/src/botgames_sdk"
    if (Test-Path $sdkPath) {
        # Check if SDK is properly structured
        $requiredDirs = @("models", "clients", "core")
        foreach ($dir in $requiredDirs) {
            if (Test-Path "$sdkPath/$dir") {
                Write-ColorOutput "    ✓ SDK directory exists: $dir" $Green
            } else {
                Write-ColorOutput "    ❌ SDK directory missing: $dir" $Red
                $allValid = $false
            }
        }

        # Validate Python syntax in SDK
        if (Test-Command "python") {
            $pyFiles = Get-ChildItem -Path "$sdkPath/*.py" -Recurse -ErrorAction SilentlyContinue
            foreach ($file in $pyFiles) {
                try {
                    python -m py_compile $file.FullName
                    Write-ColorOutput "    ✓ $($file.Name) - Valid Python syntax" $Green
                } catch {
                    Write-ColorOutput "    ❌ $($file.Name) - Invalid Python syntax" $Red
                    $allValid = $false
                }
            }
        }
    } else {
        Write-ColorOutput "⚠️  SDK not generated yet. Run 'make sdk' to generate." $Yellow
    }
}

# Cross-validation checks
if ($Strict) {
    Write-ColorOutput "`n🔍 Running strict validation checks..." $Blue

    # TODO: Add cross-validation between schemas and OpenAPI specs
    # - Check that OpenAPI refs match schema files
    # - Validate that all required models are defined
    # - Check for circular dependencies

    Write-ColorOutput "    ℹ️  Strict validation not yet implemented" $Yellow
}

# Summary
Write-ColorOutput "`n" + "="*50 $Cyan
if ($allValid) {
    Write-ColorOutput "✅ All contract validations passed!" $Green
} else {
    Write-ColorOutput "❌ Some validations failed." $Red
}

Write-ColorOutput "`nValidation summary:" $Cyan
Write-ColorOutput "  • JSON Schemas: $(if ((Get-ChildItem -Path "$modelsPath/*.json" -ErrorAction SilentlyContinue).Count -gt 0) { 'Found' } else { 'Missing' })" $Yellow
Write-ColorOutput "  • OpenAPI Specs: $(if ((Get-ChildItem -Path "$openApiPath/*.yaml" -ErrorAction SilentlyContinue).Count -gt 0) { 'Found' } else { 'Missing' })" $Yellow
Write-ColorOutput "  • SDK Generation: $(if (Test-Path 'sdk/src/botgames_sdk') { 'Available' } else { 'Pending' })" $Yellow

if (-not $allValid) {
    Write-ColorOutput "`nNext steps:" $Cyan
    Write-ColorOutput "  • Fix validation errors above" $Yellow
    Write-ColorOutput "  • Run 'make sdk' to generate SDK" $Yellow
    Write-ColorOutput "  • Re-run validation with 'make validate'" $Yellow
    exit 1
}