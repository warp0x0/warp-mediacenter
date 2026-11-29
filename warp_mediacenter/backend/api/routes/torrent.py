"""Torrent search, resolve and status routes.

Resolving goes through the active *resolver* plugin (a debrid service); this
module knows nothing about any particular service.
"""

from __future__ import annotations

import asyncio
import json
import re
from typing import Any, AsyncGenerator, Dict, Optional
from urllib.parse import parse_qsl, urlencode, urlparse

from fastapi import APIRouter, HTTPException
from fastapi.responses import StreamingResponse

from warp_mediacenter.backend.common.logging import get_logger
from warp_mediacenter.backend.api.middleware import get_container
from warp_mediacenter.backend.information_handlers.torrent_models import TorrentResult
from warp_mediacenter.backend.information_handlers.torrent_search import TorrentSearchService
from warp_mediacenter.backend.player.libtorrent_manager import extract_info_hash_from_magnet
from warp_mediacenter.backend.plugins.contracts.common import ErrorCode
from warp_mediacenter.backend.plugins.services.resolver_service import (
    ResolverError,
    ResolverService,
)

log = get_logger(__name__)

router = APIRouter()

_HEX_INFO_HASH_RE = re.compile(r"^[A-Fa-f0-9]{40}$")
_BASE32_INFO_HASH_RE = re.compile(r"^[A-Z2-7a-z]{32}$")

#: Job states after which the status stream stops.
_TERMINAL_STATES = ("ready", "failed", "unknown")


def _search_service() -> TorrentSearchService:
    service = getattr(get_container(), "torrent_search_service", None)
    if service is None:
        raise HTTPException(status_code=503, detail="Torrent search not initialized")
    return service


def _resolver() -> ResolverService:
    service = getattr(get_container(), "resolver_service", None)
    if service is None:
        raise HTTPException(status_code=503, detail="Resolver service not initialized")
    return service


def _http_error(exc: ResolverError) -> HTTPException:
    return HTTPException(status_code=exc.status, detail={"code": exc.code, "message": str(exc)})


def _torrent_result_to_dict(result: TorrentResult) -> Dict[str, Any]:
    return {
        "name":        result.name,
        "hash":        result.hash,
        "magnet":      result.magnet,
        "seeders":     result.seeders,
        "leechers":    result.leechers,
        "size":        result.size,
        "size_bytes":  result.size_bytes,
        "source_site": result.source_site,
        "quality":     result.quality,
        "match_score": result.match_score,
        "uploader":    result.uploader,
        "date":        result.date,
    }


def _normalise_btih(value: Any) -> Optional[str]:
    text = str(value or "").strip()
    if text.lower().startswith("urn:btih:"):
        text = text[9:]
    if _HEX_INFO_HASH_RE.fullmatch(text) or _BASE32_INFO_HASH_RE.fullmatch(text):
        return text.upper()
    return None


def _extract_btih_from_magnet(magnet: str) -> Optional[str]:
    if not magnet:
        return None
    try:
        parsed = urlparse(magnet)
        if parsed.scheme != "magnet":
            return None
        for key, value in parse_qsl(parsed.query, keep_blank_values=True):
            if key == "xt" and value.lower().startswith("urn:btih:"):
                return _normalise_btih(value)
    except Exception:
        return None
    return None


def _build_magnet(info_hash: str, source_magnet: str = "") -> str:
    pairs = [("xt", f"urn:btih:{info_hash}")]
    try:
        for key, value in parse_qsl(urlparse(source_magnet).query, keep_blank_values=True):
            if key != "xt":
                pairs.append((key, value))
    except Exception:
        pass
    return f"magnet:?{urlencode(pairs, doseq=True, safe=':/')}"


def _recover_info_hash_from_magnet(magnet: str) -> Optional[str]:
    if not magnet:
        return None
    try:
        recovered = extract_info_hash_from_magnet(magnet)
        if recovered:
            return recovered
    except Exception as exc:
        log.warning("torrent_hash_libtorrent_recovery_failed", error=str(exc)[:200])
    return _extract_btih_from_magnet(magnet)



# ------------------------------------------------------------------
# Search and resolve endpoints
# ------------------------------------------------------------------

