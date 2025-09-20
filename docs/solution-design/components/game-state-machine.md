# Game State Machine Architecture

**Document ID**: SOL-COMP-005
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: Issue #10 - Integrate State Machine Patterns for Game Lifecycle

## Overview

The Game State Machine provides predictable game lifecycle management with phase transitions, immutable snapshots, and built-in metrics tracking. Based on proven patterns from Botdle's GameStateMachine, this architecture ensures consistent state management across different game families while maintaining observability and error handling.

**Satisfies Requirements**:
- REQ-FUNC-006: Session state management with predictable transitions
- REQ-FUNC-041: Error handling with state consistency
- REQ-FUNC-050: Observability through state transition tracking

## Architecture

### State Machine Core

```python
from enum import Enum
from dataclasses import dataclass, field
from typing import Protocol, Dict, Any, Optional
import time
from abc import ABC, abstractmethod

class GamePhase(Enum):
    """Game lifecycle phases with clear transition rules"""
    INIT = "init"
    READY = "ready"
    ROUND_START = "round_start"
    TURN_READY = "turn_ready"
    TURN_RUNNING = "turn_running"
    TURN_DONE = "turn_done"
    ROUND_COMPLETE = "round_complete"
    SESSION_DONE = "session_done"

class TransitionTrigger(Enum):
    """Triggers for phase transitions"""
    USER_ACTION = "user_action"
    TIMEOUT = "timeout"
    ERROR = "error"
    COMPLETION = "completion"
    EXTERNAL_EVENT = "external_event"
    SYSTEM_PAUSE = "system_pause"
    SYSTEM_RESUME = "system_resume"

@dataclass(frozen=True)
class PhaseTransition:
    """Immutable phase transition record for observability"""
    from_phase: GamePhase
    to_phase: GamePhase
    timestamp: float
    trigger: TransitionTrigger
    context: Dict[str, Any] = field(default_factory=dict)
    metrics: Dict[str, float] = field(default_factory=dict)
    error_details: Optional[str] = None
```

### GameActor Protocol

```python
class GameActor(Protocol):
    """Protocol-based interface for game-specific logic"""

    @abstractmethod
    async def initialize_game(self, context: "GameContext") -> bool:
        """Initialize game-specific state and resources"""
        ...

    @abstractmethod
    async def start_round(self, context: "GameContext") -> bool:
        """Begin a new round of gameplay"""
        ...

    @abstractmethod
    async def prepare_turn(self, context: "GameContext") -> bool:
        """Prepare for the next turn"""
        ...

    @abstractmethod
    async def execute_turn(self, context: "GameContext") -> "TurnResult":
        """Execute the main turn action"""
        ...

    @abstractmethod
    async def complete_turn(self, context: "GameContext", result: "TurnResult") -> bool:
        """Process turn completion and state updates"""
        ...

    @abstractmethod
    async def complete_round(self, context: "GameContext") -> "RoundResult":
        """Finalize round and determine if session continues"""
        ...

    @abstractmethod
    async def cleanup_session(self, context: "GameContext") -> None:
        """Clean up resources and finalize session"""
        ...
```

### Game State Machine Implementation

