# Data Models and Entity Design

**Document ID**: SOL-API-001
**Version**: 1.0
**Last Updated**: 2025-01-20
**Satisfies**: [REQ-FUNC-004](../../requirements/functional/system-overview.md), [REQ-FUNC-208](../../requirements/functional/gaming.md), [REQ-FUNC-301](../../requirements/functional/personas.md)

## Overview

The BotGames system data model provides a comprehensive entity framework for automated gameplay orchestration, strategy execution, and human simulation. This document defines the complete data schema that enables type-safe communication between all microservices through the generated SDK.

The data model is designed around **permit-based orchestration**, where all game interactions are coordinated through time-bounded permits that ensure precise timing control and global synchronization across distributed game sessions.

## Responsibilities

### Primary Responsibilities
- Define all entities required for cross-service communication
- Ensure type safety through comprehensive schema validation
- Support the timing-critical permit-based orchestration model
- Enable multi-strategy execution with human simulation personas
- Provide extensible game family abstraction layer

### Secondary Responsibilities
- Support audit logging and event tracking
- Enable comprehensive metrics collection and analysis
- Facilitate debugging and troubleshooting through rich data structures
- Support future extensibility for additional game families

### Out of Scope
- Database implementation details (covered in deployment design)
- Service-specific internal data structures
- Real-time streaming data formats (WebSocket payloads)
- External game platform specific data formats

## Architecture

### High-Level Structure

```mermaid
graph TB
    subgraph "Core Orchestration"
        Session --> Permit
        Permit --> PermitComplete
    end

    subgraph "Runbook Management"
        Runbook --> Play
        Play --> Timing
        Play --> StrategyPlan
    end

    subgraph "Strategy System"
        StrategyOut --> Candidate
        Candidate --> Metrics
        Persona --> StrategyPlan
    end

    subgraph "Game Families"
        TurnPayload --> WordleContext
        TurnPayload --> RPAContext[RPA Context]
    end

    Session --> Runbook
    Permit --> TurnPayload
    StrategyOut --> Persona
```

### Entity Categories

The data model is organized into five primary categories:

1. **Core Orchestration**: Session lifecycle and permit management
2. **Runbook Management**: Game configuration and execution plans
3. **Strategy System**: Multi-strategy execution and human simulation
4. **Game Families**: Game-specific contexts and payloads
5. **Events & Monitoring**: Audit trails and system observability

### Data Flow Patterns

```mermaid
sequenceDiagram
    participant S as Scheduler
    participant R as Runbook API
    participant B as Browser Runner

    S->>R: Session(id, state, lanes)
    R->>S: Runbook(plays, strategy_plan)
    S->>B: Permit(session, payload, timing)
    B->>B: Execute strategies → StrategyOut[]
    B->>B: Apply persona → Selected candidate
    B->>S: PermitComplete(status, results)
    S->>R: Event(stage, data, metrics)
```

## Entity Design Principles

### Type Safety and Validation
- All entities use strict OpenAPI 3.0 schema definitions
- Comprehensive validation rules with explicit constraints
- Consistent use of references ($ref) for entity relationships
- Proper enum definitions for controlled vocabularies

### Extensibility Design
- Game family entities use additionalProperties for family-specific data
- Strategy system supports dynamic strategy registration
- Persona system allows flexible behavioral configuration
- Event system accommodates arbitrary payload data

### Performance Considerations
- Lightweight entity design minimizes serialization overhead
- Flat structure where possible to reduce nested object complexity
- Efficient reference patterns using UUIDs
- Optional fields marked appropriately to minimize payload size

## Core Entity Specifications

### Orchestration Entities

#### Session Entity
```yaml
Session:
  type: object
  required: [id, state, tick_ms, lanes, last_release]
  properties:
    id: { $ref: '#/components/schemas/Id' }
    state: { type: string, enum: [running, paused, completed, canceled] }
    tick_ms: { type: integer, minimum: 1 }
    lanes:
      type: object
      additionalProperties:
        type: object
        required: [min_gap_ms, timeout_ms]
        properties:
          min_gap_ms: { type: integer, minimum: 0 }
          timeout_ms: { type: integer, minimum: 1 }
    last_release:
      type: object
      additionalProperties: { type: number } # monotonic seconds
```

