# Resolver plugins

A resolver turns a torrent the user picked into a direct HTTPS URL the player
can stream — in practice a debrid service. The category is **exclusive**: one
resolver is active at a time. With none enabled, torrent search still works
(results are not screened) and resolving returns `not_configured`; the local
libtorrent path is unaffected.

The host knows nothing about any service. Everything service-specific — sign-in,
tokens, error codes, which releases the service refuses — lives in the plugin.

Contract types: `warp_mediacenter/backend/plugins/contracts/resolver.py`.
Host facade: `warp_mediacenter/backend/plugins/services/resolver_service.py`.
Reference implementations in the plugin-store sources repo:
`Resolvers/RealDebrid/realdebrid-resolver` (OAuth device flow with refresh,
release screening) and `Resolvers/TorBox/torbox-resolver` (non-expiring API
key via code sign-in or a settings field, multipart requests).

## Manifest

```json
{
  "category": "resolver",
  "capabilities": ["screen", "remove", "account"],
  "network": { "allowed_hosts": ["api.example-debrid.com"] },
  "auth": { "kind": "custom" }
}
```

`auth.kind: "custom"` makes the host dispatch `resolver.auth.start|poll|status|clear`
to the plugin, and the Settings auth panel renders whatever flow it returns
(`user_code`, `verification_url`, `status`, `detail`). Store tokens in
`context["secrets"]` and serialise refreshes with `secrets.refresh_lock()`.

## Actions

| Action | Payload | Returns |
|---|---|---|
| `resolver.add` | `{magnet, info_hash, title, media_type}` | `{job_id, state}` — start the transfer with every file selected |
| `resolver.status` | `{job_id}` | `{state, progress, speed, seeders, name, message}`; `files: [{id, path, bytes}]` once `ready` |
| `resolver.link` | `{job_id, file_id}` | `{url, file_name?, bytes?, mime_type?}` |
| `resolver.remove` | `{job_id}` | `{}` (capability `remove`) |
| `resolver.screen` | `{items: [{key, name, hash?}]}` | `{blocked: {key: reason}}` (capability `screen`) |
| `resolver.account` | `{}` | `{account: {...}}` (capability `account`) |

`state` is one of `queued`, `downloading`, `ready`, `failed`.

The host, not the plugin, chooses the file to play: the largest video file, and
it refuses archives (`.rar`, `.zip`, split parts). Plugins just report the
selected files and hand out a link for the one asked for.

## Errors

Return the shared envelope. Codes the playback flow acts on:

| Code | HTTP | Client behaviour |
|---|---|---|
| `content_blocked` | 422 | offers a local (libtorrent) download instead |
| `subscription_required` | 402 | shows the message (plan expired / locked) |
| `not_authenticated`, `reauth_required` | 401 | user signs in from the plugin's settings |
| `invalid_request` | 400 | host retries `add` once with a hash recovered from the magnet |

## Host routes the client uses

- `POST /api/v1/torrent/search` — adds `resolver: {id, name}`; `filtered` drops screened releases
- `POST /api/v1/torrent/resolve` → `{job_id, state}`
- `GET /api/v1/torrent/status/{job_id}` (and `/events` for SSE)
- `GET /api/v1/torrent/stream/{job_id}` → `{stream_url, file_name, ...}`
