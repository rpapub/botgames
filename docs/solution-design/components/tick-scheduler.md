# TickScheduler with EventQueue Integration

**Document ID**: SOL-COMP-008
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: Issue #13 - Implement TickScheduler with EventQueue Integration

## Overview

The TickScheduler provides concurrent lane execution with EventQueue integration for global timing coordination across all BotGames services. Based on proven patterns from Botdle's TickScheduler, this architecture enables timeout handling, universal control signals, and pause-aware execution with budget tracking for predictable performance.

**Satisfies Requirements**:
- REQ-FUNC-100: Global tick coordination with ±10ms tolerance
- REQ-FUNC-110: Concurrent lane execution with timeout handling
- REQ-FUNC-115: Universal control signals (pause/resume/stop) across all components

## Architecture

### Core TickScheduler Framework

```python
import asyncio
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Callable, Any, Protocol
from enum import Enum
import time
import logging
from abc import ABC, abstractmethod

class LaneStatus(Enum):
    """Status of a lane execution"""
    IDLE = "idle"
    RUNNING = "running"
    PAUSED = "paused"
    TIMEOUT = "timeout"
    ERROR = "error"
    COMPLETED = "completed"

class ControlSignal(Enum):
    """Universal control signals"""
    PAUSE = "pause"
    RESUME = "resume"
    STOP = "stop"
    EMERGENCY_STOP = "emergency_stop"

@dataclass
class TickMeta:
    """Execution context and budget tracking for tick operations"""
    tick_id: str
    session_id: str
    lane_id: str
    tick_number: int
    start_time: float
    budget_ms: int
    deadline_ts: float
    context: Dict[str, Any] = field(default_factory=dict)
    parent_tick_id: Optional[str] = None

    @property
    def elapsed_ms(self) -> float:
        """Get elapsed time since tick start"""
        return (time.time() - self.start_time) * 1000

    @property
    def remaining_budget_ms(self) -> float:
        """Get remaining execution budget"""
        return max(0, self.budget_ms - self.elapsed_ms)

    @property
    def is_overbudget(self) -> bool:
        """Check if tick is over budget"""
        return self.elapsed_ms > self.budget_ms

    @property
    def time_until_deadline(self) -> float:
        """Get time until deadline in seconds"""
        return max(0, self.deadline_ts - time.time())

@dataclass
class TickResult:
    """Result of tick execution"""
    tick_meta: TickMeta
    status: LaneStatus
    result_data: Any = None
    error_message: Optional[str] = None
    execution_time_ms: float = 0
    timeout_occurred: bool = False
    control_signal_received: Optional[ControlSignal] = None

class LaneExecutor(Protocol):
    """Protocol for lane execution handlers"""

    @abstractmethod
    async def execute_tick(self, tick_meta: TickMeta) -> TickResult:
        """Execute a single tick operation"""
        pass

    @abstractmethod
    async def handle_control_signal(self, signal: ControlSignal, tick_meta: TickMeta) -> None:
        """Handle control signal during execution"""
        pass

    @abstractmethod
    async def cleanup(self) -> None:
        """Clean up lane resources"""
        pass

class EventQueue:
    """Thread-safe asyncio.Queue for component communication"""

    def __init__(self, max_size: int = 1000):
        self.queue = asyncio.Queue(maxsize=max_size)
        self.overflow_count = 0
        self.total_events = 0

    async def push(self, event: 'Event') -> bool:
        """Push event to queue, return False if queue is full"""
        try:
            self.queue.put_nowait(event)
            self.total_events += 1
            return True
        except asyncio.QueueFull:
            self.overflow_count += 1
            return False

    async def push_blocking(self, event: 'Event', timeout: float = 1.0) -> bool:
        """Push event with timeout, blocking if queue is full"""
        try:
            await asyncio.wait_for(self.queue.put(event), timeout=timeout)
            self.total_events += 1
            return True
        except asyncio.TimeoutError:
            self.overflow_count += 1
            return False

    async def pull(self, timeout: float = 0.1) -> Optional['Event']:
        """Pull single event from queue"""
        try:
            return await asyncio.wait_for(self.queue.get(), timeout=timeout)
        except asyncio.TimeoutError:
            return None

    async def pull_all(self, timeout: float = 0.1) -> List['Event']:
        """Pull all available events from queue"""
        events = []
        try:
            # Get first event with timeout
            first_event = await asyncio.wait_for(self.queue.get(), timeout=timeout)
            events.append(first_event)

            # Get remaining events without timeout
            while not self.queue.empty():
                try:
                    event = self.queue.get_nowait()
                    events.append(event)
                except asyncio.QueueEmpty:
                    break

        except asyncio.TimeoutError:
            pass

        return events

    def size(self) -> int:
        """Get current queue size"""
        return self.queue.qsize()

    def is_full(self) -> bool:
        """Check if queue is full"""
        return self.queue.full()

    def get_stats(self) -> Dict[str, int]:
        """Get queue statistics"""
        return {
            "current_size": self.size(),
            "max_size": self.queue.maxsize,
            "total_events": self.total_events,
            "overflow_count": self.overflow_count
        }

@dataclass
class Event:
    """Event structure for inter-component communication"""
    event_type: str
    category: str  # "orchestration", "game", "browser", "user"
    source: str
    target: Optional[str] = None
    context: Dict[str, Any] = field(default_factory=dict)
    timestamp: float = field(default_factory=time.time)
    correlation_id: Optional[str] = None
    priority: int = 0  # Higher number = higher priority
```

