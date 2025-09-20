# Solver Engine Design

**Document ID**: SOL-COMP-002
**Version**: 1.0
**Last Updated**: 2025-01-20
**Satisfies**: [REQ-FUNC-208](../../requirements/functional/gaming.md), [REQ-FUNC-301](../../requirements/functional/personas.md), [REQ-FUNC-310](../../requirements/functional/personas.md)

## Overview

The Solver Engine provides constraint-based reasoning, multi-strategy execution, and human simulation for automated gameplay. It implements a sophisticated decision-making system that balances algorithmic optimization with human-like behavior patterns to achieve realistic gameplay performance.

The engine is designed around a **progressive confidence model** where decision quality improves gradually through multiple strategies, constraint accumulation, and validation pipelines, ensuring that gameplay appears naturally human rather than algorithmically perfect.

**Based on**: Exploratory implementations from `botdle/solver` and `botgames/solver` packages.

## Responsibilities

### Primary Responsibilities
- Execute multiple strategies simultaneously to generate candidate solutions
- Apply constraint-based reasoning to filter and validate candidates
- Implement progressive confidence building with realistic improvement curves
- Simulate human-like decision-making through configurable personas
- Provide explainable reasoning for commentary and debugging systems

### Secondary Responsibilities
- Inject realistic errors and corrections to maintain human appearance
- Support interactive plausibility validation for large confidence jumps
- Manage vocabulary and word lists for different game variants
- Collect metrics and performance data for strategy optimization

### Out of Scope
- Browser automation and DOM interaction (handled by Browser Runner)
- Session management and timing coordination (handled by Scheduler)
- Multi-game orchestration (handled by Runbook API)
- External API communication (handled by individual services)

## Architecture

### High-Level Structure

```mermaid
graph TB
    subgraph "Solver Engine"
        Context[Game Context] --> Strategies[Strategy Executor]
        Strategies --> Fusion[Candidate Fusion]
        Fusion --> Persona[Persona Selector]
        Persona --> Validator[Plausibility Validator]
        Validator --> Confidence[Confidence Tracker]

        Constraints[Constraint System] --> Strategies
        Constraints --> Validator

        ErrorSim[Error Simulator] --> Persona
        Vocabulary[Vocabulary Manager] --> Strategies
    end

    subgraph "External Components"
        GameRunner[Game Runner] --> Context
        Context --> GameRunner
        Commentary[Commentary Engine] --> Confidence
    end
```

### Component Interactions

The Solver Engine operates as a **stateful decision system** that:

1. **Receives game context** from the Browser Runner with current state
2. **Applies constraints** learned from previous turns and feedback
3. **Executes multiple strategies** to generate candidate solutions
4. **Fuses candidates** using persona-weighted metrics
5. **Validates plausibility** of selected candidates
6. **Tracks confidence** progression to maintain human-like improvement
7. **Returns decisions** with explanatory metadata for commentary

### Data Flow

```mermaid
sequenceDiagram
    participant BR as Browser Runner
    participant SE as Solver Engine
    participant CS as Constraint System
    participant ST as Strategy Executor
    participant PS as Persona Selector

    BR->>SE: GameContext(state, feedback, constraints)
    SE->>CS: update_constraints(feedback)
    SE->>ST: execute_strategies(context, constraints)
    ST->>ST: entropy_strategy() → candidates
    ST->>ST: distance_strategy() → candidates
    ST->>ST: filter_strategy() → candidates
    ST->>PS: fuse_candidates(strategies, persona)
    PS->>PS: apply_confidence_gates()
    PS->>SE: selected_candidate + confidence
    SE->>BR: Decision(word, confidence, reasoning)
```

## Core Components

### Game Context Management

```python
@dataclass
class GameContext:
    """Unified context for solver decision-making."""
    # Game state (required)
    attempt_number: int
    remaining_attempts: int
    word_length: int
    constraint_set: Constraints
    feedback_history: List[Tuple[str, List[str]]]
    tried_words: Set[str]
    used_letters: Set[str]
    confidence_level: float
    strategy_history: List[str]
    candidates: List[str]

    # Optional with defaults
    max_attempts: int = 6
    target_word: Optional[str] = None  # for testing
    error_count: int = 0
```

