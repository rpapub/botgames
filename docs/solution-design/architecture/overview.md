# Architecture Overview

**Document ID**: SOL-ARCH-001
**Version**: 1.0
**Last Updated**: 2025-01-20
**Satisfies**: [REQ-FUNC-001](../../requirements/functional/system-overview.md), [REQ-PERF-001](../../requirements/non-functional/performance.md)

## Architecture Summary

The BotGames system implements a **microservices architecture** with **event-driven coordination** and **contract-first development** using generated SDKs.

## Architectural Principles

### Service Isolation
- **No shared business logic**: Services communicate only via HTTP APIs
- **Generated models**: Shared data models generated from schemas
- **Independent deployment**: Services can be deployed and scaled independently
- **Fault isolation**: Service failures don't cascade

### Contract-First Development
- **Schema-driven**: All interfaces defined in JSON Schema + OpenAPI
- **Generated SDKs**: Type-safe models and clients generated from contracts
- **Backward compatibility**: Semantic versioning with compatibility rules
- **Validation**: Runtime validation at service boundaries

### Timing-Driven Architecture
- **Global tick coordination**: All activities aligned to global tick boundaries
- **Permit-based execution**: Time-bounded execution windows
- **Lane separation**: Main execution vs auxiliary operations
- **Deterministic scheduling**: Reproducible execution ordering

## System Architecture

```mermaid
graph TB
    UI[Control Panel<br/>HTMX + Jinja] --> RBAPI[Runbook API<br/>FastAPI]
    RBAPI --> SCHED[Scheduler<br/>FastAPI]
    RBAPI --> RUNNER[Browser Runner<br/>FastAPI + Playwright]
    RUNNER --> GAMES[Web Games<br/>External Sites]

    SDK[BotGames SDK<br/>Generated Models + Clients]
    SCHED -.-> SDK
    RBAPI -.-> SDK
    RUNNER -.-> SDK
    UI -.-> SDK

    SCHEMAS[JSON Schemas<br/>+ OpenAPI Specs] --> SDK

    subgraph "External"
        GAMES
    end

    subgraph "Core Services"
        SCHED
        RBAPI
        RUNNER
    end

    subgraph "User Interface"
        UI
    end

    subgraph "Contracts"
        SCHEMAS
        SDK
    end
```

## Service Architecture

### Scheduler Service
**Responsibility**: Session and permit management with timing coordination

```mermaid
graph LR
    subgraph "Scheduler"
        API[API Layer<br/>FastAPI Routes]
        DOMAIN[Domain Layer<br/>Session + Permit Logic]
        STORAGE[Storage Layer<br/>In-Memory State]

        API --> DOMAIN
        DOMAIN --> STORAGE
    end

    EXT[External Services] --> API
    API --> EXT
```

**Key Components**:
- **Session Manager**: Tracks runbook execution state
- **Permit Engine**: Issues time-bounded execution permits
- **Tick Coordinator**: Aligns all activities to global tick
- **Lane Manager**: Separates main and auxiliary execution

### Runbook API Service
**Responsibility**: Runbook orchestration and runner coordination

```mermaid
graph LR
    subgraph "Runbook API"
        API[API Layer<br/>FastAPI Routes]
        DOMAIN[Domain Layer<br/>Runbook Logic]
        SCHED_ADAPTER[Scheduler Adapter<br/>HTTP Client]

        API --> DOMAIN
        DOMAIN --> SCHED_ADAPTER
    end

    RUNNER[Browser Runner] --> API
    API --> SCHED_ADAPTER
    SCHED_ADAPTER --> SCHEDULER[Scheduler Service]
```

**Key Components**:
- **Runbook Manager**: Stores and validates runbook definitions
- **Turn Coordinator**: Sequences turns across mixed game families
- **Long-Poll Handler**: Provides work to runners via long-polling
- **Permit Broker**: Mediates permit requests with Scheduler

### Browser Runner Service
**Responsibility**: Browser automation and strategy execution

```mermaid
graph LR
    subgraph "Browser Runner"
        API[API Layer<br/>Status Endpoints]
        RUNNER[Runner Engine<br/>Coordination Logic]
        HANDLERS[Family Handlers<br/>Game-Specific Logic]
        STRATEGIES[Strategy Engine<br/>Pure Functions]
        ACTORS[Actor Engine<br/>Human Simulation]
        BROWSER[Browser Adapter<br/>Playwright Integration]

        API --> RUNNER
        RUNNER --> HANDLERS
        HANDLERS --> STRATEGIES
        HANDLERS --> ACTORS
        HANDLERS --> BROWSER
    end

    RBAPI[Runbook API] --> API
    BROWSER --> GAMES[Web Games]
```

**Key Components**:
- **Family Handlers**: Wordle, RPA Challenge game automation
- **Strategy Engine**: Pure functions for game decision-making
- **Actor Engine**: Human-like interaction simulation
- **Browser Manager**: Playwright browser lifecycle management

### Control Panel Service
**Responsibility**: Web UI for system management

```mermaid
graph LR
    subgraph "Control Panel"
        API[API Layer<br/>FastAPI Routes]
        TEMPLATES[Template Engine<br/>Jinja2]
        STATIC[Static Assets<br/>CSS + JS]
        ADAPTERS[Service Adapters<br/>HTTP Clients]

        API --> TEMPLATES
        API --> ADAPTERS
    end

    BROWSER[User Browser] --> API
    ADAPTERS --> SERVICES[Backend Services]
```

