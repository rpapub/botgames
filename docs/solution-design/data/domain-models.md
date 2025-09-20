# BotGames Domain Models and Data Design

**Document ID**: SOL-DATA-001
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: [REQ-FUNC-001](../../requirements/functional/system-overview.md), [SOL-ARCH-001](../architecture/system-architecture.md)
**Satisfies**: REQ-FUNC-036 through REQ-FUNC-038 (Data requirements and domain modeling)

## Overview

This document defines the comprehensive domain models and data architecture for the BotGames system. It establishes the core entities, relationships, and data flow patterns that support the automated gameplay platform across all service components.

## Architecture

### Data Architecture Principles

1. **Domain-Driven Design**: Clear separation between domain entities and infrastructure concerns
2. **Event Sourcing**: Immutable event streams for audit trails and state reconstruction
3. **CQRS Pattern**: Separate read and write models for performance optimization
4. **Data Consistency**: Strong consistency for critical operations, eventual consistency for analytics
5. **Schema Evolution**: Versioned schemas with backward compatibility

### Data Layer Overview

```mermaid
graph TB
    subgraph "Domain Layer"
        CORE[Core Entities]
        AGG[Aggregates]
        VO[Value Objects]
        DOM[Domain Services]
    end

    subgraph "Application Layer"
        REPO[Repositories]
        SERV[Application Services]
        DTO[Data Transfer Objects]
    end

    subgraph "Infrastructure Layer"
        PG[(PostgreSQL)]
        REDIS[(Redis)]
        ES[Event Store]
        CACHE[Query Cache]
    end

    subgraph "External Data"
        WL[Word Lists]
        CFG[Configuration]
        LOGS[Audit Logs]
    end

    CORE --> AGG
    AGG --> VO
    DOM --> AGG

    SERV --> REPO
    REPO --> PG
    REPO --> REDIS
    DTO --> CACHE

    AGG --> ES
    ES --> PG
    SERV --> WL
    DOM --> CFG
    SERV --> LOGS
```

## Core Domain Entities

### Session Aggregate Root

```python
from dataclasses import dataclass, field
from datetime import datetime
from enum import Enum
from typing import List, Optional, Dict, Any
from uuid import UUID, uuid4

class SessionStatus(Enum):
    INITIALIZING = "initializing"
    RUNNING = "running"
    PAUSED = "paused"
    COMPLETED = "completed"
    FAILED = "failed"
    CANCELLED = "cancelled"

class SessionPhase(Enum):
    INIT = "init"
    READY = "ready"
    ROUND_START = "round_start"
    TURN_READY = "turn_ready"
    TURN_RUNNING = "turn_running"
    TURN_DONE = "turn_done"
    ROUND_COMPLETE = "round_complete"
    SESSION_DONE = "session_done"

@dataclass
class Session:
    """Session aggregate root - manages runbook execution lifecycle."""

    # Identity
    id: UUID = field(default_factory=uuid4)
    runbook_id: UUID = None

    # Lifecycle
    status: SessionStatus = SessionStatus.INITIALIZING
    current_phase: SessionPhase = SessionPhase.INIT

    # Execution State
    current_play_index: int = 0
    current_round: int = 0
    current_turn: int = 0

    # Timing
    created_at: datetime = field(default_factory=datetime.utcnow)
    started_at: Optional[datetime] = None
    completed_at: Optional[datetime] = None

    # Configuration
    timing_config: 'TimingConfiguration' = None
    execution_config: 'ExecutionConfiguration' = None

    # State
    permits: List['Permit'] = field(default_factory=list)
    context: Dict[str, Any] = field(default_factory=dict)
    metrics: 'SessionMetrics' = None

    # Events
    events: List['SessionEvent'] = field(default_factory=list)

    def start_session(self, timing_config: 'TimingConfiguration'):
        """Start session execution."""
        if self.status != SessionStatus.INITIALIZING:
            raise InvalidSessionStateError("Session must be in initializing state to start")

        self.status = SessionStatus.RUNNING
        self.current_phase = SessionPhase.READY
        self.started_at = datetime.utcnow()
        self.timing_config = timing_config

        self._add_event(SessionStartedEvent(
            session_id=self.id,
            started_at=self.started_at,
            timing_config=timing_config
        ))

    def pause_session(self) -> bool:
        """Pause session execution."""
        if self.status != SessionStatus.RUNNING:
            return False

        self.status = SessionStatus.PAUSED
        self._add_event(SessionPausedEvent(
            session_id=self.id,
            paused_at=datetime.utcnow(),
            current_state=self._get_current_state()
        ))
        return True

    def resume_session(self) -> bool:
        """Resume paused session."""
        if self.status != SessionStatus.PAUSED:
            return False

        self.status = SessionStatus.RUNNING
        self._add_event(SessionResumedEvent(
            session_id=self.id,
            resumed_at=datetime.utcnow()
        ))
        return True

    def advance_to_next_play(self) -> bool:
        """Advance session to next play."""
        if self.current_phase not in [SessionPhase.TURN_DONE, SessionPhase.ROUND_COMPLETE]:
            return False

        self.current_play_index += 1
        self.current_round = 0
        self.current_turn = 0
        self.current_phase = SessionPhase.ROUND_START

        self._add_event(PlayAdvancedEvent(
            session_id=self.id,
            new_play_index=self.current_play_index,
            advanced_at=datetime.utcnow()
        ))
        return True

    def complete_session(self, metrics: 'SessionMetrics'):
        """Complete session execution."""
        self.status = SessionStatus.COMPLETED
        self.current_phase = SessionPhase.SESSION_DONE
        self.completed_at = datetime.utcnow()
        self.metrics = metrics

        self._add_event(SessionCompletedEvent(
            session_id=self.id,
            completed_at=self.completed_at,
            final_metrics=metrics
        ))

    def _add_event(self, event: 'SessionEvent'):
        """Add domain event to session."""
        self.events.append(event)

    def _get_current_state(self) -> Dict[str, Any]:
        """Get current session state snapshot."""
        return {
            "play_index": self.current_play_index,
            "round": self.current_round,
            "turn": self.current_turn,
            "phase": self.current_phase.value,
            "context": self.context.copy()
        }

@dataclass
class TimingConfiguration:
    """Timing configuration value object."""

    global_tick_ms: int = 1000
    lane_configs: Dict[str, 'LaneConfig'] = field(default_factory=dict)
    tolerance_ms: int = 10
    max_drift_ms: int = 50

    def validate(self) -> bool:
        """Validate timing configuration."""
        if self.global_tick_ms < 100:
            raise ValueError("Global tick must be at least 100ms")

        if self.tolerance_ms > self.global_tick_ms / 10:
            raise ValueError("Tolerance cannot exceed 10% of global tick")

        return True

@dataclass
class LaneConfig:
    """Lane timing configuration value object."""

    name: str
    min_gap_ms: int = 0
    timeout_ms: int = 30000
    max_concurrent: int = 1

    def validate(self) -> bool:
        """Validate lane configuration."""
        if self.min_gap_ms < 0:
            raise ValueError("Minimum gap cannot be negative")

        if self.timeout_ms < 1000:
            raise ValueError("Timeout must be at least 1 second")

        return True
```

