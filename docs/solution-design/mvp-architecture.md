# BotGames MVP Architecture

**Document ID**: SOL-MVP-001
**Version**: 1.0
**Status**: Complete
**Last Updated**: 2025-09-20
**Relates to**: [REQ-FUNC-001](../requirements/functional/system-overview.md)

## Overview

This document defines a simplified MVP architecture for BotGames focused on core functionality: automated Wordle gameplay with basic human simulation. This streamlined approach removes complex enterprise patterns in favor of rapid implementation and validation.

## MVP Scope

### What's Included
- ✅ **Single Game Family**: Wordle automation only
- ✅ **Basic Human Simulation**: Simple typing delays and decision timing
- ✅ **Core Session Management**: Start, pause, resume, stop
- ✅ **Simple REST APIs**: Essential endpoints only
- ✅ **PostgreSQL Storage**: Basic data persistence
- ✅ **Web Control Panel**: Minimal UI for monitoring

### What's Excluded (Future Phases)
- ❌ Multi-game family support (RPA Challenge, etc.)
- ❌ Advanced human simulation with 20+ parameters
- ❌ Event sourcing and audit trails
- ❌ Real-time WebSocket communication
- ❌ Complex error handling and retry mechanisms
- ❌ Performance monitoring and metrics
- ❌ Advanced caching and optimization

## Architecture

### Simple 3-Service Architecture

```mermaid
graph TB
    UI[Web Control Panel] --> API[Runbook API Service]
    API --> BR[Browser Runner Service]
    API --> DB[(PostgreSQL)]
    BR --> GAME[Wordle Game Sites]
```

### Core Services

#### Runbook API Service
**Responsibilities**:
- Session lifecycle management (start/pause/resume/stop)
- Simple runbook storage (game URL + configuration)
- Basic status tracking

**Essential Endpoints**:
```yaml
POST /sessions - Create new session
GET /sessions/{id} - Get session status
POST /sessions/{id}/start - Start session
POST /sessions/{id}/pause - Pause session
POST /sessions/{id}/resume - Resume session
POST /sessions/{id}/stop - Stop session
```

#### Browser Runner Service
**Responsibilities**:
- Playwright browser automation
- Wordle game interaction
- Basic human simulation (typing delays)

**Essential Endpoints**:
```yaml
POST /execute - Execute Wordle turn
GET /status - Service health check
```

#### Web Control Panel
**Responsibilities**:
- Simple session monitoring UI
- Basic session controls
- Display game results

**Key Features**:
- Session list and status
- Start/pause/resume/stop buttons
- Game progress display
- Simple result visualization

## Data Model (Simplified)

### Core Entities

```python
@dataclass
class Session:
    id: UUID
    status: str  # running, paused, completed, failed
    game_url: str
    current_guess: int = 0
    max_guesses: int = 6
    guesses: List[str] = field(default_factory=list)
    results: List[str] = field(default_factory=list)  # G/Y/B patterns
    created_at: datetime
    completed_at: Optional[datetime] = None

@dataclass
class GameAction:
    session_id: UUID
    action_type: str  # "guess", "start"
    guess_word: Optional[str] = None
    timing_delay_ms: int = 1000
```

### Database Schema

```sql
CREATE TABLE sessions (
    id UUID PRIMARY KEY,
    status VARCHAR(20) NOT NULL,
    game_url VARCHAR(500) NOT NULL,
    current_guess INTEGER DEFAULT 0,
    max_guesses INTEGER DEFAULT 6,
    guesses TEXT[] DEFAULT '{}',
    results TEXT[] DEFAULT '{}',
    created_at TIMESTAMP DEFAULT NOW(),
    completed_at TIMESTAMP
);

CREATE TABLE game_actions (
    id UUID PRIMARY KEY,
    session_id UUID REFERENCES sessions(id),
    action_type VARCHAR(20) NOT NULL,
    guess_word VARCHAR(10),
    timing_delay_ms INTEGER DEFAULT 1000,
    executed_at TIMESTAMP DEFAULT NOW()
);
```

## Implementation

### Technology Stack
- **Backend**: Python 3.12 + FastAPI
- **Browser**: Playwright
- **Database**: PostgreSQL
- **Frontend**: Simple HTML/JavaScript
- **Deployment**: Docker containers

### Browser Automation (Minimal)

```python
class WordleAutomation:
    async def make_guess(self, page: Page, word: str, timing_delay: int):
        """Simple Wordle guess with basic timing simulation."""
        # Type word with realistic delays
        for char in word:
            await page.keyboard.type(char)
            await page.wait_for_timeout(timing_delay + random.randint(-100, 100))

        # Press Enter
        await page.keyboard.press("Enter")

        # Wait for response
        await page.wait_for_timeout(1000)

        # Extract feedback
        return await self.extract_feedback(page)

    async def extract_feedback(self, page: Page) -> List[str]:
        """Extract G/Y/B feedback from Wordle tiles."""
        # Simple tile color extraction
        tiles = await page.locator("[data-state]").all()
        return [await tile.get_attribute("data-state") for tile in tiles[-5:]]
```

### Human Simulation (Basic)

```python
class SimpleHumanSimulation:
    def __init__(self, base_wpm: int = 45):
        self.base_wpm = base_wpm

    def calculate_typing_delay(self, character: str) -> int:
        """Calculate basic typing delay."""
        base_delay = 60000 / (self.base_wpm * 5)  # ms per character
        variance = random.uniform(0.8, 1.2)  # ±20% variance
        return int(base_delay * variance)

    def get_decision_time(self, guess_number: int) -> int:
        """Simple decision timing."""
        base_time = 2000  # 2 seconds base
        complexity = guess_number * 500  # More time for later guesses
        return base_time + complexity + random.randint(-500, 500)
```