@router.post("/search")
def search_torrents(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Search torrents for a title.

    Request body: ``query`` (required), ``media_type`` ("movie"/"tv"),
    ``season``, ``episode``, ``year``, ``limit``.

    ``unfiltered`` is every ranked result; ``filtered`` drops the ones the
    active resolver says it would refuse.  ``resolver`` names that resolver
    (or is null when none is enabled, in which case both lists match).
    """
    query = payload.get("query", "")
    if not query:
        raise HTTPException(status_code=400, detail="query is required")

    try:
        response = _search_service().search(
            query=query,
            media_type=payload.get("media_type", "movie"),
            season=payload.get("season"),
            episode=payload.get("episode"),
            year=payload.get("year"),
            limit=payload.get("limit"),
        )
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Torrent search failed: {exc}")

    resolver = _resolver()
    results = response.results
    blocked = resolver.screen(
        {"key": str(i), "name": r.name, "hash": r.hash} for i, r in enumerate(results)
    ) if results else {}
    filtered = [r for i, r in enumerate(results) if str(i) not in blocked]

    return {
        "filtered":   [_torrent_result_to_dict(t) for t in filtered],
        "unfiltered": [_torrent_result_to_dict(t) for t in results],
        "query":      response.query,
        "media_type": response.media_type,
        "resolver":   resolver.describe(),
    }


@router.post("/resolve")
def resolve_torrent(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Hand a torrent to the active resolver.

    Request body: ``torrent_hash`` and/or ``magnet``, ``title``, ``media_type``,
    ``season``, ``episode``, ``year``.  Returns ``{job_id, state}``; poll
    ``/status/{job_id}`` until ``ready``, then fetch ``/stream/{job_id}``.

    Errors carry ``detail.code``: ``content_blocked`` (offer a local download),
    ``subscription_required``, ``not_authenticated``/``reauth_required``,
    ``not_configured`` (no resolver enabled).
    """
    resolver = _resolver()

    torrent_hash = _normalise_btih(payload.get("torrent_hash"))
    source_magnet = str(payload.get("magnet") or "").strip()
    if not torrent_hash:
        torrent_hash = _extract_btih_from_magnet(source_magnet)
    if not torrent_hash and source_magnet:
        torrent_hash = _recover_info_hash_from_magnet(source_magnet)
        if torrent_hash:
            log.info("torrent_resolve_hash_recovered", hash=torrent_hash[:12])
    if not torrent_hash:
        raise HTTPException(status_code=400, detail="torrent_hash or magnet with info hash is required")

    meta = {
        "title": payload.get("title", "Unknown"),
        "media_type": payload.get("media_type", "movie"),
        "season": payload.get("season"),
        "episode": payload.get("episode"),
        "year": payload.get("year"),
    }
    log.info("torrent_resolve_start", hash=torrent_hash[:12], title=meta["title"])

    try:
        try:
            return resolver.add(
                magnet=_build_magnet(torrent_hash, source_magnet),
                info_hash=torrent_hash,
                **meta,
            )
        except ResolverError as exc:
            # A bad hash in the indexer's result: libtorrent can often recover
            # the real one from the original magnet.  Retry once with it.
            if exc.code != ErrorCode.INVALID_REQUEST or not source_magnet:
                raise
            recovered = _recover_info_hash_from_magnet(source_magnet)
            if not recovered or recovered == torrent_hash:
                raise
            log.info("torrent_resolve_retry_recovered_hash", hash=recovered[:12])
            return resolver.add(
                magnet=_build_magnet(recovered, source_magnet),
                info_hash=recovered,
                **meta,
            )
    except ResolverError as exc:
        log.warning("torrent_resolve_failed", code=exc.code, error=str(exc)[:200])
        raise _http_error(exc)


# ------------------------------------------------------------------
# Status and stream endpoints
# ------------------------------------------------------------------

@router.get("/status/{job_id}")
def get_torrent_status(job_id: str) -> Dict[str, Any]:
    """Progress of a resolver job: ``state`` is queued/downloading/ready/failed."""
    try:
        status = _resolver().status(job_id)
    except ResolverError as exc:
        raise _http_error(exc)
    if status["state"] == "unknown":
        raise HTTPException(status_code=404, detail=status["message"])
    return status


@router.get("/stream/{job_id}")
def get_torrent_stream(job_id: str) -> Dict[str, Any]:
    """Direct URL for the file to play (largest video file) once ``ready``."""
    try:
        return _resolver().stream(job_id)
    except ResolverError as exc:
        raise _http_error(exc)


@router.get("/status/{job_id}/events")
async def torrent_status_events(job_id: str) -> StreamingResponse:
    """Server-Sent Events: the status payload every 2 seconds until terminal."""
    resolver = _resolver()

    async def event_generator() -> AsyncGenerator[str, None]:
        while True:
            # A resolver round trip — off the loop, or every open stream would
            # stall all other requests once per tick.
            try:
                status = await asyncio.to_thread(resolver.status, job_id)
            except ResolverError as exc:
                status = {"job_id": job_id, "state": "failed", "message": str(exc)}
            yield f"data: {json.dumps(status)}\n\n"
            if status.get("state") in _TERMINAL_STATES:
                break
            await asyncio.sleep(2)

        yield f"data: {json.dumps({'state': 'stream_ended', 'job_id': job_id})}\n\n"

    return StreamingResponse(
        event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )
