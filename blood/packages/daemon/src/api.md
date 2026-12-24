# `tdrive.daemon` API

The daemon package models the local daemon protocol, its single-owner engine
host, request routing, configuration resolution, log redaction and the desktop
updater lifecycle.

## Wire protocol (`protocol.blood`, `session.blood`)

Transport is **newline-delimited JSON (NDJSON)**: one UTF-8 JSON object per
line terminated by `\n`; a trailing `\r` is ignored. `MAX_LINE_BYTES` (1 MiB)
bounds a single line.

A wire frame (`WireFrame`) has the fields:

- `kind`: `handshake`, `hello`, `request`, `response`, `event` or `cancel`
- `id`: request correlation id (or handshake id)
- `version`: protocol version (`PROTOCOL_VERSION = 3`)
- `command`: request command name
- `ok`, `error`, `error_code`: response outcome and stable code
- `event`: event name for event frames
- `payload`: opaque JSON text for the command, event or cancel target

Flow:

1. The client sends `handshake` with a JSON payload
   `{ "protocol_version": 3, "client": "..." }`. A mismatch returns
   `unsupported_protocol_version`; a non-handshake before handshake returns
   `handshake_required`.
2. The server answers with a `hello` frame and holds `Session.handshake = Ready`.
3. Clients send `request` frames with unique `id`s. Responses carry the same
   `id`. A duplicate in-flight id returns `duplicate_request_id`.
4. `cancel` frames carry the target request id in `payload`. The target
   receives a `cancelled` error response and the cancel frame receives an
   acknowledgement; unknown targets return `unknown_request`.
5. Server events are `event` frames. `Session.queue_event` and
   `EventHub.emit` are best-effort and drop the oldest frame on overflow.
6. `Decoder.push` reassembles frames across arbitrary read chunks. Malformed
   JSON/UTF-8 lines and lines over the cap produce `malformed_frame` /
   `line_too_large` replies without poisoning the decoder.

`Session.disconnect` and `EngineHost.disconnect` return the in-flight request
ids that must be cancelled.

## Routing (`router.blood`)

`Backend` is the narrow contract for `status`, `whoami`, `drives`, `ls`, `put`,
`get`, `cat`, `mkdir`, `mv`, `rm`, `sync`, `rebuild`, `vault unlock` and
`mount status`. Accepted command names are the Go names (`daemon.status`,
`auth.whoami`, `drive.list`, `fs.list`, `transfer.upload`, `transfer.download`,
`fs.cat`, `fs.mkdir`, `fs.move`, `fs.remove`, `maintenance.sync`,
`maintenance.rebuild`, `vault.unlock`, `mount.status`, `daemon.ping`) plus
short aliases (`status`, `whoami`, `drives`, `ls`, `put`, `get`, `cat`, `mkdir`,
`mv`, `rm`, `sync`, `rebuild`, `vault_unlock`, `mount_status`).

Every command resolves `account_id` and `drive_id` once from the payload and
default scope. Backend methods receive the fixed scope, so a later active-drive
switch cannot redirect an in-flight operation.

Stable error codes include `invalid_request`, `unknown_command`,
`duplicate_request_id`, `unknown_request`, `cancelled`, `malformed_frame`,
`line_too_large`, `handshake_required`, `unsupported_protocol_version`,
`backend_already_running`, `storage_unavailable`, `engine_not_running`, plus the
domain codes from `tdrive.core.Error.code`.

## Engine host (`engine.blood`)

`EngineHost<E, L>` combines an `EngineLifecycle + Backend` engine with an
injected `OwnerLock` implementation (`MemoryLock` is supplied for tests).

Startup order (recorded in `trace`):

1. `paths` — caller supplies resolved data/cache/log paths
2. `logging` — redacting `Logger`
3. `updater` — manifest check
4. `engine` — DB/schema; a `.Fatal` failure aborts construction, an
   `.Offline` Telegram failure records `telegram_offline` and continues
5. `backup`
6. `lock` — single-owner acquisition
7. `mount`
8. `sweep` — interrupted scratch cleanup
9. `update_cleanup` — previous-copy cleanup only after mount success

A failure rolls back completed stages in reverse dependency order and skips
later stages. Shutdown order is `connections_cancelled`, `mount_stop`,
`backup_stop`, `engine_close`, `lock_release`, `logging_close`.

`EventHub` fans events out to subscribed connections and drops the oldest
queued event when a subscriber's bounded queue is full.
`ConnectionTracker` stores each request's fixed `Scope`, handles duplicate ids
and returns cancelled ids on `disconnect`. `EngineHost.set_active_drive`
changes only the default for future requests.

## Configuration and redaction (`config.blood`)

`resolve_paths(overrides, env)` picks an explicit override, then
`$XDG_CONFIG_HOME/TDrive` / `$XDG_CACHE_HOME/TDrive`, then
`$HOME/.config/TDrive` / `$HOME/.cache/TDrive`; paths must be absolute. The
log file defaults to `<data_dir>/daemon.log`.

`redact_text(text, secrets)` replaces supplied secrets and structured sensitive
values (`password=`, `api_hash:`, JSON `"password":"..."`, etc.) with
`[redacted]`. `Logger` applies the same redaction before recording lines and
zeroes its secret list on close.

## Updater (`updater.blood`)

`Updater.check` validates a manifest and compares SemVer-like versions.
`Updater.stage` verifies SHA-256 with `std.crypto.sha256` and writes a
`.staged` payload. `Updater.install` swaps the target with a `.previous`
rollback copy and restores `.previous` on failure. `Updater.rollback` restores
manually. `Updater.cleanup_after_mount` removes `.previous` only when mount
initialization succeeded. `MemoryInstallFs` implements the `InstallFs` test
double.
