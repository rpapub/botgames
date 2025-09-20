# Human Behavior Simulation Architecture

**Document ID**: SOL-COMP-007
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: Issue #12 - Integrate Human Behavior Simulation Patterns

## Overview

The Human Behavior Simulation system creates realistic human-like interactions for browser automation, based on proven patterns from Botdle's TypingHumanizer. This architecture provides configurable error injection, timing humanization, and behavioral realism to avoid detection while maintaining performance requirements for automated gameplay.

**Satisfies Requirements**:
- REQ-FUNC-040: Human-like timing patterns and error injection
- REQ-FUNC-041: Configurable behavior profiles for different personas
- REQ-FUNC-042: Deterministic seeded behavior for reproducible testing

## Architecture

### Core Humanization Framework

```python
from dataclasses import dataclass, field
from typing import List, Dict, Any, Optional, Tuple
from enum import Enum
import random
import time
import asyncio
from abc import ABC, abstractmethod

class ErrorType(Enum):
    """Types of human typing errors"""
    SUBSTITUTION = "substitution"    # Wrong key pressed
    INSERTION = "insertion"          # Extra key pressed
    DELETION = "deletion"            # Key skipped
    TRANSPOSITION = "transposition"  # Adjacent keys swapped

class CorrectionType(Enum):
    """Types of error corrections"""
    IMMEDIATE = "immediate"          # Correct immediately after error
    DELAYED = "delayed"              # Correct after short delay
    BATCH = "batch"                  # Correct multiple errors together
    IGNORED = "ignored"              # Leave error uncorrected

@dataclass
class TypingAction:
    """Individual typing action with timing"""
    action_type: str  # "type", "backspace", "pause"
    character: Optional[str] = None
    delay_ms: int = 0
    is_error: bool = False
    correction_for: Optional[int] = None  # Index of action being corrected

@dataclass
class HumanizationConfig:
    """Configuration for human behavior simulation"""
    base_wpm: int = 45                    # Base words per minute
    error_rate: float = 0.02              # Error probability (0.0-1.0)
    correction_rate: float = 0.85         # Probability of correcting errors
    variance_factor: float = 0.2          # Timing variance (±20%)
    fatigue_factor: float = 0.0           # Performance degradation over time
    skill_level: str = "intermediate"     # beginner, intermediate, advanced
    typing_style: str = "hunt_and_peck"   # hunt_and_peck, touch_typing
    pause_frequency: float = 0.1          # Probability of brief pauses
    random_seed: Optional[int] = None     # For deterministic behavior

@dataclass
class KeyboardLayout:
    """Keyboard layout for realistic error simulation"""
    layout_name: str = "qwerty"
    adjacent_keys: Dict[str, List[str]] = field(default_factory=dict)
    shift_keys: Dict[str, str] = field(default_factory=dict)
    difficulty_multipliers: Dict[str, float] = field(default_factory=dict)

    def __post_init__(self):
        if not self.adjacent_keys:
            self.adjacent_keys = self._get_qwerty_layout()
        if not self.shift_keys:
            self.shift_keys = self._get_shift_mappings()
        if not self.difficulty_multipliers:
            self.difficulty_multipliers = self._get_difficulty_multipliers()

    def _get_qwerty_layout(self) -> Dict[str, List[str]]:
        """Standard QWERTY adjacent key mappings"""
        return {
            'q': ['w', 'a'], 'w': ['q', 'e', 's'], 'e': ['w', 'r', 'd'],
            'r': ['e', 't', 'f'], 't': ['r', 'y', 'g'], 'y': ['t', 'u', 'h'],
            'u': ['y', 'i', 'j'], 'i': ['u', 'o', 'k'], 'o': ['i', 'p', 'l'],
            'p': ['o', '[', ';'],
            'a': ['q', 's', 'z'], 's': ['a', 'w', 'd', 'x'], 'd': ['s', 'e', 'f', 'c'],
            'f': ['d', 'r', 'g', 'v'], 'g': ['f', 't', 'h', 'b'], 'h': ['g', 'y', 'j', 'n'],
            'j': ['h', 'u', 'k', 'm'], 'k': ['j', 'i', 'l', ','], 'l': ['k', 'o', ';', '.'],
            'z': ['a', 'x'], 'x': ['z', 's', 'c'], 'c': ['x', 'd', 'v'],
            'v': ['c', 'f', 'b'], 'b': ['v', 'g', 'n'], 'n': ['b', 'h', 'm'],
            'm': ['n', 'j', ',']
        }

    def _get_shift_mappings(self) -> Dict[str, str]:
        """Character mappings requiring shift key"""
        return {
            '!': '1', '@': '2', '#': '3', '$': '4', '%': '5',
            '^': '6', '&': '7', '*': '8', '(': '9', ')': '0',
            '_': '-', '+': '=', '{': '[', '}': ']', '|': '\\',
            ':': ';', '"': "'", '<': ',', '>': '.', '?': '/'
        }

    def _get_difficulty_multipliers(self) -> Dict[str, float]:
        """Typing difficulty multipliers for different characters"""
        return {
            # Easy keys (home row)
            'a': 0.8, 's': 0.8, 'd': 0.8, 'f': 0.8,
            'j': 0.8, 'k': 0.8, 'l': 0.8, ';': 0.8,
            # Medium keys
            'q': 1.2, 'w': 1.0, 'e': 1.0, 'r': 1.0, 't': 1.0,
            'y': 1.0, 'u': 1.0, 'i': 1.0, 'o': 1.0, 'p': 1.2,
            'z': 1.3, 'x': 1.1, 'c': 1.0, 'v': 1.0, 'b': 1.0,
            'n': 1.0, 'm': 1.0,
            # Numbers and symbols (harder)
            '1': 1.4, '2': 1.3, '3': 1.2, '4': 1.2, '5': 1.2,
            '6': 1.2, '7': 1.2, '8': 1.3, '9': 1.3, '0': 1.4,
            # Special characters (hardest)
            '!': 1.8, '@': 1.6, '#': 1.5, '$': 1.5, '%': 1.5,
            '^': 1.6, '&': 1.5, '*': 1.6, '(': 1.7, ')': 1.7
        }
```