### Permit Entity

```python
class PermitStatus(Enum):
    REQUESTED = "requested"
    GRANTED = "granted"
    EXECUTING = "executing"
    COMPLETED = "completed"
    TIMEOUT = "timeout"
    FAILED = "failed"

@dataclass
class Permit:
    """Permit entity - represents execution permission with timing constraints."""

    # Identity
    permit_id: UUID = field(default_factory=uuid4)
    session_id: UUID = None

    # Execution Context
    runbook_id: UUID = None
    play_index: int = 0
    round_number: int = 0
    turn_number: int = 0
    lane: str = "main"

    # Timing
    due_ts: float = 0.0  # Monotonic time
    deadline_ts: float = 0.0  # Monotonic time
    window_ms: int = 5000
    aux_min_ms: int = 0

    # Lifecycle
    status: PermitStatus = PermitStatus.REQUESTED
    requested_at: datetime = field(default_factory=datetime.utcnow)
    granted_at: Optional[datetime] = None
    started_at: Optional[datetime] = None
    completed_at: Optional[datetime] = None

    # Execution Data
    payload: Dict[str, Any] = field(default_factory=dict)
    result: Optional['PermitResult'] = None

    # Performance
    timing_metrics: 'PermitTimingMetrics' = None

    def grant_permit(self, due_time: float, deadline_time: float):
        """Grant permit with timing constraints."""
        if self.status != PermitStatus.REQUESTED:
            raise InvalidPermitStateError("Permit must be in requested state to grant")

        self.status = PermitStatus.GRANTED
        self.granted_at = datetime.utcnow()
        self.due_ts = due_time
        self.deadline_ts = deadline_time

    def start_execution(self):
        """Start permit execution."""
        if self.status != PermitStatus.GRANTED:
            raise InvalidPermitStateError("Permit must be granted to start execution")

        current_time = time.time()
        if current_time > self.deadline_ts:
            self.status = PermitStatus.TIMEOUT
            raise PermitTimeoutError("Permit deadline exceeded before execution")

        self.status = PermitStatus.EXECUTING
        self.started_at = datetime.utcnow()

    def complete_execution(self, result: 'PermitResult', timing_metrics: 'PermitTimingMetrics'):
        """Complete permit execution with results."""
        if self.status != PermitStatus.EXECUTING:
            raise InvalidPermitStateError("Permit must be executing to complete")

        self.status = PermitStatus.COMPLETED
        self.completed_at = datetime.utcnow()
        self.result = result
        self.timing_metrics = timing_metrics

    def fail_execution(self, error: str, timing_metrics: 'PermitTimingMetrics'):
        """Fail permit execution with error."""
        self.status = PermitStatus.FAILED
        self.completed_at = datetime.utcnow()
        self.result = PermitResult(success=False, error=error)
        self.timing_metrics = timing_metrics

    def is_expired(self, current_time: float) -> bool:
        """Check if permit has expired."""
        return current_time > self.deadline_ts

    def get_remaining_time_ms(self, current_time: float) -> int:
        """Get remaining execution time in milliseconds."""
        remaining_seconds = max(0, self.deadline_ts - current_time)
        return int(remaining_seconds * 1000)

@dataclass
class PermitResult:
    """Permit execution result value object."""

    success: bool
    execution_time_ms: int = 0
    game_results: Dict[str, Any] = field(default_factory=dict)
    human_simulation_metrics: 'HumanSimulationMetrics' = None
    error: Optional[str] = None
    error_details: Optional[Dict[str, Any]] = None

@dataclass
class PermitTimingMetrics:
    """Permit timing performance metrics."""

    grant_to_start_ms: int = 0
    execution_duration_ms: int = 0
    deadline_buffer_ms: int = 0
    timing_accuracy_score: float = 0.0
    human_plausibility_score: float = 0.0
```

