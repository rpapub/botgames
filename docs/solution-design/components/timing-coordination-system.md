# Timing Coordination System Design

**Document ID**: SOL-COMP-004
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-01-20
**Relates to**: [REQ-FUNC-100](../../requirements/functional/timing.md), [SOL-COMP-002](solver-engine.md), [SOL-COMP-003](actor-persona-system.md)
**Satisfies**: REQ-FUNC-101 through REQ-FUNC-123 (Complete timing coordination requirements)

## Overview

The Timing Coordination System is a critical component of the BotGames architecture that provides precise, deterministic execution coordination across all services. This system ensures all game actions, human simulation, and service coordination occur within defined timing windows while maintaining realistic human behavior patterns.

## Executive Summary

The Timing Coordination System provides precise, deterministic execution coordination across all BotGames services through global tick synchronization, permit lifecycle management, and deadline enforcement. This design addresses all requirements from REQ-FUNC-101 through REQ-FUNC-123 while integrating proven patterns from Botdle's TickScheduler architecture.

**Key Innovation**: Monotonic time-based global tick coordination with lane-specific timing enables both deterministic execution and realistic human simulation within strict performance constraints.

## Architecture

### Core Architectural Principles

1. **Global Tick Coordination**: All system activities align to configurable tick boundaries (default 1000ms)
2. **Monotonic Time Source**: Immune to system clock adjustments for consistent deadline enforcement
3. **Lane-Specific Timing**: Independent timing for main game actions and auxiliary operations
4. **Deterministic Execution**: Precise deadline enforcement with hard cutoffs and grace periods
5. **Human Simulation Integration**: Realistic timing patterns within execution windows

### System Components Overview

```mermaid
graph TD
    A[Global Tick Coordinator] --> B[Permit Timing Engine]
    A --> C[Time Window Manager]
    A --> D[Drift Detection System]

    B --> E[Lane Timing Controller]
    B --> F[Deadline Enforcer]
    B --> G[Permit Lifecycle Tracker]

    C --> H[Game-Specific Timing]
    C --> I[Human Simulation Timing]
    C --> J[Aux Operation Timing]

    E --> K[Main Lane]
    E --> L[Aux Lane]

    subgraph "Service Integration"
        M[Scheduler Service]
        N[Browser Runner]
        O[Actor-Persona System]
    end

    A --> M
    F --> N
    I --> O
```

## Global Tick Coordination

### Tick Coordinator Architecture (REQ-FUNC-101, 102)

```typescript
interface GlobalTickCoordinator {
  // Core tick management
  getCurrentTick(): TickBoundary;
  getNextTickBoundary(fromTime?: number): TickBoundary;
  waitForNextTick(): Promise<TickBoundary>;

  // Service synchronization
  registerService(serviceId: string, syncHandler: TickSyncHandler): void;
  synchronizeServices(tick: TickBoundary): Promise<SyncResult[]>;

  // Timing validation
  validateTickAlignment(timestamp: number): TimingValidation;
  detectDrift(): DriftAnalysis;
}
```

#### Monotonic Time Implementation

```typescript
class MonotonicTimeSource {
  private baseTime: number;
  private startTimestamp: number;

  constructor() {
    this.baseTime = Date.now();
    this.startTimestamp = performance.now();
  }

  getCurrentTime(): number {
    // Use performance.now() for monotonic time, adjusted to absolute timestamp
    const elapsed = performance.now() - this.startTimestamp;
    return this.baseTime + elapsed;
  }

  getTickBoundary(tickMs: number, tolerance: number = 10): TickBoundary {
    const currentTime = this.getCurrentTime();
    const tickNumber = Math.floor(currentTime / tickMs);
    const boundaryTime = tickNumber * tickMs;

    return {
      tickNumber,
      boundaryTime,
      nextBoundaryTime: boundaryTime + tickMs,
      tolerance,
      isAligned: Math.abs(currentTime - boundaryTime) <= tolerance
    };
  }
}
```

### Tick Synchronization Protocol