### TickScheduler Implementation

```python
class TickScheduler:
    """Core scheduler for concurrent lane execution with timeout handling"""

    def __init__(self, event_queue: EventQueue = None):
        self.event_queue = event_queue or EventQueue()
        self.lanes: Dict[str, LaneExecutor] = {}
        self.lane_statuses: Dict[str, LaneStatus] = {}
        self.active_ticks: Dict[str, TickMeta] = {}
        self.control_signals: Dict[str, ControlSignal] = {}
        self.execution_history: List[TickResult] = []
        self.global_paused = False
        self.running = False
        self.logger = logging.getLogger(f"{__name__}.{self.__class__.__name__}")

    def register_lane(self, lane_id: str, executor: LaneExecutor) -> None:
        """Register a lane executor"""
        self.lanes[lane_id] = executor
        self.lane_statuses[lane_id] = LaneStatus.IDLE
        self.logger.info(f"Registered lane: {lane_id}")

    def unregister_lane(self, lane_id: str) -> None:
        """Unregister a lane executor"""
        if lane_id in self.lanes:
            asyncio.create_task(self.lanes[lane_id].cleanup())
            del self.lanes[lane_id]
            del self.lane_statuses[lane_id]
            self.logger.info(f"Unregistered lane: {lane_id}")

    async def run_tick(self, tick_meta: TickMeta) -> TickResult:
        """Execute a single tick with timeout handling and control signal awareness"""

        lane_id = tick_meta.lane_id
        if lane_id not in self.lanes:
            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.ERROR,
                error_message=f"Lane {lane_id} not registered"
            )

        # Check for global pause
        if self.global_paused or self.control_signals.get(lane_id) == ControlSignal.PAUSE:
            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.PAUSED,
                control_signal_received=ControlSignal.PAUSE
            )

        # Check for stop signals
        if self.control_signals.get(lane_id) == ControlSignal.STOP:
            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.COMPLETED,
                control_signal_received=ControlSignal.STOP
            )

        executor = self.lanes[lane_id]
        start_time = time.time()

        try:
            # Set lane status
            self.lane_statuses[lane_id] = LaneStatus.RUNNING
            self.active_ticks[tick_meta.tick_id] = tick_meta

            # Execute with timeout
            timeout_seconds = tick_meta.remaining_budget_ms / 1000.0
            result = await asyncio.wait_for(
                self._execute_tick_with_control_signals(executor, tick_meta),
                timeout=timeout_seconds
            )

            execution_time = (time.time() - start_time) * 1000
            result.execution_time_ms = execution_time

            # Update status based on result
            self.lane_statuses[lane_id] = result.status

            return result

        except asyncio.TimeoutError:
            execution_time = (time.time() - start_time) * 1000
            self.logger.warning(f"Tick {tick_meta.tick_id} timed out after {execution_time:.1f}ms")

            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.TIMEOUT,
                timeout_occurred=True,
                execution_time_ms=execution_time
            )

        except Exception as e:
            execution_time = (time.time() - start_time) * 1000
            self.logger.error(f"Tick {tick_meta.tick_id} failed: {e}")

            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.ERROR,
                error_message=str(e),
                execution_time_ms=execution_time
            )

        finally:
            # Cleanup
            self.active_ticks.pop(tick_meta.tick_id, None)
            if lane_id in self.lane_statuses and self.lane_statuses[lane_id] == LaneStatus.RUNNING:
                self.lane_statuses[lane_id] = LaneStatus.IDLE

            # Record execution history
            if len(self.execution_history) > 1000:  # Limit history size
                self.execution_history = self.execution_history[-500:]

    async def _execute_tick_with_control_signals(self, executor: LaneExecutor, tick_meta: TickMeta) -> TickResult:
        """Execute tick while monitoring for control signals"""

        # Create execution task
        execution_task = asyncio.create_task(executor.execute_tick(tick_meta))

        # Monitor for control signals
        while not execution_task.done():
            # Check for control signals
            signal = self.control_signals.get(tick_meta.lane_id)
            if signal:
                if signal == ControlSignal.PAUSE:
                    # Handle pause signal
                    await executor.handle_control_signal(signal, tick_meta)
                    execution_task.cancel()
                    return TickResult(
                        tick_meta=tick_meta,
                        status=LaneStatus.PAUSED,
                        control_signal_received=signal
                    )

                elif signal in [ControlSignal.STOP, ControlSignal.EMERGENCY_STOP]:
                    # Handle stop signals
                    await executor.handle_control_signal(signal, tick_meta)
                    execution_task.cancel()
                    return TickResult(
                        tick_meta=tick_meta,
                        status=LaneStatus.COMPLETED,
                        control_signal_received=signal
                    )

            # Brief pause to avoid busy waiting
            await asyncio.sleep(0.01)

        # Return execution result
        return await execution_task

    async def start_scheduler(self) -> None:
        """Start the main scheduler loop"""
        self.running = True
        self.logger.info("TickScheduler started")

        while self.running:
            try:
                # Process events from queue
                await self._process_event_queue()

                # Handle any pending operations
                await self._handle_pending_operations()

                # Brief pause to prevent busy waiting
                await asyncio.sleep(0.01)

            except Exception as e:
                self.logger.error(f"Scheduler loop error: {e}")
                await asyncio.sleep(0.1)  # Longer pause on error

        self.logger.info("TickScheduler stopped")

    async def stop_scheduler(self) -> None:
        """Stop the scheduler"""
        self.running = False

        # Cancel all active ticks
        for tick_id, tick_meta in self.active_ticks.items():
            self.control_signals[tick_meta.lane_id] = ControlSignal.EMERGENCY_STOP

        # Wait for active ticks to complete
        max_wait = 5.0  # 5 seconds maximum
        start_time = time.time()

        while self.active_ticks and (time.time() - start_time) < max_wait:
            await asyncio.sleep(0.1)

        # Cleanup all lanes
        for lane_id in list(self.lanes.keys()):
            self.unregister_lane(lane_id)

    async def _process_event_queue(self) -> None:
        """Process events from the event queue"""

        events = await self.event_queue.pull_all(timeout=0.01)

        for event in events:
            await self._handle_event(event)

    async def _handle_event(self, event: Event) -> None:
        """Handle individual event"""

        if event.event_type == "control_signal":
            signal = ControlSignal(event.context.get("signal"))
            target_lane = event.context.get("lane_id")

            if target_lane:
                self.control_signals[target_lane] = signal
            else:
                # Global signal
                if signal == ControlSignal.PAUSE:
                    self.global_paused = True
                elif signal == ControlSignal.RESUME:
                    self.global_paused = False
                    # Clear lane-specific pause signals
                    for lane_id in self.lanes:
                        if self.control_signals.get(lane_id) == ControlSignal.PAUSE:
                            del self.control_signals[lane_id]

            self.logger.info(f"Control signal {signal.value} received for {target_lane or 'all lanes'}")

        elif event.event_type == "tick_request":
            # Handle tick execution request
            await self._handle_tick_request(event)

        elif event.event_type == "lane_registration":
            # Handle dynamic lane registration
            await self._handle_lane_registration(event)

    async def _handle_tick_request(self, event: Event) -> None:
        """Handle tick execution request from event"""

        tick_meta = TickMeta(
            tick_id=event.context.get("tick_id"),
            session_id=event.context.get("session_id"),
            lane_id=event.context.get("lane_id"),
            tick_number=event.context.get("tick_number", 0),
            start_time=time.time(),
            budget_ms=event.context.get("budget_ms", 1000),
            deadline_ts=event.context.get("deadline_ts", time.time() + 1.0),
            context=event.context.get("context", {})
        )

        result = await self.run_tick(tick_meta)
        self.execution_history.append(result)

        # Send result back via event queue
        result_event = Event(
            event_type="tick_result",
            category="orchestration",
            source="tick_scheduler",
            target=event.source,
            context={
                "tick_id": tick_meta.tick_id,
                "result": result,
                "correlation_id": event.correlation_id
            },
            correlation_id=event.correlation_id
        )

        await self.event_queue.push(result_event)

    async def _handle_lane_registration(self, event: Event) -> None:
        """Handle dynamic lane registration from event"""

        lane_id = event.context.get("lane_id")
        executor_class = event.context.get("executor_class")

        if lane_id and executor_class:
            try:
                # Create executor instance
                executor = executor_class()
                self.register_lane(lane_id, executor)

                # Send confirmation
                confirmation_event = Event(
                    event_type="lane_registered",
                    category="orchestration",
                    source="tick_scheduler",
                    target=event.source,
                    context={"lane_id": lane_id, "success": True},
                    correlation_id=event.correlation_id
                )

                await self.event_queue.push(confirmation_event)

            except Exception as e:
                self.logger.error(f"Failed to register lane {lane_id}: {e}")

                error_event = Event(
                    event_type="lane_registration_failed",
                    category="orchestration",
                    source="tick_scheduler",
                    target=event.source,
                    context={"lane_id": lane_id, "error": str(e)},
                    correlation_id=event.correlation_id
                )

                await self.event_queue.push(error_event)

    async def _handle_pending_operations(self) -> None:
        """Handle any pending scheduler operations"""

        # Check for overdue ticks
        current_time = time.time()
        for tick_id, tick_meta in list(self.active_ticks.items()):
            if current_time > tick_meta.deadline_ts:
                self.logger.warning(f"Tick {tick_id} exceeded deadline")
                # Could implement deadline handling here

        # Cleanup completed lanes
        completed_lanes = [
            lane_id for lane_id, status in self.lane_statuses.items()
            if status == LaneStatus.COMPLETED
        ]

        for lane_id in completed_lanes:
            if lane_id in self.control_signals:
                del self.control_signals[lane_id]

    def get_lane_status(self, lane_id: str) -> Optional[LaneStatus]:
        """Get current status of a lane"""
        return self.lane_statuses.get(lane_id)

    def get_active_ticks(self) -> Dict[str, TickMeta]:
        """Get all currently active ticks"""
        return self.active_ticks.copy()

    def get_performance_metrics(self) -> Dict[str, Any]:
        """Get scheduler performance metrics"""

        if not self.execution_history:
            return {}

        recent_results = self.execution_history[-100:]  # Last 100 executions

        total_executions = len(recent_results)
        successful_executions = len([r for r in recent_results if r.status == LaneStatus.COMPLETED])
        timeout_count = len([r for r in recent_results if r.timeout_occurred])
        error_count = len([r for r in recent_results if r.status == LaneStatus.ERROR])

        execution_times = [r.execution_time_ms for r in recent_results if r.execution_time_ms > 0]
        avg_execution_time = sum(execution_times) / len(execution_times) if execution_times else 0

        return {
            "total_executions": total_executions,
            "success_rate": successful_executions / total_executions if total_executions > 0 else 0,
            "timeout_rate": timeout_count / total_executions if total_executions > 0 else 0,
            "error_rate": error_count / total_executions if total_executions > 0 else 0,
            "average_execution_time_ms": avg_execution_time,
            "active_lanes": len(self.lanes),
            "active_ticks": len(self.active_ticks),
            "queue_stats": self.event_queue.get_stats()
        }
```