### TypingHumanizer Implementation

```python
class TypingHumanizer:
    """Core human behavior simulation for typing"""

    def __init__(self, config: HumanizationConfig = None, layout: KeyboardLayout = None):
        self.config = config or HumanizationConfig()
        self.layout = layout or KeyboardLayout()
        self.session_start_time = time.time()

        # Initialize random seed for deterministic behavior
        if self.config.random_seed is not None:
            random.seed(self.config.random_seed)

        # Calculate base typing delay
        self.base_delay_ms = self._calculate_base_delay()

    def humanize_typing(self, text: str) -> List[TypingAction]:
        """Convert text to humanized typing actions"""

        actions = []
        i = 0

        while i < len(text):
            char = text[i]

            # Determine if error should occur
            if self._should_make_error():
                error_actions, chars_consumed = self._generate_error_sequence(text, i)
                actions.extend(error_actions)
                i += chars_consumed
            else:
                # Normal character typing
                action = self._create_typing_action(char)
                actions.append(action)
                i += 1

            # Add occasional pauses
            if self._should_pause():
                pause_action = TypingAction(
                    action_type="pause",
                    delay_ms=self._calculate_pause_delay()
                )
                actions.append(pause_action)

        return actions

    def _calculate_base_delay(self) -> float:
        """Calculate base delay between keystrokes"""

        # Convert WPM to milliseconds per character
        # Assuming average word length of 5 characters
        chars_per_minute = self.config.base_wpm * 5
        chars_per_second = chars_per_minute / 60
        base_delay = 1000 / chars_per_second

        # Apply skill level modifier
        skill_modifiers = {
            "beginner": 1.5,
            "intermediate": 1.0,
            "advanced": 0.7
        }

        return base_delay * skill_modifiers.get(self.config.skill_level, 1.0)

    def _should_make_error(self) -> bool:
        """Determine if an error should be made"""

        # Apply fatigue factor
        session_duration = time.time() - self.session_start_time
        fatigue_multiplier = 1 + (self.config.fatigue_factor * session_duration / 3600)

        adjusted_error_rate = self.config.error_rate * fatigue_multiplier
        return random.random() < adjusted_error_rate

    def _should_pause(self) -> bool:
        """Determine if a thinking pause should occur"""
        return random.random() < self.config.pause_frequency

    def _calculate_pause_delay(self) -> int:
        """Calculate duration of thinking pause"""

        # Thinking pauses vary from 200ms to 2000ms
        base_pause = random.randint(200, 2000)

        # Longer pauses for complex text or when fatigued
        session_duration = time.time() - self.session_start_time
        fatigue_factor = 1 + (self.config.fatigue_factor * session_duration / 3600)

        return int(base_pause * fatigue_factor)

    def _generate_error_sequence(self, text: str, position: int) -> Tuple[List[TypingAction], int]:
        """Generate sequence of actions for an error and its correction"""

        char = text[position]
        error_type = self._choose_error_type()

        actions = []
        chars_consumed = 1

        if error_type == ErrorType.SUBSTITUTION:
            # Type wrong character, then correct it
            wrong_char = self._get_substitution_error(char)
            actions.append(self._create_typing_action(wrong_char, is_error=True))

            if self._should_correct_error():
                actions.extend(self._create_correction_sequence([wrong_char]))
                actions.append(self._create_typing_action(char))

        elif error_type == ErrorType.INSERTION:
            # Type extra character, then correct it
            extra_char = self._get_insertion_error(char)
            actions.append(self._create_typing_action(extra_char, is_error=True))

            if self._should_correct_error():
                actions.extend(self._create_correction_sequence([extra_char]))

            actions.append(self._create_typing_action(char))

        elif error_type == ErrorType.DELETION:
            # Skip character, then realize and type it
            if self._should_correct_error():
                # Delay before realizing the skip
                pause = TypingAction(action_type="pause", delay_ms=random.randint(100, 500))
                actions.append(pause)
                actions.append(self._create_typing_action(char))

        elif error_type == ErrorType.TRANSPOSITION:
            # Swap adjacent characters
            if position + 1 < len(text):
                next_char = text[position + 1]

                # Type in wrong order
                actions.append(self._create_typing_action(next_char, is_error=True))
                actions.append(self._create_typing_action(char, is_error=True))

                if self._should_correct_error():
                    # Correct the transposition
                    actions.extend(self._create_correction_sequence([next_char, char]))
                    actions.append(self._create_typing_action(char))
                    actions.append(self._create_typing_action(next_char))

                chars_consumed = 2

        return actions, chars_consumed

    def _choose_error_type(self) -> ErrorType:
        """Choose type of error to make"""

        error_weights = {
            ErrorType.SUBSTITUTION: 0.4,   # Most common - wrong key
            ErrorType.INSERTION: 0.25,     # Extra keypress
            ErrorType.DELETION: 0.25,      # Missed keypress
            ErrorType.TRANSPOSITION: 0.1   # Swapped order
        }

        return random.choices(
            list(error_weights.keys()),
            weights=list(error_weights.values())
        )[0]

    def _get_substitution_error(self, char: str) -> str:
        """Get plausible substitution error for character"""

        adjacent = self.layout.adjacent_keys.get(char.lower(), [])
        if adjacent:
            return random.choice(adjacent)
        else:
            # Fallback to any character
            return random.choice('abcdefghijklmnopqrstuvwxyz')

    def _get_insertion_error(self, char: str) -> str:
        """Get plausible insertion error near character"""

        # Often repeat the same key or hit adjacent key
        if random.random() < 0.3:
            return char  # Key repeat
        else:
            return self._get_substitution_error(char)

    def _should_correct_error(self) -> bool:
        """Determine if error should be corrected"""
        return random.random() < self.config.correction_rate

    def _create_correction_sequence(self, chars_to_delete: List[str]) -> List[TypingAction]:
        """Create backspace sequence to correct errors"""

        correction_type = self._choose_correction_type()
        actions = []

        if correction_type == CorrectionType.IMMEDIATE:
            # Immediate correction - backspace right away
            for _ in chars_to_delete:
                actions.append(TypingAction(
                    action_type="backspace",
                    delay_ms=self._calculate_character_delay('\b')
                ))

        elif correction_type == CorrectionType.DELAYED:
            # Delayed correction - pause then correct
            pause = TypingAction(action_type="pause", delay_ms=random.randint(200, 800))
            actions.append(pause)

            for _ in chars_to_delete:
                actions.append(TypingAction(
                    action_type="backspace",
                    delay_ms=self._calculate_character_delay('\b')
                ))

        elif correction_type == CorrectionType.BATCH:
            # Batch correction - multiple quick backspaces
            pause = TypingAction(action_type="pause", delay_ms=random.randint(300, 1000))
            actions.append(pause)

            for i, _ in enumerate(chars_to_delete):
                delay = self._calculate_character_delay('\b') * (0.5 if i > 0 else 1.0)
                actions.append(TypingAction(
                    action_type="backspace",
                    delay_ms=int(delay)
                ))

        return actions

    def _choose_correction_type(self) -> CorrectionType:
        """Choose how to correct the error"""

        correction_weights = {
            CorrectionType.IMMEDIATE: 0.5,
            CorrectionType.DELAYED: 0.3,
            CorrectionType.BATCH: 0.15,
            CorrectionType.IGNORED: 0.05
        }

        return random.choices(
            list(correction_weights.keys()),
            weights=list(correction_weights.values())
        )[0]

    def _create_typing_action(self, char: str, is_error: bool = False) -> TypingAction:
        """Create typing action for character with realistic timing"""

        delay = self._calculate_character_delay(char)

        return TypingAction(
            action_type="type",
            character=char,
            delay_ms=delay,
            is_error=is_error
        )

    def _calculate_character_delay(self, char: str) -> int:
        """Calculate realistic delay for typing character"""

        # Start with base delay
        delay = self.base_delay_ms

        # Apply character difficulty
        difficulty = self.layout.difficulty_multipliers.get(char.lower(), 1.0)
        delay *= difficulty

        # Apply typing style modifier
        if self.config.typing_style == "hunt_and_peck":
            delay *= 1.3  # Slower for hunt-and-peck
        elif self.config.typing_style == "touch_typing":
            delay *= 0.8  # Faster for touch typing

        # Apply variance
        variance = self.config.variance_factor
        multiplier = 1 + random.uniform(-variance, variance)
        delay *= multiplier

        # Apply fatigue
        session_duration = time.time() - self.session_start_time
        fatigue_multiplier = 1 + (self.config.fatigue_factor * session_duration / 3600)
        delay *= fatigue_multiplier

        return max(int(delay), 50)  # Minimum 50ms delay
```