```typescript
interface TickSyncHandler {
  prepareForTick(tick: TickBoundary): Promise<SyncPreparation>;
  executeAtTick(tick: TickBoundary): Promise<SyncExecution>;
  confirmTickCompletion(tick: TickBoundary): Promise<SyncConfirmation>;
}

class ServiceSynchronizer {
  async synchronizeToTick(
    tick: TickBoundary,
    services: Map<string, TickSyncHandler>
  ): Promise<SyncResult> {
    // Phase 1: Preparation (parallel)
    const preparations = await Promise.allSettled(
      Array.from(services.entries()).map(([serviceId, handler]) =>
        handler.prepareForTick(tick).then(prep => ({ serviceId, prep }))
      )
    );

    // Phase 2: Execution (at tick boundary)
    await this.waitForTickBoundary(tick);

    const executions = await Promise.allSettled(
      Array.from(services.entries()).map(([serviceId, handler]) =>
        handler.executeAtTick(tick).then(exec => ({ serviceId, exec }))
      )
    );

    // Phase 3: Confirmation (parallel)
    const confirmations = await Promise.allSettled(
      Array.from(services.entries()).map(([serviceId, handler]) =>
        handler.confirmTickCompletion(tick).then(conf => ({ serviceId, conf }))
      )
    );

    return {
      tick,
      preparations: this.processSyncResults(preparations),
      executions: this.processSyncResults(executions),
      confirmations: this.processSyncResults(confirmations),
      overallSuccess: this.calculateOverallSuccess([preparations, executions, confirmations])
    };
  }
}
```

## Permit Timing Engine

### Permit Lifecycle Management (REQ-FUNC-104, 105)

```typescript
interface PermitTimingEngine {
  // Permit lifecycle
  calculateDueTime(request: PermitRequest): PermitTiming;
  grantPermit(timing: PermitTiming): PermitGrant;
  trackExecution(permitId: string): PermitExecution;
  completePermit(permitId: string, status: PermitStatus): PermitCompletion;

  // Lane management
  getLaneController(laneId: string): LaneTimingController;
  createLane(config: LaneTimingConfig): LaneTimingController;
}
```

#### Due Time Calculation Algorithm

```typescript
class PermitTimingCalculator {
  calculateDueTime(
    request: PermitRequest,
    laneState: LaneTimingState,
    globalTick: TickBoundary
  ): PermitTiming {
    // REQ-FUNC-105: due_ts = max(next_tick_boundary, last_permit_complete + min_gap)
    const nextTickBoundary = globalTick.nextBoundaryTime;
    const minGapDeadline = laneState.lastPermitComplete + laneState.config.minGapMs;

    const dueTime = Math.max(nextTickBoundary, minGapDeadline);
    const deadlineTime = dueTime + request.windowMs;

    // Align to tick boundary with tolerance
    const alignedDueTime = this.alignToTickBoundary(dueTime, globalTick.tolerance);

    return {
      permitId: request.permitId,
      requestTime: request.timestamp,
      dueTime: alignedDueTime,
      deadlineTime,
      windowMs: request.windowMs,
      laneId: request.laneId,
      gameFamily: request.gameFamily,
      calculation: {
        nextTickBoundary,
        minGapDeadline,
        alignmentAdjustment: alignedDueTime - dueTime
      }
    };
  }

  private alignToTickBoundary(time: number, tolerance: number): number {
    const tickMs = 1000; // Default tick interval
    const tickBoundary = Math.ceil(time / tickMs) * tickMs;

    // If we're within tolerance of the boundary, align to it
    if (Math.abs(time - tickBoundary) <= tolerance) {
      return tickBoundary;
    }

    return time;
  }
}
```

### Lane-Specific Timing (REQ-FUNC-106)

