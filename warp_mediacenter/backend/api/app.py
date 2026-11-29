"""FastAPI application factory for Warp MediaCenter."""

from __future__ import annotations

from contextlib import asynccontextmanager
from typing import Any, AsyncIterator, Dict, Optional

import anyio.to_thread
from fastapi import FastAPI

from warp_mediacenter.backend.common.logging import get_logger
from warp_mediacenter.backend.api.routes import torrent, stream, images, scrobble, library, player, subtitles, trakt, debrid, settings, collections, files, plugins
from warp_mediacenter.backend.api.routes.discovery import search_router, catalog_router
from warp_mediacenter.backend.api.middleware import (
    setup_cors,
    setup_error_handler,
    setup_request_logging,
    get_container,
    ServiceContainer,
)
from warp_mediacenter.backend.persistence import connection as db_connection

log = get_logger(__name__)

_api_app: Optional[FastAPI] = None

#: Threads available to sync routes and sync streaming iterators (anyio's
#: default is 40). Route handlers are plain ``def`` unless they genuinely
#: ``await`` — an ``async def`` that calls blocking code (requests, sqlite, a
#: plugin) runs it on the event loop and stalls every other request until it
#: returns.
_THREADPOOL_TOKENS = 100


def create_app(
    *,
    container: Optional[ServiceContainer] = None,
    cors_origins: Optional[list] = None,
) -> FastAPI:
    """Create and configure the FastAPI application.

    Args:
        container: Service container with shared dependencies. Created if not provided.
        cors_origins: List of allowed CORS origins. Defaults to ["*"].
    """
    global _api_app

    if container is None:
        container = get_container()

    @asynccontextmanager
    async def lifespan(app: FastAPI) -> AsyncIterator[None]:
        # Sync routes and sync streaming iterators all draw on anyio's default
        # thread limiter. Its stock 40 tokens is too tight once torrent searches
        # (tens of seconds), catalog pool builds and open file streams hold
        # tokens while the TV fires a burst of row and detail requests — the
        # burst would queue for a free token instead of running.
        anyio.to_thread.current_default_thread_limiter().total_tokens = _THREADPOOL_TOKENS
        log.info("api_server_started", threadpool_tokens=_THREADPOOL_TOKENS)
        yield
        log.info("api_server_stopped")

    app = FastAPI(
        title="Warp MediaCenter",
        description="Media center backend API for thin clients.",
        version="0.1.0",
        lifespan=lifespan,
    )

    # Middleware (order matters: logging first, then error handler, then CORS)
    setup_request_logging(app)
    setup_error_handler(app)
    setup_cors(app, allow_origins=cors_origins)

    # Routes
    app.include_router(torrent.router, prefix="/api/v1/torrent", tags=["torrent"])
    app.include_router(stream.router, prefix="/api/v1/stream", tags=["stream"])
    app.include_router(images.router, prefix="/api/v1/images", tags=["images"])
    app.include_router(scrobble.router, prefix="/api/v1/scrobble", tags=["scrobble"])
    app.include_router(library.router, prefix="/api/v1/library", tags=["library"])
    app.include_router(search_router, prefix="/api/v1/search", tags=["search"])
    app.include_router(catalog_router, prefix="/api/v1/catalog", tags=["catalog"])
    app.include_router(player.router, prefix="/api/v1/player", tags=["player"])
    app.include_router(subtitles.router, prefix="/api/v1/subtitles", tags=["subtitles"])
    app.include_router(trakt.router, prefix="/api/v1/trakt", tags=["trakt"])
    app.include_router(debrid.router, prefix="/api/v1/debrid", tags=["debrid"])
    app.include_router(settings.router, prefix="/api/v1/settings", tags=["settings"])
    app.include_router(collections.router, prefix="/api/v1/collections", tags=["collections"])
    app.include_router(files.router, prefix="/api/v1/files", tags=["files"])
    app.include_router(plugins.router, prefix="/api/v1/plugins", tags=["plugins"])

    # Health check
    @app.get("/api/v1/health")
    def health_check() -> Dict[str, Any]:
        return _build_health_response()

    _api_app = app
    return app


def _build_health_response() -> Dict[str, Any]:
    """Build health check response with subsystem status."""
    status: Dict[str, Any] = {
        "status": "ok",
        "service": "warp-mediacenter",
        "subsystems": {},
    }

    # Database
    try:
        with db_connection() as conn:
            row = conn.execute("SELECT MAX(version) FROM schema_version").fetchone()
            db_version = row[0] if row and row[0] is not None else 0
            status["subsystems"]["database"] = {"status": "ok", "schema_version": db_version}
    except Exception as exc:
        status["subsystems"]["database"] = {"status": "error", "message": str(exc)}
        status["status"] = "degraded"

    # Container services
    container = get_container()
    services = {}
    if container.torrent_orchestrator is not None:
        services["torrent_orchestrator"] = "ok"
    if container.debrid_client is not None:
        services["debrid_client"] = "ok"
    if container.preload_session_manager is not None:
        services["preload_session_manager"] = "ok"
    if container.subtitle_service is not None:
        services["subtitle_service"] = "ok"
    if container.trakt_manager is not None:
        services["trakt_manager"] = "ok"
    if container.information_providers is not None:
        services["information_providers"] = "ok"
    status["subsystems"]["services"] = services

    # Plugins.  `scrobble_failures` is here because the client swallows scrobble
    # errors by design — without a counter, a broken tracker is invisible.
    tracker_service = getattr(container, "tracker_service", None)
    plugin_registry = getattr(container, "plugin_registry", None)
    if tracker_service is not None or plugin_registry is not None:
        plugins: Dict[str, Any] = {}
        if plugin_registry is not None:
            plugins["installed"] = len(plugin_registry.all())
            plugins["enabled"] = [r.plugin_id for r in plugin_registry.enabled()]
        if tracker_service is not None:
            try:
                plugins["tracker"] = tracker_service.health()
            except Exception as exc:  # noqa: BLE001
                plugins["tracker"] = {"status": "error", "message": str(exc)}
        catalog_service = getattr(container, "catalog_service", None)
        if catalog_service is not None:
            # Surfaces which sources are live and which built-in a plugin is
            # currently shadowing — the two questions asked when a row that
            # worked yesterday is empty today.
            try:
                plugins["catalog"] = catalog_service.health()
            except Exception as exc:  # noqa: BLE001
                plugins["catalog"] = {"status": "error", "message": str(exc)}
        status["subsystems"]["plugins"] = plugins

    return status


def get_app() -> Optional[FastAPI]:
    """Return the current FastAPI application instance."""
    return _api_app
