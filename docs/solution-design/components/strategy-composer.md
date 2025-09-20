# Strategy Composer Architecture

**Document ID**: SOL-COMP-006
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: Issue #11 - Port Botdle Strategy Pattern Architecture

## Overview

The Strategy Composer provides priority-based strategy selection with fallback chains for the BotGames solver engine. Based on proven patterns from Botdle's StrategyComposer, this architecture enables multi-strategy execution with conditional logic, priority-based selection, and comprehensive fallback mechanisms for robust game automation.

**Satisfies Requirements**:
- REQ-FUNC-030: Intelligent strategy selection for optimal gameplay
- REQ-FUNC-031: Fallback mechanisms for strategy failures
- REQ-FUNC-032: Context-aware strategy application based on game state

## Architecture

### Strategy Pattern Core

```python
from abc import ABC, abstractmethod
from enum import Enum
from dataclasses import dataclass, field
from typing import List, Optional, Dict, Any, Protocol
import logging

class StrategyPriority(Enum):
    """Strategy execution priority levels"""
    CRITICAL = 1     # Must-use strategies (e.g., winning moves)
    HIGH = 2         # Strong preference strategies
    MEDIUM = 3       # Standard strategies
    LOW = 4          # Fallback strategies
    EMERGENCY = 5    # Last resort strategies

class StrategyResult(Enum):
    """Strategy execution results"""
    SUCCESS = "success"
    NO_CANDIDATES = "no_candidates"
    FAILED = "failed"
    NOT_APPLICABLE = "not_applicable"

@dataclass
class SolverContext:
    """Context information for strategy application"""
    game_family: str
    round_number: int
    turn_number: int
    max_attempts: int
    remaining_attempts: int
    game_state: Dict[str, Any] = field(default_factory=dict)
    constraint_violations: List[str] = field(default_factory=list)
    previous_attempts: List[Dict[str, Any]] = field(default_factory=list)
    persona_config: Optional[Dict[str, Any]] = None
    vocabulary_size: int = 0

    @property
    def phase(self) -> str:
        """Determine current game phase"""
        if self.turn_number <= 1:
            return "opening"
        elif self.remaining_attempts <= 2:
            return "endgame"
        else:
            return "midgame"

@dataclass
class StrategyCandidate:
    """Word candidate with metadata"""
    word: str
    confidence: float
    strategy_source: str
    reasoning: Optional[str] = None
    risk_level: Optional[str] = None

class WordStrategy(ABC):
    """Abstract base class for word selection strategies"""

    @abstractmethod
    def applies_to(self, context: SolverContext) -> bool:
        """Determine if strategy applies to current context"""
        pass

    @abstractmethod
    def generate(self, context: SolverContext, vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Generate candidate words for the given context"""
        pass

    @property
    @abstractmethod
    def priority(self) -> StrategyPriority:
        """Strategy execution priority"""
        pass

    @property
    @abstractmethod
    def name(self) -> str:
        """Human-readable strategy name"""
        pass

    def get_metadata(self) -> Dict[str, Any]:
        """Get strategy metadata for debugging"""
        return {
            "name": self.name,
            "priority": self.priority.name,
            "description": self.__class__.__doc__ or "No description"
        }
```

### Strategy Composer Implementation

