# Scheduler Component Design

**Document ID**: SOL-COMP-001
**Version**: 1.0
**Last Updated**: 2025-01-20
**Satisfies**: [REQ-FUNC-100](../../requirements/functional/timing.md), [REQ-PERF-001](../../requirements/non-functional/performance.md)

## Component Overview

The Scheduler service manages session lifecycle, permit issuance, and global timing coordination for the BotGames system.

## Responsibilities

### Primary Responsibilities
- **Session Management**: Track runbook execution state and lifecycle
- **Permit Issuance**: Grant time-bounded execution windows
- **Timing Coordination**: Maintain global tick alignment
- **Lane Management**: Coordinate main and auxiliary execution lanes

### Secondary Responsibilities
- **State Persistence**: Maintain session and permit state
- **Performance Monitoring**: Track timing metrics and violations
- **Error Recovery**: Handle timing failures and service restarts

## Architecture

### Component Structure
```mermaid
graph TB
    subgraph "Scheduler Service"
        API[API Layer]
        DOMAIN[Domain Layer]
        STORAGE[Storage Layer]

        subgraph "API Layer"
            ROUTES[FastAPI Routes]
            AUTH[Authentication]
            VALIDATION[Request Validation]
        end

        subgraph "Domain Layer"
            SESSION_MGR[Session Manager]
            PERMIT_ENGINE[Permit Engine]
            TICK_COORD[Tick Coordinator]
            LANE_MGR[Lane Manager]
        end

        subgraph "Storage Layer"
            SESSION_STORE[Session Store]
            PERMIT_STORE[Permit Store]
            CONFIG_STORE[Config Store]
        end

        API --> DOMAIN
        DOMAIN --> STORAGE
    end

    EXT[External Services] --> API
```

### Data Flow
```mermaid
sequenceDiagram
    participant RB as Runbook API
    participant SCH as Scheduler
    participant SM as Session Manager
    participant PE as Permit Engine
    participant TC as Tick Coordinator

    RB->>+SCH: POST /v1/permits/request
    SCH->>+SM: Validate session
    SM-->>-SCH: Session valid
    SCH->>+TC: Get next tick boundary
    TC-->>-SCH: next_tick_ts
    SCH->>+PE: Calculate permit timing
    PE-->>-SCH: due_ts, deadline_ts
    SCH->>+PE: Issue permit
    PE-->>-SCH: Permit granted
    SCH-->>-RB: Permit response

    Note over RB,SCH: Later...
    RB->>+SCH: POST /v1/permits/{id}/complete
    SCH->>+PE: Complete permit
    PE->>SM: Update session state
    PE-->>-SCH: Completion recorded
    SCH-->>-RB: Completion acknowledged
```

## API Design

### Endpoints

#### Permit Management
```http
POST /v1/permits/request
Content-Type: application/json

{
  "session": "session-123",
  "runbook": "runbook-456",
  "play": 0,
  "turn": 1,
  "lane": "main",
  "window_ms": 1200,
  "aux_budget_ms": 400
}
```

```http
HTTP/1.1 200 OK
Content-Type: application/json

{
  "permit": "permit-789",
  "session": "session-123",
  "runbook": "runbook-456",
  "play": 0,
  "turn": 1,
  "lane": "main",
  "due_ts": 1234567890.123,
  "deadline_ts": 1234567891.323,
  "window_ms": 1200,
  "aux_budget_ms": 400,
  "payload": {
    "family": "wordle",
    "variant": "botdle",
    "url": "https://botdle.example/",
    "vars": {...}
  }
}
```

#### Session Control
```http
POST /v1/sessions/{session_id}/pause
X-Token: auth-token

{}
```

```http
POST /v1/sessions/{session_id}/resume
X-Token: auth-token

{}
```

```http
GET /v1/sessions/{session_id}

{
  "session_id": "session-123",
  "runbook_id": "runbook-456",
  "status": "running",
  "tick_ms": 1000,
  "created_at": "2024-01-01T00:00:00Z",
  "current_play": 0,
  "current_turn": 5,
  "permits_issued": 15,
  "permits_completed": 12
}
```

### Error Responses
```http
HTTP/1.1 400 Bad Request
{
  "error": "invalid_session",
  "message": "Session not found or invalid",
  "session_id": "session-123"
}
```

```http
HTTP/1.1 429 Too Many Requests
{
  "error": "rate_limit_exceeded",
  "message": "Too many permit requests",
  "retry_after": 1.5
}
```

## Domain Model

### Session Model
```python
class Session:
    session_id: str
    runbook_id: str
    status: SessionStatus  # pending, running, paused, completed, error
    tick_ms: int
    created_at: datetime
    started_at: Optional[datetime]
    paused_at: Optional[datetime]
    completed_at: Optional[datetime]
    current_play: int
    current_turn: int
    lanes: Dict[str, LaneState]  # main, aux
    config: SessionConfig
```

