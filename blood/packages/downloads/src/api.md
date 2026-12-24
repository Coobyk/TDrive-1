# tdrive.downloads

File and recursive folder download planning, chunked resumable fetch,
destination conflict policy, partial failure reporting and transactional
publication. Shared domain errors and transfer progress come from
`tdrive.core`.

## Planning (`plan.blood`)

- `PlanLimits { max_entries, max_depth }` (defaults 100,000 and 64)
- `TreeEntry { relative_path, size, is_folder }`
- `DownloadPlan { kind, root_name, directories, files, total_bytes }`
- `DownloadTarget.File { remote_path, size }` /
  `DownloadTarget.Folder { remote_path, entries }`
- `plan_download(target, limits) -> DownloadPlan fails { tdrive.core.Error }`
- `plan_file(remote_path, size)`, `plan_folder(remote_path, entries, limits)`
- `safe_remote_path(path) -> str`, `relative_path_depth(path, limits)`

Remote paths are normalized through `tdrive.core.normalize_path` after
traversal is rejected. Relative tree paths must stay within the destination
root: absolute paths, `..`, empty segments, control bytes, duplicate
case-insensitive paths, missing parents, excess depth and excess entry count
all fail before any transfer starts. Plans are parent-first and deterministic.

## Chunked fetch (`transfer.blood`)

- `ByteSource.read_range(offset, length)` — caller-supplied remote reads.
- `ChunkWriter.write_chunk(offset, data)` — staging write destination.
- `FetchObserver` — clock (`now_ms`), progress delivery and cancellation.
- `FetchOptions { id, name, total_bytes, expected_hash, chunk_bytes, max_retries }`
- `Checkpoint { offset, chunk_index, complete }`
- `FetchReport { progress, checkpoint, digest, hash_verified, complete, error }`
- `fetch_chunks(source, writer, options, start, observer) -> FetchReport`
- `effective_chunk_bytes(requested)`, `compute_speed_bps(bytes, start, now)`
- Test doubles: `MemorySource`, `MemoryWriter`, `RecordingObserver`,
  `NoObserver`.

Chunk size is clamped to `MAX_CHUNK_BYTES` (4 MiB). Retries only follow
`failure_retryable`; cancellation stops before the next read. The checkpoint
advances after the chunk is written. Completion verifies total length and,
when resuming from offset zero, the optional expected BLAKE3 hex digest. A
resumed transfer cannot reconstruct the prefix hash and reports
`hash_verified = false`; the length is still verified.

## Conflicts (`conflict.blood`)

- `FolderConflict { Skip, Overwrite, Rename }`
- `ConflictAction { Proceed, Skip, Overwrite, RenameTo(str) }`
- `resolve_root_conflict(root_name, existing, policy)`
- `resolve_file_conflict(relative_path, exists, policy, siblings)`

Rename appends ` (n)` before the extension and compares names
case-insensitively.

## Folder job (`job.blood`)

- `EntryStatus`, `EntryFailure`, `FolderReport`
- `FolderJob.new(plan, policy)`, `.begin(index)`, `.complete(index, bytes)`,
  `.skip(index)`, `.fail(index, error)`, `.cancel()`, `.progress()`, `.summary()`

Individual failures do not abort remaining files. The final report carries
each failed path with its stable failure kind and retryability. Cancellation
marks unfinished entries cancelled.

## Publication (`publish.blood`)

- `PublishOptions { allow_overwrite, expected_size }`
- `PublishResult { status, rolled_back, staging_removed, message, error }`
- `publish_staged_file(staging_path, final_path, options) needs { std.sys.Fs }`
- `publish_staged_folder(staging_path, final_path, options) needs { std.sys.Fs }`
- `cleanup_staging(path, is_folder) -> bool needs { std.sys.Fs }`

Publication verifies that staging has the expected kind and length, then
renames it into place. An existing destination is a conflict unless
`allow_overwrite` is set; replacement moves the destination to
`<final>.tdrive-backup` and restores it if the final rename fails. Staging is
removed on every conflict or failure outcome.

## Errors (`errors.blood`)

- `FailureKind`, `failure_code(kind)`, `failure_retryable(kind)`
- `classify_error(error)`, `error_retryable(error)`

Cancellation, timeout and network failures retry or resume; verification,
conflict, disk and invalid-input failures do not.
