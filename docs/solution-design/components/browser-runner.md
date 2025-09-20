# Browser Runner Service Design

**Document ID**: SOL-COMP-005
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: [REQ-FUNC-022](../../requirements/functional/system-overview.md), [REQ-FUNC-039](../../requirements/functional/system-overview.md), [SOL-ARCH-001](../architecture/system-architecture.md)
**Satisfies**: REQ-FUNC-022 through REQ-FUNC-028, REQ-FUNC-039 (Browser integration and game interaction requirements)

## Overview

The Browser Runner Service is the execution engine responsible for automated web browser interaction with game sites. It implements game family handlers, manages browser contexts, and coordinates with the Actor-Persona System to simulate realistic human gameplay patterns.

## Architecture

### Service Architecture

```mermaid
graph TB
    subgraph "Browser Runner Service"
        API[REST API Layer]
        BM[Browser Manager]
        GFH[Game Family Handlers]
        HSE[Human Simulation Engine]
        ACM[Action Coordinator]
    end

    subgraph "Game Family Handlers"
        WH[Wordle Handler]
        RH[RPA Challenge Handler]
        GH[Generic Handler]
    end

    subgraph "Browser Infrastructure"
        PW[Playwright]
        BC[Browser Contexts]
        PM[Page Manager]
    end

    subgraph "External Integration"
        APS[Actor-Persona System]
        SE[Strategy Engine]
        SCHED[Scheduler Service]
    end

    API --> BM
    API --> ACM
    BM --> GFH
    GFH --> WH
    GFH --> RH
    GFH --> GH

    BM --> PW
    PW --> BC
    BC --> PM

    ACM --> HSE
    HSE --> APS
    ACM --> SE
    API --> SCHED
```

### Core Components

#### Browser Manager
**Responsibilities**:
- Browser instance lifecycle management
- Context isolation and cleanup
- Resource monitoring and optimization
- Browser pool management for concurrent sessions

```python
class BrowserManager:
    """Manages browser instances and contexts for game automation."""

    async def create_browser_context(
        self,
        session_id: UUID,
        persona: Persona
    ) -> BrowserContext:
        """Create isolated browser context with persona configuration."""
        context = await self.browser.new_context(
            viewport={"width": persona.viewport_width, "height": persona.viewport_height},
            user_agent=persona.user_agent,
            timezone_id=persona.timezone,
            locale=persona.locale,
            extra_http_headers=persona.http_headers
        )

        # Configure human-like browser settings
        await self._configure_human_settings(context, persona)
        return context

    async def cleanup_context(self, context: BrowserContext):
        """Clean up browser context and resources."""
        await context.close()
        self._release_browser_resources()
```

#### Game Family Handlers
**Responsibilities**:
- Game-specific DOM interaction logic
- Game state detection and validation
- Action execution with game-specific timing
- Error handling and recovery for game-specific issues

```python
class GameFamilyHandler(ABC):
    """Abstract base class for game family handlers."""

    @abstractmethod
    async def detect_game_state(self, page: Page) -> GameState:
        """Detect current game state from page DOM."""
        pass

    @abstractmethod
    async def execute_action(
        self,
        action: GameAction,
        page: Page,
        timing_context: TimingContext
    ) -> ActionResult:
        """Execute game action with timing constraints."""
        pass

    @abstractmethod
    async def validate_game_response(
        self,
        page: Page,
        expected_outcome: GameOutcome
    ) -> ValidationResult:
        """Validate game response after action execution."""
        pass
```

#### Human Simulation Engine
**Responsibilities**:
- Realistic typing pattern simulation
- Mouse movement and click timing
- Error injection and correction patterns
- Attention and focus simulation

```python
class HumanSimulationEngine:
    """Simulates human-like browser interaction patterns."""

    async def simulate_typing(
        self,
        text: str,
        element: ElementHandle,
        persona: Persona,
        available_time_ms: int
    ) -> TypingResult:
        """Simulate human typing with realistic patterns."""
        typing_pattern = await self._generate_typing_pattern(text, persona)

        for keystroke in typing_pattern.keystrokes:
            # Inject natural delays and errors
            if keystroke.is_error:
                await self._simulate_typing_error(element, keystroke)
            else:
                await element.type(keystroke.character, delay=keystroke.delay_ms)

        return TypingResult(
            total_time_ms=typing_pattern.total_time_ms,
            errors_injected=typing_pattern.error_count,
            human_plausibility_score=typing_pattern.plausibility_score
        )

    async def simulate_mouse_movement(
        self,
        page: Page,
        target_element: ElementHandle,
        persona: Persona
    ) -> MouseMovementResult:
        """Simulate natural mouse movement to target element."""
        current_position = await page.evaluate("() => [window.mouseX || 0, window.mouseY || 0]")
        target_position = await target_element.bounding_box()

        movement_path = await self._generate_mouse_path(
            current_position,
            target_position,
            persona.mouse_movement_style
        )

        for point in movement_path:
            await page.mouse.move(point.x, point.y)
            await asyncio.sleep(point.delay_ms / 1000)

        return MouseMovementResult(
            total_time_ms=sum(p.delay_ms for p in movement_path),
            path_complexity=len(movement_path),
            human_plausibility_score=self._calculate_movement_plausibility(movement_path)
        )
```

