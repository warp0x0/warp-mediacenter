"""Resolver facade — turns a picked torrent into a playable URL via the active
resolver plugin.

The resolver category is exclusive, so this resolves to one plugin or to none.
With none installed, search still works (results are simply not screened) and
resolving fails with a clear "install a resolver" error; the local libtorrent
path is unaffected.

Kept host-side on purpose, because it is the same for every service:
- which tracked job belongs to which title (for the status payload),
- which file to play: the largest video file, never an archive,
- the shape the client polls.
"""

from __future__ import annotations

import threading
import time
from typing import Any, Dict, Iterable, List, Mapping, Optional

from warp_mediacenter.backend.common.logging import get_logger
from warp_mediacenter.backend.plugins.contracts.common import (
    CATEGORY_RESOLVER,
    ERROR_HTTP_STATUS,
    ErrorCode,
    error_code,
    is_ok,
    response_data,
)
from warp_mediacenter.backend.plugins.contracts.resolver import (
    ACTION_CAPABILITY,
    JobState,
    ResolverAction,
)
from warp_mediacenter.backend.plugins.manager import FAST_CALL_TIMEOUT, PluginManager
from warp_mediacenter.backend.plugins.registry import PluginRecord, PluginRegistry

log = get_logger(__name__)

VIDEO_EXTS = frozenset({
    ".mkv", ".mp4", ".avi", ".mov", ".m4v", ".wmv", ".flv", ".webm",
    ".ts", ".m2ts", ".mpg", ".mpeg", ".iso", ".vob",
})
ARCHIVE_EXTS = frozenset({".rar", ".zip", ".7z", ".tar", ".gz", ".001", ".r00", ".r01"})

#: Jobs the host stops remembering after this long without a status poll.
_JOB_TTL_S = 6 * 3600


def _ext(path: str) -> str:
    name = str(path or "").split("?", 1)[0]
    dot = name.rfind(".")
    return name[dot:].lower() if dot >= 0 else ""


class ResolverError(RuntimeError):
    """A resolver call failed; carries the HTTP status the route should use."""

    def __init__(self, status: int, message: str, code: str) -> None:
        super().__init__(message)
        self.status = status
        self.code = code