### Concrete Lane Executor Implementations

```python
class GameLaneExecutor(LaneExecutor):
    """Lane executor for game turn execution"""

    def __init__(self, browser_service: 'BrowserService', strategy_composer: 'StrategyComposer'):
        self.browser_service = browser_service
        self.strategy_composer = strategy_composer
        self.paused = False

    async def execute_tick(self, tick_meta: TickMeta) -> TickResult:
        """Execute a game turn tick"""

        try:
            # Extract game context from tick meta
            game_context = tick_meta.context.get("game_context", {})
            turn_action = tick_meta.context.get("turn_action", {})

            # Execute turn action
            if turn_action.get("type") == "make_guess":
                result = await self._execute_guess(turn_action, game_context, tick_meta)
            elif turn_action.get("type") == "start_round":
                result = await self._execute_start_round(turn_action, game_context, tick_meta)
            else:
                result = {"error": f"Unknown action type: {turn_action.get('type')}"}

            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.COMPLETED,
                result_data=result
            )

        except Exception as e:
            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.ERROR,
                error_message=str(e)
            )

    async def _execute_guess(self, action: Dict[str, Any], context: Dict[str, Any], tick_meta: TickMeta) -> Dict[str, Any]:
        """Execute a game guess"""

        word = action.get("word")
        if not word:
            # Generate word using strategy composer
            solver_context = self._create_solver_context(context, tick_meta)
            candidates = self.strategy_composer.generate_candidates(
                solver_context, context.get("vocabulary")
            )

            if not candidates:
                raise Exception("No word candidates generated")

            word = candidates[0].word

        # Execute guess via browser service
        result = await self.browser_service.make_guess(word, context)

        return {
            "word": word,
            "feedback": result.get("feedback"),
            "success": result.get("success", False),
            "execution_time_ms": tick_meta.elapsed_ms
        }

    async def _execute_start_round(self, action: Dict[str, Any], context: Dict[str, Any], tick_meta: TickMeta) -> Dict[str, Any]:
        """Execute round start action"""

        game_url = context.get("game_url")
        if not game_url:
            raise Exception("No game URL provided")

        # Start round via browser service
        result = await self.browser_service.start_round(game_url, context)

        return {
            "round_started": True,
            "game_state": result.get("game_state", {}),
            "execution_time_ms": tick_meta.elapsed_ms
        }

    def _create_solver_context(self, game_context: Dict[str, Any], tick_meta: TickMeta) -> 'SolverContext':
        """Create solver context from game context"""

        return SolverContext(
            game_family=game_context.get("game_family", "wordle"),
            round_number=game_context.get("round_number", 1),
            turn_number=game_context.get("turn_number", 1),
            max_attempts=game_context.get("max_attempts", 6),
            remaining_attempts=game_context.get("remaining_attempts", 6),
            game_state=game_context.get("game_state", {}),
            persona_config=game_context.get("persona_config", {})
        )

    async def handle_control_signal(self, signal: ControlSignal, tick_meta: TickMeta) -> None:
        """Handle control signal during execution"""

        if signal == ControlSignal.PAUSE:
            self.paused = True
            # Pause browser operations if in progress
            await self.browser_service.pause()

        elif signal == ControlSignal.RESUME:
            self.paused = False
            await self.browser_service.resume()

        elif signal in [ControlSignal.STOP, ControlSignal.EMERGENCY_STOP]:
            # Stop all operations
            await self.browser_service.stop()

    async def cleanup(self) -> None:
        """Clean up lane resources"""
        await self.browser_service.cleanup()

class AuxiliaryLaneExecutor(LaneExecutor):
    """Lane executor for auxiliary actions (comments, screenshots, etc.)"""

    def __init__(self, auxiliary_services: Dict[str, Any]):
        self.auxiliary_services = auxiliary_services

    async def execute_tick(self, tick_meta: TickMeta) -> TickResult:
        """Execute auxiliary action tick"""

        try:
            aux_action = tick_meta.context.get("aux_action", {})
            action_type = aux_action.get("type")

            if action_type == "post_comment":
                result = await self._post_comment(aux_action, tick_meta)
            elif action_type == "take_screenshot":
                result = await self._take_screenshot(aux_action, tick_meta)
            elif action_type == "collect_metrics":
                result = await self._collect_metrics(aux_action, tick_meta)
            else:
                result = {"skipped": True, "reason": f"Unknown auxiliary action: {action_type}"}

            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.COMPLETED,
                result_data=result
            )

        except Exception as e:
            return TickResult(
                tick_meta=tick_meta,
                status=LaneStatus.ERROR,
                error_message=str(e)
            )

    async def _post_comment(self, action: Dict[str, Any], tick_meta: TickMeta) -> Dict[str, Any]:
        """Post live comment"""

        comment_service = self.auxiliary_services.get("comment_service")
        if not comment_service:
            return {"skipped": True, "reason": "Comment service not available"}

        comment_text = action.get("text", "")
        platform = action.get("platform", "twitter")

        result = await comment_service.post_comment(comment_text, platform)

        return {
            "comment_posted": result.get("success", False),
            "comment_id": result.get("comment_id"),
            "execution_time_ms": tick_meta.elapsed_ms
        }

    async def _take_screenshot(self, action: Dict[str, Any], tick_meta: TickMeta) -> Dict[str, Any]:
        """Take screenshot"""

        screenshot_service = self.auxiliary_services.get("screenshot_service")
        if not screenshot_service:
            return {"skipped": True, "reason": "Screenshot service not available"}

        filename = f"screenshot_{tick_meta.tick_id}_{int(time.time())}.png"
        result = await screenshot_service.take_screenshot(filename)

        return {
            "screenshot_taken": result.get("success", False),
            "filename": filename,
            "execution_time_ms": tick_meta.elapsed_ms
        }

    async def _collect_metrics(self, action: Dict[str, Any], tick_meta: TickMeta) -> Dict[str, Any]:
        """Collect performance metrics"""

        metrics_service = self.auxiliary_services.get("metrics_service")
        if not metrics_service:
            return {"skipped": True, "reason": "Metrics service not available"}

        metrics = await metrics_service.collect_metrics()

        return {
            "metrics_collected": True,
            "metrics": metrics,
            "execution_time_ms": tick_meta.elapsed_ms
        }

    async def handle_control_signal(self, signal: ControlSignal, tick_meta: TickMeta) -> None:
        """Handle control signal during auxiliary action execution"""

        # Auxiliary actions are typically quick, so mainly handle stop signals
        if signal in [ControlSignal.STOP, ControlSignal.EMERGENCY_STOP]:
            # Cancel any pending auxiliary operations
            for service in self.auxiliary_services.values():
                if hasattr(service, 'cancel_operations'):
                    await service.cancel_operations()

    async def cleanup(self) -> None:
        """Clean up auxiliary services"""
        for service in self.auxiliary_services.values():
            if hasattr(service, 'cleanup'):
                await service.cleanup()
```