**Design Rationale**: The GameContext provides a comprehensive snapshot of game state that enables stateless strategy execution while maintaining all necessary decision-making context.

### Constraint-Based Reasoning System

```python
@dataclass
class Constraints:
    """Constraint knowledge base from feedback."""
    greens: Dict[int, str] = field(default_factory=dict)      # position → letter
    yellows: Dict[str, Set[int]] = field(default_factory=dict) # letter → banned positions
    min_counts: Dict[str, int] = field(default_factory=dict)   # letter → minimum count
    max_counts: Dict[str, int] = field(default_factory=dict)   # letter → maximum count

def update_constraints_from_feedback(
    constraints: Constraints,
    guess: str,
    feedback: List[str]
) -> None:
    """Update constraint system from game feedback."""
    # Implementation handles green/yellow/gray feedback
    # Maintains letter count constraints
    # Supports position-based reasoning
```

**Key Features**:
- **Incremental Learning**: Constraints accumulate knowledge across turns
- **Position Tracking**: Precise position-based letter constraints
- **Count Management**: Minimum/maximum letter occurrence constraints
- **Conflict Resolution**: Handles contradictory feedback gracefully

### Multi-Strategy Execution

```python
class StrategyExecutor:
    """Coordinates multiple strategy execution."""

    def __init__(self):
        self.strategies = {
            'entropy': EntropyStrategy(),
            'distance': DistanceStrategy(),
            'filter': FilterStrategy(),
            'frequency': FrequencyStrategy()
        }

    def execute_all_strategies(
        self,
        context: GameContext,
        constraints: Constraints
    ) -> Dict[str, List[Candidate]]:
        """Execute all registered strategies."""
        results = {}
        for name, strategy in self.strategies.items():
            candidates = strategy.generate_candidates(context, constraints)
            results[name] = candidates
        return results
```

**Strategy Implementations**:

#### Entropy Strategy
- **Purpose**: Maximize information gain per guess
- **Algorithm**: Calculate expected information from letter frequency distributions
- **Best For**: Early game exploration and constraint building

#### Distance Strategy
- **Purpose**: Minimize Levenshtein distance to previous guesses
- **Algorithm**: Generate candidates similar to high-confidence previous attempts
- **Best For**: Convergence when close to solution

#### Filter Strategy
- **Purpose**: Apply hard constraints and eliminate impossible candidates
- **Algorithm**: Boolean constraint satisfaction with vocabulary filtering
- **Best For**: Constraint enforcement and candidate pruning

#### Frequency Strategy
- **Purpose**: Prefer common letters and word patterns
- **Algorithm**: Rank candidates by letter frequency and word commonality
- **Best For**: Human-like word selection preferences

### Progressive Confidence System

```python
class ProgressiveConfidenceEnforcer:
    """Enforces human-like confidence building."""

    def __init__(self, max_jump: float = 0.25):
        self.max_jump = max_jump
        self.confidence_history = []

    def enforce_progressive_building(
        self,
        current_confidence: float,
        target_confidence: float
    ) -> float:
        """Limit confidence increases to maintain realism."""
        if not self.confidence_history:
            self.confidence_history.append(current_confidence)
            return current_confidence

        last_confidence = self.confidence_history[-1]
        delta = target_confidence - last_confidence

        # Limit jumps to max_jump (default 25%)
        if delta > self.max_jump:
            adjusted_confidence = last_confidence + self.max_jump
        else:
            adjusted_confidence = target_confidence

        self.confidence_history.append(adjusted_confidence)
        return adjusted_confidence
```

**Key Features**:
- **Maximum Jump Limit**: Prevents unrealistic confidence spikes (25% max)
- **Historical Tracking**: Maintains confidence progression across turns
- **Gradual Building**: Enforces natural learning curve progression
- **Validation Gates**: Triggers plausibility checks for large jumps

### Persona-Driven Candidate Selection