### Permit Model
```python
class Permit:
    permit_id: str
    session_id: str
    runbook_id: str
    play: int
    turn: int
    lane: LaneType  # main, aux
    status: PermitStatus  # pending, active, completed, timeout, error
    due_ts: float  # monotonic time
    deadline_ts: float  # monotonic time
    window_ms: int
    aux_budget_ms: int
    issued_at: float
    completed_at: Optional[float]
    payload: Dict[str, Any]
```

### Lane State Model
```python
class LaneState:
    lane: LaneType
    last_permit_ts: Optional[float]
    min_gap_ms: int
    active_permits: Set[str]
    completed_permits: int
    timeout_permits: int
    error_permits: int
```

## Core Algorithms

### Permit Timing Calculation
```python
def calculate_permit_timing(
    session: Session,
    lane: LaneType,
    requested_window_ms: Optional[int] = None
) -> Tuple[float, float]:
    """Calculate due_ts and deadline_ts for a permit."""

    # Get current monotonic time
    now = time.monotonic()

    # Calculate next tick boundary
    tick_s = session.tick_ms / 1000.0
    next_tick = math.ceil(now / tick_s) * tick_s

    # Apply lane-specific minimum gap
    lane_state = session.lanes[lane.value]
    min_gap_s = lane_state.min_gap_ms / 1000.0

    earliest_due = next_tick
    if lane_state.last_permit_ts:
        earliest_due = max(next_tick, lane_state.last_permit_ts + min_gap_s)

    # Calculate deadline
    window_ms = requested_window_ms or session.config.default_window_ms
    deadline_ts = earliest_due + (window_ms / 1000.0)

    return earliest_due, deadline_ts
```

### Session State Machine
```python
class SessionStatus(Enum):
    PENDING = "pending"
    RUNNING = "running"
    PAUSED = "paused"
    COMPLETED = "completed"
    ERROR = "error"

def transition_session_state(
    session: Session,
    action: str
) -> SessionStatus:
    """Handle session state transitions."""

    current = session.status

    transitions = {
        (SessionStatus.PENDING, "start"): SessionStatus.RUNNING,
        (SessionStatus.RUNNING, "pause"): SessionStatus.PAUSED,
        (SessionStatus.PAUSED, "resume"): SessionStatus.RUNNING,
        (SessionStatus.RUNNING, "complete"): SessionStatus.COMPLETED,
        (SessionStatus.PAUSED, "complete"): SessionStatus.COMPLETED,
        # Error transitions from any state
        ("*", "error"): SessionStatus.ERROR,
    }

    key = (current, action)
    if key in transitions:
        return transitions[key]
    elif ("*", action) in transitions:
        return transitions[("*", action)]
    else:
        raise InvalidTransitionError(f"Invalid transition: {current} + {action}")
```

## Storage Design

### In-Memory Storage (Phase 1)
```python
class MemorySchedulerStorage:
    def __init__(self):
        self.sessions: Dict[str, Session] = {}
        self.permits: Dict[str, Permit] = {}
        self.session_permits: Dict[str, Set[str]] = {}  # session_id -> permit_ids
        self._lock = asyncio.Lock()

    async def store_session(self, session: Session) -> None:
        async with self._lock:
            self.sessions[session.session_id] = session
            if session.session_id not in self.session_permits:
                self.session_permits[session.session_id] = set()

    async def store_permit(self, permit: Permit) -> None:
        async with self._lock:
            self.permits[permit.permit_id] = permit
            self.session_permits[permit.session_id].add(permit.permit_id)
```

### Persistent Storage (Phase 2)
- **Database**: PostgreSQL for ACID compliance
- **Session Table**: Store session state and configuration
- **Permits Table**: Store permit lifecycle and timing
- **Indexes**: Optimize for session and permit lookups

## Configuration

### Service Configuration
```python
class SchedulerSettings(BaseSettings):
    # Server settings
    host: str = "127.0.0.1"
    port: int = 8001

    # Timing settings
    tick_ms: int = 1000
    tick_tolerance_ms: int = 10

    # Lane settings
    main_lane_min_gap_ms: int = 100
    aux_lane_min_gap_ms: int = 50
    default_window_ms: int = 1200
    default_aux_budget_ms: int = 400

    # Performance settings
    max_permits_per_session: int = 1000
    permit_cleanup_interval_s: int = 300

    # Security
    auth_token: str = "dev-token"
    require_auth: bool = True
```

## Error Handling

### Error Categories
1. **Validation Errors**: Invalid request parameters
2. **State Errors**: Invalid session state for operation
3. **Timing Errors**: Clock synchronization issues
4. **Resource Errors**: Resource exhaustion
5. **Network Errors**: Communication failures

