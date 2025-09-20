# Runbook API Service Design

**Document ID**: SOL-COMP-006
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: [REQ-FUNC-002](../../requirements/functional/system-overview.md), [REQ-FUNC-036](../../requirements/functional/system-overview.md), [SOL-ARCH-001](../architecture/system-architecture.md)
**Satisfies**: REQ-FUNC-002, REQ-FUNC-009-011, REQ-FUNC-036 (Runbook management and workflow orchestration requirements)

## Overview

The Runbook API Service manages runbook definitions, workflow orchestration, and execution context. It serves as the central coordination point for multi-game automation sequences, providing configuration management, context tracking, and integration with the execution layer.

## Architecture

### Service Architecture

```mermaid
graph TB
    subgraph "Runbook API Service"
        API[REST API Layer]
        RM[Runbook Manager]
        WO[Workflow Orchestrator]
        CM[Context Manager]
        VM[Validation Manager]
    end

    subgraph "Data Management"
        RR[Runbook Repository]
        CR[Context Repository]
        TR[Template Repository]
        ER[Execution Repository]
    end

    subgraph "External Integration"
        SCHED[Scheduler Service]
        BR[Browser Runner]
        SE[Strategy Engine]
        CP[Control Panel]
    end

    subgraph "Storage Layer"
        PG[(PostgreSQL)]
        REDIS[(Redis)]
        FS[(File Storage)]
    end

    API --> RM
    API --> WO
    API --> CM
    API --> VM

    RM --> RR
    WO --> CR
    CM --> TR
    VM --> ER

    RR --> PG
    CR --> REDIS
    TR --> FS
    ER --> PG

    API --> SCHED
    WO --> BR
    WO --> SE
    API --> CP
```

### Core Components

#### Runbook Manager
**Responsibilities**:
- Runbook CRUD operations
- Version control and change tracking
- Template management and instantiation
- Configuration validation and schema enforcement

```python
class RunbookManager:
    """Manages runbook definitions and lifecycle."""

    async def create_runbook(
        self,
        runbook_definition: RunbookDefinition,
        creator_id: UUID
    ) -> Runbook:
        """Create new runbook with validation."""
        # Validate runbook structure
        validation_result = await self.validation_manager.validate_runbook(runbook_definition)
        if not validation_result.is_valid:
            raise RunbookValidationError(validation_result.errors)

        # Create runbook entity
        runbook = Runbook(
            id=uuid4(),
            name=runbook_definition.name,
            description=runbook_definition.description,
            plays=runbook_definition.plays,
            configuration=runbook_definition.configuration,
            creator_id=creator_id,
            created_at=datetime.utcnow(),
            version=1
        )

        # Persist to repository
        await self.runbook_repository.save(runbook)

        return runbook

    async def update_runbook(
        self,
        runbook_id: UUID,
        updates: RunbookUpdate,
        updater_id: UUID
    ) -> Runbook:
        """Update existing runbook with version control."""
        existing_runbook = await self.runbook_repository.get(runbook_id)
        if not existing_runbook:
            raise RunbookNotFoundError(runbook_id)

        # Create new version
        updated_runbook = existing_runbook.create_new_version(updates, updater_id)

        # Validate updated runbook
        validation_result = await self.validation_manager.validate_runbook(updated_runbook)
        if not validation_result.is_valid:
            raise RunbookValidationError(validation_result.errors)

        await self.runbook_repository.save(updated_runbook)
        return updated_runbook

    async def get_runbook_templates(self, game_family: str = None) -> list[RunbookTemplate]:
        """Get available runbook templates."""
        return await self.template_repository.get_templates(game_family)
```

#### Workflow Orchestrator
**Responsibilities**:
- Play sequencing and coordination
- Cross-service communication for execution
- Error handling and recovery workflows
- Performance monitoring and optimization