```typescript
interface LaneTimingController {
  // Lane configuration
  configure(config: LaneTimingConfig): void;
  getConfiguration(): LaneTimingConfig;

  // Permit management
  requestPermit(request: PermitRequest): Promise<PermitGrant>;
  executeWithTiming(permit: PermitGrant, action: LaneAction): Promise<PermitResult>;

  // State management
  getState(): LaneTimingState;
  updateState(update: LaneStateUpdate): void;
}

interface LaneTimingConfig {
  laneId: string;
  laneType: 'main' | 'aux';
  minGapMs: number;
  defaultWindowMs: number;
  timeoutMs: number;
  maxConcurrentPermits: number;
}

class MainLaneController implements LaneTimingController {
  async executeWithTiming(
    permit: PermitGrant,
    action: LaneAction
  ): Promise<PermitResult> {
    const startTime = this.timeSource.getCurrentTime();

    // Validate we're within the execution window
    if (startTime > permit.deadlineTime) {
      return {
        permitId: permit.permitId,
        status: 'deadline_exceeded',
        startTime,
        endTime: startTime,
        error: 'Execution attempted past deadline'
      };
    }

    try {
      // Execute with deadline enforcement
      const timeoutMs = permit.deadlineTime - startTime;
      const result = await Promise.race([
        action.execute(permit),
        this.createTimeoutPromise(timeoutMs)
      ]);

      const endTime = this.timeSource.getCurrentTime();

      return {
        permitId: permit.permitId,
        status: 'completed',
        startTime,
        endTime,
        result,
        windowUtilization: (endTime - startTime) / permit.windowMs
      };

    } catch (error) {
      const endTime = this.timeSource.getCurrentTime();

      if (error instanceof TimeoutError) {
        return {
          permitId: permit.permitId,
          status: 'timeout',
          startTime,
          endTime,
          error: 'Execution exceeded deadline'
        };
      }

      return {
        permitId: permit.permitId,
        status: 'error',
        startTime,
        endTime,
        error: error.message
      };
    }
  }
}

class AuxLaneController implements LaneTimingController {
  async executeWithTiming(
    permit: PermitGrant,
    action: LaneAction
  ): Promise<PermitResult> {
    // Aux lane has shorter budget and graceful degradation
    const startTime = this.timeSource.getCurrentTime();
    const budgetMs = Math.min(permit.windowMs, this.config.defaultWindowMs);
    const deadlineTime = Math.min(permit.deadlineTime, startTime + budgetMs);

    if (startTime > deadlineTime) {
      // Aux operations are discarded if budget exceeded
      return {
        permitId: permit.permitId,
        status: 'budget_exceeded',
        startTime,
        endTime: startTime,
        discarded: true
      };
    }

    try {
      const timeoutMs = deadlineTime - startTime;
      const result = await Promise.race([
        action.execute(permit),
        this.createTimeoutPromise(timeoutMs)
      ]);

      return {
        permitId: permit.permitId,
        status: 'completed',
        startTime,
        endTime: this.timeSource.getCurrentTime(),
        result,
        budgetUtilization: (this.timeSource.getCurrentTime() - startTime) / budgetMs
      };

    } catch (error) {
      if (error instanceof TimeoutError) {
        // Aux timeouts are handled gracefully
        return {
          permitId: permit.permitId,
          status: 'timeout_graceful',
          startTime,
          endTime: this.timeSource.getCurrentTime(),
          discarded: true
        };
      }

      throw error; // Re-throw non-timeout errors
    }
  }
}
```

## Game-Specific Timing

### Wordle Timing Implementation (REQ-FUNC-109)

```typescript
class WordleTimingAdapter {
  private readonly DEFAULT_TURN_WINDOW_MS = 1200;
  private readonly DEFAULT_AUX_BUDGET_MS = 400;

  configureForWordle(playConfig: PlayConfig): LaneTimingConfig[] {
    return [
      {
        laneId: 'wordle_main',
        laneType: 'main',
        minGapMs: 100,
        defaultWindowMs: playConfig.timing?.turnWindowMs ?? this.DEFAULT_TURN_WINDOW_MS,
        timeoutMs: this.DEFAULT_TURN_WINDOW_MS + 100,
        maxConcurrentPermits: 1
      },
      {
        laneId: 'wordle_aux',
        laneType: 'aux',
        minGapMs: 50,
        defaultWindowMs: playConfig.timing?.auxBudgetMs ?? this.DEFAULT_AUX_BUDGET_MS,
        timeoutMs: this.DEFAULT_AUX_BUDGET_MS + 50,
        maxConcurrentPermits: 3
      }
    ];
  }

  calculateWordleSpecificTiming(
    gameState: WordleGameState,
    persona: Persona
  ): TimingAdjustments {
    // Adjust timing based on game complexity and persona
    const baseWindow = this.DEFAULT_TURN_WINDOW_MS;

    // Early turns may need more time for exploration
    const turnMultiplier = gameState.currentTurn <= 2 ? 1.2 : 1.0;

    // Persona skill level affects timing
    const skillMultiplier = this.getSkillTimingMultiplier(persona.skillLevel);

    // Constraint complexity affects decision time
    const complexityMultiplier = this.calculateComplexityMultiplier(gameState.constraints);

    const adjustedWindow = Math.round(
      baseWindow * turnMultiplier * skillMultiplier * complexityMultiplier
    );

    return {
      turnWindowMs: Math.min(adjustedWindow, baseWindow * 1.5), // Cap at 150% of base
      auxBudgetMs: this.DEFAULT_AUX_BUDGET_MS,
      reasoning: {
        turnMultiplier,
        skillMultiplier,
        complexityMultiplier,
        finalMultiplier: adjustedWindow / baseWindow
      }
    };
  }
}
```