```python
class PersonaSelector:
    """Applies persona configuration to candidate selection."""

    def select_candidate(
        self,
        candidates: Dict[str, List[Candidate]],
        persona: Persona
    ) -> Tuple[str, float, str]:
        """Select final candidate using persona weights."""

        # Fuse candidates from all strategies
        fused_candidates = self.fuse_candidates(candidates)

        # Apply persona weights to metrics
        weighted_candidates = self.apply_persona_weights(
            fused_candidates, persona.weights
        )

        # Apply selection policy (argmax, softmax, epsilon-greedy)
        selected = self.apply_selection_policy(
            weighted_candidates, persona.policy
        )

        # Apply confidence gates and error simulation
        final_candidate, confidence = self.apply_confidence_gates(
            selected, persona
        )

        return final_candidate, confidence, self.get_reasoning(selected)
```

**Selection Policies**:
- **Argmax**: Select highest-weighted candidate (machine-like)
- **Softmax**: Probabilistic selection based on weights (human-like)
- **Epsilon-Greedy**: Mix of optimal and exploratory choices

### Human Error Simulation

```python
class HumanErrorSimulator:
    """Simulates realistic human errors and corrections."""

    def inject_errors(
        self,
        candidate: str,
        persona: Persona,
        context: GameContext
    ) -> Tuple[str, bool]:
        """Apply persona-based error injection."""

        error_probability = self.calculate_error_probability(
            persona, context.confidence_level, context.attempt_number
        )

        if random.random() < error_probability:
            # Apply error types based on persona configuration
            if persona.style.mistype_prob > random.random():
                return self.apply_typing_error(candidate), True
            elif persona.style.rare_word_avoid > random.random():
                return self.avoid_rare_words(candidate, context), True

        return candidate, False
```

**Error Types**:
- **Typing Errors**: Simulate keyboard mistakes and corrections
- **Rare Word Avoidance**: Prefer common words based on persona
- **Confidence-Based Errors**: More errors when confidence is low
- **Fatigue Simulation**: Increased errors with longer sessions

### Plausibility Validation

```python
class InteractivePlausibilityValidator:
    """Validates decision plausibility with optional intervention."""

    def validate_selection(
        self,
        candidate: str,
        confidence_jump: float,
        context: GameContext
    ) -> Tuple[bool, str]:
        """Validate if selection appears plausibly human."""

        # Check for implausible confidence jumps
        if confidence_jump > self.LARGE_JUMP_THRESHOLD:
            return self.validate_large_confidence_jump(
                candidate, confidence_jump, context
            )

        # Check for unusual word choices
        if self.is_unusual_word_choice(candidate, context):
            return self.validate_unusual_choice(candidate, context)

        # Check for strategy consistency
        if not self.is_strategy_consistent(candidate, context):
            return self.validate_strategy_inconsistency(candidate, context)

        return True, "Selection passes plausibility checks"
```

**Validation Criteria**:
- **Confidence Jump Analysis**: Flag jumps >25% for review
- **Word Choice Consistency**: Ensure words match persona preferences
- **Strategy Coherence**: Validate selection aligns with strategy history
- **Timing Plausibility**: Check decision speed against persona timing

## Error Handling

### Validation Strategies

```python
class ValidationPipeline:
    """Multi-stage validation with fallback recovery."""

    def validate_candidate(
        self,
        candidate: str,
        context: GameContext
    ) -> ValidationResult:
        """Run comprehensive candidate validation."""

        # Stage 1: Constraint Validation
        if not self.satisfies_constraints(candidate, context.constraint_set):
            return ValidationResult.CONSTRAINT_VIOLATION

        # Stage 2: Vocabulary Validation
        if not self.is_valid_word(candidate):
            return ValidationResult.INVALID_WORD

        # Stage 3: Plausibility Validation
        if not self.is_plausible_choice(candidate, context):
            return ValidationResult.IMPLAUSIBLE_CHOICE

        # Stage 4: Persona Validation
        if not self.matches_persona(candidate, context.persona):
            return ValidationResult.PERSONA_MISMATCH

        return ValidationResult.VALID
```

### Fallback Strategies

When primary selection fails validation:

1. **Constraint Fallback**: Select highest-confidence constraint-satisfying word
2. **Strategy Fallback**: Use different strategy for candidate generation
3. **Vocabulary Fallback**: Select from proven valid word list
4. **Random Fallback**: Choose randomly from valid candidates (last resort)

