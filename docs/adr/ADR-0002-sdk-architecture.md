# ADR-0002: Generated SDK for Inter-Service Communication

## Status

**ACCEPTED** - 2025-01-20

## Context

The BotGames architecture requires strict service isolation while avoiding code duplication across microservices. We need to decide how services should share common data models and API contracts.

### Initial Requirement
- **Original**: "No shared imports between services; communicate only via JSON over HTTP"
- **Problem**: This leads to significant duplication of Pydantic models across all services
- **Maintenance Burden**: Manual synchronization of identical models across 4+ services

### Options Considered

1. **Pure Duplication**: Each service maintains its own copy of all models
   - ✅ Complete isolation
   - ❌ High maintenance burden
   - ❌ Risk of model drift
   - ❌ No compile-time safety between services

2. **Shared Package**: Direct import of shared business logic package
   - ✅ No duplication
   - ❌ Tight coupling between services
   - ❌ Deployment coordination required
   - ❌ Violates microservice boundaries

3. **Generated SDK**: Generate models and clients from schemas (SELECTED)
   - ✅ Single source of truth (schemas)
   - ✅ Type safety without coupling
   - ✅ Services can adopt incrementally
   - ✅ Contract-first development
   - ⚠️ Build complexity

## Decision

**We will use a generated SDK approach with strict boundaries.**

### SDK Contents (ALLOWED)
- **Generated Models**: Pydantic classes from JSON schemas
- **Generated API Clients**: HTTP clients from OpenAPI specs
- **Pure Utilities**: Timing functions, validation helpers, constants
- **Common Enums/Types**: Status codes, error types

### SDK Boundaries (FORBIDDEN)
- **Business Logic**: Strategy implementations, domain rules
- **Service Configuration**: Settings, environment variables
- **Database Models**: ORM entities, migrations
- **Implementation Details**: Service-specific code

## Implementation

### Directory Structure
```
schemas/v1/
├── models/
│   ├── permit.json
│   ├── session.json
│   └── runbook.json
└── openapi/
    ├── scheduler.yaml
    ├── runbook-api.yaml
    └── runner.yaml

sdk/
└── src/botgames_sdk/
    ├── models/          # Generated from schemas/v1/models/
    ├── clients/         # Generated from schemas/v1/openapi/
    └── core/           # Hand-written utilities only
```

### Generation Pipeline
- **Input**: JSON Schema + OpenAPI specifications
- **Output**: Typed Python models and HTTP clients
- **Trigger**: `make sdk` or `pwsh scripts/generate-sdk.ps1`
- **Validation**: Generated code must pass mypy --strict

### Versioning Strategy
- **Schema Versions**: Semantic versioning (v1.0.0, v1.1.0, v2.0.0)
- **SDK Versions**: Track schema versions
- **Service Pinning**: `botgames-sdk~=1.0.0` (compatible minor versions)
- **Breaking Changes**: Require major version bump

### Service Adoption
Services SHOULD use generated models but MAY bypass for specific needs:

```python
# Recommended: Use generated models
from botgames_sdk.models import Permit, Session
from botgames_sdk.clients.scheduler import SchedulerClient

# Allowed: Bypass SDK for specific needs
import httpx
# Custom HTTP client with manual validation
```

## Consequences

### Positive
- **Reduced Duplication**: Common models defined once in schemas
- **Type Safety**: Compile-time checking of inter-service contracts
- **Contract-First**: Forces explicit API design before implementation
- **Gradual Adoption**: Services can migrate incrementally
- **Version Independence**: Services upgrade SDK independently

### Negative
- **Build Complexity**: Requires generation pipeline in CI/CD
- **Generated Code Quality**: May not be perfectly idiomatic Python
- **Debug Overhead**: Generated code can be harder to trace
- **Schema Limitations**: Not all patterns expressible in JSON Schema/OpenAPI

### Risks & Mitigations

**Risk**: SDK becomes dumping ground for shared code
**Mitigation**: Strict boundaries enforced by code review and automated checks

**Risk**: Services become coupled through SDK versions
**Mitigation**: Semantic versioning with backward compatibility rules

**Risk**: Generated code doesn't match Python conventions
**Mitigation**: Customize generation templates and post-processing

## Migration Path

### Phase 1: Schema Definition
- Define core models in `schemas/v1/models/`
- Create OpenAPI specs in `schemas/v1/openapi/`
- Setup generation pipeline

### Phase 2: SDK Generation
- Generate initial SDK package
- Publish to internal package registry
- Create usage documentation

### Phase 3: Service Migration
- Update services one-by-one to use SDK models
- Maintain backward compatibility during transition
- Remove duplicated model definitions

### Phase 4: Client Generation
- Generate typed HTTP clients from OpenAPI
- Update services to use generated clients (optional)
- Deprecate manual HTTP client code

## Monitoring

- **SDK Adoption**: Track which services use which SDK versions
- **Schema Evolution**: Monitor breaking vs non-breaking changes
- **Generation Success**: Ensure pipeline reliability
- **Type Safety**: Measure mypy compliance across services

## References

- [Architecture Overview](./solution-design/architecture/overview.md#sdk-architecture)
- [CONTRIBUTING.md Contract-First Development](../CONTRIBUTING.md#contract-first-development)
- [API-microservice.json Design Decisions](./solution-design/architecture/API-microservice.json)