### RPA Challenge Timing Implementation (REQ-FUNC-110)

```typescript
class RPATimingAdapter {
  private readonly DEFAULT_TURN_WINDOW_MS = 2000;
  private readonly DEFAULT_AUX_BUDGET_MS = 300;

  configureForRPA(playConfig: PlayConfig): LaneTimingConfig[] {
    return [
      {
        laneId: 'rpa_main',
        laneType: 'main',
        minGapMs: 200,
        defaultWindowMs: playConfig.timing?.turnWindowMs ?? this.DEFAULT_TURN_WINDOW_MS,
        timeoutMs: this.DEFAULT_TURN_WINDOW_MS + 200,
        maxConcurrentPermits: 1
      },
      {
        laneId: 'rpa_aux',
        laneType: 'aux',
        minGapMs: 100,
        defaultWindowMs: playConfig.timing?.auxBudgetMs ?? this.DEFAULT_AUX_BUDGET_MS,
        timeoutMs: this.DEFAULT_AUX_BUDGET_MS + 100,
        maxConcurrentPermits: 2
      }
    ];
  }

  calculateFieldSpecificTiming(
    formContext: RPAChallengeContext,
    fieldConfig: FormFieldConfig
  ): FieldTimingBreakdown {
    const baseFieldTime = 400; // Base time per field

    // Field complexity factors
    const complexityMultiplier = this.calculateFieldComplexity(fieldConfig);
    const validationMultiplier = fieldConfig.hasValidation ? 1.3 : 1.0;

    // Calculate per-field timing budget
    const fieldTime = Math.round(baseFieldTime * complexityMultiplier * validationMultiplier);
    const totalFormTime = formContext.fields.reduce((total, field) =>
      total + this.calculateFieldSpecificTiming(formContext, field).fieldTime, 0
    );

    return {
      fieldTime,
      totalFormTime,
      validationBuffer: fieldConfig.hasValidation ? 200 : 0,
      submitTime: 300,
      breakdown: {
        typing: fieldTime * 0.7,
        validation: fieldTime * 0.2,
        navigation: fieldTime * 0.1
      }
    };
  }
}
```

## Human Simulation Timing Integration

### Decision Timing Simulation (REQ-FUNC-113)

```typescript
class HumanTimingSimulator {
  calculateDecisionTiming(
    gameContext: GameContext,
    persona: Persona,
    availableWindow: number
  ): DecisionTimingBreakdown {
    const baseDecisionTime = persona.style.timing.baseDecisionTime;

    // Calculate complexity-based delay
    const complexityFactor = this.calculateComplexityFactor(gameContext);
    const complexityDelay = complexityFactor * persona.style.timing.complexityScaling;

    // Calculate confidence-based delay
    const confidenceFactor = this.calculateConfidenceFactor(gameContext.candidatePool);
    const confidenceDelay = confidenceFactor * persona.style.timing.confidenceScaling;

    // Add hesitation patterns
    const hesitationDelay = this.simulateHesitation(persona);

    // Calculate total decision time
    const totalDecisionTime = baseDecisionTime + complexityDelay + confidenceDelay + hesitationDelay;

    // Ensure we don't exceed available window (leave time for execution)
    const maxDecisionTime = availableWindow * 0.4; // Max 40% of window for decision
    const finalDecisionTime = Math.min(totalDecisionTime, maxDecisionTime);

    return {
      baseTime: baseDecisionTime,
      complexityDelay,
      confidenceDelay,
      hesitationDelay,
      totalTime: finalDecisionTime,
      capped: finalDecisionTime < totalDecisionTime,
      windowUtilization: finalDecisionTime / availableWindow,
      remainingWindow: availableWindow - finalDecisionTime
    };
  }
}
```

### Typing Timing Simulation (REQ-FUNC-112)