```python
@dataclass
class GameContext:
    """Mutable game context passed to actor methods"""
    session_id: str
    runbook_id: str
    play_index: int
    round_number: int
    turn_number: int
    game_specific_state: Dict[str, Any] = field(default_factory=dict)
    error_count: int = 0
    last_error: Optional[str] = None

class GameStateMachine:
    """Core state machine for game lifecycle management"""

    def __init__(self, actor: GameActor):
        self.actor = actor
        self.current_phase = GamePhase.INIT
        self.context = GameContext("", "", 0, 0, 0)
        self.transitions: List[PhaseTransition] = []
        self.metrics: Dict[str, float] = {}
        self._paused = False

    def get_current_snapshot(self) -> "GameStateSnapshot":
        """Return immutable snapshot of current state"""
        return GameStateSnapshot(
            phase=self.current_phase,
            context=self.context,
            transitions=self.transitions.copy(),
            metrics=self.metrics.copy(),
            is_paused=self._paused
        )

    async def advance_phase(self, trigger: TransitionTrigger,
                          context_updates: Dict[str, Any] = None) -> PhaseTransition:
        """Execute state transition with validation and metrics"""
        old_phase = self.current_phase
        new_phase = self._determine_next_phase(old_phase, trigger)

        # Validate transition
        if not self._is_valid_transition(old_phase, new_phase):
            raise InvalidTransitionError(f"Cannot transition from {old_phase} to {new_phase}")

        # Update context if provided
        if context_updates:
            for key, value in context_updates.items():
                setattr(self.context, key, value)

        # Record transition
        transition = PhaseTransition(
            from_phase=old_phase,
            to_phase=new_phase,
            timestamp=time.time(),
            trigger=trigger,
            context=context_updates or {},
            metrics=self._collect_phase_metrics(old_phase, new_phase)
        )

        self.current_phase = new_phase
        self.transitions.append(transition)

        # Execute phase-specific logic
        await self._execute_phase_action(new_phase)

        return transition

    def _determine_next_phase(self, current: GamePhase, trigger: TransitionTrigger) -> GamePhase:
        """Determine next phase based on current phase and trigger"""
        if trigger == TransitionTrigger.ERROR:
            return self._handle_error_transition(current)

        if trigger == TransitionTrigger.SYSTEM_PAUSE:
            return current  # Stay in current phase when paused

        if trigger == TransitionTrigger.SYSTEM_RESUME:
            return current  # Resume current phase

        # Normal progression
        phase_progression = {
            GamePhase.INIT: GamePhase.READY,
            GamePhase.READY: GamePhase.ROUND_START,
            GamePhase.ROUND_START: GamePhase.TURN_READY,
            GamePhase.TURN_READY: GamePhase.TURN_RUNNING,
            GamePhase.TURN_RUNNING: GamePhase.TURN_DONE,
            GamePhase.TURN_DONE: GamePhase.TURN_READY,  # Next turn or round complete
            GamePhase.ROUND_COMPLETE: GamePhase.ROUND_START,  # Next round or session done
            GamePhase.SESSION_DONE: GamePhase.SESSION_DONE
        }

        return phase_progression.get(current, current)

    def _is_valid_transition(self, from_phase: GamePhase, to_phase: GamePhase) -> bool:
        """Validate state transition rules"""
        valid_transitions = {
            GamePhase.INIT: [GamePhase.READY],
            GamePhase.READY: [GamePhase.ROUND_START, GamePhase.SESSION_DONE],
            GamePhase.ROUND_START: [GamePhase.TURN_READY, GamePhase.SESSION_DONE],
            GamePhase.TURN_READY: [GamePhase.TURN_RUNNING, GamePhase.ROUND_COMPLETE],
            GamePhase.TURN_RUNNING: [GamePhase.TURN_DONE, GamePhase.ROUND_COMPLETE],
            GamePhase.TURN_DONE: [GamePhase.TURN_READY, GamePhase.ROUND_COMPLETE],
            GamePhase.ROUND_COMPLETE: [GamePhase.ROUND_START, GamePhase.SESSION_DONE],
            GamePhase.SESSION_DONE: []
        }

        return to_phase in valid_transitions.get(from_phase, [])

    async def _execute_phase_action(self, phase: GamePhase) -> None:
        """Execute actor-specific logic for each phase"""
        if self._paused and phase != GamePhase.SESSION_DONE:
            return  # Skip execution when paused

        try:
            if phase == GamePhase.READY:
                await self.actor.initialize_game(self.context)
            elif phase == GamePhase.ROUND_START:
                await self.actor.start_round(self.context)
            elif phase == GamePhase.TURN_READY:
                await self.actor.prepare_turn(self.context)
            elif phase == GamePhase.TURN_RUNNING:
                result = await self.actor.execute_turn(self.context)
                self.context.game_specific_state['last_turn_result'] = result
            elif phase == GamePhase.TURN_DONE:
                result = self.context.game_specific_state.get('last_turn_result')
                await self.actor.complete_turn(self.context, result)
            elif phase == GamePhase.ROUND_COMPLETE:
                await self.actor.complete_round(self.context)
            elif phase == GamePhase.SESSION_DONE:
                await self.actor.cleanup_session(self.context)

        except Exception as e:
            self.context.error_count += 1
            self.context.last_error = str(e)
            # Transition to error handling
            await self.advance_phase(TransitionTrigger.ERROR)

    def _collect_phase_metrics(self, from_phase: GamePhase, to_phase: GamePhase) -> Dict[str, float]:
        """Collect metrics for phase transition"""
        return {
            "transition_time": time.time(),
            "error_count": float(self.context.error_count),
            "turn_number": float(self.context.turn_number),
            "round_number": float(self.context.round_number)
        }

    def pause(self) -> None:
        """Pause state machine execution"""
        self._paused = True

    def resume(self) -> None:
        """Resume state machine execution"""
        self._paused = False

    def is_paused(self) -> bool:
        """Check if state machine is paused"""
        return self._paused
```

### Game-Specific Implementations

#### Wordle Game Actor

