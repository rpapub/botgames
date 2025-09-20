# Control Panel Service Design

**Document ID**: SOL-COMP-007
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: [REQ-FUNC-006](../../requirements/functional/system-overview.md), [REQ-FUNC-012](../../requirements/functional/system-overview.md), [SOL-ARCH-001](../architecture/system-architecture.md)
**Satisfies**: REQ-FUNC-006 through REQ-FUNC-014 (User interface and system management requirements)

## Overview

The Control Panel Service provides a comprehensive web-based user interface for the BotGames platform. It serves multiple user roles (System Administrator, Test Engineer, Researcher) with role-specific functionality for runbook management, session monitoring, system configuration, and data analysis.

## Architecture

### Service Architecture

```mermaid
graph TB
    subgraph "Control Panel Service"
        WEB[Web Server]
        AUTH[Authentication Layer]
        API[API Gateway]
        WS[WebSocket Server]
    end

    subgraph "Frontend Application"
        UI[React/Vue Frontend]
        DASH[Real-time Dashboard]
        RB[Runbook Editor]
        MON[Monitoring Views]
        ADMIN[Admin Panel]
    end

    subgraph "Backend Services Integration"
        RBAPI[Runbook API]
        SCHED[Scheduler Service]
        BR[Browser Runner]
        APS[Actor-Persona System]
    end

    subgraph "Data Visualization"
        CHARTS[Chart Components]
        METRICS[Metrics Dashboard]
        EXPORT[Data Export]
        REPORTS[Report Generator]
    end

    subgraph "User Management"
        USER[User Service]
        RBAC[Role-Based Access]
        SESSION[Session Management]
    end

    UI --> WEB
    DASH --> WS
    RB --> API
    MON --> API
    ADMIN --> API

    API --> AUTH
    AUTH --> RBAC
    RBAC --> USER

    API --> RBAPI
    API --> SCHED
    API --> BR
    API --> APS

    WS --> SCHED
    WS --> BR

    CHARTS --> METRICS
    METRICS --> EXPORT
    EXPORT --> REPORTS
```

### Core Components

#### Web Server & API Gateway
**Responsibilities**:
- HTTP request handling and routing
- API gateway for backend service integration
- Static asset serving and optimization
- Rate limiting and request validation

```python
from fastapi import FastAPI, Depends, WebSocket, WebSocketDisconnect
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
import uvicorn

app = FastAPI(
    title="BotGames Control Panel",
    description="Web interface for BotGames automation platform",
    version="1.0.0"
)

# CORS middleware for frontend development
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000"],  # React dev server
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Static file serving for production
app.mount("/static", StaticFiles(directory="static"), name="static")

class APIGateway:
    """API Gateway for backend service integration."""

    def __init__(
        self,
        runbook_api_client: RunbookAPIClient,
        scheduler_client: SchedulerClient,
        browser_runner_client: BrowserRunnerClient
    ):
        self.runbook_api = runbook_api_client
        self.scheduler = scheduler_client
        self.browser_runner = browser_runner_client

    async def proxy_request(
        self,
        service: str,
        endpoint: str,
        method: str,
        data: dict = None,
        current_user: User = None
    ) -> dict:
        """Proxy request to appropriate backend service."""
        # Add authentication headers
        headers = {"Authorization": f"Bearer {current_user.token}"} if current_user else {}

        if service == "runbook":
            return await self.runbook_api.request(method, endpoint, data, headers)
        elif service == "scheduler":
            return await self.scheduler.request(method, endpoint, data, headers)
        elif service == "browser":
            return await self.browser_runner.request(method, endpoint, data, headers)
        else:
            raise ValueError(f"Unknown service: {service}")
```

#### Authentication & Authorization
**Responsibilities**:
- User authentication and session management
- Role-based access control (RBAC)
- JWT token management
- Security audit logging

