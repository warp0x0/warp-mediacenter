"""Subtitle search, download, and management routes for Warp MediaCenter API."""

from __future__ import annotations

import asyncio
import os
from pathlib import Path
from typing import Any, Dict, List, Optional
from uuid import uuid4

from dotenv import set_key
from fastapi import APIRouter, HTTPException, Query, Request
from fastapi.responses import FileResponse

from warp_mediacenter.backend.common.logging import get_logger
from warp_mediacenter.backend.api.middleware import get_container
from warp_mediacenter.backend.player.subtitles.models import SubtitleQuery, SubtitleResult
from warp_mediacenter.backend.player.subtitles.service import SubtitleService

log = get_logger(__name__)

router = APIRouter()

_subtitle_service: Optional[SubtitleService] = None
_temp_subtitles: Dict[str, Path] = {}
_ENV_PATH = Path(__file__).resolve().parents[3] / ".env"
_FAST_PREPARE_PROVIDERS = ("opensubtitles", "subdl", "subsource")


def set_subtitle_service(service: SubtitleService) -> None:
    """Set the global subtitle service instance for route handlers."""
    global _subtitle_service
    _subtitle_service = service


def _get_subtitle_service() -> SubtitleService:
    """Get the raw SubtitleService for direct search/download calls."""
    container = get_container()
    if container.subtitle_service is not None:
        return container.subtitle_service
    if _subtitle_service is not None:
        return _subtitle_service
    raise HTTPException(status_code=503, detail="Subtitle service not initialized")


def _result_to_dict(result: SubtitleResult) -> Dict[str, Any]:
    """Convert SubtitleResult to a dict."""
    return result.as_dict()


def _resolve_imdb_id(tmdb_id: str, media_kind: str) -> Optional[str]:
    """Look up IMDb ID from TMDb ID using the information providers."""
    try:
        from warp_mediacenter.backend.information_handlers.providers import InformationProviders
        container = get_container()
        providers = (container.information_providers if container.information_providers else InformationProviders())
        if media_kind == 'show':
            detail = providers.show_details(tmdb_id, include_credits=False)
        else:
            detail = providers.movie_details(tmdb_id, include_credits=False)
        return detail.external_ids.get('imdb_id') or None
    except Exception as exc:
        log.debug('imdb_id_lookup_failed', tmdb_id=tmdb_id, error=str(exc))
        return None


def _subtitle_file_url(request: Request, sub_id: str, path: Path) -> str:
    return str(request.url_for("get_subtitle_file", subtitle_id=sub_id, file_name=path.name))


def _register_temp_subtitle(path: Path) -> str:
    sub_id = f"sub_{uuid4().hex[:12]}"
    _temp_subtitles[sub_id] = path
    return sub_id


def _persist_env_value(key: str, value: str) -> None:
    _ENV_PATH.parent.mkdir(parents=True, exist_ok=True)
    if not _ENV_PATH.exists():
        _ENV_PATH.touch(mode=0o600)
    set_key(str(_ENV_PATH), key, value)
    os.environ[key] = value


@router.post("/opensubtitles/refresh-token")
async def refresh_opensubtitles_token() -> Dict[str, Any]:
    """Refresh OpenSubtitles JWT using backend-side credentials."""
    try:
        payload = _get_subtitle_service().refresh_opensubtitles_token()
        token = str(payload.get("token") or "")
        expires_at = str(payload.get("expires_at") or "")
        if token:
            _persist_env_value("OPENSUBTITLES_JWT_TOKEN", token)
        if expires_at:
            _persist_env_value("OPENSUBTITLES_JWT_EXPIRES_AT", expires_at)
        return {"status": "ok", "expires_at": expires_at}
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"OpenSubtitles token refresh failed: {exc}")


@router.get("/search")
async def search_subtitles(
    query: str = Query(min_length=1),
    media_kind: str = Query(default="movie", regex="^(movie|show)$"),
    language: str = Query(default="eng"),
    season: Optional[int] = Query(default=None, ge=1),
    episode: Optional[int] = Query(default=None, ge=1),
    year: Optional[int] = Query(default=None),
    imdb_id: Optional[str] = Query(default=None),
    tmdb_id: Optional[str] = Query(default=None),
    media_src: Optional[str] = Query(default=None),
) -> Dict[str, Any]:
    """Search for subtitles across providers."""
    service = _get_subtitle_service()

    # Resolve IMDb ID: use provided value, or look up from TMDb ID
    resolved_imdb_id = imdb_id or None
    if not resolved_imdb_id and tmdb_id:
        resolved_imdb_id = await asyncio.to_thread(_resolve_imdb_id, tmdb_id, media_kind)

    q = SubtitleQuery(
        title=query,
        media_kind=media_kind,
        language=language,
        season=season,
        episode=episode,
        year=year,
        imdb_id=resolved_imdb_id,
        tmdb_id=tmdb_id,
        media_path=media_src or None,
    )

    try:
        results = await asyncio.to_thread(service.search, q)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Subtitle search failed: {exc}")

    return {
        "query": query,
        "media_kind": media_kind,
        "language": language,
        "results": [_result_to_dict(r) for r in results],
        "count": len(results),
    }