### Playwright Integration

```python
class PlaywrightHumanizer:
    """Integration layer for Playwright browser automation"""

    def __init__(self, humanizer: TypingHumanizer = None):
        self.humanizer = humanizer or TypingHumanizer()

    async def type_humanized(self, page, selector: str, text: str) -> None:
        """Type text with human-like behavior"""

        # Focus on the element
        await page.click(selector)
        await asyncio.sleep(0.1)

        # Get humanized typing actions
        actions = self.humanizer.humanize_typing(text)

        # Execute actions
        for action in actions:
            await asyncio.sleep(action.delay_ms / 1000.0)

            if action.action_type == "type":
                await page.keyboard.type(action.character)
            elif action.action_type == "backspace":
                await page.keyboard.press("Backspace")
            elif action.action_type == "pause":
                # Pause action already handled by delay
                pass

    async def click_humanized(self, page, selector: str,
                            delay_before: int = None, delay_after: int = None) -> None:
        """Click with human-like timing"""

        if delay_before:
            await asyncio.sleep(delay_before / 1000.0)

        # Add slight mouse movement variation
        element = await page.locator(selector).first.bounding_box()
        if element:
            # Click slightly off-center for realism
            offset_x = random.randint(-5, 5)
            offset_y = random.randint(-5, 5)

            await page.click(
                selector,
                position={
                    "x": element["width"] / 2 + offset_x,
                    "y": element["height"] / 2 + offset_y
                }
            )

        if delay_after:
            await asyncio.sleep(delay_after / 1000.0)

    async def scroll_humanized(self, page, amount: int = 300) -> None:
        """Scroll with human-like behavior"""

        # Human scrolling is often not perfectly smooth
        scroll_steps = random.randint(2, 5)
        step_size = amount // scroll_steps

        for i in range(scroll_steps):
            # Vary scroll step size slightly
            actual_step = step_size + random.randint(-10, 10)
            await page.mouse.wheel(0, actual_step)

            # Brief pause between scroll steps
            await asyncio.sleep(random.uniform(0.05, 0.2))
```

