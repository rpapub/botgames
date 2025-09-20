# Timing and Coordination Requirements

**Document ID**: REQ-FUNC-100
**Version**: 1.0
**Last Updated**: 2025-01-20
**Relates to**: [REQ-FUNC-001](system-overview.md), [REQ-NONFUNC-001](../non-functional/performance.md)

## Overview

The BotGames system requires precise timing coordination to ensure deterministic execution across distributed services while simulating realistic human gameplay patterns.

## Requirements

### Global Timing Requirements

### Tick-Based Coordination
**REQ-FUNC-101**: The system SHALL coordinate all activities on a global tick boundary
- Global tick interval configurable (default: 1000ms)
- All permit due times align to tick boundaries ±10ms tolerance
- Services synchronize to prevent race conditions

### Monotonic Time
**REQ-FUNC-102**: The system SHALL use monotonic time for all timing calculations
- Immune to system clock adjustments
- Consistent across service restarts
- Enables precise deadline enforcement

### Time Window Management
**REQ-FUNC-103**: The system SHALL enforce turn time windows
- Each turn has configurable execution window (default: 1200ms)
- No execution allowed past window deadline
- Aux operations have separate time budget within window

## Permit Timing

### Permit Lifecycle
**REQ-FUNC-104**: The system SHALL manage permit timing through defined lifecycle
- **Request**: Permit requested with timing parameters
- **Grant**: Permit granted with due_ts and deadline_ts
- **Execute**: Work performed within time window
- **Complete**: Permit completed with status and timing

### Due Time Calculation
**REQ-FUNC-105**: The system SHALL calculate permit due times using:
```
due_ts = max(next_tick_boundary, last_permit_complete + min_gap)
deadline_ts = due_ts + window_ms
```

### Lane-Specific Timing
**REQ-FUNC-106**: The system SHALL maintain separate timing for execution lanes
- **Main lane**: Primary game actions with longer windows
- **Aux lane**: Secondary actions (comments, logging) with shorter budgets
- Independent timing prevents aux operations from blocking main flow

## Session Timing

### Session State Timing
**REQ-FUNC-107**: The system SHALL manage session timing states
- **Running**: Normal permit issuance per tick schedule
- **Paused**: Suspend permit issuance, preserve timing state
- **Resumed**: Recalculate due times from current tick
- **Completed**: No further permits issued

### Pause/Resume Latency
**REQ-FUNC-108**: The system SHALL implement pause/resume within timing constraints
- Pause effect: ≤1 tick latency
- Resume effect: ≤1 tick latency
- State preservation during pause periods

## Game-Specific Timing

### Wordle Timing
**REQ-FUNC-109**: The system SHALL support Wordle-specific timing requirements
- Turn window: 1200ms (allows for strategy calculation + typing simulation)
- Aux budget: 400ms (live commentary generation)
- Dynamic rounds: Support variable max turns per round

### RPA Challenge Timing
**REQ-FUNC-110**: The system SHALL support RPA Challenge timing requirements
- Turn window: 2000ms (form filling + validation)
- Aux budget: 300ms (progress reporting)
- Field-by-field timing for complex forms

### Mixed-Game Timing
**REQ-FUNC-111**: The system SHALL support per-play timing overrides
- Different games in same runbook may have different timing
- Timing parameters specified per play in runbook
- Global defaults with per-play overrides

## Human Simulation Timing

### Typing Simulation
**REQ-FUNC-112**: The system SHALL simulate realistic typing patterns
- Configurable words-per-minute (WPM) rates
- Variable keystroke intervals with human-like jitter
- Backspace/correction patterns based on persona

### Decision Timing
**REQ-FUNC-113**: The system SHALL simulate human decision delays
- Strategy calculation time simulation
- Confidence-based hesitation patterns
- Pause patterns between actions

### Error Recovery Timing
**REQ-FUNC-114**: The system SHALL simulate realistic error recovery
- Detection delay before correction attempts
- Multiple correction attempts with increasing delays
- Abandon patterns for persistent errors

## Deadline Enforcement

### Hard Deadlines
**REQ-FUNC-115**: The system SHALL enforce hard execution deadlines
- No work performed past deadline_ts
- In-progress work cancelled at deadline
- Deadline violations logged for analysis

### Timeout Handling
**REQ-FUNC-116**: The system SHALL handle timeout scenarios
- Main action timeout: Report as timeout, continue to next turn
- Aux action timeout: Discard aux work, no backfill
- Network timeout: Retry with exponential backoff within window

### Grace Periods
**REQ-FUNC-117**: The system SHALL provide minimal grace periods for completion
- 10ms grace period for permit completion reporting
- No grace period for main action execution
- Completion reports accepted briefly past deadline

## Timing Validation

### Drift Detection
**REQ-FUNC-118**: The system SHALL detect and correct timing drift
- Monitor tick alignment accuracy
- Alert when drift exceeds tolerance
- Automatic synchronization with external time source

### Performance Monitoring
**REQ-FUNC-119**: The system SHALL monitor timing performance
- Track permit request-to-grant latency
- Monitor execution window utilization
- Report timing violations and patterns

### Timing Metrics
**REQ-FUNC-120**: The system SHALL collect timing metrics
- Permit lifecycle duration tracking
- Turn completion time distribution
- Deadline violation frequency and causes

## Error Handling

### Clock Synchronization Issues
**REQ-FUNC-121**: The system SHALL handle clock synchronization problems
- Detect significant time jumps
- Gracefully handle NTP synchronization events
- Maintain relative timing consistency

### Service Restart Timing
**REQ-FUNC-122**: The system SHALL handle timing across service restarts
- Preserve session timing state in persistent storage
- Recalculate timing on service startup
- Graceful handover without timing disruption

### Network Latency
**REQ-FUNC-123**: The system SHALL account for network latency in timing
- Include network round-trip time in deadline calculations
- Compensate for service-to-service communication delays
- Timeout calculations include network overhead

## Acceptance Criteria

### Timing Accuracy
- **AC-TIMING-001**: Due times align to tick boundaries within ±10ms tolerance
- **AC-TIMING-002**: No work executed past deadline_ts
- **AC-TIMING-003**: Pause/resume effects visible within ≤1 tick

### Performance
- **AC-TIMING-004**: Permit request-to-grant latency ≤100ms at 95th percentile
- **AC-TIMING-005**: Timing drift ≤1ms per hour during normal operation
- **AC-TIMING-006**: Aux operations discarded cleanly when budget exceeded

### Reliability
- **AC-TIMING-007**: System maintains timing accuracy across service restarts
- **AC-TIMING-008**: No timing race conditions under normal load
- **AC-TIMING-009**: Graceful degradation during network partition events