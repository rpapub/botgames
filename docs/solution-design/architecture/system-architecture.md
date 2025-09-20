# BotGames System Architecture Design

**Document ID**: SOL-ARCH-001
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: [REQ-FUNC-001](../../requirements/functional/system-overview.md)
**Satisfies**: REQ-FUNC-001 through REQ-FUNC-043 (Complete functional system requirements)

## Overview

The BotGames system implements a distributed microservices architecture for orchestrating automated gameplay across multiple game families with realistic human simulation. This design addresses all functional requirements from the system overview while ensuring scalability, maintainability, and performance.

## Architecture

### System Architecture Principles

1. **Microservices Architecture**: Independent, scalable services with clear boundaries
2. **Event-Driven Coordination**: Asynchronous communication for real-time coordination
3. **Contract-First Design**: API specifications drive implementation
4. **Separation of Concerns**: Clear separation between orchestration, execution, and simulation
5. **Resilience by Design**: Circuit breakers, retries, and graceful degradation

### High-Level System Architecture

```mermaid
graph TB
    subgraph "User Interface Layer"
        CP[Control Panel]
        API[REST APIs]
    end

    subgraph "Orchestration Layer"
        SCHED[Scheduler Service]
        RB[Runbook API Service]
        TIMING[Timing Coordinator]
    end

    subgraph "Execution Layer"
        BR[Browser Runner]
        SE[Strategy Engine]
        APS[Actor-Persona System]
    end

    subgraph "Data Layer"
        PG[(PostgreSQL)]
        REDIS[(Redis Cache)]
        FS[(File Storage)]
    end

    subgraph "External Services"
        WL[Word Lists]
        MON[Monitoring]
        AUTH[Authentication]
    end

    CP --> API
    API --> SCHED
    API --> RB

    SCHED --> TIMING
    RB --> SCHED
    RB --> BR

    BR --> SE
    BR --> APS

    SCHED --> PG
    RB --> PG
    BR --> REDIS

    BR --> WL
    SCHED --> MON
    CP --> AUTH
```

### Service Decomposition

#### Orchestration Services

**Scheduler Service** (REQ-FUNC-004, REQ-FUNC-015-021, REQ-FUNC-029-035)
- Session lifecycle management
- Permit issuance and timing coordination
- Global tick coordination with ±10ms precision
- Session pause/resume capabilities
- Error handling and recovery

**Runbook API Service** (REQ-FUNC-002, REQ-FUNC-009-011, REQ-FUNC-036)
- Runbook definition and validation
- Workflow orchestration
- Game family configuration management
- Context and state management
- Integration with execution layer

**Timing Coordinator** (REQ-FUNC-018, REQ-FUNC-031)
- Global tick boundary enforcement
- Permit timing windows
- Drift detection and correction
- Cross-service timing synchronization

#### Execution Services

**Browser Runner Service** (REQ-FUNC-022-028, REQ-FUNC-039)
- Web browser automation via Playwright
- Game family handlers (Wordle, RPA Challenge)
- DOM interaction and state detection
- Action execution with human simulation timing
- Screenshot and debugging capabilities

**Strategy Engine** (REQ-FUNC-025)
- Pure strategy function execution
- Multi-strategy candidate generation
- Strategy selection algorithms
- Performance optimization and caching

**Actor-Persona System** (REQ-FUNC-005, REQ-FUNC-026)
- Human behavior simulation
- Persona configuration and management
- Realistic timing patterns
- Error injection and correction patterns
- Behavioral plausibility validation

#### User Interface Services

**Control Panel** (REQ-FUNC-006-014)
- Web-based user interface
- Real-time session monitoring
- Runbook creation and management
- System configuration
- Data export and analysis tools

### Data Architecture

#### Primary Data Stores

**PostgreSQL Database**
- Sessions and session state
- Runbook definitions and configurations
- Permit lifecycle tracking
- User management and authentication
- Audit logs and compliance data

