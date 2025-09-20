# BotGames SDK

Generated Python SDK for the BotGames system, providing type-safe models and API clients.

## Installation

```bash
pip install botgames-sdk
```

## Usage

### Models

Import and use generated Pydantic models:

```python
from botgames_sdk.models import Permit, Session, Runbook

# Create a permit
permit = Permit(
    permit="permit-123",
    session="session-456",
    runbook="runbook-789",
    play=0,
    turn=1,
    lane="main",
    due_ts=1234567890.0,
    deadline_ts=1234567900.0,
    payload={"family": "wordle", "variant": "botdle"}
)

# Validate data
print(permit.model_dump())
```

### API Clients

Use generated HTTP clients for service communication:

```python
from botgames_sdk.clients.scheduler import SchedulerClient

async def example():
    async with SchedulerClient(
        base_url="http://localhost:8001",
        token="your-auth-token"
    ) as client:
        # Request a permit
        permit = await client.request_permit(
            session="session-123",
            runbook="runbook-456",
            play=0,
            turn=1,
            lane="main"
        )

        # Complete the permit
        await client.complete_permit(
            permit.permit,
            status="completed",
            result={"success": True}
        )
```

### Core Utilities

Use timing and validation utilities:

```python
from botgames_sdk.core import (
    align_to_tick,
    is_past_deadline,
    validate_permit_data,
    TICK_TOLERANCE_MS
)

# Align to tick boundary
next_tick = align_to_tick(tick_ms=1000)

# Check deadline
if is_past_deadline(deadline_ts):
    print("Deadline exceeded!")

# Validate permit structure
if validate_permit_data(permit_dict):
    print("Valid permit")
```

## Architecture

### Generated Components

- **Models** (`botgames_sdk.models`): Pydantic models from JSON schemas
- **Clients** (`botgames_sdk.clients`): HTTP clients from OpenAPI specs
- **Core** (`botgames_sdk.core`): Hand-written utilities and constants

### Type Safety

All models provide full type checking with mypy:

```python
from botgames_sdk.models import Permit

def process_permit(permit: Permit) -> None:
    # Full type checking and autocompletion
    print(f"Permit {permit.permit} for session {permit.session}")

    # Validation at runtime
    if permit.lane not in ["main", "aux"]:
        raise ValueError("Invalid lane")
```

### Async Support

All API clients are async-first:

```python
import asyncio
from botgames_sdk.clients.runbook_api import RunbookAPIClient

async def main():
    client = RunbookAPIClient("http://localhost:8002")

    async with client:
        # Long-poll for next action
        response = await client.get_next_action("runbook-123")
        if response.status_code == 200:
            action = response.json()
            print(f"Next action: {action}")

asyncio.run(main())
```

## Development

This SDK is generated from schemas in the main BotGames repository.

### Generation Process

1. **Define schemas** in `schemas/v1/models/*.json`
2. **Define APIs** in `schemas/v1/openapi/*.yaml`
3. **Generate SDK** with `make sdk`
4. **Validate** with `make validate`

### Regeneration

The SDK is regenerated automatically when schemas change. Do not edit generated files directly.

**Generated files:**
- `src/botgames_sdk/models/*.py` - From JSON schemas
- `src/botgames_sdk/clients/*.py` - From OpenAPI specs

**Hand-written files:**
- `src/botgames_sdk/core/*.py` - Utilities and constants

### Contributing

1. Modify schemas in the main repository
2. Run `make sdk` to regenerate
3. Test the updated SDK
4. Submit PR with schema changes

## Version Compatibility

| SDK Version | Schema Version | Compatibility |
|-------------|----------------|---------------|
| 1.0.x       | v1.0.x         | Full          |
| 1.1.x       | v1.1.x         | Backward      |
| 2.0.x       | v2.0.x         | Breaking      |

### Versioning Strategy

- **Patch** (1.0.1): Bug fixes, no schema changes
- **Minor** (1.1.0): New features, backward compatible
- **Major** (2.0.0): Breaking changes

## API Reference

### Models

- **Permit**: Execution permit with timing and payload
- **Session**: Game session with state and configuration
- **Runbook**: Ordered sequence of gameplay actions
- **Persona**: Actor configuration for human-like behavior

### Clients

- **SchedulerClient**: Session and permit management
- **RunbookAPIClient**: Runbook orchestration
- **RunnerClient**: Status and event reporting

### Core Utilities

- **Timing**: Tick alignment and deadline checking
- **Validation**: Data structure validation
- **Constants**: System-wide configuration values

## Examples

See the [examples directory](examples/) for complete usage examples:

- Basic permit workflow
- Runbook execution
- Error handling patterns
- Testing with SDK models

## License

MIT License - see main repository for details.