# BotGames Schema Documentation Index

**Document ID**: SOL-API-000
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Satisfies**: Cross-cutting data model requirements across all functional areas

## Overview

This document provides a comprehensive index of all schema definitions for the BotGames system. The schemas are organized into entity definitions and service API specifications, following a contract-first development approach.

## Architecture

### Schema Architecture Philosophy

The BotGames schema system follows a modular, contract-first approach with clear separation between entity definitions and service APIs. This architecture enables:

1. **Contract-First Development**: API specifications drive implementation
2. **Schema Reusability**: Entity schemas shared across multiple services
3. **Type Safety**: Generated models ensure consistent data structures
4. **Version Management**: Controlled evolution through semantic versioning

### Schema Layering

- **Entity Layer**: Core business objects and data structures
- **Service Layer**: API endpoints and request/response models
- **Integration Layer**: Cross-service contracts and shared interfaces

## Schema Organization

### Entity Schema Files

Located in `docs/solution-design/api/openapi-schemas/`:

#### Core System Entities
- **[core-entities.yaml](openapi-schemas/core-entities.yaml)** - Core orchestration entities
  - `Session` - Game session with timing, lane configuration, and actor lifecycle
  - `Permit` - Execution permits with timing windows
  - `Runbook` - Workflow definitions with plays and strategies
  - `Play` - Individual game family configurations with actor and persona references
  - `Timing` - Execution window and timing constraints
  - `PhaseTransition` - **[NEW]** State machine transitions with metrics

#### Context Management
- **[context-management.yaml](openapi-schemas/context-management.yaml)** - Complete context management system
  - `RunbookContext` - Per-runbook context with family slices
  - `ContextUpdateRequest` - Context update operations (merge/set/patch)
  - `ContextSnapshot` - Point-in-time context snapshots
  - `TurnAddress` - Turn/round/play addressing system
  - `WordleContextSlice` - Wordle-specific context data
  - `RPAChallengeContextSlice` - RPA Challenge context data
  - `InferenceRecord` - Tracking provided vs inferred values

#### Game Family Entities
- **[game-entities.yaml](openapi-schemas/game-entities.yaml)** - Game-specific entities
  - `TurnPayload` - Game turn execution parameters
  - `WordleContext` - Wordle game state and constraints
  - `WordleGameState` - Complete Wordle solving state
  - `RPAChallengeContext` - RPA form and field configuration
  - `RPAGameState` - RPA Challenge execution state
  - `GameFamily` - Game family definitions
  - `GameVariant` - Variant-specific configurations

#### Strategy System
- **[strategy-entities.yaml](openapi-schemas/strategy-entities.yaml)** - Strategy and persona entities
  - `StrategyOut` - Strategy execution results
  - `Candidate` - Strategy candidate recommendations
  - `Metrics` - Confidence and performance metrics
  - `Persona` - Human behavior simulation configuration
  - `StrategyPlan` - Multi-strategy execution plans
  - `PhasePlan` - Phase-based strategy selection

#### Actor-Persona System **[NEW]**
- **[actor-persona-entities.yaml](openapi-schemas/actor-persona-entities.yaml)** - Complete Actor-Persona orchestration system
  - `Actor` - Strategy orchestrator with persona-driven behavior
  - `Persona` - Comprehensive persona configuration with behavioral traits
  - `StrategyComposer` - Multi-strategy execution coordinator
  - `HumanSimulator` - Human behavior simulation manager
  - `BehavioralMetrics` - Persona realism validation and metrics
  - `EmotionalState` - Emotional state simulation and management

#### Human Behavior Simulation **[NEW]**
- **[human-simulation-entities.yaml](openapi-schemas/human-simulation-entities.yaml)** - Detailed human simulation entities
  - `TypingSequence` - Realistic typing pattern simulation
  - `ErrorSimulation` - Human error and correction patterns
  - `DecisionTiming` - Human-like decision timing calculation
  - `AttentionState` - Focus and distraction simulation
  - `HumanBaseline` - Statistical baselines for validation
  - `PlausibilityResult` - Human-likeness validation results

#### Event and Monitoring
- **[event-entities.yaml](openapi-schemas/event-entities.yaml)** - Events and observability
  - `Event` - System events with correlation data
  - `RunnerComplete` - Execution completion reports
  - `ErrorDetails` - Error reporting and recovery
  - `SystemMetrics` - Performance and health metrics
  - `AuditEvent` - Security and access auditing
  - `Commentary` - Live commentary and analysis

#### User Management
- **[user-management-entities.yaml](openapi-schemas/user-management-entities.yaml)** - Authentication and users
  - `User` - User accounts and profiles
  - `Role` - Role-based access control
  - `Permission` - Fine-grained permissions
  - `AuthToken` - Authentication tokens and sessions
  - `APIKey` - API key management
  - `SecurityEvent` - Security event tracking

#### Configuration Management
- **[configuration-entities.yaml](openapi-schemas/configuration-entities.yaml)** - System configuration
  - `ServiceConfig` - Per-service configuration
  - `EnvironmentConfig` - Environment-specific settings
  - `FeatureFlag` - Runtime feature toggles
  - `DeploymentConfig` - Container deployment configuration
  - Database, security, and monitoring configurations

#### Browser Automation
- **[browser-entities.yaml](openapi-schemas/browser-entities.yaml)** - Browser automation entities
  - `BrowserInstance` - Browser pool management
  - `BrowserContext` - Isolated browser contexts
  - `PageContext` - Page state and navigation
  - `ElementSelector` - DOM element selection
  - `BrowserAction` - Human-simulated actions
  - `ActionExecutionResult` - Action results and performance

### Service API Specifications