### Persona-Specific Behavior Profiles

```python
class PersonaBehaviorProfile:
    """Behavior profile for different personas"""

    @staticmethod
    def get_careful_profile() -> HumanizationConfig:
        """Conservative, methodical typing behavior"""
        return HumanizationConfig(
            base_wpm=35,                  # Slower typing
            error_rate=0.01,              # Very few errors
            correction_rate=0.95,         # Always correct errors
            variance_factor=0.15,         # Consistent timing
            pause_frequency=0.15,         # More thinking pauses
            skill_level="intermediate",
            typing_style="hunt_and_peck"
        )

    @staticmethod
    def get_bold_profile() -> HumanizationConfig:
        """Fast, confident typing behavior"""
        return HumanizationConfig(
            base_wpm=65,                  # Faster typing
            error_rate=0.03,              # More errors due to speed
            correction_rate=0.7,          # Sometimes ignore minor errors
            variance_factor=0.25,         # More variation
            pause_frequency=0.05,         # Fewer pauses
            skill_level="advanced",
            typing_style="touch_typing"
        )

    @staticmethod
    def get_machine_profile() -> HumanizationConfig:
        """Consistent, optimal typing behavior"""
        return HumanizationConfig(
            base_wpm=50,                  # Steady speed
            error_rate=0.005,             # Minimal errors
            correction_rate=1.0,          # Always correct
            variance_factor=0.05,         # Very consistent
            pause_frequency=0.02,         # Rare pauses
            skill_level="advanced",
            typing_style="touch_typing"
        )

    @staticmethod
    def get_realistic_profile() -> HumanizationConfig:
        """Realistic human typing with natural variation"""
        return HumanizationConfig(
            base_wpm=45,                  # Average speed
            error_rate=0.02,              # Natural error rate
            correction_rate=0.85,         # Usually correct errors
            variance_factor=0.2,          # Natural variation
            pause_frequency=0.1,          # Occasional pauses
            skill_level="intermediate",
            typing_style="hunt_and_peck",
            fatigue_factor=0.1            # Gradual slowdown
        )
```

