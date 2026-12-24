# tdrive.backup

Encrypted photo/video backup planning, durable ledger and queue state. The
package is pure except for `Ledger.save` / `Ledger.load`, which write and read
one versioned JSON document through `std.sys.Fs`.

## Discovery

- `discover(entries: [ScanEntry], config: DiscoveryConfig) -> DiscoveryResult`
  filters a bounded caller snapshot by selected roots, hidden/temp/system
  names, symlinks, zero-byte files and the media filter. Results are sorted by
  canonical `source_path` and carry `BackupItem` candidates.
- `content_hash_label(bytes)` hashes a byte slice for the ledger.
- `DiscoveryResult.truncated` reports whether `max_entries` or
  `max_candidates` bounded the scan.

## Ledger

- `Ledger.new(scope)` creates an empty account/drive ledger.
- `Ledger.enqueue_item(item, now)` returns `Added`, `Unchanged`, `Changed`
  (size/mtime/hash changed), `DuplicateContent` or `IgnoredSize`.
- `Ledger.recover(now)` keeps confirmed receipts, resumes `Staged` work and
  holds a leftover `Uploading` record as `Paused` with `uncertain = true`.
- `Ledger.progress()` returns per-state counts and pending/active/uploaded
  byte totals.
- `Ledger.to_json` / `from_json` and `Ledger.save` / `load` round-trip the
  versioned `LedgerDocument` (`LEDGER_VERSION = 1`) and reject corrupt or
  unknown versions.

## Queue and handoff

- `Queue.enqueue(candidates, now)` adds candidates through the ledger and
  returns an `EnqueueSummary`.
- `Queue.claim(policy, now)` validates the upload policy (encryption is
  required for photo backup) and claims one eligible item within the
  concurrency budget, returning a scoped `UploadRequest` carrying account,
  drive, destination folder and staged path. `UploadRequest.valid` and
  `UploadRequest.belongs_to(scope)` help reject a handoff after a drive switch.
- `Queue.complete(item_id, outcome, now)` applies `Receipt`, `Failed` (with
  exponential backoff and attempt limits), `Uncertain` (held for explicit
  retry) or `NotStarted` (no retry budget spent).
- `Queue.pause` / `Queue.resume` persist manual pause in the ledger; pause
  blocks new claims while `Queue.is_settled` reports when in-flight work ends.
- `Queue.retry_item`, `Queue.cancel_item` and `Queue.run_step` expose explicit
  retry, cancellation and callback-driven single-step execution.
- `restart_state(ledger, options, now)` performs restart recovery and returns
  the ledger, a fresh queue and the recovery report.
- `platform_limits(platform)` reports conservative capability metadata; it
  does not promise headless scheduling or uploads after process termination.

## Limits and limitations

- The ledger keeps all records in memory and serializes one JSON document.
- Content-hash deduplication matches queued, in-flight and completed uploads;
  uncertain, failed or paused uploads are never treated as proof the content
  reached the drive.
- Backoff is wall-clock driven by the caller's `now`; this package does not
  sleep or schedule timers.
- Cancellation of an in-flight upload holds the record as uncertain; the
  caller still owns the transport cancellation.
