# BotGames Glossary

## A

**Acceptance Criteria** - Formal test conditions (AC1…ACn) verifying system invariants

**Actor** - Executor that composes and selects strategies per turn

**Actor Policy** - Selection algorithm (e.g., argmax, softmax with τ, epsilon_greedy with ε)

**Action** - RPA step type (fill, click, type+enter, wait, collect)

**Artifact** - Optional output from a runbook/turn (JSON, screenshots, text)

**Aux** - Auxiliary actions; timeboxed within aux_budget_ms; may include livecomment

**Aux Budget** (aux_budget_ms) - Maximum time slice reserved for aux within a turn window

**Aux Coalescing** - Policy to collapse multiple pending aux tasks into the last one

**Aux Min** (aux_min_ms) - Guaranteed minimum time slice for aux actions

## B

**Bomb** - Dramatic final-guess strategy on the last turn

## C

**Class to Symbol** - Mapping from game CSS classes to feedback symbols (🟩⬜🟨)

**Confidence** (conf) - Strategy metric normalized to [0,1] representing guess quality

## D

**Deadline** (deadline_ts) - Hard cutoff timestamp for turn execution; no work past this point

**Due Time** (due_ts) - Target start timestamp for turn execution

## F

**Family** - Game category with shared automation patterns (wordle, rpa_challenge)

**Feedback** - Game response to player actions (colored tiles, form validation, etc.)

**Fusion** - Process of combining outputs from multiple strategies into unified candidate pool

## G

**Guess** - Player input for word-based games

## I

**Idempotency Key** - Unique identifier ensuring operations can be safely retried

**Invariant** - System property that must always hold true

## L

**Lane** - Execution channel: main (primary game actions) or aux (secondary operations)

**Levenshtein Distance** (lev_last, lev_hist) - Edit distance metric for word similarity

## M

**Min Gap** (min_gap_ms) - Minimum time between permits in the same lane

**Monotonic Time** - Clock that never goes backward, immune to system time adjustments

## P

**Payload** - Data package containing game configuration and context

**Permit** - Time-bounded execution grant with due_ts and deadline_ts

**Persona** - Configuration defining human-like behavior patterns

**Play** - Single game instance within a runbook (family + variant + configuration)

## R

**Round** - Complete game session (e.g., one Wordle puzzle with multiple turns)

**Runbook** - Ordered sequence of plays across potentially different game families

**Runner** - Service that executes browser automation and game strategies

## S

**Scheduler** - Service managing timing coordination and permit issuance

**Session** - Execution instance of a runbook with state tracking

**Strategy** - Pure function generating game actions from current state

## T

**Tick** - Global time boundary for coordinating distributed activities

**Turn** - Single action sequence within a round (e.g., one Wordle guess)

**Turn Window** (window_ms) - Maximum time allocated for turn execution

## V

**Variant** - Specific implementation of a game family (e.g., "botdle" variant of wordle)

**Vars** - Game-specific configuration variables (selectors, word lists, etc.)

## W

**Window** (window_ms) - Time allocation for turn execution including main and aux budgets

**WPM** - Words per minute; used for simulating realistic typing speeds