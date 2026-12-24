# tdrive.tg_client

Transport-agnostic Telegram client boundary for TDrive. Every operation is a
pure value transition over `Request`/`Response`; integration supplies the
network through one Blood service.

## Wire boundary

- `service Transport { fn call(request: Request) -> Response fails { TgError } }`
- `layer Transport.Offline` — always fails with a retryable transport error.
- `layer Transport.Fixed(move response: Response)` — scripted response for tests.
- `FakeBackend` — stateful in-memory backend for tests: idempotent sends keyed
  by `random_id`, newest-first history, pts differences, downloadable bodies,
  invite state, and injectable failures (`FakeBackend.inject`).

## Account

- `op_send_code`, `op_sign_in`, `op_sign_in_password`, `op_restore_session`,
  `op_who_am_i`
- `LoginState` / `LoginEvent` / `login_transition` / `login_after_error` /
  `login_after_response` keep the phone-code hash across invalid-code retries.

## Drives and sync

- `op_list_channels`, `discover_personal_drives`, `rank_personal_drives`,
  `op_lookup_personal_drive`, `op_create_personal_drive`
- `op_channel_metadata`, `op_channel_pts`
- `op_history_page` with `HistoryCursor` (newest-first, strict progress)
- `op_difference_page` with `DifferenceCursor` (`too_long` requests rescan)

## Files and writes

- `op_upload_part` / `op_upload_part_idempotent` (positive `random_id`, 512 KiB
  part validation)
- `op_download_part` (4 KiB aligned, capped at one 1 MiB Telegram block)
- `op_resend_media` (channel-only existing document send)
- `op_send_control` / `op_send_control_idempotent` (control operation messages)
- `op_delete_messages` returns deleted and already-missing IDs
- `stable_random_id(operation_id, step)` derives a stable positive 63-bit key

## Limits, retries, events, invites

- `plan_upload`, `next_upload_chunk`, `range_request`, `split_range`
- `WriteCoordinator` owns the shared longest FLOOD_WAIT deadline; message
  writes serialize, upload parts stay concurrent
- `RetryPolicy` classifies flood wait, transient transport, uncertain send,
  deleted message and file-reference refresh; `RetryState.advance` tracks
  independent flood/transient budgets
- `EventQueue` is account/drive scoped with bounded capacity, stale-pts drops,
  cancellation, and `rescope` (old-drive events are returned, not replayed)
- `InFlightOperation.verdict` rejects a drive switch before an in-flight
  operation commits
- `op_check_invite`, `op_join_by_invite`, `op_request_join`, `op_join_flow`,
  `op_list_join_requests`, `op_resolve_join_request`, plus
  `record_pending_join_check` and terminal-state helpers

## Limitations

- `stable_random_id` uses a domain-separated FNV-1a 63-bit digest, so it is
  stable within Blood but not byte-identical to the Go client's SHA-256 key.
- The transport boundary is request/response plus `PollUpdates`; the host
  runtime is responsible for feeding live update batches into `EventQueue`.
- The package models Telegram semantics; it does not open sockets, hold sessions,
  encrypt at rest, or retry on its own. The caller owns clocks, sleeps and
  durable journals.
