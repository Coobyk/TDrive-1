# tdrive.tg_live

Live MTProto client in Blood. It owns the TCP socket, abridged transport
framing, auth-key exchange, encrypted RPCs, account login, SRP 2FA, the
high-level Telegram methods TDrive needs, sensor-free sync orchestration,
session persistence and photo-backup uploads.

## Modules

- `net.blood` — `Connection` (plain abridged transport), `CtrStream`, and
  tested obfuscated2 header/stream helpers.
- `auth.blood` — `AuthSession`, `ExchangeEntropy`,
  `exchange_auth_key` / `exchange_auth_key_with_entropy`, message-id and
  auth-key id derivation. Performs the full `req_pq_multi` → RSA/DH →
  `dh_gen_ok` handshake against a live Telegram DC.
- `client.blood` — `Client`, `Client.rpc`. Encrypts requests with MTProto 2.0
  (padding from a per-session PRNG so no `std.sys.Random` service is needed),
  unwraps `rpc_result`/`rpc_error` and returns the result body.
- `login.blood` — `parse_sent_code`, `build_sign_in`, `account_get_password`,
  `parse_password_info`, `build_check_password`.
- `srp.blood` — Telegram SRP 2FA (`pbkdf2_sha512_64`, `srp_answer`).
- `wire.blood` — layer-225 TL builders and parsers: `messages.getDialogs`,
  `users.getUsers`, `messages.getHistory`, `updates.getChannelDifference`,
  `upload.getFile`, `messages.deleteMessages`, `messages.sendMedia`,
  `upload.saveFilePart`/`saveBigFilePart`, plus Message/Channel/User/Document
  readers.
- `ops.blood` — high-level operations over `Client`: `list_channels`,
  `whoami`, `get_history`, `get_channel_difference`, `upload_part`,
  `send_media`, `download_part`, `delete_messages`.
- `sync.blood` — `sync_once` (scripted `Remote` seam) and `sync_live` (live
  client): drives `tdrive.sync.SyncEngine` with history/difference fetches,
  decodes TDX1 captions into `SyncEntry` values and projects batches into
  `tdrive.projection.Projector`.
- `session.blood` — `encode_session`/`decode_session` (`TDVSESS1` record with
  the DC id, auth key, key id, session id, server salt and an explicit
  authorization flag).
- `backup.blood` — `upload_backup_file` reads a backup file, optionally seals
  it with the v1 `tdrive.crypto_stream` format, uploads it and publishes the
  TDX1 file-upload caption; `backup_caption` builds the caption.

## Usage

```blood
let conn = tdrive.tg_live.connect(ip, 443u16, dc)?
let (conn, session) = tdrive.tg_live.exchange_auth_key(move conn, now_ns, dc)?
let client = tdrive.tg_live.Client.new(move conn, move session)
let result = client.rpc(now_ns, wrapped_query)?
```

## Limitations

- Obscured2 transport is implemented in helpers but the client currently uses
  the plain abridged transport.
- No reconnect/backoff loop or live update polling yet; `sync_live` runs one
  foreground pass per call.
- `upload_backup_file` handles single-part uploads; multipart manifests are
  not published yet.
