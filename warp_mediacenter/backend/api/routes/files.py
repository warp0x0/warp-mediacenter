"""Filesystem browse endpoint for the folder-picker UI."""

from __future__ import annotations

import asyncio
import re
import time
from pathlib import Path
from typing import Any, Dict, List, Optional
from urllib.parse import unquote, urlsplit

import requests

from fastapi import APIRouter, HTTPException, Query

from warp_mediacenter.backend.common.logging import get_logger

log = get_logger(__name__)

router = APIRouter()


@router.get("/browse")
async def browse_directory(
    path: str = Query(default=""),
    ext: str = Query(default=""),
) -> Dict[str, Any]:
    """List immediate children of a directory.

    Defaults to the user home directory when no path is given.
    Hidden entries (starting with '.') are skipped.

    ``ext`` filters files to a comma-separated list of extensions ("zip" or
    "zip,tar.gz").  Directories are always listed regardless, otherwise the
    picker could not navigate to the file it is filtering for.
    """
    target = Path(path).expanduser().resolve() if path else Path.home()

    if not target.exists():
        raise HTTPException(status_code=404, detail="Path does not exist")
    if not target.is_dir():
        raise HTTPException(status_code=400, detail="Path is not a directory")

    suffixes = {
        f".{part.strip().lstrip('.').lower()}"
        for part in ext.split(",")
        if part.strip()
    }

    entries: List[Dict[str, Any]] = []
    try:
        for child in sorted(target.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower())):
            if child.name.startswith("."):
                continue
            is_dir = child.is_dir()
            if suffixes and not is_dir:
                if not any(child.name.lower().endswith(s) for s in suffixes):
                    continue
            entries.append(
                {
                    "name": child.name,
                    "path": str(child),
                    "is_dir": is_dir,
                }
            )
    except PermissionError:
        pass  # return empty entries for unreadable dirs

    parent = str(target.parent) if target != target.parent else None

    return {
        "path": str(target),
        "parent": parent,
        "entries": entries,
    }


_DISPOSITION_FILENAME = re.compile(r'filename\*?=(?:UTF-8\'\')?"?([^";]+)"?', re.IGNORECASE)


def _filename_from(url: str, headers: Any) -> str:
    disposition = headers.get("content-disposition") or ""
    match = _DISPOSITION_FILENAME.search(disposition)
    if match:
        return unquote(match.group(1)).strip()
    name = unquote(Path(urlsplit(url).path).name)
    return name or "download"


def _probe_remote(url: str) -> requests.Response:
    """Resolve just enough of the URL to describe it — no body is downloaded.

    Tries HEAD first (cheap); some hosts (GitHub Pages among them) reject or
    mishandle HEAD, so a ranged GET for the first byte is the fallback.
    """
    resp = requests.head(url, allow_redirects=True, timeout=15)
    if resp.status_code >= 400 or resp.status_code == 405:
        resp = requests.get(
            url, allow_redirects=True, timeout=15, headers={"Range": "bytes=0-0"}, stream=True
        )
        resp.close()
    return resp


# ---------------------------------------------------------------------------
# Indexed remote stores
#
# A static host — GitHub Pages above all — serves files but publishes no
# directory listing, so a client handed the site root cannot discover what is
# in it. A store therefore ships an `index.json` naming every file it offers,
# and this walks that instead of trying to crawl HTML that may not exist.
#
# Only files are listed in the index. The directory tree is *synthesised* here
# from the path prefixes, so a store cannot describe a folder that holds
# nothing, and a listing can never disagree with the files it lists.
# ---------------------------------------------------------------------------

#: Filename a store publishes its catalogue under, at the root it is served from.
INDEX_FILENAME = "index.json"

#: How far up from the given URL to look for an index before concluding there is
#: none. Traversal hands back real URLs (``…/Catalogs/TheTVDB``), so re-entering
#: at a subdirectory has to find the root the index actually sits at; three
#: levels covers `<root>/<Category>/<Service>` with room to spare, and bounding
#: it keeps a mistyped URL from becoming a walk up the whole path.
MAX_INDEX_LOOKUP_DEPTH = 4

#: Indexes are re-fetched constantly during traversal — every folder tap is
#: another lookup of the same document. Short enough that a republished store is
#: picked up within a browsing session.
_INDEX_TTL = 120.0
_index_cache: Dict[str, Any] = {}


def _fetch_index(root: str) -> Optional[Dict[str, Any]]:
    """Fetch and validate ``<root>/index.json``, or ``None`` if there isn't one.

    Never raises: a URL that is not an indexed store is the ordinary case, not
    an error — the caller falls back to treating it as a single file.
    """

    now = time.monotonic()
    hit = _index_cache.get(root)
    if hit and now - hit[0] < _INDEX_TTL:
        return hit[1]

    try:
        resp = requests.get(f"{root}/{INDEX_FILENAME}", timeout=15, allow_redirects=True)
        if resp.status_code >= 400:
            payload = None
        else:
            body = resp.json()
            # A host that serves a catch-all HTML page for unknown paths would
            # otherwise have every URL look like a store.
            payload = body if isinstance(body, dict) and isinstance(body.get("plugins"), list) else None
    except (requests.RequestException, ValueError):
        payload = None

    _index_cache[root] = (now, payload)
    return payload