```python
from fastapi_users import FastAPIUsers, BaseUserManager
from fastapi_users.authentication import JWTAuthentication
from fastapi_users.db import SQLAlchemyUserDatabase

class UserManager(BaseUserManager):
    """Custom user manager for BotGames platform."""

    async def on_after_register(self, user: User, request: Request = None):
        """Actions after user registration."""
        # Assign default role
        await self.assign_default_role(user)

        # Log registration event
        await self.audit_logger.log_user_event(
            user_id=user.id,
            event_type="USER_REGISTERED",
            ip_address=request.client.host if request else None
        )

    async def assign_default_role(self, user: User):
        """Assign default role to new user."""
        default_role = await self.role_service.get_role("test_engineer")
        await self.role_service.assign_role(user.id, default_role.id)

class RoleBasedAccessControl:
    """Implements role-based access control."""

    def __init__(self, role_service: RoleService):
        self.role_service = role_service

    async def check_permission(
        self,
        user: User,
        resource: str,
        action: str
    ) -> bool:
        """Check if user has permission for action on resource."""
        user_roles = await self.role_service.get_user_roles(user.id)

        for role in user_roles:
            permissions = await self.role_service.get_role_permissions(role.id)

            for permission in permissions:
                if permission.resource == resource and permission.action == action:
                    return True

        return False

    def require_permission(self, resource: str, action: str):
        """Decorator to require specific permission."""
        def decorator(func):
            async def wrapper(*args, current_user: User = Depends(get_current_user), **kwargs):
                if not await self.check_permission(current_user, resource, action):
                    raise HTTPException(
                        status_code=403,
                        detail=f"Insufficient permissions for {action} on {resource}"
                    )
                return await func(*args, current_user=current_user, **kwargs)
            return wrapper
        return decorator

# Define role hierarchy
ROLE_PERMISSIONS = {
    "system_administrator": [
        ("system", "configure"),
        ("users", "manage"),
        ("services", "monitor"),
        ("data", "export"),
        ("runbooks", "*"),
        ("sessions", "*")
    ],
    "test_engineer": [
        ("runbooks", "create"),
        ("runbooks", "read"),
        ("runbooks", "update"),
        ("runbooks", "execute"),
        ("sessions", "read"),
        ("sessions", "monitor"),
        ("data", "export")
    ],
    "researcher": [
        ("runbooks", "read"),
        ("sessions", "read"),
        ("data", "read"),
        ("data", "export"),
        ("metrics", "read"),
        ("personas", "configure")
    ]
}
```

#### Real-Time Dashboard
**Responsibilities**:
- Live session monitoring
- Real-time metrics display
- WebSocket-based updates
- Performance visualization

```python
class RealtimeDashboard:
    """Real-time dashboard with WebSocket updates."""

    def __init__(self):
        self.active_connections: List[WebSocket] = []
        self.session_monitors: Dict[UUID, SessionMonitor] = {}

    async def connect(self, websocket: WebSocket, user: User):
        """Handle new WebSocket connection."""
        await websocket.accept()
        self.active_connections.append(websocket)

        # Send initial dashboard state
        dashboard_state = await self.get_dashboard_state(user)
        await websocket.send_json(dashboard_state)

    async def disconnect(self, websocket: WebSocket):
        """Handle WebSocket disconnection."""
        self.active_connections.remove(websocket)

    async def broadcast_session_update(self, session_update: SessionUpdate):
        """Broadcast session update to all connected clients."""
        message = {
            "type": "session_update",
            "data": session_update.dict()
        }

        # Send to all connected clients
        for connection in self.active_connections:
            try:
                await connection.send_json(message)
            except WebSocketDisconnect:
                await self.disconnect(connection)

    async def get_dashboard_state(self, user: User) -> dict:
        """Get current dashboard state for user."""
        # Get active sessions (filtered by user permissions)
        active_sessions = await self.get_user_accessible_sessions(user)

        # Get system metrics
        system_metrics = await self.get_system_metrics()

        # Get recent activity
        recent_activity = await self.get_recent_activity(user)

        return {
            "active_sessions": [session.dict() for session in active_sessions],
            "system_metrics": system_metrics.dict(),
            "recent_activity": [activity.dict() for activity in recent_activity],
            "timestamp": time.time()
        }

@app.websocket("/ws/dashboard")
async def dashboard_websocket(
    websocket: WebSocket,
    current_user: User = Depends(get_current_user_ws),
    dashboard: RealtimeDashboard = Depends(get_dashboard)
):
    """WebSocket endpoint for real-time dashboard updates."""
    await dashboard.connect(websocket, current_user)

    try:
        while True:
            # Keep connection alive
            await websocket.receive_text()
    except WebSocketDisconnect:
        await dashboard.disconnect(websocket)
```