### Error Recovery Patterns

```python
def recover_from_validation_failure(
    self,
    failure_type: ValidationResult,
    context: GameContext
) -> str:
    """Implement recovery strategy for validation failures."""

    if failure_type == ValidationResult.CONSTRAINT_VIOLATION:
        # Use filter strategy to find constraint-satisfying candidates
        return self.filter_strategy.generate_safe_candidate(context)

    elif failure_type == ValidationResult.IMPLAUSIBLE_CHOICE:
        # Reduce confidence and select more conservative option
        return self.select_conservative_candidate(context)

    elif failure_type == ValidationResult.PERSONA_MISMATCH:
        # Re-apply persona weights with stricter thresholds
        return self.reselect_with_strict_persona(context)

    else:
        # Final fallback to known good words
        return self.select_fallback_word(context)
```

## Performance Considerations

### Algorithmic Optimization

- **Constraint Caching**: Cache constraint satisfaction results for repeated candidates
- **Strategy Parallelization**: Execute strategies concurrently when possible
- **Vocabulary Indexing**: Pre-index word lists by letter patterns and frequencies
- **Memoization**: Cache expensive calculations (entropy, distance metrics)

### Memory Management

- **Constraint Pruning**: Remove obsolete constraints after game completion
- **History Limiting**: Maintain sliding window of recent game history
- **Vocabulary Filtering**: Load only relevant word subsets per game variant
- **Candidate Deduplication**: Remove duplicate candidates across strategies

### Real-Time Performance

```python
class PerformanceOptimizer:
    """Optimizations for real-time gameplay requirements."""

    def __init__(self):
        self.constraint_cache = {}
        self.vocabulary_index = self.build_vocabulary_index()
        self.strategy_pool = ThreadPoolExecutor(max_workers=4)

    def optimized_candidate_generation(
        self,
        context: GameContext
    ) -> List[Candidate]:
        """Generate candidates with performance optimizations."""

        # Use cached results when possible
        cache_key = self.build_cache_key(context)
        if cache_key in self.constraint_cache:
            return self.constraint_cache[cache_key]

        # Parallel strategy execution
        strategy_futures = []
        for strategy in self.strategies.values():
            future = self.strategy_pool.submit(
                strategy.generate_candidates, context
            )
            strategy_futures.append(future)

        # Collect results with timeout
        candidates = []
        for future in strategy_futures:
            try:
                result = future.result(timeout=1.0)  # 1 second max per strategy
                candidates.extend(result)
            except TimeoutError:
                continue  # Skip slow strategies

        # Cache results for future use
        self.constraint_cache[cache_key] = candidates
        return candidates
```

## Security Considerations

### Input Validation

- **Game State Validation**: Validate all input game state for consistency
- **Constraint Validation**: Ensure constraints are logically consistent
- **Persona Validation**: Validate persona parameters are within safe ranges
- **Word List Validation**: Verify vocabulary sources are trusted and clean

### Anti-Detection Measures

```python
class AntiDetectionSystem:
    """Implements measures to avoid bot detection."""

    def apply_humanization(
        self,
        candidate: str,
        timing: float,
        persona: Persona
    ) -> Tuple[str, float]:
        """Apply humanization to avoid pattern detection."""

        # Add realistic timing variation
        humanized_timing = self.add_timing_jitter(timing, persona)

        # Occasionally select suboptimal choices
        if self.should_make_suboptimal_choice(persona):
            candidate = self.select_suboptimal_alternative(candidate)

        # Add persona-consistent behavioral patterns
        candidate = self.apply_persona_preferences(candidate, persona)

        return candidate, humanized_timing
```

### Data Protection

- **No Sensitive Data**: Solver operates only on game state, no personal data
- **Audit Logging**: Log decision reasoning for compliance and debugging
- **Deterministic Replay**: Support exact replay using same random seeds
- **Privacy Preservation**: No collection of player behavioral data

## Testing Strategy

### Unit Testing