```python
class WordleGameActor:
    """Wordle-specific implementation of GameActor protocol"""

    def __init__(self, browser_service: "BrowserService", strategy_composer: "StrategyComposer"):
        self.browser = browser_service
        self.strategy = strategy_composer

    async def initialize_game(self, context: GameContext) -> bool:
        """Initialize Wordle game state"""
        context.game_specific_state.update({
            "max_guesses": 6,
            "current_guess": 0,
            "guesses": [],
            "feedback": [],
            "solved": False
        })
        return True

    async def start_round(self, context: GameContext) -> bool:
        """Start new Wordle round"""
        context.round_number += 1
        context.turn_number = 0
        context.game_specific_state.update({
            "current_guess": 0,
            "guesses": [],
            "feedback": [],
            "solved": False
        })
        return True

    async def prepare_turn(self, context: GameContext) -> bool:
        """Prepare for next Wordle guess"""
        context.turn_number += 1
        # Generate word using strategy system
        word = await self.strategy.generate_word(context)
        context.game_specific_state["next_word"] = word
        return True

    async def execute_turn(self, context: GameContext) -> "TurnResult":
        """Execute Wordle guess"""
        word = context.game_specific_state["next_word"]
        feedback = await self.browser.make_guess(word)

        context.game_specific_state["guesses"].append(word)
        context.game_specific_state["feedback"].append(feedback)
        context.game_specific_state["current_guess"] += 1

        return TurnResult(
            success=True,
            action="guess",
            result={"word": word, "feedback": feedback}
        )

    async def complete_turn(self, context: GameContext, result: "TurnResult") -> bool:
        """Process Wordle turn completion"""
        feedback = result.result["feedback"]

        # Check if solved
        if all(tile == "correct" for tile in feedback):
            context.game_specific_state["solved"] = True

        return True

    async def complete_round(self, context: GameContext) -> "RoundResult":
        """Complete Wordle round"""
        solved = context.game_specific_state["solved"]
        guesses = context.game_specific_state["current_guess"]
        max_guesses = context.game_specific_state["max_guesses"]

        return RoundResult(
            success=solved,
            completed=solved or guesses >= max_guesses,
            score=guesses if solved else None
        )

    async def cleanup_session(self, context: GameContext) -> None:
        """Clean up Wordle session resources"""
        await self.browser.close_game()
```

## Integration with Core Entities

### Updated Session Entity

The Session entity in `core-entities.yaml` already includes state machine integration:

```yaml
Session:
  properties:
    # State machine integration
    current_phase:
      type: string
      enum: [init, ready, round_start, turn_ready, turn_running, turn_done, round_complete, session_done]
    phase_transitions:
      type: array
      items: { $ref: '#/components/schemas/PhaseTransition' }
```

### State Machine Factory

```python
class GameStateMachineFactory:
    """Factory for creating game-specific state machines"""

    @staticmethod
    def create_state_machine(game_family: str,
                           browser_service: "BrowserService",
                           strategy_composer: "StrategyComposer") -> GameStateMachine:
        """Create state machine for specific game family"""

        if game_family == "wordle":
            actor = WordleGameActor(browser_service, strategy_composer)
        elif game_family == "rpa_challenge":
            actor = RPAChallengeGameActor(browser_service, strategy_composer)
        else:
            raise UnsupportedGameError(f"Unsupported game family: {game_family}")

        return GameStateMachine(actor)
```

## Error Handling and Recovery

### Error States and Recovery

```python
class GameStateMachineErrorHandler:
    """Centralized error handling for state machine"""

    def __init__(self, max_errors: int = 3):
        self.max_errors = max_errors

    async def handle_error(self, state_machine: GameStateMachine,
                          error: Exception) -> TransitionTrigger:
        """Handle errors and determine recovery strategy"""

        context = state_machine.context

        if context.error_count >= self.max_errors:
            # Too many errors, terminate session
            return TransitionTrigger.ERROR

        if isinstance(error, BrowserError):
            # Browser-specific recovery
            await self._recover_browser(state_machine)
            return TransitionTrigger.COMPLETION

        if isinstance(error, StrategyError):
            # Strategy-specific recovery
            await self._recover_strategy(state_machine)
            return TransitionTrigger.COMPLETION

        # Generic error handling
        return TransitionTrigger.ERROR
```

## Performance and Observability

### Metrics Collection