#### Runbook Editor
**Responsibilities**:
- Visual runbook creation and editing
- Drag-and-drop play sequencing
- Configuration forms and validation
- Template management

```python
class RunbookEditor:
    """Visual runbook editor with validation."""

    def __init__(
        self,
        runbook_api_client: RunbookAPIClient,
        validation_service: ValidationService
    ):
        self.runbook_api = runbook_api_client
        self.validator = validation_service

    async def create_runbook_from_template(
        self,
        template_id: UUID,
        customizations: dict,
        user: User
    ) -> RunbookDraft:
        """Create runbook from template with customizations."""
        # Get template
        template = await self.runbook_api.get_template(template_id)

        # Apply customizations
        runbook_definition = await self._apply_template_customizations(
            template, customizations
        )

        # Validate runbook
        validation_result = await self.validator.validate_runbook(runbook_definition)

        if not validation_result.is_valid:
            raise RunbookValidationError(validation_result.errors)

        # Create draft
        draft = RunbookDraft(
            id=uuid4(),
            name=runbook_definition.name,
            definition=runbook_definition,
            creator_id=user.id,
            created_at=datetime.utcnow(),
            status=DraftStatus.DRAFT
        )

        await self._save_draft(draft)
        return draft

    async def validate_runbook_realtime(
        self,
        runbook_definition: RunbookDefinition
    ) -> ValidationResult:
        """Real-time validation during editing."""
        return await self.validator.validate_runbook(runbook_definition)

@app.post("/api/runbooks/drafts")
async def create_runbook_draft(
    draft_request: RunbookDraftRequest,
    current_user: User = Depends(get_current_user),
    editor: RunbookEditor = Depends(get_runbook_editor)
) -> RunbookDraftResponse:
    """Create new runbook draft."""
    draft = await editor.create_runbook_from_template(
        draft_request.template_id,
        draft_request.customizations,
        current_user
    )

    return RunbookDraftResponse.from_draft(draft)

@app.post("/api/runbooks/validate")
async def validate_runbook_definition(
    runbook_definition: RunbookDefinition,
    editor: RunbookEditor = Depends(get_runbook_editor)
) -> ValidationResponse:
    """Validate runbook definition in real-time."""
    validation_result = await editor.validate_runbook_realtime(runbook_definition)

    return ValidationResponse(
        is_valid=validation_result.is_valid,
        errors=[error.message for error in validation_result.errors],
        warnings=[warning.message for warning in validation_result.warnings]
    )
```

## Implementation

### Frontend Application Architecture

```typescript
// React/TypeScript frontend structure

// State Management with Redux Toolkit
interface AppState {
  auth: AuthState;
  dashboard: DashboardState;
  runbooks: RunbookState;
  sessions: SessionState;
  system: SystemState;
}

// Real-time WebSocket integration
class WebSocketService {
  private ws: WebSocket | null = null;
  private reconnectAttempts = 0;
  private maxReconnectAttempts = 5;

  connect(token: string): void {
    const wsUrl = `ws://localhost:8000/ws/dashboard?token=${token}`;
    this.ws = new WebSocket(wsUrl);

    this.ws.onopen = () => {
      console.log('WebSocket connected');
      this.reconnectAttempts = 0;
    };

    this.ws.onmessage = (event) => {
      const message = JSON.parse(event.data);
      this.handleMessage(message);
    };

    this.ws.onclose = () => {
      console.log('WebSocket disconnected');
      this.attemptReconnect(token);
    };

    this.ws.onerror = (error) => {
      console.error('WebSocket error:', error);
    };
  }

  private handleMessage(message: any): void {
    switch (message.type) {
      case 'session_update':
        store.dispatch(updateSession(message.data));
        break;
      case 'system_metrics':
        store.dispatch(updateSystemMetrics(message.data));
        break;
      case 'activity_log':
        store.dispatch(addActivityLogEntry(message.data));
        break;
    }
  }

  private attemptReconnect(token: string): void {
    if (this.reconnectAttempts < this.maxReconnectAttempts) {
      this.reconnectAttempts++;
      setTimeout(() => {
        console.log(`Reconnection attempt ${this.reconnectAttempts}`);
        this.connect(token);
      }, 1000 * this.reconnectAttempts);
    }
  }
}