#### Scheduler Service
- **[scheduler-service-api.yaml](openapi-schemas/scheduler-service-api.yaml)** - Session and permit management
  - **Base URL**: `http://localhost:8001`
  - **Endpoints**:
    - `POST /sessions` - Create new session
    - `GET /sessions` - List sessions with filtering
    - `GET /sessions/{id}` - Get session details
    - `PATCH /sessions/{id}` - Update session (pause/resume)
    - `POST /permits/request` - Request execution permit
    - `POST /permits/{id}/complete` - Complete permit execution
    - `GET /health` - Service health check
    - `GET /metrics` - Operational metrics
    - `GET /events` - Real-time event stream

#### Runbook API Service
- **[runbook-service-api.yaml](openapi-schemas/runbook-service-api.yaml)** - Context and action orchestration
  - **Base URL**: `http://localhost:8002`
  - **Endpoints**:
    - `POST /runbooks` - Create runbook
    - `GET /runbooks` - List runbooks
    - `GET /runbooks/{id}` - Get runbook details
    - `PUT /runbooks/{id}` - Update runbook
    - `GET /runbooks/{id}/ctx` - Get context (with addressing)
    - `POST /runbooks/{id}/ctx` - Update context (merge/set/patch)
    - `POST /runbooks/{id}/actions/next` - Get next action
    - `GET /runbooks/{id}/events` - Event stream
    - `GET /runbooks/{id}/navigation` - Navigation state

## Schema Relationships

### Cross-Reference Matrix

| From Schema | References | Purpose |
|-------------|------------|---------|
| core-entities.yaml | game-entities.yaml | `TurnPayload` in `Permit` |
| core-entities.yaml | strategy-entities.yaml | `StrategyPlan` in `Play` |
| context-management.yaml | core-entities.yaml | `Id` references |
| context-management.yaml | game-entities.yaml | `WordleConstraints` |
| game-entities.yaml | strategy-entities.yaml | Strategy configurations |
| browser-entities.yaml | context-management.yaml | Turn addressing |
| All service APIs | Entity schemas | Request/response models |

### Entity Lifecycle Dependencies

```mermaid
graph TD
    A[Session] --> B[Permit]
    A --> C[Runbook]
    C --> D[RunbookContext]
    D --> E[WordleContext]
    D --> F[RPAChallengeContext]
    B --> G[BrowserAction]
    G --> H[ActionExecutionResult]
    H --> I[Event]
```

## Schema Versioning Strategy

### Version Management
- **Current Version**: v1.0.0
- **Schema Directory**: `schemas/v1/` (for implementation)
- **Documentation**: `docs/solution-design/api/openapi-schemas/` (for design)

### Compatibility Rules
- **Backward Compatible**: Adding optional fields, new enum values, new endpoints
- **Breaking Changes**: Removing fields, changing types, removing enum values
- **Version Bumping**: Major for breaking, minor for compatible additions

### Evolution Process
1. **Design Phase**: Update schemas in `docs/solution-design/api/openapi-schemas/`
2. **Implementation Phase**: Convert to JSON Schema in `schemas/v1/models/`
3. **SDK Generation**: Generate models and clients via `make sdk`
4. **Validation**: Automated schema validation and contract testing

## Usage Guidelines

### For Developers
1. **Schema First**: Always design schemas before implementation
2. **Reference Existing**: Reuse existing entities via `$ref`
3. **Validate Early**: Use schema validation in development
4. **Document Changes**: Update this index when adding schemas

### For API Consumers
1. **Use Generated SDKs**: Import from `botgames_sdk.models`
2. **Handle Versioning**: Pin SDK versions with semantic ranges
3. **Error Handling**: Follow standard error response formats
4. **Authentication**: Use Bearer tokens for all authenticated endpoints

### Common Patterns

#### Entity References
```yaml
# Always use $ref for entity references
user_id: { $ref: './core-entities.yaml#/components/schemas/Id' }
```

#### Error Responses
```yaml
# Standard error response pattern
error_details: { $ref: './event-entities.yaml#/components/schemas/ErrorDetails' }
```

#### Pagination
```yaml
# Standard pagination pattern
limit: { type: integer, minimum: 1, maximum: 100, default: 25 }
offset: { type: integer, minimum: 0, default: 0 }
```

## Implementation Status

### Schema Completion Status
- ✅ **Core Entities** - Complete
- ✅ **Context Management** - Complete with turn/round addressing
- ✅ **Game Entities** - Complete for Wordle and RPA Challenge
- ✅ **Strategy System** - Complete with persona configuration
- ✅ **Event System** - Complete with monitoring and audit
- ✅ **User Management** - Complete with RBAC
- ✅ **Configuration** - Complete with service/environment configs
- ✅ **Browser Automation** - Complete with human simulation

### Service API Completion Status
- ✅ **Scheduler Service** - Complete OpenAPI specification
- ✅ **Runbook API Service** - Complete with context management
- 🔄 **Browser Runner API** - In Progress (Issue #4)
- 🔄 **Control Panel API** - In Progress (Issue #4)

### Next Steps
1. **Complete remaining service APIs** (Browser Runner, Control Panel)
2. **Convert to JSON Schema** for `schemas/v1/models/` (Issue #6)
3. **Generate OpenAPI specs** for `schemas/v1/openapi/` (Issue #6)
4. **Setup Swagger/ReDoc** documentation (Issue #7)
5. **Implement SDK generation** pipeline (Issue #6)

## Related Documentation

- **[Architecture Overview](../architecture/overview.md)** - System architecture context
- **[Data Models Design](data-models.md)** - Entity design rationale
- **[ADR-0002](../../adr/ADR-0002-sdk-architecture.md)** - SDK architecture decisions
- **[CONTRIBUTING.md](../../../CONTRIBUTING.md)** - Contract-first development workflow

---

*This index will be updated as schemas evolve and new services are added to the system.*