### Runbook Aggregate

```python
class ErrorPolicy(Enum):
    FAIL_FAST = "fail_fast"
    CONTINUE = "continue"
    RETRY = "retry"

@dataclass
class Runbook:
    """Runbook aggregate - manages workflow definitions."""

    # Identity
    id: UUID = field(default_factory=uuid4)
    name: str = ""
    description: Optional[str] = None

    # Version Control
    version: int = 1
    created_at: datetime = field(default_factory=datetime.utcnow)
    updated_at: datetime = field(default_factory=datetime.utcnow)
    creator_id: UUID = None

    # Workflow Definition
    plays: List['Play'] = field(default_factory=list)
    configuration: Dict[str, Any] = field(default_factory=dict)
    error_policy: ErrorPolicy = ErrorPolicy.FAIL_FAST

    # Metadata
    tags: List[str] = field(default_factory=list)
    category: Optional[str] = None

    # Runtime Context
    execution_context: 'RunbookExecutionContext' = None

    def add_play(self, play: 'Play'):
        """Add play to runbook sequence."""
        # Validate play compatibility
        if not self._validate_play_compatibility(play):
            raise IncompatiblePlayError(f"Play {play.id} is not compatible with existing plays")

        self.plays.append(play)
        self.updated_at = datetime.utcnow()

    def remove_play(self, play_id: UUID) -> bool:
        """Remove play from runbook."""
        original_length = len(self.plays)
        self.plays = [p for p in self.plays if p.id != play_id]

        if len(self.plays) < original_length:
            self.updated_at = datetime.utcnow()
            return True
        return False

    def reorder_plays(self, new_order: List[UUID]):
        """Reorder plays in runbook."""
        if len(new_order) != len(self.plays):
            raise ValueError("New order must include all existing plays")

        # Create ordered list
        play_map = {play.id: play for play in self.plays}
        reordered_plays = []

        for play_id in new_order:
            if play_id not in play_map:
                raise ValueError(f"Play {play_id} not found in runbook")
            reordered_plays.append(play_map[play_id])

        self.plays = reordered_plays
        self.updated_at = datetime.utcnow()

    def validate_runbook(self) -> 'ValidationResult':
        """Validate complete runbook configuration."""
        errors = []
        warnings = []

        # Validate basic structure
        if not self.name:
            errors.append("Runbook name is required")

        if not self.plays:
            errors.append("Runbook must contain at least one play")

        # Validate play sequence
        for i, play in enumerate(self.plays):
            play_validation = play.validate()
            errors.extend([f"Play {i}: {error}" for error in play_validation.errors])
            warnings.extend([f"Play {i}: {warning}" for warning in play_validation.warnings])

        # Validate cross-play dependencies
        dependency_errors = self._validate_dependencies()
        errors.extend(dependency_errors)

        return ValidationResult(
            is_valid=len(errors) == 0,
            errors=errors,
            warnings=warnings
        )

    def _validate_play_compatibility(self, new_play: 'Play') -> bool:
        """Validate that new play is compatible with existing plays."""
        # Check for conflicting configurations
        for existing_play in self.plays:
            if existing_play.family == new_play.family:
                # Validate family-specific compatibility
                if not self._check_family_compatibility(existing_play, new_play):
                    return False

        return True

    def _validate_dependencies(self) -> List[str]:
        """Validate cross-play variable dependencies."""
        errors = []
        defined_variables = set()

        for play in self.plays:
            # Check variable references
            for variable in play.get_variable_references():
                if variable not in defined_variables:
                    errors.append(f"Play {play.id} references undefined variable: {variable}")

            # Add variables defined by this play
            defined_variables.update(play.get_output_variables())

        return errors

@dataclass
class Play:
    """Play entity - represents single game interaction."""

    # Identity
    id: UUID = field(default_factory=uuid4)
    name: Optional[str] = None

    # Game Configuration
    family: str = ""  # wordle, rpa_challenge, etc.
    variant: str = ""  # specific variant within family
    url: str = ""

    # Execution Configuration
    timing: 'PlayTiming' = None
    variables: Dict[str, Any] = field(default_factory=dict)
    configuration: Dict[str, Any] = field(default_factory=dict)

    # Strategy Configuration
    actor_config: 'ActorConfiguration' = None
    persona_id: Optional[UUID] = None
    strategy_plan: 'StrategyPlan' = None

    # Auxiliary Operations
    aux_operations: List['AuxOperation'] = field(default_factory=list)

    def validate(self) -> 'ValidationResult':
        """Validate play configuration."""
        errors = []
        warnings = []

        if not self.family:
            errors.append("Play family is required")

        if not self.variant:
            errors.append("Play variant is required")

        if not self.url:
            errors.append("Play URL is required")

        # Validate timing configuration
        if self.timing:
            timing_validation = self.timing.validate()
            errors.extend(timing_validation.errors)
            warnings.extend(timing_validation.warnings)

        return ValidationResult(
            is_valid=len(errors) == 0,
            errors=errors,
            warnings=warnings
        )

    def get_variable_references(self) -> List[str]:
        """Get list of variables referenced by this play."""
        references = []

        # Check configuration values for variable references
        def find_variables(obj, prefix=""):
            if isinstance(obj, str) and obj.startswith("${"):
                variable_name = obj[2:-1]  # Remove ${ and }
                references.append(variable_name)
            elif isinstance(obj, dict):
                for key, value in obj.items():
                    find_variables(value, f"{prefix}.{key}" if prefix else key)
            elif isinstance(obj, list):
                for i, item in enumerate(obj):
                    find_variables(item, f"{prefix}[{i}]" if prefix else f"[{i}]")

        find_variables(self.configuration)
        return references

    def get_output_variables(self) -> List[str]:
        """Get list of variables that this play outputs."""
        # Extract from configuration or metadata
        return self.configuration.get("output_variables", [])

@dataclass
class PlayTiming:
    """Play timing configuration value object."""

    window_ms: int = 5000
    aux_min_ms: int = 0
    max_execution_time_ms: int = 30000
    human_simulation_enabled: bool = True

    def validate(self) -> 'ValidationResult':
        """Validate timing configuration."""
        errors = []
        warnings = []

        if self.window_ms < 1000:
            errors.append("Execution window must be at least 1 second")

        if self.aux_min_ms < 0:
            errors.append("Auxiliary minimum time cannot be negative")

        if self.max_execution_time_ms < self.window_ms:
            warnings.append("Maximum execution time is less than window time")

        return ValidationResult(
            is_valid=len(errors) == 0,
            errors=errors,
            warnings=warnings
        )
```