class ResolverService:
    def __init__(self, *, manager: PluginManager, registry: PluginRegistry) -> None:
        self._manager = manager
        self._registry = registry
        self._jobs: Dict[str, Dict[str, Any]] = {}
        self._lock = threading.Lock()

    # -- plugin resolution ------------------------------------------------

    def active(self) -> Optional[PluginRecord]:
        return self._registry.active_for_category(CATEGORY_RESOLVER)

    def describe(self) -> Optional[Dict[str, Any]]:
        """``{id, name}`` of the active resolver, or None.  Used by the client to
        label progress ("Caching on <name>") without knowing any service."""

        record = self.active()
        if record is None:
            return None
        return {"id": record.plugin_id, "name": record.name}

    def health(self) -> Dict[str, Any]:
        record = self.active()
        return {"active_plugin_id": record.plugin_id if record else None}

    def _require_active(self) -> PluginRecord:
        record = self.active()
        if record is None:
            raise ResolverError(
                409,
                "No resolver plugin is enabled. Install and enable one under "
                "Settings → Plugins → Resolvers.",
                ErrorCode.NOT_CONFIGURED,
            )
        return record

    def _call(
        self,
        action: str,
        payload: Optional[Mapping[str, Any]] = None,
        *,
        timeout: Optional[float] = None,
    ) -> Dict[str, Any]:
        record = self._require_active()
        capability = ACTION_CAPABILITY.get(action)
        if capability and not record.supports(capability):
            raise ResolverError(501, f"{record.name} does not support {action}", ErrorCode.UNSUPPORTED_ACTION)
        result = self._manager.execute(record.plugin_id, action, payload, timeout=timeout)
        if is_ok(result):
            return response_data(result)
        code = error_code(result) or ErrorCode.INTERNAL_ERROR
        error = result.get("error") or {}
        message = str(error.get("message") or code)
        raise ResolverError(ERROR_HTTP_STATUS.get(code, 502), message, code)

    # -- search screening -------------------------------------------------

    def screen(self, items: Iterable[Mapping[str, Any]]) -> Dict[str, str]:
        """Return ``{key: reason}`` for releases the active resolver would refuse.

        Best-effort: no resolver, no ``screen`` capability, or a failing plugin
        all mean "nothing known to be blocked" — search results must never
        disappear because a plugin hiccuped.
        """

        record = self.active()
        if record is None or not record.supports(ACTION_CAPABILITY[ResolverAction.SCREEN]):
            return {}
        payload = {"items": [dict(item) for item in items]}
        try:
            data = self._call(ResolverAction.SCREEN, payload, timeout=FAST_CALL_TIMEOUT)
        except ResolverError as exc:
            log.warning("resolver_screen_failed", error=str(exc))
            return {}
        blocked = data.get("blocked")
        if not isinstance(blocked, Mapping):
            return {}
        return {str(k): str(v or "blocked") for k, v in blocked.items()}

    # -- jobs ---------------------------------------------------------------

    def add(
        self,
        *,
        magnet: str,
        info_hash: str,
        title: str = "",
        media_type: str = "movie",
        season: Optional[int] = None,
        episode: Optional[int] = None,
        year: Optional[int] = None,
    ) -> Dict[str, Any]:
        data = self._call(
            ResolverAction.ADD,
            {
                "magnet": magnet,
                "info_hash": info_hash,
                "title": title,
                "media_type": media_type,
            },
        )
        job_id = str(data.get("job_id") or "")
        if not job_id:
            raise ResolverError(502, "Resolver returned no job id", ErrorCode.UPSTREAM_ERROR)
        with self._lock:
            self._prune_locked()
            self._jobs[job_id] = {
                "title": title,
                "media_type": media_type,
                "season": season,
                "episode": episode,
                "year": year,
                "started_at": time.time(),
                "touched_at": time.time(),
            }
        return {"job_id": job_id, "state": data.get("state") or JobState.QUEUED}

    def status(self, job_id: str) -> Dict[str, Any]:
        with self._lock:
            meta = self._jobs.get(job_id)
            if meta is not None:
                meta["touched_at"] = time.time()
        if meta is None:
            return {"job_id": job_id, "state": "unknown", "progress": 0,
                    "message": "Job not tracked — resolve it again"}

        data = self._call(ResolverAction.STATUS, {"job_id": job_id}, timeout=FAST_CALL_TIMEOUT * 2)
        state = str(data.get("state") or JobState.QUEUED)
        status: Dict[str, Any] = {
            "job_id": job_id,
            "state": state,
            "name": data.get("name"),
            "progress": data.get("progress") or 0,
            "speed": data.get("speed") or 0,
            "seeders": data.get("seeders") or 0,
            "message": data.get("message") or "",
            "title": meta["title"],
            "media_type": meta["media_type"],
            "season": meta.get("season"),
            "episode": meta.get("episode"),
            "elapsed_seconds": round(time.time() - meta["started_at"], 1),
        }
        return status

    def stream(self, job_id: str) -> Dict[str, Any]:
        """Pick the file to play and return its direct URL.

        Largest video file wins (transfers are added with every file selected,
        so samples and extras are present too); with no video file, the
        largest file overall.  Archives cannot be streamed and are refused.
        """

        data = self._call(ResolverAction.STATUS, {"job_id": job_id}, timeout=FAST_CALL_TIMEOUT * 2)
        if data.get("state") != JobState.READY:
            raise ResolverError(409, "Not ready yet", ErrorCode.CONFLICT)
        files = [f for f in (data.get("files") or []) if isinstance(f, Mapping)]
        if not files:
            raise ResolverError(502, "Resolver reported no files", ErrorCode.UPSTREAM_ERROR)

        def size(f: Mapping[str, Any]) -> int:
            try:
                return int(f.get("bytes") or 0)
            except (TypeError, ValueError):
                return 0

        videos = [f for f in files if _ext(str(f.get("path") or "")) in VIDEO_EXTS]
        target = max(videos or files, key=size)
        if _ext(str(target.get("path") or "")) in ARCHIVE_EXTS:
            raise ResolverError(
                422,
                "This release is packaged as an archive and cannot be streamed. Try a different source.",
                ErrorCode.INVALID_REQUEST,
            )

        link = self._call(ResolverAction.LINK, {"job_id": job_id, "file_id": target.get("id")})
        url = str(link.get("url") or "")
        if not url:
            raise ResolverError(502, "Resolver returned no link", ErrorCode.UPSTREAM_ERROR)
        if _ext(url) in ARCHIVE_EXTS:
            raise ResolverError(
                422,
                "This release is packaged as an archive and cannot be streamed. Try a different source.",
                ErrorCode.INVALID_REQUEST,
            )
        log.info("resolver_stream_resolved", job_id=job_id, file=target.get("path"))
        return {
            "job_id": job_id,
            "file_id": target.get("id"),
            "file_name": link.get("file_name") or target.get("path"),
            "stream_url": url,
            "mime_type": link.get("mime_type"),
            "filesize": link.get("bytes") or size(target),
        }

    def _prune_locked(self) -> None:
        cutoff = time.time() - _JOB_TTL_S
        for job_id in [j for j, m in self._jobs.items() if m.get("touched_at", 0) < cutoff]:
            self._jobs.pop(job_id, None)


__all__ = ["ARCHIVE_EXTS", "ResolverError", "ResolverService", "VIDEO_EXTS"]