### Error Recovery
```python
async def handle_permit_request_error(
    error: Exception,
    request: PermitRequest
) -> PermitResponse:
    """Handle errors during permit request processing."""

    if isinstance(error, SessionNotFoundError):
        # Create session if it doesn't exist
        session = await create_default_session(request.session)
        return await process_permit_request(request, session)

    elif isinstance(error, ClockSkewError):
        # Resynchronize clock and retry
        await synchronize_clock()
        return await process_permit_request(request)

    elif isinstance(error, ResourceExhaustedError):
        # Return retry-after response
        raise HTTPException(
            status_code=429,
            detail="Resource exhausted",
            headers={"Retry-After": "5"}
        )

    else:
        # Log and propagate unexpected errors
        logger.exception("Unexpected error processing permit request")
        raise
```

## Performance Optimizations

### Permit Queue Optimization
```python
import heapq
from dataclasses import dataclass

@dataclass
class QueuedPermit:
    due_ts: float
    permit_id: str

    def __lt__(self, other):
        return self.due_ts < other.due_ts

class PermitQueue:
    def __init__(self):
        self._heap: List[QueuedPermit] = []
        self._cancelled: Set[str] = set()

    def enqueue(self, permit: Permit) -> None:
        heapq.heappush(self._heap, QueuedPermit(permit.due_ts, permit.permit_id))

    def get_ready_permits(self, now: float) -> List[str]:
        ready = []
        while self._heap and self._heap[0].due_ts <= now:
            queued = heapq.heappop(self._heap)
            if queued.permit_id not in self._cancelled:
                ready.append(queued.permit_id)
        return ready
```

### Caching Strategy
- **Session Cache**: LRU cache for active sessions
- **Configuration Cache**: Cache runbook configurations
- **Timing Cache**: Cache tick calculations

## Monitoring and Metrics

### Key Metrics
```python
# Timing metrics
permit_request_duration = Histogram("permit_request_duration_seconds")
tick_alignment_error = Histogram("tick_alignment_error_ms")
permit_queue_size = Gauge("permit_queue_size")

# Throughput metrics
permits_issued_total = Counter("permits_issued_total")
permits_completed_total = Counter("permits_completed_total")
sessions_active = Gauge("sessions_active")

# Error metrics
permit_errors_total = Counter("permit_errors_total", ["error_type"])
session_state_errors_total = Counter("session_state_errors_total")
```

### Health Checks
```python
async def health_check() -> Dict[str, Any]:
    """Comprehensive health check for scheduler service."""

    checks = {
        "service": "healthy",
        "timestamp": time.time(),
        "uptime": time.monotonic() - start_time,
        "sessions_active": len(storage.sessions),
        "permits_pending": get_pending_permits_count(),
        "tick_drift": calculate_tick_drift(),
        "memory_usage": get_memory_usage(),
    }

    # Check for critical issues
    if checks["tick_drift"] > 100:  # >100ms drift
        checks["service"] = "degraded"
        checks["warnings"] = ["High tick drift detected"]

    if checks["memory_usage"] > 0.9:  # >90% memory
        checks["service"] = "degraded"
        checks["warnings"] = checks.get("warnings", []) + ["High memory usage"]

    return checks
```

## Testing Strategy

### Unit Tests
- Permit timing calculations
- Session state transitions
- Lane management logic
- Error handling scenarios

### Integration Tests
- API endpoint functionality
- Storage layer integration
- Cross-service communication
- Authentication and authorization

### Performance Tests
- Permit request throughput
- Session management scalability
- Memory usage under load
- Timing accuracy validation

## Deployment

### Container Configuration
```dockerfile
FROM python:3.12-slim

WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt

COPY src/scheduler ./scheduler
CMD ["uvicorn", "scheduler.main:app", "--host", "0.0.0.0", "--port", "8001"]
```

### Environment Variables
```env
BG_SCHED_HOST=0.0.0.0
BG_SCHED_PORT=8001
BG_SCHED_TICK_MS=1000
BG_SCHED_AUTH_TOKEN=secure-token
BG_SCHED_LOG_LEVEL=INFO
```

## Security Considerations

### Authentication
- **X-Token Header**: Required for all mutating operations
- **Token Validation**: Configurable token verification
- **Rate Limiting**: Per-client request rate limits

### Authorization
- **Service-to-Service**: Trust model for known services
- **Admin Operations**: Elevated permissions for admin endpoints
- **Audit Logging**: Log all state changes with timestamps

### Data Protection
- **No Sensitive Data**: Scheduler doesn't store game credentials
- **Encryption**: Sensitive configuration encrypted at rest
- **Network Security**: HTTPS for all external communication

## Future Enhancements

### Phase 2 Features
- Persistent storage with PostgreSQL
- Distributed scheduling across multiple instances
- Advanced monitoring and alerting
- Performance auto-tuning

### Phase 3 Features
- Multi-tenant session isolation
- Advanced permit scheduling algorithms
- Real-time session collaboration
- Machine learning for timing optimization