**Key Components**:
- **Session Dashboard**: Monitor and control sessions
- **Runbook Editor**: Create and modify runbooks
- **Status Monitor**: Real-time system health display
- **Service Proxies**: HTTP clients for backend services

## Data Architecture

### Data Flow
```mermaid
graph TD
    USER[User] --> UI[Control Panel]
    UI --> RBAPI[Runbook API]
    RBAPI --> SCHED[Scheduler]
    SCHED --> RBAPI
    RBAPI --> RUNNER[Browser Runner]
    RUNNER --> GAMES[Web Games]
    GAMES --> RUNNER
    RUNNER --> RBAPI

    RUNNER --> EVENTS[Event Stream]
    EVENTS --> UI
```

### State Management
- **Scheduler**: Session state, permit queue, timing state
- **Runbook API**: Runbook definitions, execution progress
- **Browser Runner**: Browser state, strategy state, metrics
- **Control Panel**: UI state, user preferences

### Data Persistence
- **Phase 1**: In-memory storage for all services
- **Phase 2**: Persistent storage for session data and runbooks
- **Phase 3**: Metrics database for analytics

## Communication Patterns

### Synchronous Communication
- **HTTP REST APIs**: Primary service-to-service communication
- **Request-Response**: Real-time coordination and control
- **Load Balancing**: Round-robin across service instances

### Asynchronous Communication
- **Long-Polling**: Runner coordination with Runbook API
- **Event Streaming**: Status updates and monitoring (future)
- **Background Tasks**: Metrics collection and cleanup

### Protocol Specifications
- **HTTP/1.1**: Standard REST APIs
- **JSON**: Data serialization format
- **WebDriver**: Browser automation protocol
- **Server-Sent Events**: Real-time UI updates (future)

## Deployment Architecture

### Container Strategy
```mermaid
graph TB
    subgraph "Docker Containers"
        SCHED_C[Scheduler<br/>Container]
        RBAPI_C[Runbook API<br/>Container]
        RUNNER_C[Browser Runner<br/>Container]
        UI_C[Control Panel<br/>Container]
    end

    subgraph "Infrastructure"
        LB[Load Balancer]
        NET[Container Network]
        VOL[Shared Volumes]
    end

    LB --> SCHED_C
    LB --> RBAPI_C
    LB --> RUNNER_C
    LB --> UI_C

    SCHED_C --> NET
    RBAPI_C --> NET
    RUNNER_C --> NET
    UI_C --> NET
```

### Scaling Strategy
- **Horizontal Scaling**: Add service instances behind load balancer
- **Vertical Scaling**: Increase container resources per instance
- **Auto-Scaling**: Scale based on CPU/memory utilization
- **Session Affinity**: Route browser sessions to same runner

## Security Architecture

### Authentication & Authorization
- **Service-to-Service**: X-Token header authentication
- **User Access**: Session-based authentication via Control Panel
- **Role-Based Access**: Admin, operator, viewer roles

### Network Security
- **Service Mesh**: Encrypted service-to-service communication
- **API Gateway**: Single entry point with rate limiting
- **Container Network**: Isolated container networking

### Data Security
- **Encryption at Rest**: Sensitive configuration data
- **Encryption in Transit**: HTTPS for all external communication
- **Secret Management**: External secret store integration

## Quality Attributes

### Reliability
- **Fault Tolerance**: Service failures don't cascade
- **Circuit Breakers**: Prevent cascading failures
- **Health Checks**: Continuous service health monitoring
- **Graceful Degradation**: Reduced functionality during partial failures

### Performance
- **Response Time**: <100ms for critical operations
- **Throughput**: 1000 concurrent sessions
- **Resource Efficiency**: <100MB per session
- **Caching**: Aggressive caching of static data

### Maintainability
- **Modular Design**: Clear service boundaries
- **Contract Versioning**: Backward-compatible API evolution
- **Observability**: Comprehensive logging and metrics
- **Documentation**: Auto-generated API documentation

## Technology Stack

### Core Technologies
- **Python 3.12+**: Programming language
- **FastAPI**: Web framework
- **Pydantic**: Data validation and serialization
- **Playwright**: Browser automation
- **HTTPX**: HTTP client library

### Development Tools
- **uv**: Python package management
- **Ruff**: Linting and formatting
- **mypy**: Type checking
- **pytest**: Testing framework
- **PowerShell Core**: Cross-platform scripting

### Infrastructure
- **Docker**: Containerization
- **Docker Compose**: Local development
- **Kubernetes**: Production orchestration (future)
- **Prometheus**: Metrics collection (future)

## Migration and Evolution

### Phase 1: Foundation (Current)
- Core services with in-memory state
- Basic browser automation
- Development environment setup

### Phase 2: Production Ready
- Persistent storage integration
- Comprehensive monitoring
- Production deployment pipeline

### Phase 3: Advanced Features
- Real-time collaboration
- Advanced analytics
- Multi-tenant support

## Acceptance Criteria

### Architecture Validation
- **AC-ARCH-001**: Services deploy independently without downtime
- **AC-ARCH-002**: Service failures isolated and don't cascade
- **AC-ARCH-003**: All communication via defined HTTP APIs

### Performance Validation
- **AC-ARCH-004**: System supports 1000 concurrent sessions
- **AC-ARCH-005**: Response times meet specified targets
- **AC-ARCH-006**: Resource utilization within defined limits

### Maintainability Validation
- **AC-ARCH-007**: New service can be added without modifying existing services
- **AC-ARCH-008**: API changes maintain backward compatibility
- **AC-ARCH-009**: Full system can be deployed from scratch in <30 minutes