**Design Rationale**: Sessions provide the top-level coordination context with configurable timing lanes for different types of operations (main game actions vs auxiliary tasks like live commentary).

#### Permit Entity
```yaml
Permit:
  type: object
  required: [permit_id, session, runbook, play, round, turn, lane, due_ts, deadline_ts, window_ms, aux_min_ms, payload]
  properties:
    permit_id: { $ref: '#/components/schemas/Id' }
    session: { $ref: '#/components/schemas/Id' }
    runbook: { $ref: '#/components/schemas/Id' }
    play: { type: integer, minimum: 0 }
    round: { type: integer, minimum: 0 }
    turn: { type: integer, minimum: 0 }
    lane: { type: string, enum: [main] }
    due_ts: { type: number }       # monotonic seconds
    deadline_ts: { type: number }  # monotonic seconds
    window_ms: { type: integer, minimum: 1 }
    aux_min_ms: { type: integer, minimum: 0 }
    payload: { $ref: '#/components/schemas/TurnPayload' }
```

**Design Rationale**: Permits enable precise timing control by providing time-bounded execution windows. The permit contains all context needed for autonomous execution without requiring additional service calls.

### Strategy System Entities

#### Persona Entity
```yaml
Persona:
  type: object
  required: [id, mode, seed, weights, policy, style, boldness, likability]
  properties:
    id: { type: string }
    mode: { type: string, enum: [human, machine] }
    seed: { type: integer }
    weights: { type: object, additionalProperties: { type: number } }
    policy:
      type: object
      properties:
        type: { type: string, enum: [argmax, softmax, epsilon_greedy] }
        temperature: { type: number, minimum: 0 }
        epsilon: { type: number, minimum: 0, maximum: 1 }
    style:
      type: object
      properties:
        typing_wpm: { type: integer, minimum: 0 }
        typing_jitter_ms: { type: array, items: { type: integer }, minItems: 2, maxItems: 2 }
        enter_delay_ms: { type: array, items: { type: integer }, minItems: 2, maxItems: 2 }
        backspace_prob: { type: number, minimum: 0, maximum: 1 }
        pause_before_consider_ms: { type: array, items: { type: integer }, minItems: 2, maxItems: 2 }
        mistype_prob: { type: number, minimum: 0, maximum: 1 }
        rare_word_avoid: { type: number, minimum: 0, maximum: 1 }
        obscure_cutoff: { type: number, minimum: 0, maximum: 1 }
    boldness: { type: number, minimum: 0, maximum: 1 }
    likability: { type: number, minimum: 0, maximum: 1 }
```

**Design Rationale**: Personas enable sophisticated human simulation through configurable behavioral parameters covering decision-making policies, typing patterns, and personality traits.

#### Strategy and Candidate System
```yaml
StrategyOut:
  type: object
  required: [strategy, candidates]
  properties:
    strategy: { type: string }   # e.g., entropy, distance, filter
    candidates:
      type: array
      items: { $ref: '#/components/schemas/Candidate' }

Candidate:
  type: object
  required: [word, metrics]
  properties:
    word: { type: string }
    metrics: { $ref: '#/components/schemas/Metrics' }
    sources:
      type: array
      items: { type: string }

Metrics:
  type: object
  required: [conf, lev_last]
  properties:
    conf: { type: number, minimum: 0, maximum: 1 }
    lev_last: { type: number, minimum: 0, maximum: 1 }
    lev_hist: { type: number, minimum: 0, maximum: 1 }
    entropy: { type: number, minimum: 0, maximum: 1 }
    pattern: { type: number, minimum: 0, maximum: 1 }
    freq_rank: { type: number, minimum: 0, maximum: 1 }
    novelty: { type: number, minimum: 0, maximum: 1 }
    risk: { type: number, minimum: 0, maximum: 1 }
```

**Design Rationale**: The strategy system supports multi-strategy execution where each strategy contributes candidates with normalized metrics (0-1 range) enabling strategy fusion through persona-weighted selection.

### Game Family Entities