```python
class TestConstraintSystem:
    """Comprehensive constraint system testing."""

    def test_constraint_learning(self):
        """Test constraint accumulation from feedback."""
        constraints = Constraints()

        # Test green letter learning
        update_constraints_from_feedback(
            constraints, "STARE", ["g", "b", "b", "b", "b"]
        )
        assert constraints.greens[0] == "S"

        # Test yellow letter learning
        update_constraints_from_feedback(
            constraints, "LOWER", ["b", "b", "b", "y", "b"]
        )
        assert "E" in constraints.yellows
        assert 3 in constraints.yellows["E"]

    def test_constraint_consistency(self):
        """Test constraint logical consistency."""
        # Verify constraints don't contradict each other
        # Test edge cases and boundary conditions
```

### Integration Testing

```python
class TestSolverIntegration:
    """Test solver integration with game runner."""

    def test_complete_game_simulation(self):
        """Test full game from start to finish."""
        solver = SolverEngine(persona=test_persona)
        game_runner = MockGameRunner(target_word="STARE")

        while not game_runner.is_complete():
            context = game_runner.get_context()
            decision = solver.make_decision(context)
            result = game_runner.apply_decision(decision)
            solver.update_from_feedback(result)

        assert game_runner.was_successful()
        assert solver.confidence_progression_is_realistic()
```

### Performance Testing

```python
class TestPerformanceRequirements:
    """Validate performance under load."""

    def test_decision_timing(self):
        """Ensure decisions made within timing windows."""
        solver = SolverEngine()

        for _ in range(100):
            start_time = time.time()
            decision = solver.make_decision(test_context)
            decision_time = time.time() - start_time

            # Must make decision within 2 seconds
            assert decision_time < 2.0

    def test_memory_usage(self):
        """Validate memory usage stays within bounds."""
        # Test memory usage over extended sessions
        # Verify no memory leaks in constraint system
```

## Future Enhancements

### Advanced Strategy Development

- **Machine Learning Strategies**: Learn from successful gameplay patterns
- **Adaptive Strategies**: Adjust strategy weights based on game performance
- **Meta-Strategies**: Strategies that choose which other strategies to use
- **Collaborative Strategies**: Multi-agent strategy coordination

### Enhanced Human Simulation

**NOTE**: Human simulation capabilities are now fully designed in the [Actor-Persona System](actor-persona-system.md). The solver engine integrates with this system as follows:

- **Actor Integration**: Solver provides strategy candidates to Actor for persona-driven selection
- **Human Timing**: Actor applies human-like decision timing based on solver complexity metrics
- **Error Simulation**: Actor introduces realistic mistakes in solver-recommended actions
- **Persona Adaptation**: Solver strategy weights adjusted based on persona configuration

### Performance Optimization

- **GPU Acceleration**: Accelerate entropy calculations using CUDA
- **Distributed Computing**: Distribute strategy execution across nodes
- **Caching Systems**: Implement Redis-based caching for web deployment
- **Streaming Processing**: Real-time constraint updates via event streaming

## References

- [Gaming Requirements](../../requirements/functional/gaming.md)
- [Persona Requirements](../../requirements/functional/personas.md)
- **[Actor-Persona System](actor-persona-system.md)** - Complete human simulation and actor orchestration
- [Data Models Documentation](../api/data-models.md)
- [Strategy Entity Schemas](../api/openapi-schemas/strategy-entities.yaml)
- [Actor-Persona Entity Schemas](../api/openapi-schemas/actor-persona-entities.yaml)
- [Human Simulation Entity Schemas](../api/openapi-schemas/human-simulation-entities.yaml)
- [Game Entity Schemas](../api/openapi-schemas/game-entities.yaml)

---

## Implementation Notes

### Porting from Exploratory Implementation

The design in this document is based directly on the proven exploratory implementation in `botdle/solver`. Key porting considerations:

1. **Preserve Core Algorithms**: The constraint system, confidence tracking, and strategy patterns are production-ready
2. **Enhance Integration**: Add explicit interfaces for service communication via SDK
3. **Improve Configurability**: Make strategy weights and persona parameters more configurable
4. **Add Monitoring**: Enhance logging and metrics collection for production deployment

### Development Priority

This component should be developed in **Phase 2** after core orchestration services are operational, as it requires:
- Stable game context communication from Browser Runner
- Persona configuration from Control Panel
- Event logging integration with monitoring systems
- Performance metrics collection infrastructure