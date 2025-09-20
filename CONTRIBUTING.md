# CONTRIBUTING

## Python best practices (targeted to this architecture)

**General**

* Python ≥3.12; `uv` for envs; strict `pyproject.toml`; pin via ranges + lock.
* PowerShell Core for all scripts; use `make` targets for cross-platform builds.
* One package per service under `src/…`; no shared business logic; generated models via SDK allowed.
* Services communicate via HTTP + JSON; shared contracts defined in `schemas/`.

**Typing & Style**

* `mypy --strict` (per service), `ruff` (E+I+Q+F), line-length ≤100.
* Public datatypes mirrored as JSON Schemas/OpenAPI; keep internal types private.

**Config**

* `pydantic-settings` with service-specific prefixes (e.g., `BG_SCHED_`, `BG_RBAPI_`).
* Do not read env at import; instantiate settings in `main()`.

**Time & Scheduling**

* Use `time.monotonic()` for all timing math; never `time.time()` for deadlines.
* Tolerance: encode ±10ms in tests; centralize constants.

**Async I/O**

* FastAPI + `httpx.AsyncClient(timeout=...)`; one client per process (lifespan); no per-call new clients.
* Long-poll endpoints with `timeout=None` server-side; client uses high but finite timeouts + retry.
* Timebox with `asyncio.wait_for()`; cancel cleanly; catch `CancelledError` explicitly.

**Playwright**

* Single browser instance per runner; reuse contexts/pages; guard via `page.is_closed()`.
* Navigation reuse rule: `if page and page.url.startswith(url): reuse else goto`.
* Selector/timeouts via vars; avoid hardcoded waits; prefer `wait_for_selector`.

**Strategies (purity)**

* Functions: `next_guess(state, vars) -> str`, `next_actions(state, vars) -> list[dict]]`.
* No I/O, no randomness (or seeded deterministically); hash inputs in tests to assert determinism.

**HTTP Contracts**

* Content-Type `application/json` only; validate request/response with Pydantic models at edges.
* Mutations require `X-Token`; verify in dependency; return 401/403 accordingly.
* Idempotency: `Idempotency-Key: {permit}` on `/complete`; de-dupe server-side.

**Errors & Retries**

* Runner: on main failure → `/complete{status:error}`; aux failures are swallowed (no backfill).
* Do not auto-retry aux; document as invariant.

**Logging & Observability**

* `structlog` or stdlib JSON logs; include `session`, `runbook`, `play`, `turn`, `permit`.
* Correlate by `permit` id; log deadlines, durations, timeouts.

**Testing**

* `pytest-asyncio` for async; `pytest-playwright` optional for smoke.
* Unit: strategy determinism, URL reuse rule, deadline guard.
* Contract: OpenAPI schema validation with `schemathesis` (optional).
* Acceptance (per AC):

  * Tick alignment: assert `due_ts % tick≈0` within ±10ms.
  * Deadline: simulate slow main/aux; ensure no work after `deadline_ts`.
  * Aux drop: wrap in `wait_for` with `aux_budget_ms`; verify no retries.
  * Pause/resume: pause → no new permits ≤1 tick; resume → next permit ≤1 tick.
  * Page reuse: two plays same prefix → no `goto` call recorded.

**CI/CD**

* Jobs: lint→type→tests; matrix per service.
* Cache Playwright browsers; run headless only in CI.
* Artifacts: publish OpenAPI JSON; generate client (optional) but do **not** import cross-service.

**Security**

* Rate-limit mutating endpoints; minimal scopes.
* Validate all external strings used in selectors/URLs.
* Avoid leaking env in error messages.

**Data & Schemas**

* Keep `schemas/*.json` versioned; use `$id` and semantic version fields.
* Backward-compatible schema evolution: additive fields; no required removals without major bump.

**Resilience**

* Guard long-poll with heartbeat headers; server may 204 at EOF.
* Cancel pending status-event tasks on permit completion/deadline.

## Contract-First Development

**Schema Workflow**

* Define schemas in `schemas/v1/*.json` before implementation.
* Generate SDK after schema changes: `make sdk` or `pwsh scripts/generate-sdk.ps1`.
* Services SHOULD use generated models for consistency: `from botgames_sdk.models import Permit`.
* Services MAY bypass SDK for specific needs but must validate against schemas.

**SDK Usage Guidelines**

* Import models: `from botgames_sdk.models import Permit, Session, Runbook`
* Import clients: `from botgames_sdk.clients.scheduler import SchedulerClient`
* Import utilities: `from botgames_sdk.core.timing import align_to_tick`
* Generated code is read-only; modifications go in schemas, not generated files.
* Pin SDK version in pyproject.toml: `botgames-sdk~=1.0.0`

**SDK Boundaries**

* SDK contains ONLY: generated models, generated API clients, pure utilities, constants
* SDK must NOT contain: business logic, service config, database models, service-specific code

**Scripts & Build**

* All scripts use PowerShell Core (`pwsh`) for cross-platform compatibility.
* Use Makefile targets: `make setup`, `make test`, `make lint`, `make run-scheduler`
* Direct script usage: `pwsh scripts/setup.ps1`, `pwsh scripts/test.ps1 -Type unit`

**Documentation**

* Follow modular documentation structure in `docs/` - see [ADR-0001](docs/adr/ADR-0001.md)
* **Requirements**: Business needs, functional behavior, acceptance criteria in `docs/requirements/`
* **Solution Design**: Technical architecture, component designs in `docs/solution-design/`
* **ADRs**: Document significant architectural decisions using template from [ADR-0000](docs/adr/ADR-0000-adr-template.md)
* **Schemas**: API contracts and data models in `schemas/` with versioning rules in `schemas/README.md`

## Task Management

The project uses **GitHub Issues with structured templates** for task tracking and workflow management.

**Quick Start**:
```bash
# Setup labels (one-time)
./.projectmanagement/scripts/setup-labels.sh

# Create development task with assignee
./.projectmanagement/scripts/create-task.sh -t dev -c solver -p p1 -T "Implement constraint system" -a "@me"

# List my current tasks
./.projectmanagement/scripts/list-tasks.sh -a @me -s in-progress

# Update task status
./.projectmanagement/scripts/update-task.sh 123 -s done -c
```

**Note**: Scripts handle non-interactive GitHub CLI automatically using temporary files for issue body generation and separate project assignment commands.

**Templates**: Use structured issue templates for consistent task creation:
* **Development Task** (`-t dev`): Feature implementation, component development
* **Bug Report** (`-t bug`): System defects and error conditions
* **Design Document** (`-t design`): Architecture decisions, component designs
* **Integration Task** (`-t integration`): Cross-service coordination

**Workflow**: Tasks follow label-based status progression:
```
backlog → ready → in-progress → review → testing → done
```

**Component Organization**: All tasks tagged with component labels:
* `component:scheduler` - Session orchestration, permit management
* `component:solver` - Strategy execution, constraint reasoning
* `component:browser-runner` - Browser automation, game interaction
* `component:runbook-api` - Runbook management, workflow orchestration
* `component:control-panel` - Web UI, user management
* `component:sdk` - Generated models, API clients

**Detailed Documentation**: See [Task Management Guide](docs/projectmanagement/task-management-guide.md) for comprehensive usage instructions and [ADR-0003](docs/adr/ADR-0003-github-task-management.md) for system design decisions.

