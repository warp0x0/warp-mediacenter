"""Library and catalog routes for Warp MediaCenter API."""

from __future__ import annotations

import json
import mimetypes
import re
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, HTTPException, Query, Request
from fastapi.responses import FileResponse, Response, StreamingResponse

from warp_mediacenter.backend.common.logging import get_logger
from warp_mediacenter.backend.api.middleware import get_container
from warp_mediacenter.backend.information_handlers.models import MediaType
from warp_mediacenter.backend.plugins.contracts.common import (
    MediaRef,
    error_code,
    is_ok,
    response_data,
)
from warp_mediacenter.backend.persistence import (
    connection as db_connection,
    list_titles,
    search_titles,
    get_recently_added,
    get_title_by_id,
    get_title_by_tmdb,
    get_episodes_for_title,
    get_sources_for_title,
    get_title_by_tmdb_with_sources,
    list_library_sections,
    get_library_section,
    record_playback,
    upsert_title,
)

log = get_logger(__name__)

router = APIRouter()


def _paginate(items: List[Dict[str, Any]], limit: int, offset: int, total: Optional[int] = None) -> Dict[str, Any]:
    """Wrap items in a pagination envelope."""
    actual_total = total if total is not None else len(items)
    sliced = items[offset : offset + limit]
    return {
        "items": sliced,
        "total": actual_total,
        "limit": limit,
        "offset": offset,
        "has_next": offset + limit < actual_total,
    }


def _row_to_dict(row) -> Dict[str, Any]:
    """Convert a sqlite3.Row to a dict."""
    return dict(row)


def _resolve_title(conn, title_id: str):
    """Look up a title by DB id or TMDb id.

    Numeric strings are tried as a DB auto-increment id first; if that returns
    nothing (e.g. the caller passed a large TMDb id like '97630') we fall back
    to a TMDb id lookup so both id formats work transparently.
    """
    row = None
    if title_id.isdigit():
        row = get_title_by_id(conn, int(title_id))
    if row is None:
        row = get_title_by_tmdb(conn, title_id)
    return row


def _int_or_none(value: Any) -> Optional[int]:
    if value is None or value == "":
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def _str_or_none(value: Any) -> Optional[str]:
    if value is None:
        return None
    text = str(value).strip()
    return text or None


_VALID_LIBRARY_SORTS = {"title", "added_at", "year"}


_LOCAL_FILTER = (
    " AND EXISTS ("
    "SELECT 1 FROM sources"
    " WHERE sources.title_id = titles.id"
    " AND sources.source_type = 'local'"
    " AND sources.status != 'missing'"
    ")"
)


@router.get("/movies")
def list_movies(
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    sort: str = Query(default="added_at"),
    order: str = Query(default="desc"),
    local_only: bool = Query(default=False),
) -> Dict[str, Any]:
    """List movies with pagination and sorting."""
    sort_col = sort if sort in _VALID_LIBRARY_SORTS else "added_at"
    order_dir = "ASC" if order.lower() == "asc" else "DESC"
    extra = _LOCAL_FILTER if local_only else ""

    with db_connection() as conn:
        total_row = conn.execute(
            f"SELECT COUNT(*) as cnt FROM titles WHERE type = 'movie'{extra}"
        ).fetchone()
        total = total_row["cnt"] if total_row else 0
        rows = conn.execute(
            f"SELECT * FROM titles WHERE type = 'movie'{extra}"
            f" ORDER BY {sort_col} {order_dir} LIMIT ? OFFSET ?",
            (limit + 1, offset),
        ).fetchall()

    items = [_row_to_dict(r) for r in rows]
    has_next = len(items) > limit
    return {"items": items[:limit], "total": total, "limit": limit, "offset": offset, "has_next": has_next}