## Implementation

### Wordle Family Handler Implementation

```python
class WordleHandler(GameFamilyHandler):
    """Handler for Wordle-family games (Wordle, Absurdle, etc.)."""

    async def detect_game_state(self, page: Page) -> WordleGameState:
        """Extract Wordle game state from DOM elements."""
        # Detect game board state
        board_selector = "[data-testid='board']"
        if not await page.locator(board_selector).is_visible():
            raise GameStateError("Wordle board not found")

        # Extract current guesses and feedback
        guesses = await self._extract_current_guesses(page)
        feedback = await self._extract_guess_feedback(page)

        # Determine available letters
        keyboard_state = await self._extract_keyboard_state(page)

        return WordleGameState(
            current_guess_number=len(guesses),
            guesses=guesses,
            feedback=feedback,
            available_letters=keyboard_state.available_letters,
            eliminated_letters=keyboard_state.eliminated_letters,
            confirmed_letters=keyboard_state.confirmed_letters,
            game_complete=await self._is_game_complete(page),
            game_won=await self._is_game_won(page)
        )

    async def execute_action(
        self,
        action: WordleAction,
        page: Page,
        timing_context: TimingContext
    ) -> WordleActionResult:
        """Execute Wordle game action with human simulation."""
        if action.type == WordleActionType.SUBMIT_GUESS:
            return await self._submit_guess(action.guess, page, timing_context)
        elif action.type == WordleActionType.DELETE_LETTER:
            return await self._delete_letter(page, timing_context)
        else:
            raise UnsupportedActionError(f"Action type {action.type} not supported")

    async def _submit_guess(
        self,
        guess: str,
        page: Page,
        timing_context: TimingContext
    ) -> WordleActionResult:
        """Submit word guess with human-like typing."""
        start_time = time.time()

        # Clear any existing input
        input_element = await self._get_current_input_element(page)
        await input_element.clear()

        # Type guess with human simulation
        persona = timing_context.persona
        typing_result = await self.human_simulation_engine.simulate_typing(
            guess, input_element, persona, timing_context.available_time_ms
        )

        # Submit with Enter key
        await input_element.press("Enter")

        # Wait for game response
        await self._wait_for_guess_processing(page)

        # Validate result
        new_state = await self.detect_game_state(page)

        execution_time = (time.time() - start_time) * 1000

        return WordleActionResult(
            action_type=WordleActionType.SUBMIT_GUESS,
            guess_submitted=guess,
            execution_time_ms=execution_time,
            typing_metrics=typing_result,
            game_state_after=new_state,
            success=True
        )
```

### RPA Challenge Handler Implementation

```python
class RPAChallengeHandler(GameFamilyHandler):
    """Handler for RPA Challenge form automation."""

    async def detect_game_state(self, page: Page) -> RPAGameState:
        """Extract RPA challenge form state."""
        # Detect form fields and requirements
        form_fields = await self._extract_form_fields(page)
        required_fields = await self._extract_required_fields(page)
        current_round = await self._extract_current_round(page)

        return RPAGameState(
            current_round=current_round,
            total_rounds=await self._extract_total_rounds(page),
            form_fields=form_fields,
            required_fields=required_fields,
            timer_remaining_ms=await self._extract_timer(page),
            form_complete=await self._is_form_complete(page)
        )

    async def execute_action(
        self,
        action: RPAAction,
        page: Page,
        timing_context: TimingContext
    ) -> RPAActionResult:
        """Execute RPA form action with human simulation."""
        if action.type == RPAActionType.FILL_FIELD:
            return await self._fill_field(action.field_data, page, timing_context)
        elif action.type == RPAActionType.SUBMIT_FORM:
            return await self._submit_form(page, timing_context)
        else:
            raise UnsupportedActionError(f"Action type {action.type} not supported")

    async def _fill_field(
        self,
        field_data: FieldData,
        page: Page,
        timing_context: TimingContext
    ) -> RPAActionResult:
        """Fill form field with human-like interaction."""
        # Locate field element
        field_selector = await self._build_field_selector(field_data.field_name)
        field_element = page.locator(field_selector)

        if not await field_element.is_visible():
            raise FieldNotFoundError(f"Field {field_data.field_name} not visible")

        # Simulate human attention and focus
        await self.human_simulation_engine.simulate_mouse_movement(
            page, field_element, timing_context.persona
        )

        # Click to focus
        await field_element.click()

        # Type value with human simulation
        typing_result = await self.human_simulation_engine.simulate_typing(
            field_data.value,
            field_element,
            timing_context.persona,
            timing_context.available_time_ms
        )

        return RPAActionResult(
            action_type=RPAActionType.FILL_FIELD,
            field_name=field_data.field_name,
            value_entered=field_data.value,
            typing_metrics=typing_result,
            success=True
        )
```