// Dashboard Component
interface DashboardProps {
  user: User;
}

const Dashboard: React.FC<DashboardProps> = ({ user }) => {
  const dispatch = useAppDispatch();
  const dashboardState = useAppSelector(state => state.dashboard);
  const [websocket] = useState(new WebSocketService());

  useEffect(() => {
    // Connect to WebSocket for real-time updates
    websocket.connect(user.token);

    // Fetch initial dashboard data
    dispatch(fetchDashboardData());

    return () => {
      websocket.disconnect();
    };
  }, [user.token]);

  return (
    <div className="dashboard">
      <div className="dashboard-header">
        <h1>BotGames Control Panel</h1>
        <SystemStatus metrics={dashboardState.systemMetrics} />
      </div>

      <div className="dashboard-grid">
        <ActiveSessions sessions={dashboardState.activeSessions} />
        <RecentActivity activities={dashboardState.recentActivity} />
        <PerformanceMetrics metrics={dashboardState.performanceMetrics} />
        <QuickActions user={user} />
      </div>
    </div>
  );
};

// Runbook Editor Component
interface RunbookEditorProps {
  runbookId?: string;
  templateId?: string;
}

const RunbookEditor: React.FC<RunbookEditorProps> = ({ runbookId, templateId }) => {
  const [runbook, setRunbook] = useState<RunbookDefinition | null>(null);
  const [validationResult, setValidationResult] = useState<ValidationResult | null>(null);
  const [isDirty, setIsDirty] = useState(false);

  // Real-time validation
  useEffect(() => {
    if (runbook && isDirty) {
      const debounceValidation = debounce(async () => {
        const result = await validateRunbook(runbook);
        setValidationResult(result);
      }, 500);

      debounceValidation();
    }
  }, [runbook, isDirty]);

  const handlePlayAdd = (play: PlayDefinition) => {
    setRunbook(prev => ({
      ...prev!,
      plays: [...prev!.plays, play]
    }));
    setIsDirty(true);
  };

  const handlePlayUpdate = (index: number, play: PlayDefinition) => {
    setRunbook(prev => ({
      ...prev!,
      plays: prev!.plays.map((p, i) => i === index ? play : p)
    }));
    setIsDirty(true);
  };

  return (
    <div className="runbook-editor">
      <div className="editor-header">
        <h2>{runbook?.name || 'New Runbook'}</h2>
        <div className="editor-actions">
          <button onClick={handleSave} disabled={!isDirty || !validationResult?.isValid}>
            Save
          </button>
          <button onClick={handleValidate}>
            Validate
          </button>
        </div>
      </div>

      <div className="editor-content">
        <div className="play-sequence">
          <PlaySequencer
            plays={runbook?.plays || []}
            onPlayAdd={handlePlayAdd}
            onPlayUpdate={handlePlayUpdate}
            onPlayDelete={handlePlayDelete}
            onPlayReorder={handlePlayReorder}
          />
        </div>

        <div className="editor-sidebar">
          <ValidationPanel result={validationResult} />
          <PlayTemplates onTemplateSelect={handleTemplateSelect} />
          <ConfigurationPanel
            configuration={runbook?.configuration}
            onChange={handleConfigurationChange}
          />
        </div>
      </div>
    </div>
  );
};
```

### Data Visualization Components

```typescript
// Performance Metrics Dashboard
interface MetricsComponentProps {
  sessionId?: string;
  timeRange: TimeRange;
}