```python
class StrategyComposer:
    """Orchestrates multiple strategies with priority-based selection"""

    def __init__(self, strategies: List[WordStrategy] = None):
        self.strategies = strategies or []
        self.execution_history: List[Dict[str, Any]] = []
        self.logger = logging.getLogger(f"{__name__}.{self.__class__.__name__}")

    def register_strategy(self, strategy: WordStrategy) -> None:
        """Register a new strategy"""
        self.strategies.append(strategy)
        self.logger.info(f"Registered strategy: {strategy.name} (priority: {strategy.priority.name})")

    def get_sorted_strategies(self, context: SolverContext) -> List[WordStrategy]:
        """Get applicable strategies sorted by priority"""
        applicable = [s for s in self.strategies if s.applies_to(context)]
        return sorted(applicable, key=lambda s: s.priority.value)

    def generate_candidates(self, context: SolverContext, vocabulary: "Vocabulary",
                          max_candidates: int = 10) -> List[StrategyCandidate]:
        """Generate word candidates using priority-based strategy selection"""

        all_candidates = []
        strategies_used = []

        # Get strategies sorted by priority
        sorted_strategies = self.get_sorted_strategies(context)

        if not sorted_strategies:
            self.logger.warning("No applicable strategies found for context")
            return self._emergency_fallback(context, vocabulary)

        # Execute strategies in priority order
        for strategy in sorted_strategies:
            try:
                self.logger.debug(f"Executing strategy: {strategy.name}")
                candidates = strategy.generate(context, vocabulary)

                if candidates:
                    all_candidates.extend(candidates)
                    strategies_used.append(strategy.name)

                    # Log strategy success
                    self._log_strategy_execution(strategy, StrategyResult.SUCCESS, len(candidates))

                    # Stop if we have enough candidates
                    if len(all_candidates) >= max_candidates:
                        break

                else:
                    self._log_strategy_execution(strategy, StrategyResult.NO_CANDIDATES, 0)

            except Exception as e:
                self.logger.error(f"Strategy {strategy.name} failed: {e}")
                self._log_strategy_execution(strategy, StrategyResult.FAILED, 0, str(e))
                continue

        # Deduplicate and rank candidates
        final_candidates = self._rank_and_deduplicate(all_candidates, context)

        # Record execution history
        self.execution_history.append({
            "context": context,
            "strategies_used": strategies_used,
            "candidates_generated": len(final_candidates),
            "timestamp": time.time()
        })

        return final_candidates[:max_candidates]

    def _rank_and_deduplicate(self, candidates: List[StrategyCandidate],
                            context: SolverContext) -> List[StrategyCandidate]:
        """Remove duplicates and rank candidates"""

        # Deduplicate by word
        unique_candidates = {}
        for candidate in candidates:
            if candidate.word not in unique_candidates:
                unique_candidates[candidate.word] = candidate
            else:
                # Keep higher confidence candidate
                existing = unique_candidates[candidate.word]
                if candidate.confidence > existing.confidence:
                    unique_candidates[candidate.word] = candidate

        # Sort by confidence descending
        ranked = sorted(unique_candidates.values(),
                       key=lambda c: c.confidence,
                       reverse=True)

        return ranked

    def _emergency_fallback(self, context: SolverContext,
                          vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Last resort candidate generation"""

        self.logger.warning("Using emergency fallback strategy")

        # Simple fallback: return random valid words
        emergency_strategy = RandomValidWordStrategy()
        try:
            return emergency_strategy.generate(context, vocabulary)
        except Exception as e:
            self.logger.error(f"Emergency fallback failed: {e}")
            return []

    def _log_strategy_execution(self, strategy: WordStrategy, result: StrategyResult,
                              candidate_count: int, error: str = None) -> None:
        """Log strategy execution results"""

        log_data = {
            "strategy": strategy.name,
            "priority": strategy.priority.name,
            "result": result.value,
            "candidates": candidate_count
        }

        if error:
            log_data["error"] = error

        if result == StrategyResult.SUCCESS:
            self.logger.info(f"Strategy executed: {log_data}")
        elif result == StrategyResult.NO_CANDIDATES:
            self.logger.debug(f"Strategy no candidates: {log_data}")
        else:
            self.logger.warning(f"Strategy failed: {log_data}")

    def get_performance_metrics(self) -> Dict[str, Any]:
        """Get strategy performance metrics"""

        if not self.execution_history:
            return {}

        strategy_stats = {}
        total_executions = len(self.execution_history)

        # Analyze strategy usage
        for execution in self.execution_history:
            for strategy_name in execution["strategies_used"]:
                if strategy_name not in strategy_stats:
                    strategy_stats[strategy_name] = {
                        "usage_count": 0,
                        "total_candidates": 0
                    }
                strategy_stats[strategy_name]["usage_count"] += 1
                strategy_stats[strategy_name]["total_candidates"] += execution["candidates_generated"]

        return {
            "total_executions": total_executions,
            "strategy_performance": strategy_stats,
            "average_candidates_per_execution": sum(e["candidates_generated"] for e in self.execution_history) / total_executions
        }
```

