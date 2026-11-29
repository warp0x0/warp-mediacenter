"""Torrent-API-Py configuration settings."""

from __future__ import annotations

import os
import threading
from dataclasses import dataclass
from typing import Any, Dict, Optional

from warp_mediacenter.config.settings.library import load_user_settings, write_user_settings

_SETTINGS_LOCK = threading.Lock()
_SETTINGS_SINGLETON: Optional["TorrentSettings"] = None


@dataclass
class TorrentSettings:
    """Configuration for the Torrent-API-Py service."""

    api_base_url: str = "http://localhost:8009"
    api_key: Optional[str] = None
    min_seeders: int = 5
    max_results: int = 20
    preferred_qualities: tuple[str, ...] = ("2160p", "1080p", "720p")
    fuzzy_match_threshold: float = 0.6

    @classmethod
    def from_dict(cls, data: Dict[str, Any]) -> "TorrentSettings":
        return cls(
            api_base_url=data.get("api_base_url", cls.api_base_url),
            api_key=data.get("api_key"),
            min_seeders=int(data.get("min_seeders", cls.min_seeders)),
            max_results=int(data.get("max_results", cls.max_results)),
            preferred_qualities=tuple(data.get("preferred_qualities", cls.preferred_qualities)),
            fuzzy_match_threshold=float(data.get("fuzzy_match_threshold", cls.fuzzy_match_threshold)),
        )

    def to_dict(self) -> Dict[str, Any]:
        return {
            "api_base_url": self.api_base_url,
            "api_key": self.api_key,
            "min_seeders": self.min_seeders,
            "max_results": self.max_results,
            "preferred_qualities": list(self.preferred_qualities),
            "fuzzy_match_threshold": self.fuzzy_match_threshold,
        }


def _build_settings() -> TorrentSettings:
    torrent = TorrentSettings.from_dict(load_user_settings().get("torrent", {}))

    env_base_url = os.getenv("TORRENT_API_URL")
    if env_base_url:
        torrent.api_base_url = env_base_url

    env_api_key = os.getenv("TORRENT_API_KEY")
    if env_api_key:
        torrent.api_key = env_api_key

    return torrent


def get_torrent_settings(*, reload: bool = False) -> TorrentSettings:
    global _SETTINGS_SINGLETON
    with _SETTINGS_LOCK:
        if _SETTINGS_SINGLETON is None or reload:
            _SETTINGS_SINGLETON = _build_settings()
        return _SETTINGS_SINGLETON


def update_torrent_settings(**kwargs: Any) -> TorrentSettings:
    from datetime import datetime, timezone

    current = get_torrent_settings()
    for key, value in kwargs.items():
        if hasattr(current, key):
            setattr(current, key, value)

    user_cfg = load_user_settings()
    user_cfg["torrent"] = current.to_dict()
    user_cfg["updated_at"] = datetime.now(timezone.utc).isoformat(timespec="seconds")
    write_user_settings(user_cfg)
    return get_torrent_settings(reload=True)


__all__ = [
    "TorrentSettings",
    "get_torrent_settings",
    "update_torrent_settings",
]
