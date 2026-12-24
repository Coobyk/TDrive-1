# Blood workstream contract

This directory is the Blood rewrite of TDrive. It is a Blood workspace with one
package per subsystem. Every package depends on `core` (namespace `tdrive.core`),
which owns the shared domain types, limits and errors.

## Toolchain

```sh
export PATH=/home/servitrum/.blood/toolchains/v0.0.20:$PATH
export XDG_CACHE_HOME=/tmp/blood-cache
export BLOOD_CC=/tmp/blood-cc.sh
```

`BLOOD_CC` is required for Linux UI builds (it drops `-fno-gnu-inline-asm`).

Read these before writing Blood:

- `/home/servitrum/.blood/toolchains/v0.0.20/share/skill/SKILL.md`
- `/home/servitrum/.blood/toolchains/v0.0.20/share/skill/references/language.md`
- `/home/servitrum/.blood/toolchains/v0.0.20/share/skill/references/traps.md`
- `/home/servitrum/.blood/toolchains/v0.0.20/share/skill/references/errors.md`
- The working reference app at `/home/servitrum/Projects/zapfast/blood/src`

## Rules

- Own only your package directory (`blood/packages/<name>/`). Do not edit
  `core`, `workspace.blood`, another package, or any Go/frontend source.
- You may replace the placeholder `src/root.blood` and add any number of
  `.blood` files. Keep `package.blood` valid; add external `.Blood` deps only
  with `blood pkg add ...` when truly needed.
- Use `namespace tdrive.<name>` (or the namespace already in your placeholder).
- Shared types live in `blood/packages/core/src/`. Reuse them instead of
  duplicating: `Error`, `Drive`, `Folder`, `FileEntry`, `Dirent`,
  `FileRevision`, `FilePart`, `Tombstone`, `Rendition`, `Operation`, `OpType`,
  `OpOutcome`, `ByteRange`, `TransferProgress`, `GalleryItem`, `VaultConfig`,
  `BackupItem`, `MountConfig`, `UpdateManifest`, plus limits in
  `tdrive.core` (`PART_MAX_BYTES`, `MAX_FILE_BYTES`, `MAX_PARTS`,
  `encrypted_stored_size`, `stored_offset`, `normalize_path`, ...).
- Run `blood test` inside your package directory and fix all failures. Also
  run `blood check` in your package. Report exact commands and results.
- If the workspace has unrelated unfinished packages, restrict test/check to
  your own files with `blood test src/<file>.blood` and `blood check
  src/<file>.blood`; package paths must contain at least one file.
- No `/* */` comments, no `dbg` in production code, no secrets in logs.
- Do not commit, push or switch branches. Do not run destructive git commands.
- Write tests that exercise observable behavior and failure paths, not
  implementation trivia. Prefer inline `test "..."` blocks beside the code.
- Keep public APIs small and document the important entry points in a short
  `src/api.md` or header comment so the integration package can wire them.

## Integration

The root agent wires packages into `tdrive_cli` and `tdrive_ui`, runs the
workspace checks and builds, and pushes the branch. Your package must stand on
its own and compile with `blood check`.