@router.post("/prepare")
async def prepare_subtitles(payload: Dict[str, Any], request: Request) -> Dict[str, Any]:
    """Search and download the best subtitles for an external player launch."""
    service = _get_subtitle_service()
    query = str(payload.get("query") or "").strip()
    if not query:
        raise HTTPException(status_code=400, detail="query is required")

    media_kind = str(payload.get("media_kind") or "movie").strip().lower()
    if media_kind not in {"movie", "show"}:
        raise HTTPException(status_code=400, detail="media_kind must be movie or show")

    language = str(payload.get("language") or "eng").strip() or "eng"
    tmdb_id = str(payload.get("tmdb_id") or "").strip() or None
    imdb_id = str(payload.get("imdb_id") or "").strip() or None
    if not imdb_id and tmdb_id:
        imdb_id = await asyncio.to_thread(_resolve_imdb_id, tmdb_id, media_kind)

    def int_or_none(value: Any) -> Optional[int]:
        try:
            return int(value)
        except (TypeError, ValueError):
            return None

    q = SubtitleQuery(
        title=query,
        media_kind=media_kind,
        language=language,
        season=int_or_none(payload.get("season")),
        episode=int_or_none(payload.get("episode")),
        year=int_or_none(payload.get("year")),
        imdb_id=imdb_id,
        tmdb_id=tmdb_id,
        media_path=str(payload.get("media_src") or "").strip() or None,
    )
    limit = int_or_none(payload.get("limit")) or 5
    limit = max(1, min(limit, 5))
    include_subliminal = bool(payload.get("include_subliminal") is True)
    providers = None if include_subliminal else _FAST_PREPARE_PROVIDERS

    try:
        results = await asyncio.to_thread(service.search, q, include_providers=providers)
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Subtitle prepare search failed: {exc}")

    prepared: List[Dict[str, Any]] = []
    failures: List[Dict[str, str]] = []
    for result in results:
        if len(prepared) >= limit:
            break
        try:
            download = await asyncio.to_thread(service.download, result)
        except Exception as exc:  # noqa: BLE001
            failures.append({"provider": result.provider, "file_name": result.file_name, "error": str(exc)})
            continue

        sub_id = _register_temp_subtitle(download.path)
        prepared.append({
            "id": sub_id,
            "provider": result.provider,
            "language": result.language,
            "score": result.score,
            "release": result.release,
            "file_name": download.path.name or result.file_name,
            "path": str(download.path),
            "url": _subtitle_file_url(request, sub_id, download.path),
        })

    return {
        "query": query,
        "media_kind": media_kind,
        "language": language,
        "count": len(prepared),
        "results": prepared,
        "failures": failures,
    }


@router.post("/download")
async def download_subtitle(payload: Dict[str, Any], request: Request) -> Dict[str, Any]:
    """Download a subtitle file by result data.

    Returns the local file path where the subtitle was saved.
    """
    service = _get_subtitle_service()

    result = SubtitleResult(
        provider=payload["provider"],
        language=payload["language"],
        score=payload.get("score", 0.0),
        release=payload.get("release", ""),
        download_link=payload["download_link"],
        file_name=payload["file_name"],
        hearing_impaired=payload.get("hearing_impaired", False),
        rating=payload.get("rating"),
        metadata=payload.get("metadata", {}),
    )

    try:
        download = await asyncio.to_thread(service.download, result)
        sub_id = _register_temp_subtitle(download.path)
        return {
            "id": sub_id,
            "file_name": result.file_name,
            "path": str(download.path),
            "url": _subtitle_file_url(request, sub_id, download.path),
        }
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Subtitle download failed: {exc}")


@router.get("/{subtitle_id}/file/{file_name}", name="get_subtitle_file")
async def get_subtitle_file(subtitle_id: str, file_name: str) -> FileResponse:
    """Serve a downloaded temporary subtitle file to remote players."""
    path = _temp_subtitles.get(subtitle_id)
    if not path or not path.exists() or not path.is_file():
        raise HTTPException(status_code=404, detail="Subtitle file not found")
    return FileResponse(path, media_type="text/plain; charset=utf-8", filename=path.name)


@router.delete("/{subtitle_id}")
async def delete_subtitle(subtitle_id: str) -> Dict[str, Any]:
    """Delete a downloaded subtitle file."""
    if subtitle_id not in _temp_subtitles:
        raise HTTPException(status_code=404, detail="Subtitle not found")

    path = _temp_subtitles.pop(subtitle_id)
    try:
        if path.exists():
            path.unlink()
        return {"status": "deleted", "id": subtitle_id}
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Delete failed: {exc}")


@router.post("/cleanup")
async def cleanup_subtitles() -> Dict[str, Any]:
    """Clean up all temporary subtitle files."""
    deleted = 0
    for sub_id, path in list(_temp_subtitles.items()):
        try:
            if path.exists():
                path.unlink()
                deleted += 1
        except Exception:
            pass
        del _temp_subtitles[sub_id]

    try:
        _get_subtitle_service().cleanup_temp()
    except Exception as exc:
        log.debug("subtitle_temp_cleanup_failed", error=str(exc))

    return {"status": "cleaned", "deleted": deleted}