@router.get("/shows")
def list_shows(
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    sort: str = Query(default="added_at"),
    order: str = Query(default="desc"),
    local_only: bool = Query(default=False),
) -> Dict[str, Any]:
    """List shows with pagination and sorting."""
    sort_col = sort if sort in _VALID_LIBRARY_SORTS else "added_at"
    order_dir = "ASC" if order.lower() == "asc" else "DESC"
    extra = _LOCAL_FILTER if local_only else ""

    with db_connection() as conn:
        total_row = conn.execute(
            f"SELECT COUNT(*) as cnt FROM titles WHERE type IN ('tv', 'show'){extra}"
        ).fetchone()
        total = total_row["cnt"] if total_row else 0
        rows = conn.execute(
            f"SELECT * FROM titles WHERE type IN ('tv', 'show'){extra}"
            f" ORDER BY {sort_col} {order_dir} LIMIT ? OFFSET ?",
            (limit + 1, offset),
        ).fetchall()

    items = [_row_to_dict(r) for r in rows]
    has_next = len(items) > limit
    return {"items": items[:limit], "total": total, "limit": limit, "offset": offset, "has_next": has_next}


@router.get("/recent")
def list_recent(
    limit: int = Query(default=20, ge=1, le=100),
) -> Dict[str, Any]:
    """List recently added titles."""
    with db_connection() as conn:
        rows = get_recently_added(conn, limit=limit)

    items = [_row_to_dict(r) for r in rows]
    return {"items": items, "count": len(items)}


@router.get("/title/{title_id}")
def get_title(title_id: str) -> Dict[str, Any]:
    """Get title details by ID (numeric) or TMDb ID."""
    with db_connection() as conn:
        row = _resolve_title(conn, title_id)

        if row is None:
            raise HTTPException(status_code=404, detail="Title not found")

        result = _row_to_dict(row)
        source_info = get_title_by_tmdb_with_sources(conn, result.get("tmdb_id", ""))
        if source_info:
            result["has_local_source"] = source_info.get("has_local_source", False)
            result["source_count"] = source_info.get("source_count", 0)
            result["source_types"] = source_info.get("source_types", [])

    return result


@router.get("/title/{title_id}/episodes")
def get_title_episodes(
    title_id: str,
    season: Optional[int] = Query(default=None, ge=1),
) -> Dict[str, Any]:
    """Get episodes for a show, optionally filtered by season."""
    with db_connection() as conn:
        row = _resolve_title(conn, title_id)

        if row is None:
            raise HTTPException(status_code=404, detail="Title not found")

        if row["type"] not in ("tv", "show"):
            raise HTTPException(status_code=400, detail="Title is not a TV show")

        title_id_int = int(row["id"])
        episodes = get_episodes_for_title(conn, title_id_int, season=season)

    items = [_row_to_dict(e) for e in episodes]
    return {
        "title_id": title_id_int,
        "title": row["title"],
        "season_filter": season,
        "episodes": items,
        "count": len(items),
    }


@router.get("/sources/{source_id}/stream/{filename:path}")
def stream_local_source(source_id: int, filename: str, request: Request) -> Response:
    """Stream a local file with full HTTP Range support for mpv seeking and resume.

    The {filename} path suffix is ignored by the backend — it exists solely so
    mpv sees the real file extension in the URL and picks the right demuxer.
    The backend resolves the actual file from the source_id in the database.
    """
    with db_connection() as conn:
        row = conn.execute(
            "SELECT s.file_path "
            "FROM sources s "
            "WHERE s.id = ? AND s.source_type = 'local' AND s.status != 'missing'",
            (source_id,),
        ).fetchone()

    if row is None or not row["file_path"]:
        raise HTTPException(status_code=404, detail="Local source not found")

    file_path = Path(row["file_path"])
    if not file_path.is_file():
        raise HTTPException(status_code=404, detail="File not found on disk")

    file_size = file_path.stat().st_size
    mime_type, _ = mimetypes.guess_type(file_path.name)
    content_type = mime_type or "application/octet-stream"
    disposition = f'inline; filename="{file_path.name}"'

    range_header = request.headers.get("Range")
    if range_header:
        m = re.match(r"bytes=(\d+)-(\d*)", range_header)
        if m:
            start = int(m.group(1))
            end = int(m.group(2)) if m.group(2) else file_size - 1
            end = min(end, file_size - 1)
            length = end - start + 1

            # Sync generators: Starlette iterates them on the threadpool, so a
            # slow disk read (a USB drive spinning up) never blocks the loop.
            def _range_iter():
                with open(file_path, "rb") as f:
                    f.seek(start)
                    remaining = length
                    while remaining > 0:
                        chunk = f.read(min(65536, remaining))
                        if not chunk:
                            break
                        remaining -= len(chunk)
                        yield chunk

            return StreamingResponse(
                _range_iter(),
                status_code=206,
                media_type=content_type,
                headers={
                    "Accept-Ranges": "bytes",
                    "Content-Range": f"bytes {start}-{end}/{file_size}",
                    "Content-Length": str(length),
                    "Content-Disposition": disposition,
                },
            )

    # Full-file response — still streams in chunks but reports full Content-Length
    # so mpv can calculate seek positions for --start=X%.
    def _full_iter():
        with open(file_path, "rb") as f:
            while True:
                chunk = f.read(65536)
                if not chunk:
                    break
                yield chunk

    return StreamingResponse(
        _full_iter(),
        media_type=content_type,
        headers={
            "Accept-Ranges": "bytes",
            "Content-Length": str(file_size),
            "Content-Disposition": disposition,
        },
    )


