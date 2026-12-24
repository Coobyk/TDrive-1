# tdrive.projection public API

`Projector` is an in-memory, deterministic state machine for one or more
Telegram channels. It mirrors the Go projector's namespace validation and
derived values without reading the wall clock or depending on another Blood
package.

## Ingestion

- `Projector.new()` creates an empty projector.
- `Projector.apply(op: tdrive.core.Operation) -> tdrive.core.OpOutcome`
  - Idempotent per `(channel_id, msg_id)`.
  - Writable operations (`FileCommit`, `FileReplace`, `FolderCommit`,
    `Relocate`, `TrashTree`, `HardDeleteTree`, `RestoreTree`) are also
    idempotent per `op_id`, so a repeated publication under a new message id
    resolves to the first outcome.
  - A changed raw hash for an already-seen message records tamper evidence
    while preserving the first observation.
  - Validation failures return an `OpOutcome` with `accepted == false` and a
    `rejection` reason (`code: message`); the namespace is unchanged and the
    rejection is recorded.
- `Projector.rebuild(entries: Vec<tdrive.core.ReplayEntry>) -> RebuildSummary`
  - Clears derived namespace tables and replays stored operations in
    `(channel_id, msg_id)` order.
  - Preserves replay history and tamper evidence. Repeated operations collapse
    by `op_id`.

## Reads

- `Projector.list_dir(channel_id, parent_id) -> tdrive.core.FolderContents`
- `Projector.resolve_path(channel_id, path) -> Option<tdrive.core.Dirent>`
- `Projector.search(channel_id, query, limit) -> Vec<SearchHit>`
- `Projector.get_file(channel_id, file_id) -> Option<tdrive.core.FileEntry>`
- `Projector.get_folder(channel_id, folder_id) -> Option<tdrive.core.Folder>`
- `Projector.get_dirent(channel_id, object_id) -> Option<tdrive.core.Dirent>`
- `Projector.trash_entries(channel_id) -> Vec<TrashEntry>`
- `Projector.purgeable_trash(channel_id, now) -> Vec<TrashEntry>`
- `Projector.tombstones(channel_id) -> Vec<tdrive.core.Tombstone>`
- `Projector.tamper_records(channel_id) -> Vec<TamperRecord>`
- `Projector.replay_records(channel_id) -> Vec<ReplayRecord>`
- `Projector.file_revisions(channel_id, file_id) -> Vec<StoredRevision>`
- `Projector.multipart_parts(channel_id, upload_uuid) -> Vec<tdrive.core.FilePart>`
- `Projector.encryption_config(channel_id) -> Option<EncConfigRecord>`

All read helpers are pure and deterministic. Purge timing helpers take a
caller-supplied `now` timestamp.