```python
class WorkflowOrchestrator:
    """Orchestrates runbook execution workflows."""

    async def orchestrate_runbook_execution(
        self,
        session_id: UUID,
        runbook: Runbook,
        execution_config: ExecutionConfig
    ) -> ExecutionOrchestration:
        """Orchestrate complete runbook execution."""
        execution = ExecutionOrchestration(
            session_id=session_id,
            runbook_id=runbook.id,
            plays=runbook.plays,
            current_play_index=0,
            status=ExecutionStatus.INITIALIZED
        )

        try:
            # Initialize execution context
            context = await self.context_manager.initialize_execution_context(
                session_id, runbook, execution_config
            )

            # Coordinate with Scheduler Service
            await self.scheduler_client.initialize_session(
                session_id, runbook, execution_config
            )

            execution.status = ExecutionStatus.RUNNING

            # Execute plays in sequence
            for play_index, play in enumerate(runbook.plays):
                execution.current_play_index = play_index

                play_result = await self._execute_play(
                    session_id, play, context, execution_config
                )

                execution.play_results.append(play_result)

                # Update context with play results
                await self.context_manager.update_context_with_play_result(
                    session_id, play_result
                )

                # Handle play failure
                if not play_result.success and runbook.error_policy == ErrorPolicy.FAIL_FAST:
                    execution.status = ExecutionStatus.FAILED
                    break

            # Finalize execution
            if execution.status == ExecutionStatus.RUNNING:
                execution.status = ExecutionStatus.COMPLETED

            await self.scheduler_client.finalize_session(session_id)

        except Exception as e:
            execution.status = ExecutionStatus.ERROR
            execution.error = str(e)
            await self._handle_execution_error(session_id, e)

        return execution

    async def _execute_play(
        self,
        session_id: UUID,
        play: Play,
        context: ExecutionContext,
        config: ExecutionConfig
    ) -> PlayResult:
        """Execute individual play with coordination."""
        play_start_time = time.time()

        try:
            # Get game-specific configuration
            game_config = await self._resolve_play_configuration(play, context)

            # Coordinate with Strategy Engine for action planning
            strategy_plan = await self.strategy_client.plan_play_execution(
                play, game_config, context
            )

            # Execute play through Browser Runner
            execution_result = await self.browser_runner_client.execute_play(
                session_id=session_id,
                play=play,
                strategy_plan=strategy_plan,
                game_config=game_config,
                timing_constraints=config.timing_constraints
            )

            play_execution_time = (time.time() - play_start_time) * 1000

            return PlayResult(
                play_id=play.id,
                family=play.family,
                variant=play.variant,
                execution_time_ms=play_execution_time,
                success=execution_result.success,
                game_results=execution_result.game_results,
                strategy_metrics=execution_result.strategy_metrics,
                human_simulation_metrics=execution_result.human_simulation_metrics
            )

        except Exception as e:
            return PlayResult(
                play_id=play.id,
                family=play.family,
                variant=play.variant,
                execution_time_ms=(time.time() - play_start_time) * 1000,
                success=False,
                error=str(e)
            )
```

#### Context Manager
**Responsibilities**:
- Execution context initialization and management
- Cross-play state preservation
- Variable resolution and substitution
- Context-aware configuration generation