@router.get("/title/{title_id}/sources")
def get_title_sources(
    title_id: str,
    source_type: Optional[str] = Query(default=None),
) -> Dict[str, Any]:
    """Get sources for a title, optionally filtered by source_type."""
    with db_connection() as conn:
        row = _resolve_title(conn, title_id)

        if row is None:
            raise HTTPException(status_code=404, detail="Title not found")

        title_id_int = int(row["id"])
        sources = get_sources_for_title(conn, title_id_int, source_type=source_type)

    items = [_row_to_dict(s) for s in sources]
    return {
        "title_id": title_id_int,
        "title": row["title"],
        "source_type_filter": source_type,
        "sources": items,
        "count": len(items),
    }


@router.get("/sections")
def list_sections(
    kind: Optional[str] = Query(default=None),
    enabled_only: bool = Query(default=True),
) -> Dict[str, Any]:
    """List library sections."""
    with db_connection() as conn:
        rows = list_library_sections(conn, kind=kind, enabled_only=enabled_only)

    items = []
    for r in rows:
        d = _row_to_dict(r)
        d["paths"] = json.loads(d.pop("paths_json", "[]"))
        items.append(d)

    return {"sections": items, "count": len(items)}


@router.get("/sections/{section_id}")
def get_section(section_id: int) -> Dict[str, Any]:
    """Get a library section by ID."""
    with db_connection() as conn:
        row = get_library_section(conn, section_id)
        if row is None:
            raise HTTPException(status_code=404, detail="Section not found")

        d = _row_to_dict(row)
        d["paths"] = json.loads(d.pop("paths_json", "[]"))

    return d


@router.get("/search")
def search_library(
    q: str = Query(min_length=1),
    limit: int = Query(default=20, ge=1, le=100),
) -> Dict[str, Any]:
    """Search local library by title."""
    with db_connection() as conn:
        rows = search_titles(conn, q, limit=limit)

    items = [_row_to_dict(r) for r in rows]
    return {
        "query": q,
        "items": items,
        "count": len(items),
    }