def _find_index(url: str) -> Optional[tuple[str, Dict[str, Any], str]]:
    """Locate the store root at or above ``url``.

    Returns ``(root_url, index, subpath)`` where ``subpath`` is the part of the
    URL below the root — the directory being listed — or ``None``.
    """

    root = url.rstrip("/")
    trailing: List[str] = []

    for _ in range(MAX_INDEX_LOOKUP_DEPTH + 1):
        index = _fetch_index(root)
        if index is not None:
            return root, index, "/".join(reversed(trailing))

        parsed = urlsplit(root)
        # Stop at the origin: there is no useful parent above it.
        if not parsed.path.strip("/"):
            return None
        head, _, tail = root.rpartition("/")
        if not tail or not head or head.endswith("/"):
            return None
        trailing.append(tail)
        root = head

    return None


def _indexed_paths(index: Dict[str, Any]) -> List[str]:
    out = []
    for item in index.get("plugins") or []:
        if not isinstance(item, dict):
            continue
        path = str(item.get("path") or "").strip().lstrip("/")
        # A store must not be able to point the picker outside itself.
        if path and ".." not in path.split("/"):
            out.append(path)
    return out


def _is_directory(index: Dict[str, Any], subpath: str) -> bool:
    """Whether ``subpath`` names a folder of this store rather than a file.

    The root always is. Below that, a folder is one some listed path lives
    inside — which makes a URL pointing straight at a package, or at a file the
    index says nothing about, correctly *not* a directory. Both then fall
    through to being resolved as a single pickable file, so a direct link to a
    .zip keeps working exactly as it did before any of this existed.
    """

    if not subpath:
        return True
    prefix = f"{subpath}/"
    return any(path.startswith(prefix) for path in _indexed_paths(index))


def _listing_from_index(
    root: str, index: Dict[str, Any], subpath: str
) -> Dict[str, Any]:
    """One directory's worth of entries, synthesised from the index's paths."""

    prefix = f"{subpath}/" if subpath else ""
    dirs: Dict[str, int] = {}
    files: List[Dict[str, Any]] = []

    for item in index.get("plugins") or []:
        if not isinstance(item, dict):
            continue
        path = str(item.get("path") or "").strip().lstrip("/")
        # A store must not be able to point the picker outside itself.
        if not path or ".." in path.split("/") or not path.startswith(prefix):
            continue

        rest = path[len(prefix):]
        head, sep, _ = rest.partition("/")
        if sep:
            dirs[head] = dirs.get(head, 0) + 1
            continue

        label = str(item.get("name") or head)
        version = str(item.get("version") or "")
        size = item.get("size")
        detail = " · ".join(
            part
            for part in (
                f"{label} {version}".strip(),
                f"{int(size) / 1024:.0f} KB" if isinstance(size, int) and size > 0 else "",
            )
            if part
        )
        files.append(
            {
                "name": head,
                "path": f"{root}/{path}",
                "is_dir": False,
                "subtitle": detail or None,
            }
        )

    entries: List[Dict[str, Any]] = [
        {
            "name": name,
            "path": f"{root}/{prefix}{name}".rstrip("/"),
            "is_dir": True,
            "subtitle": f"{count} package{'s' if count != 1 else ''}",
        }
        for name, count in sorted(dirs.items(), key=lambda kv: kv[0].lower())
    ]
    entries.extend(sorted(files, key=lambda e: e["name"].lower()))

    here = f"{root}/{subpath}".rstrip("/") if subpath else root
    parent = here.rpartition("/")[0] if subpath else None

    return {
        "path": here,
        "parent": parent,
        "entries": entries,
        "store": index.get("name") or urlsplit(root).netloc,
    }


@router.get("/browse-remote")
async def browse_remote(url: str = Query(...)) -> Dict[str, Any]:
    """Resolve a remote http(s) URL to a listing the picker can walk.

    Two shapes, decided by whether the URL sits inside an indexed store:

    * **An indexed store** — the URL is at or below a directory publishing
      ``index.json``. That catalogue is walked, and this returns the folders and
      packages of the requested level, with a ``parent`` so the picker can go
      back up. Entry paths are real URLs, so re-entering at any depth works.
    * **Anything else** — the URL is resolved to a single pickable file, as
      before. A direct link to a ``.zip`` keeps working with no index involved.

    A network-mounted filesystem path (SMB/NFS already mounted on this host) is
    not "remote" from this process's point of view at all — that goes through
    ``/browse`` above, which already handles any path the OS can stat.
    """
    parsed = urlsplit(url)
    if parsed.scheme not in ("http", "https") or not parsed.netloc:
        raise HTTPException(
            status_code=400, detail="Enter a full http:// or https:// URL"
        )

    # A URL naming the index itself is the store root — people paste the link
    # they were given, and that is often the catalogue rather than the folder.
    normalised = url.strip()
    if normalised.rstrip("/").endswith(f"/{INDEX_FILENAME}"):
        normalised = normalised.rstrip("/")[: -len(INDEX_FILENAME) - 1]

    found = await asyncio.to_thread(_find_index, normalised)
    if found is not None:
        root, index, subpath = found
        if _is_directory(index, subpath):
            return _listing_from_index(root, index, subpath)

    try:
        resp = await asyncio.to_thread(_probe_remote, url)
    except requests.RequestException as exc:
        raise HTTPException(status_code=502, detail=f"Could not reach that URL: {exc}") from exc

    if resp.status_code >= 400:
        raise HTTPException(
            status_code=404, detail=f"URL returned HTTP {resp.status_code}"
        )

    name = _filename_from(url, resp.headers)
    return {
        "path": url,
        "parent": None,
        "entries": [{"name": name, "path": url, "is_dir": False}],
    }