```python
class ContextManager:
    """Manages execution context across runbook plays."""

    async def initialize_execution_context(
        self,
        session_id: UUID,
        runbook: Runbook,
        execution_config: ExecutionConfig
    ) -> ExecutionContext:
        """Initialize execution context for runbook."""
        context = ExecutionContext(
            session_id=session_id,
            runbook_id=runbook.id,
            variables=execution_config.variables.copy(),
            game_family_contexts={},
            play_history=[],
            created_at=datetime.utcnow()
        )

        # Initialize game family contexts
        for play in runbook.plays:
            if play.family not in context.game_family_contexts:
                family_context = await self._initialize_family_context(
                    play.family, runbook.configuration
                )
                context.game_family_contexts[play.family] = family_context

        # Store context in Redis for fast access
        await self.context_repository.save_context(session_id, context)

        return context

    async def update_context_with_play_result(
        self,
        session_id: UUID,
        play_result: PlayResult
    ) -> ExecutionContext:
        """Update context with play execution results."""
        context = await self.context_repository.get_context(session_id)

        # Add play to history
        context.play_history.append(PlayHistoryEntry(
            play_id=play_result.play_id,
            family=play_result.family,
            completed_at=datetime.utcnow(),
            success=play_result.success,
            results=play_result.game_results
        ))

        # Update family-specific context
        if play_result.success and play_result.game_results:
            family_context = context.game_family_contexts[play_result.family]
            await self._update_family_context(
                family_context, play_result.game_results
            )

        # Extract variables from results
        if play_result.success:
            extracted_vars = await self._extract_context_variables(play_result)
            context.variables.update(extracted_vars)

        await self.context_repository.save_context(session_id, context)
        return context

    async def resolve_play_configuration(
        self,
        play: Play,
        context: ExecutionContext
    ) -> ResolvedPlayConfiguration:
        """Resolve play configuration with context variables."""
        # Start with base configuration
        resolved_config = play.configuration.copy()

        # Resolve variable substitutions
        for key, value in resolved_config.items():
            if isinstance(value, str) and value.startswith("${"):
                variable_name = value[2:-1]  # Remove ${ and }
                if variable_name in context.variables:
                    resolved_config[key] = context.variables[variable_name]
                else:
                    raise VariableResolutionError(f"Variable {variable_name} not found in context")

        # Apply family-specific context
        family_context = context.game_family_contexts.get(play.family)
        if family_context:
            resolved_config.update(family_context.get_configuration_overrides())

        return ResolvedPlayConfiguration(
            play_id=play.id,
            family=play.family,
            variant=play.variant,
            configuration=resolved_config,
            resolved_at=datetime.utcnow()
        )

    async def _initialize_family_context(
        self,
        family: str,
        base_config: dict
    ) -> GameFamilyContext:
        """Initialize game family-specific context."""
        if family == "wordle":
            return WordleContext(
                word_lists=base_config.get("word_lists", {}),
                difficulty_settings=base_config.get("difficulty", {}),
                strategy_preferences=base_config.get("strategies", {}),
                previous_words=[],
                learned_patterns={}
            )
        elif family == "rpa_challenge":
            return RPAContext(
                form_templates=base_config.get("form_templates", {}),
                data_sources=base_config.get("data_sources", {}),
                completion_targets=base_config.get("targets", {}),
                performance_history=[]
            )
        else:
            return GenericGameFamilyContext(
                family=family,
                configuration=base_config
            )
```

#### Validation Manager
**Responsibilities**:
- Runbook structure validation
- Configuration schema validation
- Cross-reference validation
- Performance and resource validation

```python
class ValidationManager:
    """Validates runbook definitions and configurations."""

    async def validate_runbook(self, runbook: RunbookDefinition) -> ValidationResult:
        """Comprehensive runbook validation."""
        errors = []
        warnings = []

        # Validate basic structure
        structure_result = await self._validate_structure(runbook)
        errors.extend(structure_result.errors)
        warnings.extend(structure_result.warnings)

        # Validate play configurations
        for play in runbook.plays:
            play_result = await self._validate_play(play)
            errors.extend(play_result.errors)
            warnings.extend(play_result.warnings)

        # Validate cross-play dependencies
        dependency_result = await self._validate_dependencies(runbook.plays)
        errors.extend(dependency_result.errors)

        # Validate resource requirements
        resource_result = await self._validate_resource_requirements(runbook)
        warnings.extend(resource_result.warnings)

        return ValidationResult(
            is_valid=len(errors) == 0,
            errors=errors,
            warnings=warnings
        )

    async def _validate_structure(self, runbook: RunbookDefinition) -> ValidationResult:
        """Validate runbook structure and required fields."""
        errors = []

        if not runbook.name or len(runbook.name.strip()) == 0:
            errors.append(ValidationError("Runbook name is required"))

        if not runbook.plays or len(runbook.plays) == 0:
            errors.append(ValidationError("Runbook must contain at least one play"))

        # Validate play order and numbering
        for i, play in enumerate(runbook.plays):
            if not play.id:
                errors.append(ValidationError(f"Play {i} missing required ID"))

            if not play.family:
                errors.append(ValidationError(f"Play {i} missing required family"))

            if not play.variant:
                errors.append(ValidationError(f"Play {i} missing required variant"))

        return ValidationResult(is_valid=len(errors) == 0, errors=errors)

    async def _validate_play(self, play: Play) -> ValidationResult:
        """Validate individual play configuration."""
        errors = []
        warnings = []

        # Validate game family support
        if play.family not in self.supported_game_families:
            errors.append(ValidationError(f"Unsupported game family: {play.family}"))

        # Validate variant configuration
        family_validator = self.family_validators.get(play.family)
        if family_validator:
            variant_result = await family_validator.validate_variant(play.variant, play.configuration)
            errors.extend(variant_result.errors)
            warnings.extend(variant_result.warnings)

        # Validate timing configuration
        if play.timing:
            timing_result = await self._validate_timing_configuration(play.timing)
            errors.extend(timing_result.errors)

        return ValidationResult(
            is_valid=len(errors) == 0,
            errors=errors,
            warnings=warnings
        )

    async def _validate_dependencies(self, plays: list[Play]) -> ValidationResult:
        """Validate cross-play dependencies and variable references."""
        errors = []
        defined_variables = set()

        for play in plays:
            # Check variable references in configuration
            for key, value in play.configuration.items():
                if isinstance(value, str) and value.startswith("${"):
                    variable_name = value[2:-1]
                    if variable_name not in defined_variables:
                        errors.append(ValidationError(
                            f"Play {play.id} references undefined variable: {variable_name}"
                        ))

            # Add variables that this play defines
            if play.output_variables:
                defined_variables.update(play.output_variables)

        return ValidationResult(is_valid=len(errors) == 0, errors=errors)
```