### Error Handling and Recovery

```python
class BrowserErrorHandler:
    """Handles browser automation errors and recovery."""

    async def handle_page_load_error(
        self,
        page: Page,
        url: str,
        max_retries: int = 3
    ) -> PageLoadResult:
        """Handle page load failures with retry logic."""
        for attempt in range(max_retries):
            try:
                await page.goto(url, wait_until="domcontentloaded", timeout=10000)
                await self._wait_for_page_stability(page)
                return PageLoadResult(success=True, attempts=attempt + 1)

            except TimeoutError as e:
                if attempt == max_retries - 1:
                    raise PageLoadError(f"Failed to load {url} after {max_retries} attempts") from e
                await asyncio.sleep(2 ** attempt)  # Exponential backoff

            except Exception as e:
                await self._capture_error_screenshot(page, f"page_load_error_{attempt}")
                raise BrowserAutomationError(f"Unexpected error loading page: {e}") from e

    async def handle_element_interaction_error(
        self,
        page: Page,
        element_selector: str,
        action: str
    ) -> ElementInteractionResult:
        """Handle element interaction failures."""
        try:
            # Wait for element to be available
            element = page.locator(element_selector)
            await element.wait_for(state="visible", timeout=5000)

            # Verify element is interactable
            if not await element.is_enabled():
                raise ElementNotInteractableError(f"Element {element_selector} is not enabled")

            return ElementInteractionResult(success=True, element_found=True)

        except Exception as e:
            # Capture diagnostic information
            screenshot = await self._capture_error_screenshot(page, f"element_error_{action}")
            page_source = await page.content()

            raise ElementInteractionError(
                f"Failed to interact with element {element_selector}: {e}",
                context={
                    "screenshot_path": screenshot,
                    "page_source": page_source,
                    "attempted_action": action
                }
            ) from e
```

### Performance Optimization

```python
class BrowserPerformanceOptimizer:
    """Optimizes browser automation performance."""

    async def optimize_browser_context(
        self,
        context: BrowserContext,
        performance_profile: PerformanceProfile
    ):
        """Apply performance optimizations to browser context."""
        # Disable unnecessary features for performance
        if performance_profile.disable_images:
            await context.route("**/*.{jpg,jpeg,png,gif,svg}", lambda route: route.abort())

        if performance_profile.disable_css:
            await context.route("**/*.css", lambda route: route.abort())

        # Set resource limits
        await context.set_default_timeout(performance_profile.default_timeout_ms)
        await context.set_default_navigation_timeout(performance_profile.navigation_timeout_ms)

    async def preload_common_resources(self, context: BrowserContext, game_family: str):
        """Preload common resources for game family."""
        if game_family == "wordle":
            # Preload common Wordle site resources
            await self._preload_wordle_resources(context)
        elif game_family == "rpa_challenge":
            # Preload RPA Challenge resources
            await self._preload_rpa_resources(context)

    async def monitor_browser_performance(
        self,
        context: BrowserContext
    ) -> BrowserPerformanceMetrics:
        """Monitor browser context performance metrics."""
        # Collect memory usage
        memory_info = await context.evaluate("() => performance.memory")

        # Collect timing metrics
        timing_info = await context.evaluate("() => performance.timing")

        # Collect resource usage
        resource_info = await context.evaluate("""
            () => performance.getEntriesByType('navigation')[0]
        """)

        return BrowserPerformanceMetrics(
            memory_used_mb=memory_info["usedJSHeapSize"] / 1024 / 1024,
            memory_total_mb=memory_info["totalJSHeapSize"] / 1024 / 1024,
            page_load_time_ms=timing_info["loadEventEnd"] - timing_info["navigationStart"],
            dom_ready_time_ms=timing_info["domContentLoadedEventEnd"] - timing_info["navigationStart"],
            resource_count=len(await context.evaluate("() => performance.getEntriesByType('resource')"))
        )
```

