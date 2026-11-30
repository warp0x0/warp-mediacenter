# AGENTS.md - Warp MediaCenter

## Repo Shape

- `warp_mediacenter/` is the Python backend/runtime package; there is no `pyproject.toml` or `setup.py`, so run Python module commands from the repo root.
- `flutter_client/` is the only client. Shipped targets are macOS and Android TV; the iOS/Windows/Linux runners are kept but not built.
- `torr-quest/` is a symlink to the sibling torr-quest repo (the torrent search server; replaced the Torrent-Api-py fork), with its own `AGENTS.md`; read it before editing there. Root `warp-startup` can launch its `main.py`.
- Root `.gitignore` ignores `.claude/`, `*.code-workspace`, root `Resources/`, and `warp-mediacenter-client/`; do not treat those as tracked app code unless asked.

## Commands

- Python deps: `pip install -r requirements.txt`
- Backend startup smoke: `python -m warp_mediacenter.warpmc_startup`
- CLI discovery: `python -m warp_mediacenter.cli.media --help` and `python -m warp_mediacenter.cli.admin --help`
- Full API server with services wired: `python -m warp_mediacenter.cli.media serve --host 0.0.0.0 --port 8000`
- API + torr-quest: `python -m warp_mediacenter.cli.media warp-startup --port 8000 --torrent-port 8009`
- Player API contract smoke: `python scripts/phase6_contract_smoke.py`; it imports `httpx`, which is not in root `requirements.txt`.
- Catalog HTTP smoke, with API already running: `python scripts/catalog_smoke.py --base http://localhost:8000 [--source ID]`; this exercises rows the way the Flutter client fetches them.
- Python focused verification: `python -m py_compile <changed .py files>` plus the relevant CLI/API smoke; there is no pytest config, Python linter, mypy config, pre-commit, or CI workflow.
- Flutter setup/checks from `flutter_client/`: `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter analyze`, `flutter test`
- Single Flutter test from `flutter_client/`: `flutter test test/widget_test.dart` or any specific file under `test/`.

## Backend Notes

- Prefer `python -m warp_mediacenter.cli.media serve` over direct `uvicorn warp_mediacenter.backend.api.app:create_app --factory`; the CLI initializes `ServiceContainer` and legacy route globals before creating the app.
- FastAPI routes are registered in `warp_mediacenter/backend/api/app.py` under `/api/v1/*`; service wiring lives in `warp_mediacenter/cli/api_server.py` and `warp_mediacenter/backend/api/middleware/container.py`.
- Settings load `warp_mediacenter/.env` (not repo-root `.env`). JSON config placeholders like `${TMDB_API_KEY}` expand from `os.environ` and become empty strings if unset.
- Runtime DB/cache/tokens/plugins default under `warp_mediacenter/var/`; path overrides/defaults are in `warp_mediacenter/config/settings/paths.py` plus `warp_mediacenter/config/config_paths.json`.
- SQLite schema auto-migrates on `warp_mediacenter/backend/persistence/sqlite.py:connect()`. Add a new incremental migration and bump `_SCHEMA_VERSION`; do not rewrite already-applied migration steps.
- Use `InformationProviders` (`warp_mediacenter/backend/information_handlers/providers.py`) as the TMDb/Trakt/public-archives facade; Trakt can be unavailable while other providers still work.
- Normalized media types/models live in `warp_mediacenter/backend/information_handlers/models.py`; avoid returning raw provider payloads from new API surfaces unless an existing route already does.
- Playback is client-owned. Backend player routes should stay limited to preload sessions, loopback stream proxying, subtitle search/download/file serving, and scrobble endpoints.
- Torrent search depends on torr-quest (`/api/v1/all/search`). Use `--torrent-executable` or `TORRENT_API_MAIN_PATH` to locate it; code does not read `TORRENT_API_EXECUTABLE`.
- Debrid services are **resolver plugins only** (exclusive `resolver` category, `docs/plugins/resolver.md`); the base app must stay free of any specific debrid service's code, names or credentials. Routes: `/api/v1/torrent/{search,resolve,status,stream}` via `ResolverService`.
- Plugins require a `plugin.json`; entrypoints must be `module:function` (`warp_mediacenter/backend/plugins/manifest.py`).

## Flutter Notes

- `flutter_client/lib/main.dart` initializes `media_kit`, locks landscape, applies immersive Android mode, detects Android TV density, and persists API base URL via Riverpod/shared_preferences.
- API base URL defaults to `http://localhost:8000` in `flutter_client/lib/api/api_client.dart`; Settings can persist a different URL.
- Routing is generated from `flutter_client/lib/navigation/router.dart` with GoRouter/Riverpod; generated `*.g.dart` and `*.freezed.dart` files are tracked.
- Rerun `dart run build_runner build --delete-conflicting-outputs` after changing Riverpod providers, GoRouter routes, or json/freezed models.
- `flutter_client/build.yaml` sets `json_serializable` `field_rename: snake`; keep backend JSON field names aligned with that.
- Android plays through native Media3 (`android/app/.../NativeMedia3Player*.kt`) or hands off to MX Player; media_kit/libmpv is only initialized off Android, and libmpv is deliberately not bundled in the APK (per-platform `media_kit_libs_*` packages, no Android one).

## Low-Signal Docs

- Root `README.md` and `warp_mediacenter/backend/information_handlers/README.md` are empty; trust executable config and source over those docs.