### Game Family Entities

```python
@dataclass
class GameState:
    """Base game state interface."""

    family: str
    variant: str
    timestamp: datetime = field(default_factory=datetime.utcnow)
    game_complete: bool = False
    game_won: Optional[bool] = None

@dataclass
class WordleGameState(GameState):
    """Wordle-specific game state."""

    current_guess_number: int = 0
    max_guesses: int = 6
    word_length: int = 5

    # Current state
    guesses: List[str] = field(default_factory=list)
    feedback: List[List[str]] = field(default_factory=list)  # G/Y/B for each position

    # Available letters
    available_letters: set = field(default_factory=lambda: set('ABCDEFGHIJKLMNOPQRSTUVWXYZ'))
    eliminated_letters: set = field(default_factory=set)
    confirmed_letters: Dict[int, str] = field(default_factory=dict)  # position -> letter
    possible_letters: Dict[int, set] = field(default_factory=dict)  # position -> possible letters

    def update_with_guess_feedback(self, guess: str, feedback: List[str]):
        """Update state with new guess and feedback."""
        self.guesses.append(guess.upper())
        self.feedback.append(feedback)
        self.current_guess_number += 1

        # Update letter knowledge
        for i, (letter, fb) in enumerate(zip(guess.upper(), feedback)):
            if fb == 'G':  # Green - correct position
                self.confirmed_letters[i] = letter
                self.available_letters.discard(letter)
            elif fb == 'Y':  # Yellow - wrong position
                self.available_letters.discard(letter)
                if i not in self.possible_letters:
                    self.possible_letters[i] = set()
                self.possible_letters[i].add(letter)
            else:  # B - Black - not in word
                self.eliminated_letters.add(letter)
                self.available_letters.discard(letter)

        # Check if game is complete
        if feedback == ['G'] * len(guess) or self.current_guess_number >= self.max_guesses:
            self.game_complete = True
            self.game_won = feedback == ['G'] * len(guess)

@dataclass
class RPAGameState(GameState):
    """RPA Challenge game state."""

    current_round: int = 1
    total_rounds: int = 10

    # Form state
    form_fields: Dict[str, 'FormField'] = field(default_factory=dict)
    required_fields: List[str] = field(default_factory=list)
    completed_fields: List[str] = field(default_factory=list)

    # Timing
    timer_remaining_ms: int = 60000
    start_time: Optional[datetime] = None

    # Performance
    accuracy_score: float = 0.0
    speed_score: float = 0.0

    def update_field_completion(self, field_name: str, value: str, correct: bool):
        """Update field completion status."""
        self.completed_fields.append(field_name)

        if field_name in self.form_fields:
            self.form_fields[field_name].value = value
            self.form_fields[field_name].correct = correct

        # Update scores
        self._recalculate_scores()

        # Check if round is complete
        if len(self.completed_fields) >= len(self.required_fields):
            self.game_complete = True
            self.game_won = all(
                self.form_fields[field].correct
                for field in self.required_fields
            )

    def _recalculate_scores(self):
        """Recalculate accuracy and speed scores."""
        if not self.completed_fields:
            return

        # Accuracy: percentage of correct fields
        correct_count = sum(
            1 for field in self.completed_fields
            if self.form_fields[field].correct
        )
        self.accuracy_score = correct_count / len(self.completed_fields)

        # Speed: based on time taken vs time available
        if self.start_time:
            elapsed_ms = (datetime.utcnow() - self.start_time).total_seconds() * 1000
            time_efficiency = 1.0 - (elapsed_ms / 60000)  # Normalize to 60 seconds
            self.speed_score = max(0.0, time_efficiency)

@dataclass
class FormField:
    """RPA form field value object."""

    name: str
    field_type: str  # text, email, phone, etc.
    label: str
    required: bool = False
    value: Optional[str] = None
    correct: Optional[bool] = None
    validation_pattern: Optional[str] = None
```