#### Turn Payload and Game Contexts
```yaml
TurnPayload:
  type: object
  required: [family, variant, url, vars, aux]
  properties:
    family: { type: string, enum: [wordle, rpa_challenge] }
    variant: { type: string }
    url: { type: string, format: uri }
    vars: { type: object, additionalProperties: true }
    aux: { type: array, items: { $ref: '#/components/schemas/AuxSpec' } }

WordleContext:
  type: object
  properties:
    rounds:
      type: array
      items:
        type: object
        required: [k, m, guesses, feedback]
        properties:
          k: { type: integer, minimum: 1 } # word length
          m: { type: integer, minimum: 1 } # max turns
          guesses: { type: array, items: { type: string } }
          feedback: { type: array, items: { type: string } }
          stats:
            type: object
            properties:
              greens: { type: integer, minimum: 0 }
              yellows: { type: integer, minimum: 0 }
              grays: { type: integer, minimum: 0 }
```

**Design Rationale**: Game family entities provide extensible abstractions where family-specific context is encapsulated while maintaining a common interface for cross-game operations.

## Error Handling

### Validation Strategies
- **Schema Validation**: All entities validated against OpenAPI schemas before processing
- **Business Logic Validation**: Service-specific validation for complex business rules
- **Cross-Service Validation**: Contract testing ensures service compatibility

### Error Response Patterns
```yaml
ErrorResponse:
  type: object
  required: [error_code, message, timestamp]
  properties:
    error_code: { type: string }
    message: { type: string }
    timestamp: { type: number }
    details: { type: object, additionalProperties: true }
    request_id: { type: string, format: uuid }
```

## Performance Considerations

### Serialization Optimization
- **Minimal Nesting**: Flat entity structures where possible
- **Reference Patterns**: UUID references instead of embedded objects
- **Optional Fields**: Extensive use of optional fields to minimize payload size
- **Efficient Enums**: String enums for human readability with validation

### Memory Management
- **Stateless Design**: Entities contain all required context
- **Immutable Patterns**: Entities treated as immutable value objects
- **Garbage Collection**: No circular references in entity relationships

### Network Efficiency
- **Compression**: Entities designed for effective JSON compression
- **Caching**: Entity structure supports effective HTTP caching
- **Batch Operations**: Support for bulk entity operations where appropriate

## Security Considerations

### Data Protection
- **No Sensitive Data**: Entities contain no passwords or secrets
- **Audit Support**: All entities include tracking fields for audit trails
- **Access Control**: Entity access controlled at API layer, not entity level

### Privacy Design
- **Data Minimization**: Entities contain only necessary data
- **Anonymization**: User identification through UUIDs only
- **Retention**: Entity design supports automated data retention policies

## Testing Strategy

### Schema Testing
- **Validation Testing**: Comprehensive test suite for schema validation
- **Serialization Testing**: Round-trip serialization validation
- **Contract Testing**: Cross-service contract validation using schemas

### Integration Testing
- **Entity Compatibility**: Test entity compatibility across service versions
- **Performance Testing**: Entity serialization performance under load
- **Error Testing**: Validation error handling and recovery

## Future Enhancements

### Planned Extensions
- **RPA Challenge Context**: Complete context entity for form automation
- **User Management**: User and role entities for authentication
- **Advanced Metrics**: Enhanced strategy performance measurement
- **Plugin Support**: Dynamic entity registration for extensible game families

### Versioning Strategy
- **Schema Versioning**: Semantic versioning for entity schema changes
- **Migration Support**: Entity migration patterns for version upgrades
- **Backward Compatibility**: Compatibility requirements for entity evolution

## References

- [Functional Requirements: System Overview](../../requirements/functional/system-overview.md)
- [Functional Requirements: Gaming](../../requirements/functional/gaming.md)
- [Functional Requirements: Personas](../../requirements/functional/personas.md)
- [Architecture Overview](../architecture/overview.md)
- [SDK Architecture ADR](../../adr/ADR-0002-sdk-architecture.md)

---

## Implementation Notes

### SDK Generation
The entity definitions in this document are used to generate type-safe SDK packages for Python and TypeScript. The generated SDK provides:

- Automatic serialization/deserialization
- Runtime validation
- IDE autocomplete and type checking
- Comprehensive error handling

### Contract-First Development
All services are implemented using the contract-first approach where:

1. Entities are defined first in OpenAPI schemas
2. SDK is generated from schemas
3. Services implement against generated interfaces
4. Contract tests validate service compatibility

This approach ensures type safety and enables independent service development with confident integration.