## Implementation

### REST API Implementation

```python
from fastapi import FastAPI, Depends, HTTPException, status
from pydantic import BaseModel
from typing import List, Optional

app = FastAPI(title="Runbook API Service", version="1.0.0")

class RunbookCreateRequest(BaseModel):
    name: str
    description: Optional[str] = None
    plays: List[PlayDefinition]
    configuration: dict = {}
    tags: List[str] = []

class RunbookResponse(BaseModel):
    id: UUID
    name: str
    description: Optional[str]
    plays: List[Play]
    configuration: dict
    version: int
    created_at: datetime
    updated_at: datetime
    creator_id: UUID

@app.post("/runbooks", response_model=RunbookResponse, status_code=status.HTTP_201_CREATED)
async def create_runbook(
    request: RunbookCreateRequest,
    current_user: User = Depends(get_current_user),
    runbook_manager: RunbookManager = Depends(get_runbook_manager)
) -> RunbookResponse:
    """Create new runbook."""
    try:
        runbook_definition = RunbookDefinition(
            name=request.name,
            description=request.description,
            plays=request.plays,
            configuration=request.configuration
        )

        runbook = await runbook_manager.create_runbook(runbook_definition, current_user.id)
        return RunbookResponse.from_entity(runbook)

    except RunbookValidationError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Runbook validation failed: {e.errors}"
        )

@app.get("/runbooks", response_model=List[RunbookResponse])
async def list_runbooks(
    skip: int = 0,
    limit: int = 100,
    family: Optional[str] = None,
    tags: Optional[List[str]] = None,
    current_user: User = Depends(get_current_user),
    runbook_manager: RunbookManager = Depends(get_runbook_manager)
) -> List[RunbookResponse]:
    """List runbooks with filtering."""
    filters = RunbookFilters(
        creator_id=current_user.id,
        family=family,
        tags=tags,
        skip=skip,
        limit=limit
    )

    runbooks = await runbook_manager.list_runbooks(filters)
    return [RunbookResponse.from_entity(rb) for rb in runbooks]

@app.get("/runbooks/{runbook_id}", response_model=RunbookResponse)
async def get_runbook(
    runbook_id: UUID,
    current_user: User = Depends(get_current_user),
    runbook_manager: RunbookManager = Depends(get_runbook_manager)
) -> RunbookResponse:
    """Get runbook by ID."""
    runbook = await runbook_manager.get_runbook(runbook_id)
    if not runbook:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Runbook not found"
        )

    # Check access permissions
    if not await runbook_manager.check_access(runbook, current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied"
        )

    return RunbookResponse.from_entity(runbook)

@app.post("/runbooks/{runbook_id}/execute")
async def execute_runbook(
    runbook_id: UUID,
    execution_config: ExecutionConfig,
    current_user: User = Depends(get_current_user),
    workflow_orchestrator: WorkflowOrchestrator = Depends(get_workflow_orchestrator)
) -> ExecutionResponse:
    """Execute runbook with specified configuration."""
    runbook = await get_runbook_or_404(runbook_id, current_user)

    # Create new session
    session_id = uuid4()

    # Start orchestration
    orchestration = await workflow_orchestrator.orchestrate_runbook_execution(
        session_id, runbook, execution_config
    )

    return ExecutionResponse(
        session_id=session_id,
        status=orchestration.status,
        play_count=len(orchestration.plays),
        started_at=orchestration.started_at
    )

@app.get("/runbooks/{runbook_id}/context")
async def get_runbook_context(
    runbook_id: UUID,
    session_id: Optional[UUID] = None,
    context_manager: ContextManager = Depends(get_context_manager)
) -> ContextResponse:
    """Get current execution context for runbook."""
    if session_id:
        context = await context_manager.get_context(session_id)
    else:
        # Get template context for runbook
        context = await context_manager.get_template_context(runbook_id)

    return ContextResponse.from_context(context)

@app.post("/runbooks/{runbook_id}/validate")
async def validate_runbook(
    runbook_id: UUID,
    validation_manager: ValidationManager = Depends(get_validation_manager)
) -> ValidationResponse:
    """Validate runbook configuration."""
    runbook = await get_runbook_or_404(runbook_id)

    validation_result = await validation_manager.validate_runbook(runbook)

    return ValidationResponse(
        is_valid=validation_result.is_valid,
        errors=[error.message for error in validation_result.errors],
        warnings=[warning.message for warning in validation_result.warnings]
    )
```