### Advanced Features

#### Adaptive Behavior

```python
class AdaptiveHumanizer(TypingHumanizer):
    """Humanizer that adapts behavior based on context"""

    def __init__(self, config: HumanizationConfig = None, layout: KeyboardLayout = None):
        super().__init__(config, layout)
        self.performance_history = []
        self.context_adaptations = {}

    def adapt_to_context(self, context: Dict[str, Any]) -> None:
        """Adapt behavior based on game context"""

        difficulty = context.get("difficulty", "medium")
        pressure = context.get("time_pressure", False)
        text_complexity = context.get("text_complexity", "simple")

        # Adjust error rate based on pressure
        if pressure:
            self.config.error_rate *= 1.5
            self.config.base_wpm *= 1.2

        # Adjust for text complexity
        if text_complexity == "complex":
            self.config.pause_frequency *= 1.3
            self.config.base_wpm *= 0.9

        # Store adaptation for consistency
        context_key = f"{difficulty}_{pressure}_{text_complexity}"
        self.context_adaptations[context_key] = {
            "error_rate": self.config.error_rate,
            "base_wpm": self.config.base_wpm,
            "pause_frequency": self.config.pause_frequency
        }

    def learn_from_performance(self, success: bool, time_taken: float) -> None:
        """Adjust behavior based on performance feedback"""

        self.performance_history.append({
            "success": success,
            "time_taken": time_taken,
            "timestamp": time.time()
        })

        # Adapt based on recent performance
        recent_failures = sum(1 for p in self.performance_history[-10:] if not p["success"])

        if recent_failures > 3:
            # Too many failures - be more careful
            self.config.error_rate *= 0.8
            self.config.base_wpm *= 0.9
        elif recent_failures == 0:
            # Perfect performance - can be more aggressive
            self.config.base_wpm *= 1.05
```

#### Validation and Testing

```python
class HumanizationValidator:
    """Validates that humanization produces realistic behavior"""

    @staticmethod
    def validate_timing_distribution(actions: List[TypingAction]) -> Dict[str, float]:
        """Analyze timing distribution for realism"""

        delays = [action.delay_ms for action in actions if action.action_type == "type"]

        if not delays:
            return {"error": "No typing actions found"}

        import statistics

        return {
            "mean_delay": statistics.mean(delays),
            "median_delay": statistics.median(delays),
            "std_deviation": statistics.stdev(delays) if len(delays) > 1 else 0,
            "coefficient_of_variation": statistics.stdev(delays) / statistics.mean(delays) if len(delays) > 1 and statistics.mean(delays) > 0 else 0,
            "min_delay": min(delays),
            "max_delay": max(delays)
        }

    @staticmethod
    def validate_error_patterns(actions: List[TypingAction]) -> Dict[str, Any]:
        """Analyze error patterns for realism"""

        total_actions = len([a for a in actions if a.action_type == "type"])
        error_actions = len([a for a in actions if a.is_error])
        correction_actions = len([a for a in actions if a.action_type == "backspace"])

        return {
            "error_rate": error_actions / total_actions if total_actions > 0 else 0,
            "correction_ratio": correction_actions / error_actions if error_actions > 0 else 0,
            "total_actions": total_actions,
            "error_actions": error_actions,
            "correction_actions": correction_actions
        }

    @staticmethod
    def is_behavior_realistic(actions: List[TypingAction]) -> Tuple[bool, List[str]]:
        """Check if behavior appears realistic"""

        issues = []

        timing_stats = HumanizationValidator.validate_timing_distribution(actions)
        error_stats = HumanizationValidator.validate_error_patterns(actions)

        # Check timing realism
        if timing_stats.get("coefficient_of_variation", 0) < 0.1:
            issues.append("Timing too consistent (robotic)")

        if timing_stats.get("mean_delay", 0) < 100:
            issues.append("Typing too fast (inhuman)")

        # Check error realism
        if error_stats.get("error_rate", 0) < 0.005:
            issues.append("Error rate too low (perfect)")

        if error_stats.get("error_rate", 0) > 0.1:
            issues.append("Error rate too high (incompetent)")

        return len(issues) == 0, issues
```

