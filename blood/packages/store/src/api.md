# tdrive.store

Durable local state for TDrive's namespace and sync bookkeeping. `Store` keeps
every table in in-memory maps, indexes live children by parent and raw-message
claims by message id, and appends every mutation to an ordered journal.

## Types

- `Store`: in-memory tables, derived indexes, journal and sequence counter.
- `Snapshot`, `DriveRecord`, `FolderRecord`, `FileRecord`, `DirentRecord`,
  `RevisionRecord`, `PartRecord`, `TombstoneRecord`, `RenditionRecord`,
  `ReplayRecord`, `TamperRecord`, `OutcomeRecord`, `JoinRecord`,
  `TransferJobRecord`, `BackupRecord`, `KvRecord`: versioned JSON mirrors
  (`SNAPSHOT_VERSION = 1`).
- `JournalEntry { seq, op }`, `JournalOp`: ordered mutation log.
- `Cursor`, `ChildrenPage`, `ReplayPage`, `ResolvedPath`, `ReplayResult`,
  `TamperEvidence`, `RawClaim`, `TransferJob`.
- `MAX_PAGE_SIZE = 500`.

## Lifecycle and atomicity

- `Store.new()` creates an empty store.
- `store.begin()` returns a `Transaction { working, base }`; mutate
  `tx.working` with the normal methods, then `tx.commit()` or
  `tx.rollback()` to obtain the resulting `Store`.
- `store.write(ops)` / `store.transaction(ops)` apply a `Vec<JournalOp>`
  atomically: all succeed or the store is left unchanged.
- `store.snapshot()` / `Store.from_snapshot(move snapshot)` convert to and
  from the JSON image. `from_snapshot` rejects unknown versions.
- `store.save_snapshot(path)` / `Store.load_snapshot(path)` write/read the
  snapshot atomically via `std.sys.write_text`; corrupt JSON and unknown
  versions fail `Error.InvalidInput`.
- `store.save_journal(path)` / `Store.load_journal(path)` persist the journal;
  `store.replay_journal(entries)` applies entries in ascending `seq` order.
  `Store.load_with_journal(snapshot_path, journal_path)` combines both.
- `store.journal_entries()` returns the sequenced mutation log.

## Tables and lookups

- Drives: `put_drive`, `drive`, `drives` (personal first), `delete_drive`,
  `advance_watermark` (monotonic), `set_pts`.
- Namespace: `put_folder` / `folder` / `remove_folder`,
  `put_file` / `file` / `remove_file`, `put_dirent` / `dirent` /
  `remove_dirent`. Names are validated (no path separators or controls) and
  live siblings are unique case-insensitively via ASCII folding.
- Ordering: `children(drive_id, parent_id, after: Option<Cursor>, limit)` is
  sorted by `(name, object_id)` with an exclusive keyset cursor.
- Paths and search: `resolve_path(drive_id, path)` and `search(drive_id,
  query, limit)` (case-insensitive substring, bounded).
- Revisions: `put_revision`, `revision`, `remove_revision`, `revisions`
  (ascending, bounded).
- Multipart: `put_part`, `part`, `parts_for_upload` (ordered by part index).
- Trash: `put_tombstone`, `tombstone`, `remove_tombstone`, `unpurged_trash`
  (`purge_after > now`, newest first, bounded).
- Renditions: `put_rendition`, `rendition`, `file_renditions`.
- Replay evidence: `observe_replay` returns `.New`, `.AlreadySeen` or
  `.Tampered`; the first raw hash and operation stay canonical and tamper
  details go to `tamper_evidence` / `tamper_events`. `replay_entry`,
  `replay_entries` (ascending) and `replay_page` (keyset) read it.
- Operation outcomes: `record_outcome` is first-wins; `outcome` reads it.
- Pending joins: `put_join`, `pending_join`, `pending_joins`.
- Transfers: `put_transfer`, `transfer`, `transfers` (drive-scoped).
- Backup ledger: `put_backup`, `backup`, `backups` (drive-scoped).
- KV state: `kv_set`, `kv_get`, `kv_remove`, `kv_entries`.
- Raw-message ownership: `message_claim`, `is_message_claimed`,
  `file_uploader`, `file_owned_by`. Claims cover file bodies, revision
  bodies, multipart parts, renditions and tombstones.

## Limitations

- Name comparison uses ASCII case folding; Unicode NFC/case-fold equivalence
  (uconv/go `CanonicalNameKey`) is not implemented.
- Listing is bounded by `MAX_PAGE_SIZE`; `limit == 0` yields an empty page.
- Snapshots hold all tables in memory; there is no incremental file format.
- File I/O requires `std.sys.Fs`; the rest of the package is pure.