### Human Simulation Models

```python
@dataclass
class Persona:
    """Persona configuration for human simulation."""

    # Identity
    id: UUID = field(default_factory=uuid4)
    name: str = ""
    description: Optional[str] = None

    # Behavioral Configuration
    role_type: str = "human"  # human, machine, bot
    skill_level: str = "intermediate"  # beginner, intermediate, advanced, expert

    # Typing Characteristics
    base_wpm: int = 45
    wpm_variance: float = 0.15
    error_rate: float = 0.02
    correction_delay_ms: int = 200

    # Decision Making
    base_decision_time_ms: int = 2000
    complexity_factor: float = 1.5
    time_pressure_sensitivity: float = 1.0

    # Attention and Focus
    attention_span_ms: int = 300000  # 5 minutes
    distraction_probability: float = 0.01
    focus_recovery_time_ms: int = 1000

    # Mouse Movement
    mouse_movement_style: str = "natural"  # linear, natural, hesitant
    click_precision: float = 0.95

    # Emotional State
    stress_level: float = 0.0
    confidence_level: float = 0.7
    patience_level: float = 0.8

    # Browser Preferences
    viewport_width: int = 1920
    viewport_height: int = 1080
    user_agent: Optional[str] = None
    timezone: str = "UTC"
    locale: str = "en-US"

    def calculate_typing_delay(self, character: str, context: str = "") -> int:
        """Calculate realistic typing delay for character."""
        # Base delay from WPM
        base_delay_ms = 60000 / (self.base_wpm * 5)  # 5 chars per word average

        # Add variance
        variance = random.uniform(-self.wpm_variance, self.wpm_variance)
        delay_ms = base_delay_ms * (1 + variance)

        # Character-specific adjustments
        if character.isupper():
            delay_ms *= 1.2  # Shift key slows down typing

        if character in ".,!?;:":
            delay_ms *= 1.1  # Punctuation requires more thought

        # Skill level adjustment
        skill_multiplier = {
            "beginner": 1.5,
            "intermediate": 1.0,
            "advanced": 0.8,
            "expert": 0.6
        }
        delay_ms *= skill_multiplier.get(self.skill_level, 1.0)

        return int(delay_ms)

    def should_inject_error(self) -> bool:
        """Determine if typing error should be injected."""
        base_probability = self.error_rate

        # Adjust for stress level
        stress_adjustment = self.stress_level * 0.5

        # Adjust for skill level
        skill_adjustment = {
            "beginner": 1.5,
            "intermediate": 1.0,
            "advanced": 0.7,
            "expert": 0.3
        }

        adjusted_probability = base_probability * (1 + stress_adjustment) * skill_adjustment.get(self.skill_level, 1.0)
        return random.random() < adjusted_probability

    def calculate_decision_time(self, complexity_score: float, time_pressure: float) -> int:
        """Calculate decision time based on complexity and pressure."""
        base_time = self.base_decision_time_ms

        # Complexity adjustment
        complexity_adjustment = complexity_score * self.complexity_factor

        # Time pressure adjustment
        pressure_adjustment = time_pressure * self.time_pressure_sensitivity

        # Skill level adjustment
        skill_multiplier = {
            "beginner": 2.0,
            "intermediate": 1.0,
            "advanced": 0.7,
            "expert": 0.5
        }

        decision_time = base_time * complexity_adjustment * (1 + pressure_adjustment) * skill_multiplier.get(self.skill_level, 1.0)

        return int(decision_time)

@dataclass
class HumanSimulationMetrics:
    """Metrics for human simulation validation."""

    # Typing Metrics
    actual_wpm: float = 0.0
    typing_variance: float = 0.0
    error_count: int = 0
    correction_count: int = 0

    # Decision Metrics
    average_decision_time_ms: float = 0.0
    decision_consistency_score: float = 0.0

    # Attention Metrics
    attention_lapses: int = 0
    focus_duration_ms: int = 0

    # Plausibility Scores
    typing_plausibility: float = 0.0
    timing_plausibility: float = 0.0
    behavior_plausibility: float = 0.0
    overall_plausibility: float = 0.0

    def calculate_overall_plausibility(self):
        """Calculate overall human plausibility score."""
        scores = [
            self.typing_plausibility,
            self.timing_plausibility,
            self.behavior_plausibility
        ]

        self.overall_plausibility = sum(scores) / len(scores)
        return self.overall_plausibility

    def validate_human_baseline(self, baseline: 'HumanBaseline') -> bool:
        """Validate metrics against human baseline."""
        # Check if metrics fall within expected human ranges
        checks = [
            baseline.wpm_min <= self.actual_wpm <= baseline.wpm_max,
            self.error_count <= baseline.max_errors_per_minute,
            self.decision_consistency_score >= baseline.min_consistency_score,
            self.overall_plausibility >= baseline.min_plausibility_threshold
        ]

        return all(checks)

@dataclass
class HumanBaseline:
    """Statistical baselines for human behavior validation."""

    # Typing baselines
    wpm_min: float = 20.0
    wpm_max: float = 120.0
    max_errors_per_minute: int = 10

    # Decision baselines
    min_decision_time_ms: int = 500
    max_decision_time_ms: int = 30000
    min_consistency_score: float = 0.6

    # Plausibility thresholds
    min_plausibility_threshold: float = 0.7
    max_perfect_behavior_threshold: float = 0.95
```