const PerformanceMetrics: React.FC<MetricsComponentProps> = ({ sessionId, timeRange }) => {
  const [metrics, setMetrics] = useState<PerformanceMetrics[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetchMetrics();
  }, [sessionId, timeRange]);

  const fetchMetrics = async () => {
    setLoading(true);
    try {
      const data = await metricsAPI.getPerformanceMetrics({
        sessionId,
        startTime: timeRange.start,
        endTime: timeRange.end
      });
      setMetrics(data);
    } catch (error) {
      console.error('Failed to fetch metrics:', error);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="performance-metrics">
      <div className="metrics-header">
        <h3>Performance Metrics</h3>
        <TimeRangeSelector value={timeRange} onChange={setTimeRange} />
      </div>

      {loading ? (
        <LoadingSpinner />
      ) : (
        <div className="metrics-grid">
          <LineChart
            title="Response Times"
            data={metrics}
            xAxis="timestamp"
            yAxis="responseTime"
            color="#2196F3"
          />

          <BarChart
            title="Throughput"
            data={metrics}
            xAxis="timestamp"
            yAxis="requestsPerSecond"
            color="#4CAF50"
          />

          <AreaChart
            title="Error Rate"
            data={metrics}
            xAxis="timestamp"
            yAxis="errorRate"
            color="#F44336"
          />

          <GaugeChart
            title="System Load"
            value={metrics[metrics.length - 1]?.systemLoad || 0}
            maxValue={100}
            color="#FF9800"
          />
        </div>
      )}
    </div>
  );
};

// Session Monitoring Component
const SessionMonitor: React.FC<{ sessionId: string }> = ({ sessionId }) => {
  const [session, setSession] = useState<SessionDetails | null>(null);
  const [permits, setPermits] = useState<PermitStatus[]>([]);

  useEffect(() => {
    // Subscribe to session updates
    const unsubscribe = sessionService.subscribeToSession(sessionId, (update) => {
      setSession(update.session);
      setPermits(update.permits);
    });

    return unsubscribe;
  }, [sessionId]);

  return (
    <div className="session-monitor">
      <div className="session-header">
        <h3>Session {sessionId}</h3>
        <SessionStatus status={session?.status} />
      </div>

      <div className="session-progress">
        <ProgressBar
          current={session?.currentPlay || 0}
          total={session?.totalPlays || 0}
          label="Play Progress"
        />
      </div>

      <div className="permit-timeline">
        <h4>Permit Timeline</h4>
        <Timeline
          items={permits.map(permit => ({
            id: permit.id,
            timestamp: permit.issuedAt,
            status: permit.status,
            duration: permit.completedAt ? permit.completedAt - permit.issuedAt : null,
            title: `Play ${permit.playNumber}`,
            description: permit.gameFamily
          }))}
        />
      </div>

      <div className="session-metrics">
        <MetricCard
          title="Average Response Time"
          value={session?.averageResponseTime}
          unit="ms"
          trend={session?.responseTimeTrend}
        />
        <MetricCard
          title="Success Rate"
          value={session?.successRate}
          unit="%"
          trend={session?.successRateTrend}
        />
        <MetricCard
          title="Human Plausibility"
          value={session?.humanPlausibilityScore}
          unit=""
          trend={session?.plausibilityTrend}
        />
      </div>
    </div>
  );
};
```

### System Administration Features

```python
@app.get("/api/admin/system-status")
@rbac.require_permission("system", "monitor")
async def get_system_status(
    current_user: User = Depends(get_current_user),
    system_monitor: SystemMonitor = Depends(get_system_monitor)
) -> SystemStatusResponse:
    """Get comprehensive system status for administrators."""

    # Service health checks
    service_health = await system_monitor.check_all_services()

    # Resource utilization
    resource_usage = await system_monitor.get_resource_usage()

    # Active sessions and performance
    session_metrics = await system_monitor.get_session_metrics()

    # Error rates and alerts
    error_metrics = await system_monitor.get_error_metrics()

    return SystemStatusResponse(
        services=service_health,
        resources=resource_usage,
        sessions=session_metrics,
        errors=error_metrics,
        timestamp=datetime.utcnow()
    )

@app.post("/api/admin/system-config")
@rbac.require_permission("system", "configure")
async def update_system_configuration(
    config_update: SystemConfigUpdate,
    current_user: User = Depends(get_current_user),
    config_manager: ConfigurationManager = Depends(get_config_manager)
) -> ConfigurationResponse:
    """Update system configuration."""

    # Validate configuration changes
    validation_result = await config_manager.validate_config(config_update)
    if not validation_result.is_valid:
        raise HTTPException(
            status_code=400,
            detail=f"Configuration validation failed: {validation_result.errors}"
        )

    # Apply configuration changes
    await config_manager.apply_config(config_update)

    # Log configuration change
    await audit_logger.log_admin_action(
        user_id=current_user.id,
        action="SYSTEM_CONFIG_UPDATE",
        details=config_update.dict()
    )

    return ConfigurationResponse(
        status="success",
        applied_changes=config_update.dict(),
        restart_required=config_update.requires_restart
    )

