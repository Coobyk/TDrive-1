# tdrive.imports API

Archive planning (`archive.blood`, `policy.blood`):

- `classify_archive(path) -> Option<ArchiveKind>` / `is_archive(path)` / `archive_folder_name(path)`
- `sanitize_archive_path(name) -> Option<str>` (relative, forward-slash, rejects traversal/absolute)
- `scan_archive(kind, data: [u8], options: ScanOptions) -> ArchiveScan fails { core.Error }`
  parses zip central-directory / tar headers (tar.gz is decompressed under a hard byte cap)
- `plan_archive(kind, data, top_name, options: ArchivePlanOptions) -> ArchivePlan fails { core.Error }`
  applies ignore policy, strips a duplicate archive root, drops empty files, enforces
  `core.exceeds_file_limit`/`core.encrypted_stored_size`, derives the folder set and reports
  admission limits, unsafe/special/malformed counts.

Folder walking (`walker.blood`):

- `plan_folder(top_name, entries: [WalkEntry], existing: [ExistingNode], options) -> FolderPlan`
  deterministic lexicographic parent-first ordering, relative paths, ignore pruning,
  matching-folder merge/reuse (`ExistingNode` with ids), `ConflictPolicy.Skip` / `.KeepBoth`
  file handling, bounded errors and admission-limit flagging.
- `resolve_folder` / `decide_file_conflict` expose the per-node decisions.

Retry report (`retry.blood`):

- `FailureCategory` + `failure_code` / `failure_retryable` / `failure_uncertain` /
  `failure_from_error`
- `retry_report(sources, failures: [UploadFailure], current: [SourceSnapshot]) -> RetryReport`
  retains only unchanged retryable original sources; uncertain outcomes are never resent and
  Skip-policy siblings wait for the uncertain original to sync.

Job state machine (`job.blood`):

- `ImportJob.new(root_name, plan)`; `start`; `begin` / `begin_batch` (per-entry `Handoff`);
  `complete(index, EntryOutcome)`; `cancel`; `progress`; `summary(fatal)`.
- `Staging.track` / `Staging.cleanup` (idempotent; cleaned when the job completes, cancels or
  fails, and reported in `ImportSummary.staging_removed`).
- `preflight(inputs, encrypted, max_items)` reports missing, empty and oversize selections.
