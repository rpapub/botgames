"""Control Panel service main application.

FastAPI application with HTMX-based UI for managing BotGames.
"""

from contextlib import asynccontextmanager
from typing import AsyncGenerator

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncGenerator[None, None]:
    """Application lifespan management."""
    print("🚀 Starting Control Panel service")
    yield
    print("🛑 Shutting down Control Panel service")


def create_app() -> FastAPI:
    """Create and configure the FastAPI application."""
    app = FastAPI(
        title="BotGames Control Panel",
        description="Web UI for managing BotGames sessions and runbooks",
        version="0.1.0",
        lifespan=lifespan,
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # Mount static files
    app.mount("/static", StaticFiles(directory="src/controlpanel/static"), name="static")

    # Setup templates
    templates = Jinja2Templates(directory="src/controlpanel/templates")

    # TODO: Add routes
    @app.get("/")
    async def root(request: Request):
        return templates.TemplateResponse("index.html", {"request": request})

    @app.get("/health")
    async def health():
        return {"status": "healthy"}

    return app


app = create_app()