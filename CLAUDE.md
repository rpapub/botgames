# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Development Commands

**Environment Setup:**
```bash
make setup          # Setup development environment with uv
make dev-setup       # Setup + SDK generation (full environment)
```

**Core Development Workflow:**
```bash
make sdk            # Generate SDK from schemas (critical - run after schema changes)
make dev-check      # validate + lint + test-unit (fast development check)
make lint           # Run ruff + mypy --strict
make test           # Run all tests (unit + integration + contract)
make test-unit      # Unit tests only
make test-integration # Integration tests
```

**Service Management:**
```bash
make run-scheduler  # Run Scheduler service (port 8001)
make run-runbook    # Run Runbook API service (port 8002)
make run-runner     # Run Browser Runner service (port 8003)
make run-panel      # Run Control Panel UI (port 8000)
make run-all        # Run all services concurrently
```

**Testing Individual Components:**
```bash
# Run tests for specific service
pytest src/scheduler/tests/ -m unit
pytest src/browser_runner/tests/ -m integration

# Run specific test file
pytest src/solver/tests/test_strategies.py::test_progressive_confidence -v

# Contract testing
make test-contract  # OpenAPI schema validation with schemathesis
```

## Architecture Overview

**BotGames** is a microservices system for automated gameplay orchestration using permit-based timing to simulate human behavior and avoid detection.

### Core Services

1. **Scheduler** (`src/scheduler/`) - Session orchestration and permit management with global tick coordination
2. **Runbook API** (`src/runbook_api/`) - Workflow orchestration and action sequence management
3. **Browser Runner** (`src/browser_runner/`) - Browser automation and game interaction execution
4. **Control Panel** (`src/controlpanel/`) - Web UI for user management and system control

### Contract-First Development

**Critical Pattern**: All inter-service communication uses generated SDK to prevent code duplication while maintaining service isolation.

- Schemas defined in `schemas/v1/` (JSON Schema + OpenAPI 3.1)
- SDK generated to `sdk/src/botgames_sdk/` via `make sdk`
- Services import: `from botgames_sdk.models import Permit, Session`
- **Always run `make sdk` after schema changes**

### Permit-Based Orchestration

**Core Innovation**: Global timing system prevents detection through human-like behavior simulation.

- Services request permits with session/runbook/play/turn context
- Permits include `due_ts`/`deadline_ts` (monotonic time)
- Actions executed within timing windows with ±10ms tolerance
- Completion reported via HTTP with idempotency keys

### Strategy and Solver Engine

**Advanced Component**: Constraint-based solving with progressive confidence building.

- Located in `src/solver/` with design doc at `docs/solution-design/components/solver-engine.md`
- Implements human error simulation and multi-strategy execution
- Progressive confidence (max 25% jumps), entropy/distance/filter strategies
- Strategy functions: `next_guess(state, vars) -> str`, `next_actions(state, vars) -> list[dict]`

### Python Standards

- **Python ≥3.12** with `uv` (not pip/venv)
- **Strict typing**: `mypy --strict` per service
- **Async patterns**: FastAPI + `httpx.AsyncClient`, one client per process
- **Timing**: Use `time.monotonic()` for all deadline math
- **Config**: `pydantic-settings` with service prefixes (`BG_SCHED_`, `BG_RBAPI_`)

### Testing Strategy

- **Unit**: Pure functions, strategy determinism (`@pytest.mark.unit`)
- **Integration**: Cross-service communication (`@pytest.mark.integration`)
- **Contract**: OpenAPI validation with schemathesis (`@pytest.mark.contract`)
- **Acceptance**: Timing precision, deadline guards, pause/resume behavior

### Development Best Practices

**Reference**: [docs/development/python-best-practices.md](docs/development/python-best-practices.md)

Key patterns:
- **Frequent commits**: Every 15-30 minutes during active development
- **Task-driven development**: Always start with GitHub Issue creation
- **Test-driven workflow**: `make dev-check` after every logical change

### Task Management

Uses GitHub Issues with structured templates and CLI automation:

```bash
# Create development task
./.projectmanagement/scripts/create-task.sh -t dev -c solver -p p1 -T "Implement constraint system"

# Update task status
./.projectmanagement/scripts/update-task.sh 123 -s in-progress -a @me
```

**Reference**: [.projectmanagement/README.md](.projectmanagement/README.md)

Component labels: `component:scheduler`, `component:solver`, `component:browser-runner`, `component:runbook-api`, `component:control-panel`, `component:sdk`

### Key Development Patterns

**Playwright Browser Automation:**
- Single browser instance per runner, reuse contexts/pages
- Navigation reuse: `if page and page.url.startswith(url): reuse else goto`
- Use `wait_for_selector`, avoid hardcoded waits

**Error Handling:**
- Main failures → `/complete{status:error}`
- Aux failures swallowed (no backfill)
- Structured logging with permit correlation

**Security:**
- Mutations require `X-Token` with 401/403 responses
- Validate external strings in selectors/URLs
- No env leaking in error messages