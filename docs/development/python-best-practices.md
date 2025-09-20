# Python Development Best Practices

**Document ID**: DEV-BP-001
**Version**: 1.0
**Last Updated**: 2025-09-20

## Environment Setup

### Required Tools
```bash
# Python 3.12+ with uv (NEVER use pip/venv)
uv --version  # Verify uv is installed
python --version  # Must be ≥3.12

# Development environment setup
make setup      # Basic environment
make dev-setup  # Full environment with SDK generation
```

### Project Structure
```
src/
├── scheduler/       # Service packages
├── runbook_api/
├── browser_runner/
├── solver/
└── controlpanel/
sdk/                 # Generated SDK (DO NOT EDIT)
schemas/v1/          # JSON Schema + OpenAPI specs
tests/               # Cross-service integration tests
```

## Development Workflow

### 0. Task Management Integration

**Start every development task by creating a GitHub Issue:**
```bash
# Create development task (see .projectmanagement/README.md)
./.projectmanagement/scripts/create-task.sh \
  -t dev \
  -c solver \
  -p p1 \
  -T "Implement constraint system" \
  -a @me

# Update status when starting work
./.projectmanagement/scripts/update-task.sh 123 -s in-progress
```

**Reference**: See [.projectmanagement/README.md](../../.projectmanagement/README.md) for complete task management workflows.

### 1. Branch and Commit Strategy

**Branch Naming:**
```bash
# Feature development
git checkout -b feature/123-implement-constraint-system

# Bug fixes
git checkout -b fix/124-permit-timeout-handling

# Documentation
git checkout -b docs/125-api-documentation
```

**Commit Frequency:**
- Commit **every 15-30 minutes** during active development
- Commit after each logical change (function, test, refactor)
- Commit before switching tasks or taking breaks

**Commit Message Format:**
```bash
# Good commit messages
git commit -m "Add constraint validation to solver engine

- Implement position constraints for Wordle
- Add letter frequency validation
- Update strategy selection logic

Addresses #123"

# Quick development commits
git commit -m "WIP: Add basic constraint structure"
git commit -m "Implement position constraint validation"
git commit -m "Add unit tests for constraints"
git commit -m "Refactor constraint interface"
```

### 2. Code Development Cycle

**Every Development Session:**
```bash
# 1. Start fresh
git pull origin main
git checkout -b feature/new-task

# 2. Make changes (commit frequently)
# ... code changes ...
git add .
git commit -m "Add basic implementation"

# 3. Test frequently
make dev-check    # Run after each logical change
make lint         # Fix issues immediately

# 4. Schema changes require SDK regeneration
make sdk          # CRITICAL after any schema changes

# 5. Commit final state
git add .
git commit -m "Complete feature implementation"
```

**Frequent Git Commits Pattern:**
```bash
# Example 30-minute development session
git commit -m "Add solver interface definition"        # 5 min
git commit -m "Implement basic strategy structure"     # 10 min
git commit -m "Add unit tests for strategy"            # 15 min
git commit -m "Fix mypy type errors"                   # 20 min
git commit -m "Add integration test"                   # 25 min
git commit -m "Update documentation"                   # 30 min
```

## Code Quality Standards

### Type Safety (Strict)
```python
# All services use mypy --strict
from typing import Optional, List, Dict, Any, Protocol
from dataclasses import dataclass
from pydantic import BaseModel

# Good: Explicit types everywhere
@dataclass
class SolverContext:
    game_family: str
    round_number: int
    constraints: Dict[str, Any]
    vocabulary: Optional[List[str]] = None

# Bad: Any types or missing annotations
def process_data(data):  # Missing types
    return data.get("result")  # Could fail
```

### Async Patterns
```python
# Good: FastAPI + httpx.AsyncClient
import httpx
from fastapi import FastAPI

class ServiceClient:
    def __init__(self):
        self.client = httpx.AsyncClient()  # One per process

    async def make_request(self, url: str) -> Dict[str, Any]:
        response = await self.client.get(url)
        response.raise_for_status()
        return response.json()

# Bad: Blocking requests or multiple clients
import requests  # Don't use
response = requests.get(url)  # Blocking
```