## Integration Points

### API Integration

```yaml
# Human behavior endpoints
paths:
  /humanization/profiles:
    get:
      summary: Get available behavior profiles
      responses:
        200:
          content:
            application/json:
              schema:
                type: array
                items:
                  $ref: '#/components/schemas/HumanizationProfile'

  /humanization/generate:
    post:
      summary: Generate humanized typing actions
      requestBody:
        content:
          application/json:
            schema:
              type: object
              properties:
                text:
                  type: string
                profile:
                  type: string
                  enum: [careful, bold, machine, realistic]
                seed:
                  type: integer
      responses:
        200:
          content:
            application/json:
              schema:
                type: array
                items:
                  $ref: '#/components/schemas/TypingAction'
```

### Browser Runner Integration

```python
class HumanizedBrowserRunner:
    """Browser runner with integrated human behavior simulation"""

    def __init__(self, persona_config: Dict[str, Any] = None):
        self.persona_config = persona_config or {}
        self.humanizer = self._create_humanizer()
        self.playwright_humanizer = PlaywrightHumanizer(self.humanizer)

    def _create_humanizer(self) -> TypingHumanizer:
        """Create humanizer based on persona configuration"""

        persona_type = self.persona_config.get("type", "realistic")

        if persona_type == "careful":
            config = PersonaBehaviorProfile.get_careful_profile()
        elif persona_type == "bold":
            config = PersonaBehaviorProfile.get_bold_profile()
        elif persona_type == "machine":
            config = PersonaBehaviorProfile.get_machine_profile()
        else:
            config = PersonaBehaviorProfile.get_realistic_profile()

        # Apply any custom overrides
        for key, value in self.persona_config.items():
            if hasattr(config, key):
                setattr(config, key, value)

        return TypingHumanizer(config)

    async def execute_humanized_action(self, page, action: Dict[str, Any]) -> None:
        """Execute browser action with human behavior simulation"""

        action_type = action.get("type")

        if action_type == "type":
            await self.playwright_humanizer.type_humanized(
                page, action["selector"], action["text"]
            )
        elif action_type == "click":
            await self.playwright_humanizer.click_humanized(
                page, action["selector"]
            )
        elif action_type == "scroll":
            await self.playwright_humanizer.scroll_humanized(
                page, action.get("amount", 300)
            )
```

## Implementation Guidelines

### Phase 1: Core Humanization Framework
1. Implement `TypingHumanizer` class with basic error injection and timing
2. Create `HumanizationConfig` and `KeyboardLayout` data structures
3. Add basic error types and correction patterns
4. Integrate with Playwright automation

### Phase 2: Advanced Behavior Patterns
1. Implement persona-specific behavior profiles
2. Add adaptive behavior based on context and performance
3. Create validation framework for behavior realism
4. Add comprehensive error pattern simulation

### Phase 3: Integration and Optimization
1. Integrate with Browser Runner service
2. Add API endpoints for humanization configuration
3. Implement performance monitoring and optimization
4. Add deterministic seeded behavior for testing

### Phase 4: Advanced Features
1. Add machine learning for behavior adaptation
2. Implement context-aware behavior modification
3. Add advanced error pattern analysis
4. Optimize for performance while maintaining realism

This human behavior simulation architecture provides sophisticated, configurable human-like behavior while maintaining the performance and reliability requirements for automated gameplay.