### Performance and Metrics Models

```python
@dataclass
class SessionMetrics:
    """Comprehensive session performance metrics."""

    # Session Identity
    session_id: UUID
    runbook_id: UUID

    # Timing Metrics
    total_execution_time_ms: int = 0
    average_permit_time_ms: float = 0.0
    timing_accuracy_score: float = 0.0
    deadline_violations: int = 0

    # Performance Metrics
    total_permits: int = 0
    successful_permits: int = 0
    failed_permits: int = 0
    timeout_permits: int = 0

    # Human Simulation Metrics
    human_simulation_metrics: HumanSimulationMetrics = None
    behavioral_consistency_score: float = 0.0

    # Game-Specific Metrics
    game_family_metrics: Dict[str, 'GameFamilyMetrics'] = field(default_factory=dict)

    # Resource Usage
    memory_usage_mb: float = 0.0
    cpu_usage_percent: float = 0.0
    network_requests: int = 0

    def calculate_success_rate(self) -> float:
        """Calculate overall success rate."""
        if self.total_permits == 0:
            return 0.0
        return self.successful_permits / self.total_permits

    def calculate_efficiency_score(self) -> float:
        """Calculate execution efficiency score."""
        # Combine success rate, timing accuracy, and resource efficiency
        success_rate = self.calculate_success_rate()
        timing_efficiency = self.timing_accuracy_score
        resource_efficiency = max(0.0, 1.0 - (self.cpu_usage_percent / 100.0))

        return (success_rate + timing_efficiency + resource_efficiency) / 3.0

@dataclass
class GameFamilyMetrics:
    """Game family-specific performance metrics."""

    family: str
    plays_executed: int = 0
    plays_successful: int = 0
    average_execution_time_ms: float = 0.0
    family_specific_metrics: Dict[str, Any] = field(default_factory=dict)

@dataclass
class WordleMetrics(GameFamilyMetrics):
    """Wordle-specific metrics."""

    average_guesses: float = 0.0
    win_rate: float = 0.0
    hard_mode_compliance: bool = True
    word_list_efficiency: float = 0.0

    def __post_init__(self):
        self.family = "wordle"
        self.family_specific_metrics = {
            "average_guesses": self.average_guesses,
            "win_rate": self.win_rate,
            "hard_mode_compliance": self.hard_mode_compliance,
            "word_list_efficiency": self.word_list_efficiency
        }

@dataclass
class RPAMetrics(GameFamilyMetrics):
    """RPA Challenge-specific metrics."""

    average_accuracy: float = 0.0
    average_speed_score: float = 0.0
    form_completion_rate: float = 0.0
    field_error_rate: float = 0.0

    def __post_init__(self):
        self.family = "rpa_challenge"
        self.family_specific_metrics = {
            "average_accuracy": self.average_accuracy,
            "average_speed_score": self.average_speed_score,
            "form_completion_rate": self.form_completion_rate,
            "field_error_rate": self.field_error_rate
        }
```

## Data Storage Architecture

### Database Schema Design