### Configuration Management
```python
# Good: pydantic-settings with service prefixes
from pydantic_settings import BaseSettings

class SchedulerConfig(BaseSettings):
    model_config = SettingsConfig(env_prefix="BG_SCHED_")

    port: int = 8001
    database_url: str
    log_level: str = "INFO"

# Environment variables: BG_SCHED_PORT, BG_SCHED_DATABASE_URL
config = SchedulerConfig()
```

### Timing and Precision
```python
# Good: monotonic time for all deadline math
import time

class PermitManager:
    def create_permit(self, window_ms: int) -> Permit:
        now = time.monotonic()
        return Permit(
            due_ts=now + (window_ms / 1000.0),
            deadline_ts=now + ((window_ms + 100) / 1000.0)  # +100ms buffer
        )

    def is_overdue(self, permit: Permit) -> bool:
        return time.monotonic() > permit.deadline_ts

# Bad: wall clock time (affected by system time changes)
import datetime
now = datetime.datetime.now()  # Don't use for timing
```

## Testing Strategy

### Test Categories and Frequency
```bash
# During development (run frequently)
make dev-check     # lint + mypy + unit tests (fast ~30s)

# Before committing
make test-unit     # All unit tests (~2 min)

# Before pushing
make test          # All tests including integration (~5 min)

# After schema changes
make sdk           # Regenerate SDK
make test-contract # Validate OpenAPI contracts
```

### Test Structure
```python
# Unit tests: Pure functions, deterministic
import pytest
from solver.strategies import ConstraintStrategy

@pytest.mark.unit
def test_constraint_validation():
    strategy = ConstraintStrategy()
    context = SolverContext(game_family="wordle", round_number=1)

    result = strategy.validate_constraints(context, "TESTS")

    assert result.is_valid
    assert result.confidence > 0.5

# Integration tests: Cross-service communication
@pytest.mark.integration
async def test_scheduler_permit_flow():
    async with httpx.AsyncClient() as client:
        # Test full permit request/grant/complete flow
        response = await client.post(
            "http://localhost:8001/permits",
            json={"session_id": "test", "window_ms": 1000}
        )
        assert response.status_code == 201
```

### Commit Testing Pattern
```bash
# Every commit should pass basic checks
git add .
git commit -m "Add feature X"
make dev-check  # Ensure this passes

# If tests fail, fix immediately
make lint      # Fix linting issues
make test-unit # Fix failing tests
git add .
git commit -m "Fix linting and test issues"
```

## Service-Specific Patterns

### Scheduler Service
```python
# Permit management with precise timing
class PermitService:
    async def grant_permit(self, request: PermitRequest) -> Permit:
        # Check timing constraints
        now = time.monotonic()
        last_release = self.sessions[request.session_id].last_release

        if now < last_release + self.min_gap_seconds:
            raise PermitDeniedError("Too soon after last release")

        # Grant with precise timing
        return Permit(
            permit_id=uuid4(),
            due_ts=now + request.window_ms / 1000.0,
            deadline_ts=now + (request.window_ms + 100) / 1000.0
        )
```

### Solver Engine
```python
# Strategy pattern with progressive confidence
class StrategyComposer:
    def next_guess(self, context: SolverContext) -> str:
        strategies = self.get_applicable_strategies(context)

        for strategy in strategies:
            candidates = strategy.generate_candidates(context)
            if candidates:
                return self.select_best_candidate(candidates, context)

        raise NoValidCandidatesError("All strategies exhausted")
```

### Browser Runner
```python
# Playwright automation with reuse patterns
class BrowserAutomation:
    async def navigate_to_game(self, url: str) -> None:
        # Reuse existing page if possible
        if self.current_page and self.current_page.url.startswith(url):
            return  # Already on correct page

        await self.current_page.goto(url)
        await self.current_page.wait_for_selector("[data-testid='game-board']")
```

## Error Handling and Logging