```typescript
class TypingTimingSimulator {
  calculateTypingTiming(
    text: string,
    persona: Persona,
    availableWindow: number
  ): TypingTimingBreakdown {
    const wpm = persona.style.typing.wpm;
    const baseCharTime = 60000 / (wpm * 5); // Convert WPM to ms per character

    let totalTypingTime = 0;
    const charTimings: CharacterTiming[] = [];

    for (let i = 0; i < text.length; i++) {
      const char = text[i];
      const prevChar = i > 0 ? text[i - 1] : '';

      // Calculate character-specific timing
      const charTime = this.calculateCharacterTime(char, prevChar, persona);
      const jitteredTime = this.addJitter(charTime, persona.style.typing.jitterMs);

      totalTypingTime += jitteredTime;

      charTimings.push({
        character: char,
        baseTime: charTime,
        jitteredTime,
        cumulativeTime: totalTypingTime
      });
    }

    // Add error correction time
    const errorCorrectionTime = this.calculateErrorCorrectionTime(text, persona);
    const finalTypingTime = totalTypingTime + errorCorrectionTime;

    // Validate against available window
    const maxTypingTime = availableWindow * 0.8; // Max 80% of window for typing
    const cappedTypingTime = Math.min(finalTypingTime, maxTypingTime);

    return {
      text,
      baseTypingTime: totalTypingTime,
      errorCorrectionTime,
      finalTime: cappedTypingTime,
      capped: cappedTypingTime < finalTypingTime,
      characterTimings: charTimings,
      averageCharTime: totalTypingTime / text.length,
      effectiveWPM: this.calculateEffectiveWPM(text, cappedTypingTime)
    };
  }
}
```

## Session State Management

### Pause/Resume Timing (REQ-FUNC-108)

```typescript
class SessionTimingManager {
  private pausedSessions: Map<string, PausedSessionState> = new Map();

  async pauseSession(sessionId: string): Promise<PauseResult> {
    const session = await this.getSession(sessionId);
    const currentTick = this.tickCoordinator.getCurrentTick();

    // Preserve timing state at pause
    const pausedState: PausedSessionState = {
      sessionId,
      pausedAt: currentTick.boundaryTime,
      pausedTick: currentTick.tickNumber,
      laneStates: await this.captureLaneStates(sessionId),
      pendingPermits: await this.getPendingPermits(sessionId),
      tickOffset: 0 // Will be calculated on resume
    };

    this.pausedSessions.set(sessionId, pausedState);

    // Cancel pending permits
    await this.cancelPendingPermits(sessionId);

    // Update session state
    await this.updateSessionState(sessionId, 'paused');

    return {
      sessionId,
      pausedAt: pausedState.pausedAt,
      pauseLatency: this.tickCoordinator.getCurrentTime() - currentTick.boundaryTime
    };
  }

  async resumeSession(sessionId: string): Promise<ResumeResult> {
    const pausedState = this.pausedSessions.get(sessionId);
    if (!pausedState) {
      throw new Error(`No paused state found for session ${sessionId}`);
    }

    const currentTick = this.tickCoordinator.getCurrentTick();
    const pauseDuration = currentTick.boundaryTime - pausedState.pausedAt;

    // Calculate tick offset for timing recalculation
    const tickOffset = Math.ceil(pauseDuration / this.tickCoordinator.tickMs);

    // Restore lane states with adjusted timing
    await this.restoreLaneStates(sessionId, pausedState.laneStates, tickOffset);

    // Recalculate pending permit timings
    await this.recalculatePendingPermits(sessionId, pausedState.pendingPermits, tickOffset);

    // Update session state
    await this.updateSessionState(sessionId, 'running');

    // Clean up paused state
    this.pausedSessions.delete(sessionId);

    return {
      sessionId,
      resumedAt: currentTick.boundaryTime,
      pauseDuration,
      tickOffset,
      resumeLatency: this.tickCoordinator.getCurrentTime() - currentTick.boundaryTime
    };
  }
}
```

## Timing Validation and Monitoring

### Drift Detection (REQ-FUNC-118)

```typescript
class TimingDriftDetector {
  private driftHistory: DriftMeasurement[] = [];
  private readonly MAX_DRIFT_TOLERANCE_MS = 1; // 1ms per hour as per AC-TIMING-005

  async detectDrift(): Promise<DriftAnalysis> {
    const currentTime = this.timeSource.getCurrentTime();
    const systemTime = Date.now();
    const drift = Math.abs(currentTime - systemTime);

    const measurement: DriftMeasurement = {
      timestamp: currentTime,
      systemTime,
      drift,
      source: 'monotonic_vs_system'
    };

    this.driftHistory.push(measurement);

    // Keep last 24 hours of measurements
    const cutoffTime = currentTime - (24 * 60 * 60 * 1000);
    this.driftHistory = this.driftHistory.filter(m => m.timestamp > cutoffTime);

    // Calculate drift rate
    const driftRate = this.calculateDriftRate();
    const hourlyDrift = driftRate * (60 * 60 * 1000); // Convert to drift per hour

    return {
      currentDrift: drift,
      driftRate,
      hourlyDrift,
      exceedsTolerance: hourlyDrift > this.MAX_DRIFT_TOLERANCE_MS,
      measurements: this.driftHistory.slice(-100), // Last 100 measurements
      recommendation: this.generateDriftRecommendation(hourlyDrift)
    };
  }

  private calculateDriftRate(): number {
    if (this.driftHistory.length < 2) return 0;

    const recent = this.driftHistory.slice(-10); // Last 10 measurements
    if (recent.length < 2) return 0;

    const timeSpan = recent[recent.length - 1].timestamp - recent[0].timestamp;
    const driftSpan = recent[recent.length - 1].drift - recent[0].drift;

    return timeSpan > 0 ? driftSpan / timeSpan : 0;
  }
}
```