### EventBus Integration

```python
class EventBus:
    """Event bus for universal control signal distribution"""

    def __init__(self):
        self.subscribers: Dict[str, List[Callable]] = {}
        self.event_queue = EventQueue(max_size=5000)
        self.running = False

    def subscribe(self, event_type: str, callback: Callable) -> None:
        """Subscribe to event type"""
        if event_type not in self.subscribers:
            self.subscribers[event_type] = []
        self.subscribers[event_type].append(callback)

    def unsubscribe(self, event_type: str, callback: Callable) -> None:
        """Unsubscribe from event type"""
        if event_type in self.subscribers:
            self.subscribers[event_type].remove(callback)

    async def publish(self, event: Event) -> None:
        """Publish event to subscribers"""
        await self.event_queue.push(event)

    async def start(self) -> None:
        """Start event processing loop"""
        self.running = True

        while self.running:
            events = await self.event_queue.pull_all(timeout=0.1)

            for event in events:
                await self._process_event(event)

    async def stop(self) -> None:
        """Stop event processing"""
        self.running = False

    async def _process_event(self, event: Event) -> None:
        """Process individual event"""
        subscribers = self.subscribers.get(event.event_type, [])

        for callback in subscribers:
            try:
                await callback(event)
            except Exception as e:
                logging.error(f"Event callback failed: {e}")

# Universal control signal publisher
async def publish_control_signal(event_bus: EventBus, signal: ControlSignal,
                                target_lane: str = None, session_id: str = None) -> None:
    """Publish universal control signal"""

    event = Event(
        event_type="control_signal",
        category="orchestration",
        source="control_panel",
        context={
            "signal": signal.value,
            "lane_id": target_lane,
            "session_id": session_id
        }
    )

    await event_bus.publish(event)
```

