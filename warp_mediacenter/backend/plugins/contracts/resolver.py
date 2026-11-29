"""The Resolver plugin contract.

A resolver turns a torrent (magnet + info hash) into a direct, streamable HTTPS
URL — typically a debrid service.
The host never learns which service it is talking to: it hands over a magnet,
polls a job until it is ready, picks the file to play and asks for its link.

Everything service-specific — sign-in, tokens, error codes, which releases the
service refuses — lives in the plugin.  The category is exclusive: exactly one
resolver handles playback at a time.

Actions
-------
``resolver.add``     ``{magnet, info_hash, title?, media_type?}``
                     -> ``{job_id, state}``.  Should start the transfer with every
                     file selected; the host chooses the file to play afterwards.
``resolver.status``  ``{job_id}`` -> a :data:`JOB_STATES` ``state`` plus progress
                     fields; ``files`` (``[{id, path, bytes}]``) once ``ready``.
``resolver.link``    ``{job_id, file_id}`` -> ``{url, file_name?, bytes?, mime_type?}``.
``resolver.remove``  ``{job_id}`` -> ``{}`` (capability ``remove``).
``resolver.screen``  ``{items: [{key, name, hash?}]}`` -> ``{blocked: {key: reason}}``
                     (capability ``screen``): releases the service is known to
                     refuse, so search can flag them before the user picks one.
``resolver.account`` -> ``{account: {...}}`` (capability ``account``).
``resolver.auth.*``  only for ``auth.kind == "custom"``, same shape trackers use.

Errors use the shared envelope.  Two codes matter to the playback flow:
``content_blocked`` (the service refused this torrent — the client offers a
local download instead) and ``subscription_required`` (account is not premium /
expired / locked).
"""

from __future__ import annotations

from typing import Dict


class ResolverAction:
    DESCRIBE = "resolver.describe"
    ADD = "resolver.add"
    STATUS = "resolver.status"
    LINK = "resolver.link"
    REMOVE = "resolver.remove"
    SCREEN = "resolver.screen"
    ACCOUNT = "resolver.account"

    AUTH_START = "resolver.auth.start"
    AUTH_POLL = "resolver.auth.poll"
    AUTH_STATUS = "resolver.auth.status"
    AUTH_CLEAR = "resolver.auth.clear"


class ResolverCapability:
    SCREEN = "screen"
    REMOVE = "remove"
    ACCOUNT = "account"


ACTION_CAPABILITY: Dict[str, str] = {
    ResolverAction.SCREEN: ResolverCapability.SCREEN,
    ResolverAction.REMOVE: ResolverCapability.REMOVE,
    ResolverAction.ACCOUNT: ResolverCapability.ACCOUNT,
}


class JobState:
    QUEUED = "queued"
    DOWNLOADING = "downloading"
    READY = "ready"
    FAILED = "failed"


JOB_STATES = (JobState.QUEUED, JobState.DOWNLOADING, JobState.READY, JobState.FAILED)


__all__ = [
    "ACTION_CAPABILITY",
    "JOB_STATES",
    "JobState",
    "ResolverAction",
    "ResolverCapability",
]