@app.get("/api/admin/audit-log")
@rbac.require_permission("system", "audit")
async def get_audit_log(
    start_date: datetime = None,
    end_date: datetime = None,
    user_id: UUID = None,
    action_type: str = None,
    limit: int = 100,
    current_user: User = Depends(get_current_user),
    audit_service: AuditService = Depends(get_audit_service)
) -> AuditLogResponse:
    """Get system audit log for administrators."""

    filters = AuditLogFilters(
        start_date=start_date,
        end_date=end_date,
        user_id=user_id,
        action_type=action_type,
        limit=limit
    )

    audit_entries = await audit_service.get_audit_log(filters)

    return AuditLogResponse(
        entries=[entry.dict() for entry in audit_entries],
        total_count=len(audit_entries),
        filters=filters.dict()
    )
```

## Testing Strategy

### Frontend Testing
```typescript
// Unit tests for React components
describe('Dashboard Component', () => {
  test('renders dashboard with active sessions', async () => {
    const mockSessions = [createMockSession()];
    render(<Dashboard user={mockUser} sessions={mockSessions} />);

    expect(screen.getByText('Active Sessions')).toBeInTheDocument();
    expect(screen.getByText(mockSessions[0].id)).toBeInTheDocument();
  });

  test('handles WebSocket session updates', async () => {
    const { rerender } = render(<Dashboard user={mockUser} sessions={[]} />);

    // Simulate WebSocket message
    act(() => {
      mockWebSocket.simulateMessage({
        type: 'session_update',
        data: createMockSessionUpdate()
      });
    });

    await waitFor(() => {
      expect(screen.getByText('Session Updated')).toBeInTheDocument();
    });
  });
});

// Integration tests
describe('Runbook Editor Integration', () => {
  test('creates and validates runbook', async () => {
    render(<RunbookEditor />);

    // Add play
    fireEvent.click(screen.getByText('Add Play'));
    fireEvent.change(screen.getByLabelText('Game Family'), {
      target: { value: 'wordle' }
    });

    // Trigger validation
    fireEvent.click(screen.getByText('Validate'));

    await waitFor(() => {
      expect(screen.getByText('Validation Passed')).toBeInTheDocument();
    });
  });
});
```

### Backend API Testing
```python
@pytest.mark.asyncio
async def test_dashboard_websocket_connection():
    """Test WebSocket connection for real-time dashboard."""
    with TestClient(app).websocket_connect("/ws/dashboard") as websocket:
        # Send authentication
        websocket.send_json({"token": test_user_token})

        # Receive initial dashboard state
        data = websocket.receive_json()
        assert "active_sessions" in data
        assert "system_metrics" in data

@pytest.mark.asyncio
async def test_runbook_editor_validation():
    """Test real-time runbook validation."""
    response = client.post(
        "/api/runbooks/validate",
        json=test_runbook_definition,
        headers={"Authorization": f"Bearer {test_user_token}"}
    )

    assert response.status_code == 200
    validation_result = response.json()
    assert "is_valid" in validation_result

@pytest.mark.asyncio
async def test_admin_system_status():
    """Test system status endpoint for administrators."""
    response = client.get(
        "/api/admin/system-status",
        headers={"Authorization": f"Bearer {admin_user_token}"}
    )

    assert response.status_code == 200
    status = response.json()
    assert "services" in status
    assert "resources" in status
```

## Conclusion

The Control Panel Service provides a comprehensive, role-based web interface for the BotGames platform. Key features include:

- **Real-Time Monitoring**: WebSocket-based live updates for sessions and system metrics
- **Visual Runbook Editor**: Intuitive drag-and-drop interface with real-time validation
- **Role-Based Access**: Secure, permission-based access to features and data
- **Comprehensive Administration**: System configuration, monitoring, and audit capabilities
- **Data Visualization**: Rich charts and dashboards for performance analysis

The design emphasizes usability, security, and real-time responsiveness, ensuring users can effectively manage and monitor the BotGames automation platform across all supported roles and use cases.

---

*This design document serves as the authoritative specification for implementing the Control Panel Service in the BotGames project.*