### Integration with Scheduler Service

```python
class SchedulerServiceIntegration:
    """Integration between TickScheduler and Scheduler Service"""

    def __init__(self, tick_scheduler: TickScheduler, event_bus: EventBus):
        self.tick_scheduler = tick_scheduler
        self.event_bus = event_bus
        self.session_lane_mapping: Dict[str, List[str]] = {}

        # Subscribe to relevant events
        event_bus.subscribe("session_started", self._handle_session_started)
        event_bus.subscribe("permit_granted", self._handle_permit_granted)
        event_bus.subscribe("session_control", self._handle_session_control)

    async def _handle_session_started(self, event: Event) -> None:
        """Handle session start event"""

        session_id = event.context.get("session_id")
        runbook_config = event.context.get("runbook_config", {})

        # Create lanes for session
        lanes = []

        # Main game lane
        game_lane_id = f"{session_id}_game"
        game_executor = GameLaneExecutor(
            browser_service=event.context.get("browser_service"),
            strategy_composer=event.context.get("strategy_composer")
        )
        self.tick_scheduler.register_lane(game_lane_id, game_executor)
        lanes.append(game_lane_id)

        # Auxiliary lanes if configured
        if runbook_config.get("enable_auxiliary_actions", False):
            aux_lane_id = f"{session_id}_aux"
            aux_executor = AuxiliaryLaneExecutor(
                auxiliary_services=event.context.get("auxiliary_services", {})
            )
            self.tick_scheduler.register_lane(aux_lane_id, aux_executor)
            lanes.append(aux_lane_id)

        self.session_lane_mapping[session_id] = lanes

    async def _handle_permit_granted(self, event: Event) -> None:
        """Handle permit granted event"""

        permit = event.context.get("permit")
        if not permit:
            return

        session_id = permit.get("session")
        lane_type = permit.get("lane", "main")

        # Map lane type to actual lane ID
        lane_id = f"{session_id}_{lane_type}"

        # Create tick meta from permit
        tick_meta = TickMeta(
            tick_id=permit.get("permit_id"),
            session_id=session_id,
            lane_id=lane_id,
            tick_number=permit.get("turn", 0),
            start_time=time.time(),
            budget_ms=permit.get("window_ms", 1000),
            deadline_ts=permit.get("deadline_ts", time.time() + 1.0),
            context=permit.get("payload", {})
        )

        # Execute tick
        result = await self.tick_scheduler.run_tick(tick_meta)

        # Send result back to scheduler service
        result_event = Event(
            event_type="tick_result",
            category="orchestration",
            source="tick_scheduler",
            target="scheduler_service",
            context={
                "permit_id": permit.get("permit_id"),
                "result": result,
                "session_id": session_id
            }
        )

        await self.event_bus.publish(result_event)

    async def _handle_session_control(self, event: Event) -> None:
        """Handle session control signals"""

        session_id = event.context.get("session_id")
        control_action = event.context.get("action")

        if session_id not in self.session_lane_mapping:
            return

        lanes = self.session_lane_mapping[session_id]

        if control_action == "pause":
            for lane_id in lanes:
                await publish_control_signal(self.event_bus, ControlSignal.PAUSE, lane_id, session_id)

        elif control_action == "resume":
            for lane_id in lanes:
                await publish_control_signal(self.event_bus, ControlSignal.RESUME, lane_id, session_id)

        elif control_action == "stop":
            for lane_id in lanes:
                await publish_control_signal(self.event_bus, ControlSignal.STOP, lane_id, session_id)

            # Cleanup session lanes
            for lane_id in lanes:
                self.tick_scheduler.unregister_lane(lane_id)

            del self.session_lane_mapping[session_id]
```

