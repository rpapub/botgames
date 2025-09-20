"""Scheduler service configuration."""

from functools import lru_cache
from typing import Literal

from pydantic_settings import BaseSettings, SettingsConfigDict


class SchedulerSettings(BaseSettings):
    """Configuration settings for the Scheduler service."""

    model_config = SettingsConfigDict(
        env_prefix="BG_SCHED_",
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
    )

    # Server configuration
    host: str = "127.0.0.1"
    port: int = 8001
    environment: Literal["dev", "test", "prod"] = "dev"
    log_level: Literal["DEBUG", "INFO", "WARNING", "ERROR"] = "INFO"

    # Scheduler configuration
    tick_ms: int = 1000  # Global tick interval in milliseconds
    tick_tolerance_ms: int = 10  # Tick alignment tolerance
    max_permits_per_session: int = 1000  # Safety limit
    permit_cleanup_interval_s: int = 300  # Clean up completed permits

    # Lane configuration
    main_lane_min_gap_ms: int = 100  # Minimum gap between main permits
    aux_lane_min_gap_ms: int = 50   # Minimum gap between aux permits
    default_window_ms: int = 1200   # Default turn window
    default_aux_budget_ms: int = 400  # Default aux budget

    # Security
    auth_token: str = "dev-token-change-in-production"
    require_auth: bool = True

    # Storage (in-memory for now, can be extended)
    storage_type: Literal["memory", "redis"] = "memory"
    redis_url: str = "redis://localhost:6379"


@lru_cache()
def get_settings() -> SchedulerSettings:
    """Get cached settings instance."""
    return SchedulerSettings()