```sql
-- Core Tables
CREATE TABLE sessions (
    id UUID PRIMARY KEY,
    runbook_id UUID NOT NULL,
    status VARCHAR(20) NOT NULL,
    current_phase VARCHAR(20) NOT NULL,
    current_play_index INTEGER DEFAULT 0,
    current_round INTEGER DEFAULT 0,
    current_turn INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    started_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    timing_config JSONB,
    execution_config JSONB,
    context JSONB DEFAULT '{}',
    metrics JSONB,
    FOREIGN KEY (runbook_id) REFERENCES runbooks(id)
);

CREATE TABLE permits (
    permit_id UUID PRIMARY KEY,
    session_id UUID NOT NULL,
    runbook_id UUID NOT NULL,
    play_index INTEGER NOT NULL,
    round_number INTEGER NOT NULL,
    turn_number INTEGER NOT NULL,
    lane VARCHAR(50) DEFAULT 'main',
    status VARCHAR(20) NOT NULL,
    due_ts DOUBLE PRECISION NOT NULL,
    deadline_ts DOUBLE PRECISION NOT NULL,
    window_ms INTEGER NOT NULL,
    aux_min_ms INTEGER DEFAULT 0,
    requested_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    granted_at TIMESTAMP WITH TIME ZONE,
    started_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    payload JSONB DEFAULT '{}',
    result JSONB,
    timing_metrics JSONB,
    FOREIGN KEY (session_id) REFERENCES sessions(id),
    FOREIGN KEY (runbook_id) REFERENCES runbooks(id)
);

CREATE TABLE runbooks (
    id UUID PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    version INTEGER DEFAULT 1,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    creator_id UUID NOT NULL,
    plays JSONB NOT NULL DEFAULT '[]',
    configuration JSONB DEFAULT '{}',
    error_policy VARCHAR(20) DEFAULT 'fail_fast',
    tags TEXT[] DEFAULT '{}',
    category VARCHAR(100),
    FOREIGN KEY (creator_id) REFERENCES users(id)
);

-- Event Store
CREATE TABLE session_events (
    id UUID PRIMARY KEY,
    session_id UUID NOT NULL,
    event_type VARCHAR(100) NOT NULL,
    event_data JSONB NOT NULL,
    occurred_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    sequence_number BIGSERIAL,
    FOREIGN KEY (session_id) REFERENCES sessions(id)
);

-- Metrics Tables
CREATE TABLE session_metrics (
    session_id UUID PRIMARY KEY,
    total_execution_time_ms INTEGER,
    average_permit_time_ms DOUBLE PRECISION,
    timing_accuracy_score DOUBLE PRECISION,
    deadline_violations INTEGER DEFAULT 0,
    total_permits INTEGER DEFAULT 0,
    successful_permits INTEGER DEFAULT 0,
    failed_permits INTEGER DEFAULT 0,
    timeout_permits INTEGER DEFAULT 0,
    human_simulation_metrics JSONB,
    behavioral_consistency_score DOUBLE PRECISION,
    game_family_metrics JSONB DEFAULT '{}',
    memory_usage_mb DOUBLE PRECISION,
    cpu_usage_percent DOUBLE PRECISION,
    network_requests INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    FOREIGN KEY (session_id) REFERENCES sessions(id)
);

-- Indexes for Performance
CREATE INDEX idx_sessions_status ON sessions(status);
CREATE INDEX idx_sessions_created_at ON sessions(created_at);
CREATE INDEX idx_permits_session_id ON permits(session_id);
CREATE INDEX idx_permits_status ON permits(status);
CREATE INDEX idx_permits_due_ts ON permits(due_ts);
CREATE INDEX idx_session_events_session_id ON session_events(session_id);
CREATE INDEX idx_session_events_occurred_at ON session_events(occurred_at);
```

### Redis Data Structures

```python
# Redis key patterns and data structures

class RedisKeyPatterns:
    """Standard Redis key patterns for BotGames data."""

    # Session data
    SESSION_STATE = "session:{session_id}:state"
    SESSION_PERMITS = "session:{session_id}:permits"
    SESSION_CONTEXT = "session:{session_id}:context"

    # Permit queues
    PERMIT_QUEUE = "permits:queue:{lane}"
    PERMIT_PROCESSING = "permits:processing:{session_id}"

    # Timing coordination
    GLOBAL_TICK = "timing:global_tick"
    LANE_TIMING = "timing:lane:{lane}"
    DRIFT_METRICS = "timing:drift_metrics"

    # Caching
    RUNBOOK_CACHE = "cache:runbook:{runbook_id}"
    STRATEGY_CACHE = "cache:strategy:{strategy_key}"
    GAME_STATE_CACHE = "cache:game_state:{session_id}"

    # Real-time metrics
    LIVE_METRICS = "metrics:live:{session_id}"
    SYSTEM_HEALTH = "metrics:system:health"

# Example Redis data structures
session_state_data = {
    "id": "uuid4-string",
    "status": "running",
    "current_phase": "turn_running",
    "current_play_index": 2,
    "timing_config": {
        "global_tick_ms": 1000,
        "tolerance_ms": 10
    },
    "updated_at": "2025-09-20T10:30:00Z"
}

permit_queue_item = {
    "permit_id": "uuid4-string",
    "session_id": "uuid4-string",
    "priority": 1,
    "due_ts": 1695204600.123,
    "deadline_ts": 1695204605.123,
    "payload": {"play_index": 2, "game_family": "wordle"}
}

live_metrics_data = {
    "timestamp": 1695204600,
    "active_sessions": 45,
    "permits_per_second": 23.5,
    "average_response_time_ms": 245,
    "error_rate": 0.02,
    "system_load": 67.3
}
```