## Testing Framework

```python
import pytest
from unittest.mock import AsyncMock, Mock

class TestTickScheduler:

    @pytest.fixture
    def event_queue(self):
        return EventQueue(max_size=100)

    @pytest.fixture
    def tick_scheduler(self, event_queue):
        return TickScheduler(event_queue)

    @pytest.fixture
    def mock_executor(self):
        executor = AsyncMock(spec=LaneExecutor)
        executor.execute_tick.return_value = TickResult(
            tick_meta=Mock(),
            status=LaneStatus.COMPLETED,
            result_data={"success": True}
        )
        return executor

    async def test_lane_registration(self, tick_scheduler, mock_executor):
        """Test lane registration and execution"""

        lane_id = "test_lane"
        tick_scheduler.register_lane(lane_id, mock_executor)

        assert lane_id in tick_scheduler.lanes
        assert tick_scheduler.lane_statuses[lane_id] == LaneStatus.IDLE

    async def test_tick_execution(self, tick_scheduler, mock_executor):
        """Test successful tick execution"""

        lane_id = "test_lane"
        tick_scheduler.register_lane(lane_id, mock_executor)

        tick_meta = TickMeta(
            tick_id="test_tick",
            session_id="test_session",
            lane_id=lane_id,
            tick_number=1,
            start_time=time.time(),
            budget_ms=1000,
            deadline_ts=time.time() + 1.0
        )

        result = await tick_scheduler.run_tick(tick_meta)

        assert result.status == LaneStatus.COMPLETED
        assert result.execution_time_ms > 0
        mock_executor.execute_tick.assert_called_once_with(tick_meta)

    async def test_timeout_handling(self, tick_scheduler):
        """Test tick timeout handling"""

        # Create executor that takes too long
        slow_executor = AsyncMock(spec=LaneExecutor)
        slow_executor.execute_tick.side_effect = lambda meta: asyncio.sleep(2.0)

        lane_id = "slow_lane"
        tick_scheduler.register_lane(lane_id, slow_executor)

        tick_meta = TickMeta(
            tick_id="timeout_tick",
            session_id="test_session",
            lane_id=lane_id,
            tick_number=1,
            start_time=time.time(),
            budget_ms=500,  # 500ms budget
            deadline_ts=time.time() + 0.5
        )

        result = await tick_scheduler.run_tick(tick_meta)

        assert result.status == LaneStatus.TIMEOUT
        assert result.timeout_occurred

    async def test_control_signals(self, tick_scheduler, mock_executor):
        """Test control signal handling"""

        lane_id = "test_lane"
        tick_scheduler.register_lane(lane_id, mock_executor)

        # Send pause signal
        tick_scheduler.control_signals[lane_id] = ControlSignal.PAUSE

        tick_meta = TickMeta(
            tick_id="paused_tick",
            session_id="test_session",
            lane_id=lane_id,
            tick_number=1,
            start_time=time.time(),
            budget_ms=1000,
            deadline_ts=time.time() + 1.0
        )

        result = await tick_scheduler.run_tick(tick_meta)

        assert result.status == LaneStatus.PAUSED
        assert result.control_signal_received == ControlSignal.PAUSE

    async def test_event_queue_integration(self, tick_scheduler):
        """Test event queue processing"""

        # Add tick request event
        event = Event(
            event_type="tick_request",
            category="orchestration",
            source="test",
            context={
                "tick_id": "event_tick",
                "session_id": "test_session",
                "lane_id": "test_lane",
                "budget_ms": 1000,
                "deadline_ts": time.time() + 1.0
            }
        )

        await tick_scheduler.event_queue.push(event)

        # Register executor for the lane
        mock_executor = AsyncMock(spec=LaneExecutor)
        mock_executor.execute_tick.return_value = TickResult(
            tick_meta=Mock(),
            status=LaneStatus.COMPLETED
        )
        tick_scheduler.register_lane("test_lane", mock_executor)

        # Process event
        await tick_scheduler._process_event_queue()

        # Check that result was sent back
        result_events = await tick_scheduler.event_queue.pull_all()
        assert len(result_events) > 0
        assert result_events[0].event_type == "tick_result"
```

## Implementation Guidelines

### Phase 1: Core TickScheduler Framework
1. Implement `TickScheduler` class with basic lane management
2. Create `EventQueue` and `Event` data structures
3. Add timeout handling and control signal processing
4. Integrate with existing timing coordination system

### Phase 2: Lane Executor Implementations
1. Create `GameLaneExecutor` for main game execution
2. Implement `AuxiliaryLaneExecutor` for supporting actions
3. Add control signal handling in executors
4. Test lane execution and coordination

### Phase 3: EventBus Integration
1. Implement `EventBus` for universal control signal distribution
2. Create scheduler service integration layer
3. Add session-to-lane mapping and lifecycle management
4. Test event-driven coordination

### Phase 4: Performance and Monitoring
1. Add comprehensive performance metrics
2. Implement adaptive timeout handling
3. Add event queue overflow management
4. Optimize for high-throughput scenarios

This TickScheduler architecture provides robust, concurrent execution coordination with comprehensive timeout handling and universal control signal distribution across all BotGames services.