### Integration with External Services

```python
class SchedulerServiceClient:
    """Client for Scheduler Service integration."""

    async def initialize_session(
        self,
        session_id: UUID,
        runbook: Runbook,
        execution_config: ExecutionConfig
    ) -> SessionInitResponse:
        """Initialize session in Scheduler Service."""
        request = SessionInitRequest(
            session_id=session_id,
            runbook_id=runbook.id,
            timing_config=execution_config.timing_constraints,
            play_count=len(runbook.plays)
        )

        async with self.http_client.post(
            f"{self.base_url}/sessions",
            json=request.dict()
        ) as response:
            response.raise_for_status()
            return SessionInitResponse.parse_obj(await response.json())

class BrowserRunnerClient:
    """Client for Browser Runner Service integration."""

    async def execute_play(
        self,
        session_id: UUID,
        play: Play,
        strategy_plan: StrategyPlan,
        game_config: GameConfiguration,
        timing_constraints: TimingConstraints
    ) -> PlayExecutionResult:
        """Execute play through Browser Runner."""
        request = PlayExecutionRequest(
            session_id=session_id,
            play=play,
            strategy_plan=strategy_plan,
            game_config=game_config,
            timing_constraints=timing_constraints
        )

        async with self.http_client.post(
            f"{self.base_url}/sessions/{session_id}/execute-play",
            json=request.dict()
        ) as response:
            response.raise_for_status()
            return PlayExecutionResult.parse_obj(await response.json())

class StrategyEngineClient:
    """Client for Strategy Engine integration."""

    async def plan_play_execution(
        self,
        play: Play,
        game_config: GameConfiguration,
        context: ExecutionContext
    ) -> StrategyPlan:
        """Get strategy plan for play execution."""
        request = StrategyPlanRequest(
            game_family=play.family,
            variant=play.variant,
            configuration=game_config,
            context=context.get_strategy_context()
        )

        async with self.http_client.post(
            f"{self.base_url}/strategy/plan",
            json=request.dict()
        ) as response:
            response.raise_for_status()
            return StrategyPlan.parse_obj(await response.json())
```

### Event-Driven Integration

```python
class RunbookEventHandler:
    """Handles events from other services."""

    async def handle_play_completed(self, event: PlayCompletedEvent):
        """Handle play completion from Browser Runner."""
        session_id = event.session_id
        play_result = event.play_result

        # Update execution context
        await self.context_manager.update_context_with_play_result(
            session_id, play_result
        )

        # Notify orchestrator to continue with next play
        await self.workflow_orchestrator.continue_execution(session_id)

    async def handle_session_error(self, event: SessionErrorEvent):
        """Handle session error from Scheduler."""
        session_id = event.session_id
        error = event.error

        # Update execution status
        await self.execution_repository.update_execution_status(
            session_id, ExecutionStatus.ERROR, error
        )

        # Trigger error recovery if configured
        if event.recoverable:
            await self.workflow_orchestrator.recover_session(session_id)

    async def handle_timing_violation(self, event: TimingViolationEvent):
        """Handle timing constraint violations."""
        session_id = event.session_id

        # Log timing violation
        await self.execution_repository.log_timing_violation(session_id, event)

        # Apply adaptive timing if configured
        if event.adaptive_timing_enabled:
            await self.context_manager.adjust_timing_parameters(session_id, event.violation_type)
```