**Redis Cache**
- Real-time session state
- Permit queues and timing data
- Strategy function caching
- Browser context caching
- Performance metrics buffer

**File Storage**
- Game screenshots and artifacts
- Exported data and reports
- Configuration templates
- Log file archives

#### Data Flow Patterns

```mermaid
sequenceDiagram
    participant U as User
    participant CP as Control Panel
    participant RB as Runbook API
    participant SCHED as Scheduler
    participant BR as Browser Runner
    participant DB as Database

    U->>CP: Create runbook
    CP->>RB: Store runbook definition
    RB->>DB: Persist runbook data

    U->>CP: Start session
    CP->>SCHED: Initialize session
    SCHED->>DB: Create session record

    loop Game Execution
        SCHED->>BR: Issue permit
        BR->>BR: Execute game actions
        BR->>SCHED: Report completion
        SCHED->>DB: Update session state
    end

    SCHED->>CP: Session complete
    CP->>U: Display results
```

## Implementation

### Service Implementation Strategy

#### Technology Stack
- **Programming Language**: Python 3.12+ with FastAPI
- **Database**: PostgreSQL 15+ with SQLAlchemy async
- **Cache**: Redis 7+ for real-time data
- **Message Queue**: Redis Streams for event coordination
- **Browser Automation**: Playwright for cross-browser support
- **Monitoring**: Prometheus + Grafana for metrics
- **Deployment**: Docker containers with Kubernetes orchestration

#### API Design Patterns

**RESTful APIs** for synchronous operations:
- Session management
- Runbook CRUD operations
- Configuration management
- Data export

**Event Streaming** for asynchronous coordination:
- Permit lifecycle events
- Session state changes
- Error and recovery events
- Metrics and monitoring data

#### Communication Patterns

```python
# REST API example - Session management
@app.post("/sessions", response_model=SessionResponse)
async def create_session(
    session_request: SessionRequest,
    db: AsyncSession = Depends(get_db)
) -> SessionResponse:
    """Create new game session."""
    pass

# Event streaming example - Permit coordination
async def handle_permit_granted(event: PermitGrantedEvent):
    """React to permit grant with browser action preparation."""
    browser_context = await prepare_browser_context(event.session_id)
    await strategy_service.prepare_execution(event.permit_id, browser_context)
```

### Service Integration Patterns

#### Circuit Breaker Pattern
```python
@circuit_breaker(failure_threshold=5, timeout=10)
async def call_external_service(request):
    """Call external service with circuit breaker protection."""
    pass
```

#### Retry Pattern
```python
@retry(max_attempts=3, backoff=exponential_backoff)
async def browser_action_with_retry(action):
    """Execute browser action with exponential backoff retry."""
    pass
```

#### Health Check Pattern
```python
@app.get("/health")
async def health_check():
    """Service health check endpoint."""
    return {
        "status": "healthy",
        "database": await check_database_connection(),
        "redis": await check_redis_connection(),
        "external_services": await check_external_services()
    }
```

### Error Handling and Resilience

#### Service-Level Error Handling (REQ-FUNC-041-043)

**Game Interaction Errors**:
- Page load failure detection and retry
- Game state validation and recovery
- Network timeout handling
- Game rule change adaptation

**System Error Recovery**:
- Service failure isolation
- Automatic service restart
- State preservation during failures
- Graceful degradation under load

**User Error Prevention**:
- Input validation and sanitization
- Configuration validation before execution
- Clear error messaging and guidance
- Undo/rollback capabilities

#### Monitoring and Alerting

```python
# Performance metrics collection
@metrics.timer('browser_action_duration')
@metrics.counter('browser_action_attempts')
async def execute_browser_action(action: BrowserAction):
    """Execute browser action with metrics collection."""
    pass

# Error tracking and alerting
@error_tracker.capture_exception
async def handle_critical_error(error: Exception, context: dict):
    """Capture and alert on critical system errors."""
    pass
```

### Performance Architecture