### Performance Monitoring (REQ-FUNC-119, 120)

```typescript
class TimingPerformanceMonitor {
  private metrics: TimingMetrics = new TimingMetrics();

  async recordPermitLifecycle(permit: PermitLifecycleRecord): Promise<void> {
    const lifecycle = {
      permitId: permit.permitId,
      requestTime: permit.requestTime,
      grantTime: permit.grantTime,
      startTime: permit.startTime,
      endTime: permit.endTime,

      // Calculate latencies
      requestToGrantLatency: permit.grantTime - permit.requestTime,
      grantToStartLatency: permit.startTime - permit.grantTime,
      executionDuration: permit.endTime - permit.startTime,
      totalLifecycle: permit.endTime - permit.requestTime,

      // Window utilization
      windowUtilization: (permit.endTime - permit.startTime) / permit.windowMs,
      deadlineMet: permit.endTime <= permit.deadlineTime,

      // Context
      laneId: permit.laneId,
      gameFamily: permit.gameFamily,
      status: permit.status
    };

    this.metrics.recordPermitLifecycle(lifecycle);

    // Check for violations
    if (lifecycle.requestToGrantLatency > 100) {
      this.metrics.recordViolation('grant_latency', lifecycle);
    }

    if (!lifecycle.deadlineMet) {
      this.metrics.recordViolation('deadline_exceeded', lifecycle);
    }
  }

  generatePerformanceReport(): TimingPerformanceReport {
    return {
      // Latency metrics
      averageGrantLatency: this.metrics.calculateAverageGrantLatency(),
      p95GrantLatency: this.metrics.calculateP95GrantLatency(),
      p99GrantLatency: this.metrics.calculateP99GrantLatency(),

      // Execution metrics
      averageExecutionDuration: this.metrics.calculateAverageExecutionDuration(),
      windowUtilizationDistribution: this.metrics.getWindowUtilizationDistribution(),

      // Violation metrics
      deadlineViolationRate: this.metrics.calculateDeadlineViolationRate(),
      grantLatencyViolationRate: this.metrics.calculateGrantLatencyViolationRate(),

      // Trends
      performanceTrends: this.metrics.calculatePerformanceTrends(),

      // Recommendations
      recommendations: this.generatePerformanceRecommendations()
    };
  }
}
```

## Error Handling and Recovery

### Network Latency Compensation (REQ-FUNC-123)

```typescript
class NetworkLatencyCompensator {
  private latencyHistory: Map<string, LatencyMeasurement[]> = new Map();

  async measureServiceLatency(serviceId: string): Promise<LatencyMeasurement> {
    const startTime = this.timeSource.getCurrentTime();

    try {
      // Ping service with small payload
      await this.pingService(serviceId);
      const endTime = this.timeSource.getCurrentTime();
      const roundTripTime = endTime - startTime;

      const measurement: LatencyMeasurement = {
        serviceId,
        timestamp: startTime,
        roundTripTime,
        oneWayLatency: roundTripTime / 2, // Estimate
        successful: true
      };

      this.recordLatencyMeasurement(serviceId, measurement);
      return measurement;

    } catch (error) {
      const measurement: LatencyMeasurement = {
        serviceId,
        timestamp: startTime,
        roundTripTime: -1,
        oneWayLatency: -1,
        successful: false,
        error: error.message
      };

      this.recordLatencyMeasurement(serviceId, measurement);
      return measurement;
    }
  }

  compensateDeadlineForLatency(
    baseDeadline: number,
    targetServiceId: string,
    safetyMargin: number = 1.5
  ): number {
    const latencyEstimate = this.getLatencyEstimate(targetServiceId);
    const compensatedLatency = latencyEstimate * safetyMargin;

    return baseDeadline - compensatedLatency;
  }

  private getLatencyEstimate(serviceId: string): number {
    const measurements = this.latencyHistory.get(serviceId) || [];
    const recentMeasurements = measurements
      .filter(m => m.successful)
      .slice(-10); // Last 10 successful measurements

    if (recentMeasurements.length === 0) {
      return 50; // Default 50ms estimate
    }

    // Use 95th percentile for conservative estimation
    const sortedLatencies = recentMeasurements
      .map(m => m.oneWayLatency)
      .sort((a, b) => a - b);

    const p95Index = Math.floor(sortedLatencies.length * 0.95);
    return sortedLatencies[p95Index] || sortedLatencies[sortedLatencies.length - 1];
  }
}
```