### Structured Error Handling
```python
# Good: Structured errors with context
from enum import Enum
import structlog

logger = structlog.get_logger()

class PermitError(Exception):
    def __init__(self, permit_id: str, reason: str):
        self.permit_id = permit_id
        self.reason = reason
        super().__init__(f"Permit {permit_id}: {reason}")

async def process_permit(permit: Permit) -> None:
    try:
        result = await execute_action(permit)
        logger.info("permit_completed", permit_id=permit.permit_id,
                   execution_time_ms=result.duration)
    except Exception as e:
        logger.error("permit_failed", permit_id=permit.permit_id,
                    error=str(e), error_type=type(e).__name__)
        raise PermitError(permit.permit_id, str(e))
```

### Security Patterns
```python
# Input validation for external data
from pydantic import BaseModel, validator

class GameSelector(BaseModel):
    element: str

    @validator('element')
    def validate_selector(cls, v):
        # Prevent injection attacks
        if any(char in v for char in ['<', '>', '"', "'"]):
            raise ValueError("Invalid characters in selector")
        return v

# API authentication
from fastapi import HTTPException, Header

async def verify_token(x_token: str = Header(None)):
    if not x_token or x_token != expected_token:
        raise HTTPException(status_code=401, detail="Invalid token")
```

## Development Productivity Tips

### Fast Feedback Loop
```bash
# Keep these running in separate terminals during development
make run-scheduler  # Terminal 1
make run-runbook    # Terminal 2

# Development terminal
watch -n 5 'make dev-check'  # Auto-run checks every 5 seconds

# Git workflow
git commit -m "WIP: working on feature"  # Commit early and often
```

### Code Generation
```bash
# Always regenerate SDK after schema changes
make sdk

# Verify generated code
ls sdk/src/botgames_sdk/models/  # Check generated models
```

### Debugging
```python
# Use structured logging instead of print
import structlog
logger = structlog.get_logger()

# Good debugging
logger.debug("strategy_selection",
             candidates=len(candidates),
             selected=selected_word,
             confidence=confidence_score)

# Bad debugging
print(f"Selected {selected_word}")  # Remove before commit
```

## Performance Guidelines

### Async Best Practices
```python
# Good: Concurrent operations
async def process_multiple_permits(permits: List[Permit]) -> List[PermitResult]:
    tasks = [process_permit(permit) for permit in permits]
    return await asyncio.gather(*tasks)

# Bad: Sequential processing
results = []
for permit in permits:
    result = await process_permit(permit)  # Blocks each iteration
    results.append(result)
```

### Resource Management
```python
# Good: Proper resource cleanup
async with httpx.AsyncClient() as client:
    response = await client.get(url)
    return response.json()

# Context managers for browser automation
async with self.browser_context() as context:
    page = await context.new_page()
    await page.goto(url)
    return await page.content()
```

## Integration with SDK

### Contract-First Development
```python
# Import from generated SDK (not local definitions)
from botgames_sdk.models import Permit, Session, PermitRequest
from botgames_sdk.client import SchedulerClient

# Service implementation uses SDK models
class SchedulerService:
    async def create_permit(self, request: PermitRequest) -> Permit:
        # Implementation uses exact SDK types
        return Permit(
            permit_id=str(uuid4()),
            session=request.session,
            due_ts=time.monotonic() + request.window_ms / 1000.0
        )
```

### Schema Evolution
```bash
# When changing APIs:
1. Update schemas in schemas/v1/
2. make sdk  # Regenerate
3. Update service implementations
4. make test-contract  # Validate
5. git commit -m "Update API schema and implementation"
```

## Daily Development Checklist

### Start of Day
- [ ] `git pull origin main`
- [ ] `make dev-setup` (if dependencies changed)
- [ ] `make dev-check` (verify clean state)

### During Development (Every 15-30 min)
- [ ] `git add . && git commit -m "Description of change"`
- [ ] `make dev-check` (after significant changes)
- [ ] `make sdk` (after schema changes)

### End of Session
- [ ] `make test-unit` (all unit tests pass)
- [ ] `git push origin feature-branch`
- [ ] Update issue status if task completed

### Before Pull Request
- [ ] `make test` (all tests pass)
- [ ] `make lint` (no linting issues)
- [ ] Clean commit history (squash WIP commits if needed)
- [ ] Reference issue numbers in commits

This development guide ensures high code quality, frequent commits, and smooth collaboration while maintaining the fast feedback loops essential for productive Python development.