### Session Management (Simplified)

```python
class SessionManager:
    async def create_session(self, game_url: str) -> Session:
        """Create new Wordle session."""
        session = Session(
            id=uuid4(),
            status="created",
            game_url=game_url
        )
        await self.db.save_session(session)
        return session

    async def start_session(self, session_id: UUID):
        """Start automated Wordle gameplay."""
        session = await self.db.get_session(session_id)
        session.status = "running"

        # Launch browser and start game
        async with Browser() as browser:
            page = await browser.new_page()
            await page.goto(session.game_url)

            # Play until win or max guesses
            while session.current_guess < session.max_guesses:
                if session.status == "paused":
                    await asyncio.sleep(1)
                    continue

                if session.status == "stopped":
                    break

                # Make guess (simplified strategy)
                word = await self.strategy.get_next_word(session)
                result = await self.automation.make_guess(page, word, 1000)

                # Update session
                session.guesses.append(word)
                session.results.append("".join(result))
                session.current_guess += 1

                await self.db.update_session(session)

                # Check if won
                if all(tile == "correct" for tile in result):
                    session.status = "completed"
                    break
```

## API Specifications (Essential Only)

### Runbook API Endpoints

```yaml
openapi: 3.1.0
info:
  title: BotGames MVP API
  version: 1.0.0

paths:
  /sessions:
    post:
      summary: Create new session
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              properties:
                game_url:
                  type: string
                  example: "https://www.nytimes.com/games/wordle/index.html"
      responses:
        201:
          description: Session created
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/Session'

  /sessions/{session_id}/start:
    post:
      summary: Start session execution
      parameters:
        - name: session_id
          in: path
          required: true
          schema:
            type: string
            format: uuid
      responses:
        200:
          description: Session started

  /sessions/{session_id}/status:
    get:
      summary: Get session status
      parameters:
        - name: session_id
          in: path
          required: true
          schema:
            type: string
            format: uuid
      responses:
        200:
          description: Session status
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/Session'

components:
  schemas:
    Session:
      type: object
      properties:
        id:
          type: string
          format: uuid
        status:
          type: string
          enum: [created, running, paused, completed, failed]
        game_url:
          type: string
        current_guess:
          type: integer
        guesses:
          type: array
          items:
            type: string
        results:
          type: array
          items:
            type: string
```

## Web Control Panel (Minimal)

### Simple HTML Interface

```html
<!DOCTYPE html>
<html>
<head>
    <title>BotGames MVP Control Panel</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        .session { border: 1px solid #ccc; padding: 10px; margin: 10px 0; }
        .status { font-weight: bold; }
        .running { color: green; }
        .paused { color: orange; }
        .completed { color: blue; }
        .failed { color: red; }
    </style>
</head>
<body>
    <h1>BotGames MVP Control Panel</h1>

    <div>
        <h2>Create New Session</h2>
        <input type="url" id="gameUrl" placeholder="Wordle Game URL">
        <button onclick="createSession()">Create Session</button>
    </div>

    <div>
        <h2>Active Sessions</h2>
        <div id="sessions"></div>
    </div>

    <script>
        async function createSession() {
            const url = document.getElementById('gameUrl').value;
            const response = await fetch('/api/sessions', {
                method: 'POST',
                headers: {'Content-Type': 'application/json'},
                body: JSON.stringify({game_url: url})
            });
            const session = await response.json();
            loadSessions();
        }

        async function loadSessions() {
            const response = await fetch('/api/sessions');
            const sessions = await response.json();

            const container = document.getElementById('sessions');
            container.innerHTML = sessions.map(session => `
                <div class="session">
                    <div class="status ${session.status}">${session.status.toUpperCase()}</div>
                    <div>Guess ${session.current_guess}/${session.max_guesses}</div>
                    <div>Guesses: ${session.guesses.join(', ')}</div>
                    <button onclick="startSession('${session.id}')">Start</button>
                    <button onclick="pauseSession('${session.id}')">Pause</button>
                    <button onclick="stopSession('${session.id}')">Stop</button>
                </div>
            `).join('');
        }

        // Load sessions on page load
        loadSessions();
        setInterval(loadSessions, 2000); // Refresh every 2 seconds
    </script>
</body>
</html>
```

## Implementation Timeline

### Phase 1 (Week 1): Core Backend
- [ ] FastAPI service with basic session endpoints
- [ ] PostgreSQL database setup
- [ ] Basic Playwright Wordle automation
- [ ] Simple session management

### Phase 2 (Week 2): Browser Automation
- [ ] Wordle game interaction
- [ ] Basic human simulation timing
- [ ] Session state persistence
- [ ] Error handling

### Phase 3 (Week 3): Control Panel
- [ ] Simple web interface
- [ ] Session monitoring
- [ ] Control buttons (start/pause/stop)
- [ ] Result visualization

### Phase 4 (Week 4): Polish & Testing
- [ ] End-to-end testing
- [ ] Docker deployment
- [ ] Documentation
- [ ] Demo preparation

## Success Criteria

**MVP is successful if**:
1. Can automatically play Wordle games from start to finish
2. Web interface shows game progress in real-time
3. Can pause/resume sessions without losing state
4. Human-like typing timing (not obviously robotic)
5. Works reliably for 10+ consecutive games

**MVP validates**:
- Core automation concept
- Basic session management
- Simple human simulation
- Browser interaction patterns
- Foundation for future expansion

---

This MVP architecture removes ~70% of complexity from the original design while preserving all essential functionality needed to prove the BotGames concept works.