### Concrete Strategy Implementations

#### High-Priority Strategies

```python
class WinningMoveStrategy(WordStrategy):
    """Identifies guaranteed winning moves"""

    @property
    def priority(self) -> StrategyPriority:
        return StrategyPriority.CRITICAL

    @property
    def name(self) -> str:
        return "WinningMove"

    def applies_to(self, context: SolverContext) -> bool:
        """Apply when solution can be determined with certainty"""
        return (
            context.game_family == "wordle" and
            len(context.game_state.get("known_positions", {})) >= 3
        )

    def generate(self, context: SolverContext, vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Generate words that fit all known constraints exactly"""

        known_positions = context.game_state.get("known_positions", {})
        excluded_letters = context.game_state.get("excluded_letters", set())
        required_letters = context.game_state.get("required_letters", set())

        candidates = []

        for word in vocabulary.get_valid_words():
            if self._matches_all_constraints(word, known_positions, excluded_letters, required_letters):
                candidates.append(StrategyCandidate(
                    word=word,
                    confidence=1.0,
                    strategy_source=self.name,
                    reasoning="Matches all known constraints",
                    risk_level="none"
                ))

        return candidates

    def _matches_all_constraints(self, word: str, known_positions: Dict[int, str],
                                excluded_letters: set, required_letters: set) -> bool:
        """Check if word satisfies all constraints"""

        # Check known positions
        for pos, letter in known_positions.items():
            if pos < len(word) and word[pos] != letter:
                return False

        # Check excluded letters
        if any(letter in word for letter in excluded_letters):
            return False

        # Check required letters
        if not all(letter in word for letter in required_letters):
            return False

        return True

class ConstraintOptimizationStrategy(WordStrategy):
    """Optimizes for maximum constraint satisfaction"""

    @property
    def priority(self) -> StrategyPriority:
        return StrategyPriority.HIGH

    @property
    def name(self) -> str:
        return "ConstraintOptimization"

    def applies_to(self, context: SolverContext) -> bool:
        """Apply when multiple constraints need balancing"""
        return (
            context.game_family == "wordle" and
            context.turn_number > 1 and
            len(context.game_state.get("partial_constraints", [])) > 0
        )

    def generate(self, context: SolverContext, vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Generate words optimized for constraint satisfaction"""

        candidates = []
        partial_constraints = context.game_state.get("partial_constraints", [])

        for word in vocabulary.get_valid_words():
            score = self._calculate_constraint_score(word, partial_constraints)
            if score > 0.5:  # Threshold for consideration
                candidates.append(StrategyCandidate(
                    word=word,
                    confidence=score,
                    strategy_source=self.name,
                    reasoning=f"Constraint satisfaction score: {score:.2f}",
                    risk_level="low"
                ))

        return sorted(candidates, key=lambda c: c.confidence, reverse=True)

    def _calculate_constraint_score(self, word: str, constraints: List[Dict]) -> float:
        """Calculate how well word satisfies constraints"""

        total_score = 0.0
        total_weight = 0.0

        for constraint in constraints:
            weight = constraint.get("weight", 1.0)
            satisfaction = self._evaluate_constraint(word, constraint)
            total_score += satisfaction * weight
            total_weight += weight

        return total_score / total_weight if total_weight > 0 else 0.0

    def _evaluate_constraint(self, word: str, constraint: Dict) -> float:
        """Evaluate how well word satisfies a specific constraint"""
        # Implementation depends on constraint type
        constraint_type = constraint.get("type")

        if constraint_type == "letter_frequency":
            return self._evaluate_frequency_constraint(word, constraint)
        elif constraint_type == "position_probability":
            return self._evaluate_position_constraint(word, constraint)
        else:
            return 0.5  # Neutral score for unknown constraints
```