### Service Restart Recovery (REQ-FUNC-122)

```typescript
class TimingStateRecovery {
  async preserveTimingState(sessionId: string): Promise<void> {
    const session = await this.getSession(sessionId);
    const currentTick = this.tickCoordinator.getCurrentTick();

    const timingState: PersistedTimingState = {
      sessionId,
      preservedAt: currentTick.boundaryTime,
      preservedTick: currentTick.tickNumber,

      // Lane states
      laneStates: await this.captureLaneStates(sessionId),

      // Active permits
      activePermits: await this.getActivePermits(sessionId),

      // Timing configuration
      globalTickMs: this.tickCoordinator.tickMs,
      tolerance: this.tickCoordinator.tolerance,

      // Session context
      sessionState: session.state,
      currentPhase: session.currentPhase
    };

    await this.persistTimingState(sessionId, timingState);
  }

  async restoreTimingState(sessionId: string): Promise<TimingStateRestoration> {
    const persistedState = await this.loadPersistedTimingState(sessionId);
    if (!persistedState) {
      throw new Error(`No persisted timing state found for session ${sessionId}`);
    }

    const currentTick = this.tickCoordinator.getCurrentTick();
    const downtime = currentTick.boundaryTime - persistedState.preservedAt;
    const tickOffset = Math.ceil(downtime / persistedState.globalTickMs);

    // Restore lane states with time adjustments
    const restoredLanes = await this.restoreLaneStates(
      persistedState.laneStates,
      tickOffset
    );

    // Handle active permits
    const permitRecovery = await this.recoverActivePermits(
      persistedState.activePermits,
      downtime
    );

    // Update session state
    await this.updateSessionAfterRestore(sessionId, persistedState, currentTick);

    return {
      sessionId,
      restoredAt: currentTick.boundaryTime,
      downtime,
      tickOffset,
      restoredLanes,
      permitRecovery,
      gracefulRecovery: downtime < persistedState.globalTickMs * 2 // Within 2 ticks
    };
  }
}
```

## Implementation

### Core Implementation Strategy

The Timing Coordination System is implemented as a distributed service architecture with the following key components:

1. **Global Tick Coordinator**: Central timing authority using monotonic time source
2. **Permit Timing Engine**: Manages permit lifecycle with lane-specific timing
3. **Time Window Manager**: Coordinates game-specific and human simulation timing
4. **Drift Detection System**: Monitors and corrects timing deviations

### Service Architecture

The implementation follows a microservices pattern with timing coordination as a cross-cutting concern integrated into the Scheduler Service, Browser Runner, and Actor-Persona System.

## Integration with Existing Systems

### Scheduler Service Integration

```typescript
interface SchedulerTimingIntegration {
  // Enhanced scheduler endpoints
  requestPermitWithTiming(request: TimedPermitRequest): Promise<TimedPermitGrant>;
  completePermitWithTiming(completion: TimedPermitCompletion): Promise<void>;

  // Session timing management
  pauseSessionTiming(sessionId: string): Promise<PauseResult>;
  resumeSessionTiming(sessionId: string): Promise<ResumeResult>;

  // Timing metrics
  getSessionTimingMetrics(sessionId: string): Promise<SessionTimingMetrics>;
  getGlobalTimingHealth(): Promise<GlobalTimingHealth>;
}
```

### Actor-Persona System Integration

```typescript
interface ActorTimingIntegration {
  // Human simulation timing
  calculatePersonaDecisionTime(
    persona: Persona,
    gameContext: GameContext,
    availableWindow: number
  ): Promise<DecisionTimingBreakdown>;

  generateHumanTypingTiming(
    text: string,
    persona: Persona,
    availableWindow: number
  ): Promise<TypingTimingBreakdown>;

  // Timing adaptation
  adaptTimingForPersona(
    baseTiming: GameTiming,
    persona: Persona
  ): Promise<PersonaAdaptedTiming>;
}
```

