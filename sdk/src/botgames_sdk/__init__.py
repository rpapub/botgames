"""BotGames SDK - Generated models and clients.

This package provides:
- Generated Pydantic models from JSON schemas
- Generated HTTP clients from OpenAPI specifications
- Core utilities and constants

Usage:
    from botgames_sdk.models import Permit, Session, Runbook
    from botgames_sdk.clients.scheduler import SchedulerClient
    from botgames_sdk.core import align_to_tick, TICK_TOLERANCE_MS

The SDK is generated from schemas in the main BotGames repository.
Do not edit generated files directly - modify the source schemas instead.
"""

__version__ = "1.0.0"
__author__ = "BotGames Team"

# Import core utilities for convenience
from .core import *

# Version information
VERSION = __version__