#### Scalability Targets (Referenced from REQ-PERF-001)
- **Concurrent Sessions**: 1000+ simultaneous game sessions
- **Permit Throughput**: 10,000+ permits per minute
- **Response Times**: <500ms for API calls, <1000ms for strategy execution
- **Browser Actions**: <50ms overhead for human simulation

#### Performance Optimization Strategies

**Horizontal Scaling**:
- Stateless service design for easy scaling
- Load balancing across service instances
- Database read replicas for query distribution
- Redis clustering for cache scaling

**Caching Strategies**:
- Strategy function result caching
- Browser context caching
- Database query result caching
- CDN for static assets

**Resource Optimization**:
- Connection pooling for database and external services
- Async I/O for concurrent request handling
- Memory-efficient data structures
- Garbage collection tuning

### Security Architecture

#### Authentication and Authorization
- JWT-based authentication
- Role-based access control (RBAC)
- API key management for service-to-service communication
- Session timeout and refresh token management

#### Data Security
- Encryption at rest for sensitive data
- TLS/SSL for all network communication
- Input validation and sanitization
- SQL injection prevention through parameterized queries

#### Operational Security
- Service isolation through containerization
- Network segmentation and firewall rules
- Audit logging for all user actions
- Regular security scanning and updates

## Integration with External Services

### Browser Integration (REQ-FUNC-039)
```python
# Playwright browser management
class BrowserManager:
    async def create_browser_context(self, persona: Persona) -> BrowserContext:
        """Create isolated browser context with persona settings."""
        context = await self.browser.new_context(
            viewport=persona.viewport_size,
            user_agent=persona.user_agent,
            timezone_id=persona.timezone
        )
        return context
```

### External Service Integration (REQ-FUNC-040)
```python
# Word list service integration
class WordListService:
    async def get_word_list(self, game_variant: str) -> list[str]:
        """Fetch word list for specific game variant."""
        pass

# Monitoring integration
class MonitoringService:
    async def send_metrics(self, metrics: dict):
        """Send performance metrics to monitoring system."""
        pass
```

### Game Family Extensibility

#### Game Family Handler Interface
```python
class GameFamilyHandler(ABC):
    """Abstract base class for game family handlers."""

    @abstractmethod
    async def detect_game_state(self, page: Page) -> GameState:
        """Detect current game state from page."""
        pass

    @abstractmethod
    async def execute_action(
        self,
        action: GameAction,
        page: Page,
        persona: Persona
    ) -> ActionResult:
        """Execute game action with human simulation."""
        pass
```

#### Wordle Family Handler
```python
class WordleHandler(GameFamilyHandler):
    """Handler for Wordle-family games."""

    async def detect_game_state(self, page: Page) -> WordleGameState:
        """Extract Wordle game state from DOM."""
        pass

    async def submit_guess(
        self,
        guess: str,
        page: Page,
        persona: Persona
    ) -> WordleResult:
        """Submit word guess with human typing simulation."""
        pass
```

## Future Extensibility

### New Game Family Integration
1. **Handler Implementation**: Create new GameFamilyHandler subclass
2. **Strategy Functions**: Implement game-specific strategy functions
3. **Configuration Schema**: Define game configuration parameters
4. **Testing Suite**: Comprehensive test coverage for new family

### Advanced Features
- **Machine Learning Integration**: AI-powered strategy optimization
- **Advanced Analytics**: Behavioral pattern analysis and optimization
- **Multi-Region Deployment**: Geographic distribution for performance
- **Advanced Human Simulation**: ML-based behavioral modeling

## Conclusion

This architecture design provides a robust, scalable foundation for the BotGames system that fully addresses all functional requirements while maintaining flexibility for future enhancements. The microservices architecture ensures independent scaling and maintenance, while the event-driven communication patterns enable real-time coordination across services.

The design emphasizes performance, reliability, and human simulation accuracy, creating a platform capable of sophisticated game automation that maintains realistic human behavioral patterns.

---

*This architecture design serves as the foundational specification for implementing the complete BotGames system.*