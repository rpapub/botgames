"""Core utilities for BotGames SDK.

This module contains hand-written utilities and constants.
These are not generated and can be modified as needed.

Utilities include:
- Timing functions for tick alignment and deadline checking
- Permit validation and state management
- System constants and configuration values

Usage:
    from botgames_sdk.core import (
        align_to_tick,
        is_past_deadline,
        validate_permit_data,
        TICK_TOLERANCE_MS
    )

    # Align to next tick boundary
    next_tick = align_to_tick(tick_ms=1000)

    # Check if deadline passed
    if is_past_deadline(deadline_ts):
        print("Deadline exceeded")

    # Validate permit data
    if validate_permit_data(permit_dict):
        print("Valid permit")
"""

from .constants import *
from .timing import *
from .permits import *

__all__ = [
    # Constants
    "TICK_TOLERANCE_MS",
    "DEFAULT_TIMEOUT_MS",
    "MAX_TIMEOUT_MS",
    "DEFAULT_SCHEDULER_PORT",
    "DEFAULT_RUNBOOK_API_PORT",
    "DEFAULT_BROWSER_RUNNER_PORT",
    "DEFAULT_CONTROL_PANEL_PORT",
    "API_VERSION",
    "SDK_VERSION",

    # Timing utilities
    "monotonic_time",
    "monotonic_time_ms",
    "align_to_tick",
    "is_past_deadline",
    "time_until_deadline",

    # Permit utilities
    "PermitStatus",
    "LaneType",
    "validate_permit_data",
    "is_main_lane",
    "is_aux_lane",
]