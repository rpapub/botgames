# BotGames

**Intelligent Automated Gameplay Orchestration Platform**

BotGames is a sophisticated microservices platform designed for automated gameplay with human-like behavior simulation. The system combines advanced constraint-based reasoning, precise timing orchestration, and browser automation to create intelligent agents capable of playing web-based games while maintaining undetectable, human-like patterns.

## Vision & Purpose

BotGames addresses the challenge of creating automated gameplay systems that can interact with complex web games while remaining undetected by anti-bot measures. Through innovative permit-based timing orchestration and progressive confidence modeling, the platform simulates authentic human decision-making patterns and interaction timing.

**Core Capabilities:**
- **Human Behavior Simulation**: Progressive confidence building with realistic error patterns
- **Anti-Detection Architecture**: Timing variability and interaction patterns that mimic human players
- **Constraint-Based Intelligence**: Advanced reasoning engine for optimal strategy selection
- **Scalable Orchestration**: Microservices architecture supporting concurrent game sessions

## Architecture Philosophy

### Contract-First Microservices
BotGames employs strict contract-first development where all inter-service communication occurs through generated SDKs, ensuring type safety and service isolation while preventing code duplication.

### Permit-Based Timing Orchestration
The platform's core innovation is a global permit system that coordinates action timing across all services. This ensures human-like behavioral patterns through:
- **Monotonic Timing**: Precise deadline enforcement with microsecond accuracy
- **Global Tick Coordination**: Synchronized timing across distributed services
- **Adaptive Delays**: Context-aware timing variations

### Progressive Intelligence Model
The solver engine implements sophisticated reasoning patterns:
- **Confidence Evolution**: Maximum 25% confidence jumps per iteration
- **Multi-Strategy Fusion**: Entropy, distance, and filter strategy combination
- **Human Error Simulation**: Realistic mistake patterns and recovery behaviors
- **Constraint Satisfaction**: Advanced reasoning for complex game state analysis

## System Components

### Core Services
- **Scheduler**: Session orchestration and permit lifecycle management
- **Solver Engine**: Constraint-based reasoning and strategy selection
- **Browser Runner**: Web automation with human-like interaction patterns
- **Runbook API**: Workflow orchestration and action sequence management
- **Control Panel**: Administrative interface and system monitoring

### Supporting Systems
- **Generated SDK**: Type-safe inter-service communication layer
- **Schema Management**: Contract versioning and validation
- **Documentation System**: Modular requirements and solution design docs
- **Task Management**: GitHub-based development workflow with automation

## Technology Foundation

**Languages & Frameworks:**
- Python e3.12 with strict typing enforcement
- FastAPI for service APIs with async/await patterns
- Playwright for browser automation
- Pydantic for data validation and settings management

**Architecture Patterns:**
- Microservices with HTTP/JSON communication
- Event-driven workflows with long-polling
- Immutable configuration with environment-based overrides
- Comprehensive testing strategy (unit, integration, contract, acceptance)

## Strategic Applications

### Game Strategy Research
- Algorithm development for constraint satisfaction problems
- Human behavior modeling and simulation
- Progressive learning and adaptation systems
- Multi-agent coordination and timing

### Browser Automation Platform
- Advanced web interaction patterns
- Anti-detection methodology research
- Distributed automation orchestration
- Real-time decision making under timing constraints

### Microservices Architecture Reference
- Contract-first development methodology
- SDK generation and type safety patterns
- Permit-based resource coordination
- Comprehensive testing and validation strategies

## Development Philosophy

BotGames emphasizes **engineering excellence** through:
- **Type Safety**: Strict mypy enforcement across all services
- **Contract Validation**: Automated schema compliance testing
- **Human-Centric Design**: Realistic behavior simulation over simple automation
- **Modularity**: Clear service boundaries with minimal coupling
- **Observability**: Comprehensive logging and monitoring with correlation IDs

The platform serves as both a practical automated gameplay solution and a reference implementation for advanced microservices patterns, constraint-based reasoning, and human behavior simulation techniques.

## License and Attribution

This project is licensed under the **Creative Commons Attribution 4.0 International License (CC BY 4.0)**.

You are free to use, share, and adapt this work for any purpose, including commercial use, as long as you provide appropriate attribution.

**Attribution Example:**
```
Based on BotGames by Christian Prior-Mamulyan
https://github.com/rpapub/botgames
Licensed under CC BY 4.0
```

For full license details, see [LICENSE](LICENSE). For contributor information, see [AUTHORS.md](AUTHORS.md).

---

*For development documentation, see [CONTRIBUTING.md](CONTRIBUTING.md). For technical architecture details, see [docs/](docs/).*