## Testing Strategy

### Unit Testing
```python
@pytest.mark.asyncio
async def test_runbook_creation_with_validation():
    """Test runbook creation with comprehensive validation."""
    runbook_manager = RunbookManager()
    runbook_definition = create_test_runbook_definition()

    runbook = await runbook_manager.create_runbook(runbook_definition, test_user_id)

    assert runbook.id is not None
    assert runbook.name == runbook_definition.name
    assert len(runbook.plays) == len(runbook_definition.plays)
    assert runbook.version == 1

@pytest.mark.asyncio
async def test_workflow_orchestration():
    """Test complete workflow orchestration."""
    orchestrator = WorkflowOrchestrator()
    runbook = create_test_runbook()
    execution_config = create_test_execution_config()

    execution = await orchestrator.orchestrate_runbook_execution(
        test_session_id, runbook, execution_config
    )

    assert execution.status in [ExecutionStatus.COMPLETED, ExecutionStatus.RUNNING]
    assert len(execution.play_results) <= len(runbook.plays)

@pytest.mark.asyncio
async def test_context_variable_resolution():
    """Test context variable resolution across plays."""
    context_manager = ContextManager()
    context = create_test_context_with_variables()
    play = create_play_with_variable_references()

    resolved_config = await context_manager.resolve_play_configuration(play, context)

    assert "${word_list}" not in str(resolved_config.configuration)
    assert resolved_config.configuration["word_list"] == context.variables["word_list"]
```

### Integration Testing
```python
@pytest.mark.integration
async def test_end_to_end_runbook_execution():
    """Test complete runbook execution flow."""
    # Create test runbook
    runbook_api = RunbookAPIService()
    runbook = await runbook_api.create_runbook(test_runbook_definition, test_user_id)

    # Execute runbook
    execution_result = await runbook_api.execute_runbook(
        runbook.id, test_execution_config
    )

    # Verify execution completed successfully
    assert execution_result.status == ExecutionStatus.COMPLETED
    assert all(result.success for result in execution_result.play_results)

@pytest.mark.integration
async def test_cross_service_integration():
    """Test integration with Scheduler and Browser Runner services."""
    # Mock external services
    mock_scheduler = create_mock_scheduler_service()
    mock_browser_runner = create_mock_browser_runner()

    workflow_orchestrator = WorkflowOrchestrator(
        scheduler_client=mock_scheduler,
        browser_runner_client=mock_browser_runner
    )

    # Execute workflow
    result = await workflow_orchestrator.orchestrate_runbook_execution(
        test_session_id, test_runbook, test_config
    )

    # Verify service interactions
    assert mock_scheduler.initialize_session.called
    assert mock_browser_runner.execute_play.called
    assert result.status == ExecutionStatus.COMPLETED
```

## Conclusion

The Runbook API Service provides a comprehensive platform for managing complex, multi-game automation workflows. The service design emphasizes:

- **Flexibility**: Support for multiple game families with extensible configuration
- **Reliability**: Robust error handling and recovery mechanisms
- **Scalability**: Efficient context management and resource utilization
- **Integration**: Seamless coordination with execution and timing services

Key innovations include:
- **Context-Aware Configuration**: Dynamic variable resolution across plays
- **Workflow Orchestration**: Sophisticated coordination of multi-service execution
- **Comprehensive Validation**: Multi-level validation ensuring runbook quality
- **Event-Driven Architecture**: Real-time coordination with external services

This design ensures the Runbook API Service can handle complex automation scenarios while maintaining high reliability and performance standards required by the BotGames platform.

---

*This design document serves as the authoritative specification for implementing the Runbook API Service in the BotGames project.*