## Data Flow Patterns

### Event Sourcing Implementation

```python
class SessionEventStore:
    """Event store for session aggregate events."""

    async def append_events(
        self,
        session_id: UUID,
        events: List[SessionEvent],
        expected_version: int
    ):
        """Append events to session stream with optimistic concurrency."""
        async with self.db_pool.acquire() as conn:
            async with conn.transaction():
                # Check current version
                current_version = await self._get_stream_version(conn, session_id)

                if current_version != expected_version:
                    raise ConcurrencyError(
                        f"Expected version {expected_version}, got {current_version}"
                    )

                # Insert events
                for event in events:
                    await conn.execute(
                        """
                        INSERT INTO session_events
                        (id, session_id, event_type, event_data, occurred_at)
                        VALUES ($1, $2, $3, $4, $5)
                        """,
                        event.id,
                        session_id,
                        event.event_type,
                        json.dumps(event.dict()),
                        event.occurred_at
                    )

    async def get_events(
        self,
        session_id: UUID,
        from_version: int = 0
    ) -> List[SessionEvent]:
        """Get events for session from specified version."""
        async with self.db_pool.acquire() as conn:
            rows = await conn.fetch(
                """
                SELECT event_type, event_data, occurred_at, sequence_number
                FROM session_events
                WHERE session_id = $1 AND sequence_number > $2
                ORDER BY sequence_number ASC
                """,
                session_id,
                from_version
            )

            events = []
            for row in rows:
                event_data = json.loads(row['event_data'])
                event_class = self._get_event_class(row['event_type'])
                event = event_class(**event_data)
                events.append(event)

            return events

    async def rebuild_aggregate(self, session_id: UUID) -> Session:
        """Rebuild session aggregate from event stream."""
        events = await self.get_events(session_id)

        # Start with empty session
        session = Session(id=session_id)

        # Apply events in order
        for event in events:
            session = event.apply(session)

        return session
```

### CQRS Query Models

```python
class SessionQueryModel:
    """Optimized read model for session queries."""

    async def get_session_summary(self, session_id: UUID) -> SessionSummary:
        """Get session summary optimized for UI display."""
        async with self.read_db.acquire() as conn:
            row = await conn.fetchrow(
                """
                SELECT
                    s.id,
                    s.status,
                    s.current_phase,
                    s.current_play_index,
                    s.created_at,
                    s.started_at,
                    r.name as runbook_name,
                    COUNT(p.permit_id) as total_permits,
                    COUNT(CASE WHEN p.status = 'completed' THEN 1 END) as completed_permits,
                    AVG(CASE WHEN p.status = 'completed' THEN p.timing_metrics->>'execution_duration_ms' END) as avg_execution_time
                FROM sessions s
                JOIN runbooks r ON s.runbook_id = r.id
                LEFT JOIN permits p ON s.id = p.session_id
                WHERE s.id = $1
                GROUP BY s.id, r.name
                """,
                session_id
            )

            return SessionSummary(**dict(row))

    async def get_active_sessions_dashboard(self, user_id: UUID) -> List[SessionDashboard]:
        """Get active sessions for dashboard display."""
        # Optimized query with pre-calculated metrics
        async with self.read_db.acquire() as conn:
            rows = await conn.fetch(
                """
                SELECT
                    s.id,
                    s.status,
                    r.name as runbook_name,
                    s.current_play_index,
                    COUNT(p.permit_id) as progress,
                    sm.timing_accuracy_score,
                    sm.behavioral_consistency_score
                FROM sessions s
                JOIN runbooks r ON s.runbook_id = r.id AND r.creator_id = $1
                LEFT JOIN permits p ON s.id = p.session_id
                LEFT JOIN session_metrics sm ON s.id = sm.session_id
                WHERE s.status IN ('running', 'paused')
                GROUP BY s.id, r.name, sm.timing_accuracy_score, sm.behavioral_consistency_score
                ORDER BY s.started_at DESC
                """,
                user_id
            )

            return [SessionDashboard(**dict(row)) for row in rows]
```

## Conclusion

This comprehensive domain model design provides a robust foundation for the BotGames system, addressing all functional requirements while supporting scalability, maintainability, and performance. The design emphasizes:

- **Rich Domain Models**: Comprehensive entities with business logic encapsulation
- **Event Sourcing**: Complete audit trails and state reconstruction capabilities
- **CQRS Optimization**: Separate read/write models for performance
- **Human Simulation**: Detailed persona and metrics models for realistic behavior
- **Performance Monitoring**: Comprehensive metrics and analytics capabilities

The data architecture supports both transactional requirements and analytical workloads, ensuring the BotGames platform can scale to handle high-volume automation scenarios while maintaining data integrity and providing rich insights into system performance and human simulation effectiveness.

---

*This domain model design serves as the authoritative specification for implementing data structures and persistence in the BotGames project.*