#### Medium-Priority Strategies

```python
class InformationGainStrategy(WordStrategy):
    """Maximizes information gain for future turns"""

    @property
    def priority(self) -> StrategyPriority:
        return StrategyPriority.MEDIUM

    @property
    def name(self) -> str:
        return "InformationGain"

    def applies_to(self, context: SolverContext) -> bool:
        """Apply in opening and midgame phases"""
        return context.phase in ["opening", "midgame"]

    def generate(self, context: SolverContext, vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Generate words that maximize information gain"""

        candidates = []
        unknown_letters = vocabulary.get_unknown_letters(context.game_state)

        for word in vocabulary.get_valid_words():
            info_gain = self._calculate_information_gain(word, unknown_letters)
            if info_gain > 0.3:  # Minimum threshold
                candidates.append(StrategyCandidate(
                    word=word,
                    confidence=info_gain,
                    strategy_source=self.name,
                    reasoning=f"Information gain: {info_gain:.2f}",
                    risk_level="medium"
                ))

        return candidates

    def _calculate_information_gain(self, word: str, unknown_letters: set) -> float:
        """Calculate expected information gain from word"""

        unique_letters = set(word)
        overlap = unique_letters.intersection(unknown_letters)

        # Base score on unique unknown letters
        base_score = len(overlap) / max(len(unknown_letters), 1)

        # Bonus for letter diversity
        diversity_bonus = len(unique_letters) / len(word)

        return (base_score * 0.7) + (diversity_bonus * 0.3)

class FrequencyBasedStrategy(WordStrategy):
    """Uses letter frequency analysis"""

    @property
    def priority(self) -> StrategyPriority:
        return StrategyPriority.MEDIUM

    @property
    def name(self) -> str:
        return "FrequencyBased"

    def applies_to(self, context: SolverContext) -> bool:
        """Apply when frequency analysis is beneficial"""
        return context.turn_number <= 3

    def generate(self, context: SolverContext, vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Generate words based on letter frequency analysis"""

        candidates = []
        letter_frequencies = vocabulary.get_letter_frequencies()

        for word in vocabulary.get_valid_words():
            frequency_score = self._calculate_frequency_score(word, letter_frequencies)
            candidates.append(StrategyCandidate(
                word=word,
                confidence=frequency_score,
                strategy_source=self.name,
                reasoning=f"Frequency score: {frequency_score:.2f}",
                risk_level="low"
            ))

        return sorted(candidates, key=lambda c: c.confidence, reverse=True)

    def _calculate_frequency_score(self, word: str, frequencies: Dict[str, float]) -> float:
        """Calculate score based on letter frequencies"""

        total_score = 0.0
        for letter in word:
            total_score += frequencies.get(letter, 0.0)

        return total_score / len(word)
```

#### Fallback Strategies

```python
class RandomValidWordStrategy(WordStrategy):
    """Emergency fallback strategy"""

    @property
    def priority(self) -> StrategyPriority:
        return StrategyPriority.EMERGENCY

    @property
    def name(self) -> str:
        return "RandomValid"

    def applies_to(self, context: SolverContext) -> bool:
        """Always applicable as last resort"""
        return True

    def generate(self, context: SolverContext, vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Generate random valid words"""

        import random

        valid_words = vocabulary.get_valid_words()
        if not valid_words:
            return []

        # Return up to 3 random words
        sample_size = min(3, len(valid_words))
        random_words = random.sample(valid_words, sample_size)

        return [
            StrategyCandidate(
                word=word,
                confidence=0.1,
                strategy_source=self.name,
                reasoning="Random fallback",
                risk_level="high"
            )
            for word in random_words
        ]
```

### Strategy Factory