@router.post("/mark-watched")
def mark_watched(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Mark a title (movie) or episode as watched.

    Updates local play_history and syncs to Trakt if authenticated.

    Body:
        tmdb_id: TMDb ID of the title
        media_type: "movie" | "show" | "episode"
        season: (optional) season number for episodes
        episode: (optional) episode number for episodes
        playback_id: (optional) Trakt playback progress id to remove
        title_id: (optional) local DB title_id (resolved from tmdb_id if not provided)
    """
    tmdb_id = str(payload.get("tmdb_id") or "").strip()
    media_type_raw = str(payload.get("media_type") or "movie").strip().lower()
    season = _int_or_none(payload.get("season"))
    episode = _int_or_none(payload.get("episode"))
    title_id = _int_or_none(payload.get("title_id"))
    playback_id = _int_or_none(payload.get("playback_id"))

    if not tmdb_id:
        raise HTTPException(status_code=400, detail="tmdb_id is required")

    if media_type_raw not in {"movie", "show", "episode"}:
        raise HTTPException(status_code=400, detail="media_type must be 'movie', 'show', or 'episode'")

    if media_type_raw == "episode" and (season is None or episode is None):
        raise HTTPException(status_code=400, detail="season and episode are required for episode mark-watched")

    title_type = "show" if media_type_raw in {"show", "episode"} else "movie"
    local_recorded = False

    # Record a full-progress play_history entry locally
    with db_connection() as conn:
        row = get_title_by_id(conn, title_id) if title_id is not None else None
        if row is None:
            row = get_title_by_tmdb(conn, tmdb_id)
        if row is None:
            title = _str_or_none(payload.get("title")) or _str_or_none(payload.get("name")) or "Unknown"
            title_id = upsert_title(
                conn,
                tmdb_id=tmdb_id,
                type=title_type,
                title=title,
                year=_int_or_none(payload.get("year")),
                overview=_str_or_none(payload.get("overview")),
                poster_url=_str_or_none(payload.get("poster_path")) or _str_or_none(payload.get("poster_url")),
                backdrop_url=_str_or_none(payload.get("backdrop_path")) or _str_or_none(payload.get("backdrop_url")),
            )
        else:
            title_id = int(row["id"])
        record_playback(conn, title_id=title_id, position=3600000, duration=3600000)
        local_recorded = True

    # Sync to whichever tracker is active.  The local play_history write above is
    # unconditional — a user with no tracker still gets local watched state.
    container = get_container()
    providers = container.information_providers if container else None
    tracker = getattr(container, "tracker_service", None) if container else None

    tracker_ok = False
    tracker_skipped = False
    playback_removed = False
    tracker_error = None
    errors: List[str] = []

    if tracker is not None:
        media = MediaRef.from_mark_watched_payload(
            {
                "media_type": media_type_raw,
                "tmdb_id": tmdb_id,
                "title": payload.get("title") or payload.get("name"),
                "year": payload.get("year"),
                "season": season,
                "episode": episode,
            }
        )
        result = tracker.mark_watched(media)
        if is_ok(result):
            data = response_data(result)
            tracker_skipped = bool(data.get("skipped"))
            tracker_ok = not tracker_skipped
        else:
            tracker_error = (result.get("error") or {}).get("message") or error_code(result)
            errors.append(f"tracker_history: {tracker_error}")
            log.warning("tracker_mark_watched_failed", error=tracker_error)

        # Clearing the resume point is what actually removes the item from
        # Continue Watching; adding history alone leaves it sitting there.
        if tracker_ok and playback_id is not None:
            removal = tracker.remove_from_continue_watching(
                media, playback_id=playback_id
            )
            if is_ok(removal):
                playback_removed = bool(response_data(removal).get("removed"))
            else:
                message = (removal.get("error") or {}).get("message") or error_code(removal)
                errors.append(f"tracker_playback: {message}")
                log.warning(
                    "tracker_playback_delete_failed",
                    playback_id=playback_id,
                    error=message,
                )

    cache_invalidated = False
    try:
        if providers:
            providers.invalidate_continue_watching_cache()
        if tracker is not None:
            tracker.invalidate()
        cache_invalidated = True
    except Exception as exc:
        errors.append(f"cache_invalidation: {exc}")
        log.warning("mark_watched_cache_invalidation_failed", error=str(exc))

    return {
        "ok": True,
        "title_id": title_id,
        "media_type": media_type_raw,
        "local_recorded": local_recorded,
        # `trakt_*` keys are kept because existing clients read them; the
        # `tracker_*` keys are the ones to use going forward.
        "trakt_synced": tracker_ok,
        "trakt_history_synced": tracker_ok,
        "trakt_playback_removed": playback_removed,
        "trakt_error": tracker_error,
        "tracker_synced": tracker_ok,
        "tracker_skipped": tracker_skipped,
        "tracker_playback_removed": playback_removed,
        "tracker_id": tracker.active_plugin_id if tracker is not None else None,
        "tracker_mode": tracker.mode if tracker is not None else "none",
        "cache_invalidated": cache_invalidated,
        "errors": errors,
    }