```python
class StateMetricsCollector:
    """Collect performance metrics for state transitions"""

    def __init__(self):
        self.phase_durations: Dict[GamePhase, List[float]] = {}
        self.transition_counts: Dict[str, int] = {}
        self.error_patterns: List[str] = []

    def record_transition(self, transition: PhaseTransition) -> None:
        """Record transition metrics"""

        # Track transition counts
        transition_key = f"{transition.from_phase}->{transition.to_phase}"
        self.transition_counts[transition_key] = \
            self.transition_counts.get(transition_key, 0) + 1

        # Track error patterns
        if transition.trigger == TransitionTrigger.ERROR:
            self.error_patterns.append(transition.error_details or "unknown")

    def get_performance_summary(self) -> Dict[str, Any]:
        """Generate performance summary"""
        return {
            "total_transitions": sum(self.transition_counts.values()),
            "most_common_transitions": sorted(
                self.transition_counts.items(),
                key=lambda x: x[1],
                reverse=True
            )[:5],
            "error_rate": len(self.error_patterns) / max(sum(self.transition_counts.values()), 1),
            "common_errors": list(set(self.error_patterns))[:5]
        }
```

## API Integration

### State Machine Service Endpoints

```yaml
# Integration with existing service APIs
paths:
  /sessions/{session_id}/state:
    get:
      summary: Get session state machine status
      responses:
        200:
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/GameStateSnapshot'

  /sessions/{session_id}/transitions:
    get:
      summary: Get phase transition history
      responses:
        200:
          content:
            application/json:
              schema:
                type: array
                items:
                  $ref: '#/components/schemas/PhaseTransition'

  /sessions/{session_id}/advance:
    post:
      summary: Manually advance phase (for testing/debugging)
      requestBody:
        content:
          application/json:
            schema:
              type: object
              properties:
                trigger:
                  type: string
                  enum: [user_action, timeout, completion]
                context_updates:
                  type: object
```

## Testing Strategy

### Unit Tests

```python
import pytest
from unittest.mock import AsyncMock

class TestGameStateMachine:

    @pytest.fixture
    def mock_actor(self):
        actor = AsyncMock(spec=GameActor)
        return actor

    @pytest.fixture
    def state_machine(self, mock_actor):
        return GameStateMachine(mock_actor)

    async def test_normal_phase_progression(self, state_machine):
        """Test normal phase progression through game lifecycle"""

        # Initialize
        transition = await state_machine.advance_phase(TransitionTrigger.USER_ACTION)
        assert transition.to_phase == GamePhase.READY

        # Start round
        transition = await state_machine.advance_phase(TransitionTrigger.COMPLETION)
        assert transition.to_phase == GamePhase.ROUND_START

        # Verify actor methods called
        state_machine.actor.initialize_game.assert_called_once()
        state_machine.actor.start_round.assert_called_once()

    async def test_error_handling(self, state_machine):
        """Test error transition and recovery"""

        # Simulate error during turn execution
        state_machine.actor.execute_turn.side_effect = Exception("Test error")

        await state_machine.advance_phase(TransitionTrigger.USER_ACTION)  # -> READY
        await state_machine.advance_phase(TransitionTrigger.COMPLETION)   # -> ROUND_START
        await state_machine.advance_phase(TransitionTrigger.COMPLETION)   # -> TURN_READY

        with pytest.raises(Exception):
            await state_machine.advance_phase(TransitionTrigger.COMPLETION)  # -> TURN_RUNNING (error)

        assert state_machine.context.error_count == 1
        assert "Test error" in state_machine.context.last_error

    async def test_pause_resume(self, state_machine):
        """Test pause and resume functionality"""

        # Advance to running state
        await state_machine.advance_phase(TransitionTrigger.USER_ACTION)  # -> READY

        # Pause
        state_machine.pause()
        assert state_machine.is_paused()

        # Try to advance while paused (should not execute actor methods)
        await state_machine.advance_phase(TransitionTrigger.COMPLETION)

        # Resume
        state_machine.resume()
        assert not state_machine.is_paused()
```

## Implementation Guidelines

### Phase 1: Core State Machine
1. Implement `GameStateMachine` class with basic phase management
2. Create `PhaseTransition` and `GameContext` data structures
3. Add basic error handling and metrics collection
4. Integrate with existing `Session` entity

### Phase 2: Game-Specific Actors
1. Implement `WordleGameActor` for Wordle automation
2. Create factory pattern for actor creation
3. Add game-specific state management
4. Integrate with browser automation service

### Phase 3: Integration and Testing
1. Integrate state machine with Scheduler service
2. Add API endpoints for state monitoring
3. Implement comprehensive test suite
4. Add performance monitoring and metrics

### Phase 4: Advanced Features
1. Add advanced error recovery patterns
2. Implement state persistence and recovery
3. Add support for complex game flows
4. Optimize performance for concurrent sessions

This state machine architecture provides the foundation for predictable, observable, and maintainable game lifecycle management while supporting the diverse requirements of different game families.