```python
class StrategyFactory:
    """Factory for creating strategy instances"""

    _strategy_registry = {
        "winning_move": WinningMoveStrategy,
        "constraint_optimization": ConstraintOptimizationStrategy,
        "information_gain": InformationGainStrategy,
        "frequency_based": FrequencyBasedStrategy,
        "random_valid": RandomValidWordStrategy
    }

    @classmethod
    def create_strategy(cls, strategy_name: str, **kwargs) -> WordStrategy:
        """Create strategy instance by name"""

        strategy_class = cls._strategy_registry.get(strategy_name)
        if not strategy_class:
            raise ValueError(f"Unknown strategy: {strategy_name}")

        return strategy_class(**kwargs)

    @classmethod
    def create_default_composer(cls) -> StrategyComposer:
        """Create composer with default strategies"""

        composer = StrategyComposer()

        # Register default strategies
        default_strategies = [
            "winning_move",
            "constraint_optimization",
            "information_gain",
            "frequency_based",
            "random_valid"
        ]

        for strategy_name in default_strategies:
            strategy = cls.create_strategy(strategy_name)
            composer.register_strategy(strategy)

        return composer

    @classmethod
    def register_strategy(cls, name: str, strategy_class: type) -> None:
        """Register custom strategy"""

        if not issubclass(strategy_class, WordStrategy):
            raise ValueError("Strategy must implement WordStrategy interface")

        cls._strategy_registry[name] = strategy_class
```

### Persona Integration

```python
class PersonaAwareStrategy(WordStrategy):
    """Base class for persona-aware strategies"""

    def __init__(self, base_strategy: WordStrategy):
        self.base_strategy = base_strategy

    @property
    def priority(self) -> StrategyPriority:
        return self.base_strategy.priority

    @property
    def name(self) -> str:
        return f"Persona{self.base_strategy.name}"

    def applies_to(self, context: SolverContext) -> bool:
        """Delegate to base strategy"""
        return self.base_strategy.applies_to(context)

    def generate(self, context: SolverContext, vocabulary: "Vocabulary") -> List[StrategyCandidate]:
        """Apply persona modulation to base strategy"""

        base_candidates = self.base_strategy.generate(context, vocabulary)
        return self._apply_persona_modulation(base_candidates, context)

    def _apply_persona_modulation(self, candidates: List[StrategyCandidate],
                                context: SolverContext) -> List[StrategyCandidate]:
        """Modify candidates based on persona characteristics"""

        persona_config = context.persona_config or {}
        persona_type = persona_config.get("type", "balanced")

        if persona_type == "careful":
            return self._apply_careful_modulation(candidates)
        elif persona_type == "bold":
            return self._apply_bold_modulation(candidates)
        elif persona_type == "machine":
            return self._apply_machine_modulation(candidates)
        else:
            return candidates

    def _apply_careful_modulation(self, candidates: List[StrategyCandidate]) -> List[StrategyCandidate]:
        """Conservative candidate selection"""

        # Prefer low-risk, high-confidence candidates
        modulated = []
        for candidate in candidates:
            if candidate.risk_level in ["none", "low"] and candidate.confidence > 0.6:
                # Boost confidence for conservative choices
                candidate.confidence = min(1.0, candidate.confidence * 1.1)
                modulated.append(candidate)

        return modulated

    def _apply_bold_modulation(self, candidates: List[StrategyCandidate]) -> List[StrategyCandidate]:
        """Aggressive candidate selection"""

        # Prefer high-risk, high-reward candidates
        modulated = []
        for candidate in candidates:
            if candidate.risk_level in ["medium", "high"]:
                # Boost confidence for bold choices
                candidate.confidence = min(1.0, candidate.confidence * 1.2)
                modulated.append(candidate)

        return modulated

    def _apply_machine_modulation(self, candidates: List[StrategyCandidate]) -> List[StrategyCandidate]:
        """Optimal algorithmic selection"""

        # Strict confidence-based ranking
        return sorted(candidates, key=lambda c: c.confidence, reverse=True)
```

## Integration with Core Systems

### API Integration