### Integration with Other Services

```python
class BrowserRunnerAPI:
    """REST API for Browser Runner service."""

    def __init__(
        self,
        browser_manager: BrowserManager,
        game_handlers: dict[str, GameFamilyHandler],
        human_simulation_engine: HumanSimulationEngine
    ):
        self.browser_manager = browser_manager
        self.game_handlers = game_handlers
        self.human_simulation_engine = human_simulation_engine

    @app.post("/sessions/{session_id}/execute-action")
    async def execute_action(
        self,
        session_id: UUID,
        action_request: ActionRequest
    ) -> ActionResponse:
        """Execute game action in browser context."""
        # Get or create browser context
        context = await self.browser_manager.get_or_create_context(
            session_id, action_request.persona
        )

        # Get appropriate game handler
        handler = self.game_handlers[action_request.game_family]

        # Execute action with timing constraints
        result = await handler.execute_action(
            action_request.action,
            context.pages[0],
            action_request.timing_context
        )

        return ActionResponse(
            session_id=session_id,
            action_result=result,
            execution_time_ms=result.execution_time_ms,
            human_simulation_metrics=result.human_simulation_metrics
        )

    @app.get("/sessions/{session_id}/game-state")
    async def get_game_state(
        self,
        session_id: UUID,
        game_family: str
    ) -> GameStateResponse:
        """Get current game state from browser context."""
        context = await self.browser_manager.get_context(session_id)
        handler = self.game_handlers[game_family]

        game_state = await handler.detect_game_state(context.pages[0])

        return GameStateResponse(
            session_id=session_id,
            game_family=game_family,
            game_state=game_state,
            timestamp=time.time()
        )
```

## Testing Strategy

### Unit Testing
```python
@pytest.mark.asyncio
async def test_wordle_guess_submission():
    """Test Wordle guess submission with timing validation."""
    handler = WordleHandler()
    mock_page = create_mock_page()
    timing_context = create_test_timing_context()

    result = await handler.execute_action(
        WordleAction(type=WordleActionType.SUBMIT_GUESS, guess="RAISE"),
        mock_page,
        timing_context
    )

    assert result.success
    assert result.guess_submitted == "RAISE"
    assert result.execution_time_ms < timing_context.available_time_ms

@pytest.mark.asyncio
async def test_human_typing_simulation():
    """Test human typing simulation produces realistic patterns."""
    simulation_engine = HumanSimulationEngine()
    persona = create_test_persona()

    result = await simulation_engine.simulate_typing(
        "test input", mock_element, persona, 5000
    )

    assert result.human_plausibility_score > 0.8
    assert result.total_time_ms > len("test input") * persona.min_keystroke_delay_ms
```

### Integration Testing
```python
@pytest.mark.integration
async def test_end_to_end_wordle_gameplay():
    """Test complete Wordle gameplay flow."""
    browser_runner = BrowserRunner()
    session_id = UUID4()

    # Initialize session
    await browser_runner.initialize_session(session_id, wordle_config)

    # Execute game actions
    for guess in ["RAISE", "CLOUT", "MOUND"]:
        result = await browser_runner.execute_action(
            session_id,
            WordleAction(type=WordleActionType.SUBMIT_GUESS, guess=guess)
        )
        assert result.success

    # Verify final state
    final_state = await browser_runner.get_game_state(session_id, "wordle")
    assert final_state.game_complete
```

## Conclusion

The Browser Runner Service provides a robust, scalable foundation for automated web browser interaction with realistic human simulation. The modular design supports multiple game families while maintaining high performance and reliability.

Key innovations include:
- **Game Family Abstraction**: Extensible handler pattern for different game types
- **Human Simulation Integration**: Realistic interaction patterns with timing validation
- **Performance Optimization**: Resource management and performance monitoring
- **Error Resilience**: Comprehensive error handling and recovery mechanisms

This design ensures the Browser Runner can handle high-volume concurrent game sessions while maintaining the behavioral realism required for the BotGames platform.

---

*This design document serves as the authoritative specification for implementing the Browser Runner Service in the BotGames project.*