### Browser Runner Integration

```typescript
interface BrowserTimingIntegration {
  // Deadline-aware execution
  executeWithDeadline<T>(
    action: BrowserAction,
    deadline: number
  ): Promise<TimedActionResult<T>>;

  // Human timing application
  applyHumanTiming(
    action: BrowserAction,
    timing: HumanTimingBreakdown
  ): Promise<BrowserAction>;

  // Performance monitoring
  recordBrowserActionTiming(result: TimedActionResult): Promise<void>;
}
```

## Performance Optimization

### Real-Time Constraints

```typescript
class TimingPerformanceOptimizer {
  // Pre-calculate timing for performance
  async precomputeGameTiming(
    gameFamily: string,
    persona: Persona
  ): Promise<PrecomputedTiming> {
    const baseTiming = this.getBaseTimingForGame(gameFamily);
    const personaAdjustments = await this.calculatePersonaAdjustments(persona);

    return {
      gameFamily,
      personaId: persona.id,
      baseTiming,
      adjustments: personaAdjustments,
      computedAt: this.timeSource.getCurrentTime(),
      validUntil: this.timeSource.getCurrentTime() + (60 * 60 * 1000) // 1 hour
    };
  }

  // Optimize frequent calculations
  private timingCache: Map<string, CachedTiming> = new Map();

  getCachedTiming(key: string): CachedTiming | null {
    const cached = this.timingCache.get(key);
    if (cached && cached.validUntil > this.timeSource.getCurrentTime()) {
      return cached;
    }
    return null;
  }
}
```

## Testing and Validation

### Timing Accuracy Tests

```typescript
class TimingAccuracyValidator {
  async validateTickAlignment(): Promise<TickAlignmentResult> {
    const measurements: TickMeasurement[] = [];
    const tickMs = 1000;
    const tolerance = 10;

    for (let i = 0; i < 100; i++) {
      const tick = await this.tickCoordinator.waitForNextTick();
      const actualTime = this.timeSource.getCurrentTime();
      const expectedTime = tick.boundaryTime;
      const deviation = Math.abs(actualTime - expectedTime);

      measurements.push({
        tickNumber: tick.tickNumber,
        expectedTime,
        actualTime,
        deviation,
        withinTolerance: deviation <= tolerance
      });
    }

    const withinToleranceCount = measurements.filter(m => m.withinTolerance).length;
    const averageDeviation = measurements.reduce((sum, m) => sum + m.deviation, 0) / measurements.length;
    const maxDeviation = Math.max(...measurements.map(m => m.deviation));

    return {
      totalMeasurements: measurements.length,
      withinToleranceCount,
      tolerancePercentage: (withinToleranceCount / measurements.length) * 100,
      averageDeviation,
      maxDeviation,
      passed: tolerancePercentage >= 95 && maxDeviation <= tolerance * 2
    };
  }
}
```

## Future Enhancements

### Advanced Timing Features

1. **Adaptive Timing**: Dynamic adjustment based on system load and performance
2. **Predictive Timing**: Use ML to predict optimal timing based on game context
3. **Cross-Game Timing**: Optimize timing across different game families in mixed runbooks
4. **Distributed Timing**: Extend timing coordination across multiple deployment regions

### Performance Optimization

1. **Hardware Acceleration**: Use high-resolution timers for sub-millisecond precision
2. **Timing Prediction**: Pre-calculate timing scenarios for faster decision making
3. **Load Balancing**: Distribute timing-sensitive operations across service instances
4. **Caching Strategies**: Cache computed timing calculations for frequently used patterns

## Conclusion

The Timing Coordination System provides a robust, precise foundation for deterministic execution across the BotGames architecture. By integrating proven patterns from Botdle with comprehensive timing requirements, the system ensures:

- **Deterministic Execution**: Global tick coordination with ±10ms precision
- **Human Simulation**: Realistic timing patterns within execution constraints
- **Service Coordination**: Lane-specific timing with deadline enforcement
- **Performance Monitoring**: Comprehensive metrics and drift detection
- **Error Recovery**: Graceful handling of timing disruptions and service restarts

This design forms the temporal backbone of the BotGames system, enabling both precise automation and convincing human simulation within strict performance requirements.

---

*This design document serves as the authoritative specification for implementing the Timing Coordination System in the BotGames project.*