```yaml
# Strategy service endpoints
paths:
  /strategies/candidates:
    post:
      summary: Generate word candidates using strategy composer
      requestBody:
        content:
          application/json:
            schema:
              type: object
              properties:
                context:
                  $ref: '#/components/schemas/SolverContext'
                vocabulary_id:
                  type: string
                max_candidates:
                  type: integer
                  default: 10
      responses:
        200:
          content:
            application/json:
              schema:
                type: array
                items:
                  $ref: '#/components/schemas/StrategyCandidate'

  /strategies/performance:
    get:
      summary: Get strategy performance metrics
      responses:
        200:
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/StrategyPerformanceMetrics'
```

### Testing Strategy

```python
import pytest
from unittest.mock import Mock

class TestStrategyComposer:

    @pytest.fixture
    def mock_vocabulary(self):
        vocab = Mock()
        vocab.get_valid_words.return_value = ["APPLE", "GRAPE", "PEACH"]
        vocab.get_unknown_letters.return_value = set("ABCDEFG")
        vocab.get_letter_frequencies.return_value = {"A": 0.8, "P": 0.6, "L": 0.4}
        return vocab

    @pytest.fixture
    def sample_context(self):
        return SolverContext(
            game_family="wordle",
            round_number=1,
            turn_number=2,
            max_attempts=6,
            remaining_attempts=4,
            game_state={"known_positions": {0: "A"}},
            persona_config={"type": "balanced"}
        )

    def test_strategy_priority_ordering(self, sample_context, mock_vocabulary):
        """Test strategies execute in priority order"""

        composer = StrategyComposer()

        # Register strategies in reverse priority order
        composer.register_strategy(RandomValidWordStrategy())
        composer.register_strategy(WinningMoveStrategy())
        composer.register_strategy(InformationGainStrategy())

        sorted_strategies = composer.get_sorted_strategies(sample_context)

        # Should be ordered by priority value (ascending)
        priorities = [s.priority.value for s in sorted_strategies]
        assert priorities == sorted(priorities)

    def test_fallback_chain(self, sample_context, mock_vocabulary):
        """Test fallback mechanism when strategies fail"""

        composer = StrategyComposer()

        # Create mock strategy that fails
        failing_strategy = Mock(spec=WordStrategy)
        failing_strategy.applies_to.return_value = True
        failing_strategy.priority = StrategyPriority.HIGH
        failing_strategy.name = "FailingStrategy"
        failing_strategy.generate.side_effect = Exception("Strategy failed")

        # Add fallback strategy
        composer.register_strategy(failing_strategy)
        composer.register_strategy(RandomValidWordStrategy())

        candidates = composer.generate_candidates(sample_context, mock_vocabulary)

        # Should get candidates from fallback strategy
        assert len(candidates) > 0
        assert candidates[0].strategy_source == "RandomValid"
```

## Implementation Guidelines

### Phase 1: Core Strategy Framework
1. Implement `WordStrategy` interface and `StrategyComposer` class
2. Create `SolverContext` and `StrategyCandidate` data structures
3. Add basic priority-based selection and fallback mechanisms
4. Integrate with existing solver engine

### Phase 2: Concrete Strategy Implementations
1. Implement high-priority strategies (WinningMove, ConstraintOptimization)
2. Create medium-priority strategies (InformationGain, FrequencyBased)
3. Add fallback strategies and emergency mechanisms
4. Test strategy combinations and priority ordering

### Phase 3: Persona Integration
1. Create persona-aware strategy modulation
2. Implement behavioral differences for careful/bold/machine personas
3. Add persona configuration and selection mechanisms
4. Test persona effects on strategy selection

### Phase 4: Performance and Optimization
1. Add strategy performance metrics and monitoring
2. Implement advanced constraint satisfaction algorithms
3. Optimize strategy execution and candidate ranking
4. Add comprehensive test suite and validation

This strategy composer architecture provides a robust, extensible foundation for intelligent game automation while supporting diverse gameplay styles and persona-driven behavior patterns.