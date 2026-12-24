# TDrive in Blood

This directory rewrites TDrive's Go backend and Svelte frontend as a Blood
workspace. It is built and tested with Blood `0.0.20`.

The Go and Svelte implementation remains at the repository root as the
behavioural reference (and for the existing Windows/macOS/mobile packaging).

## Toolchain

```sh
export PATH=/home/servitrum/.blood/toolchains/v0.0.20:$PATH
export XDG_CACHE_HOME=/tmp/blood-cache
export BLOOD_CC=/tmp/blood-cc.sh
```

`BLOOD_CC` must drop `-fno-gnu-inline-asm` for the Linux `pkg/ui` C sources
(see the ZapFast reference at `/home/servitrum/Projects/zapfast/blood`).

## Workspace layout

Every package depends on `core` (`tdrive.core`) for the shared domain model,
limits and error codes.

| Package | Responsibility |
| --- | --- |
| `core` | Domain model, operation types, limits, paths, ranges, view models |
| `tg_protocol` | MTProto TL codec, transport framing, auth/session state, flood wait |
| `tg_client` | High-level Telegram client, retry coordinator, live updates |
| `store` | Durable local state, replay log, watermarks, snapshots and journal |
| `projection` | `ProjectFromOp`, validation, multipart and writable projection |
| `sync` | Initial scan, difference sync, live updates and backfill |
| `uploads` | Upload planning, multipart, resumable jobs and retry rules |
| `downloads` | File/folder downloads, staging and transactional publish |
| `imports` | Folder and zip/tar imports, merge/skip/retry policy |
| `vault` | Argon2id + AEAD master-key vault, leases, per-file key derivation |
| `crypto_stream` | v1 chunked encrypted stream and authenticated random access |
| `media` | Byte ranges, capability sessions, leases, player and preview state |
| `gallery` | Timeline indexing, keyset paging, anchors, bounded cache |
| `shared` | Drive membership, invites, join review, shared copies |
| `backup` | Encrypted photo/video backup ledger and queue |
| `mount_dav` | WebDAV methods, XML, path safety and locks |
| `mount_fs` | Mounted write journal/recovery, process lock, updater |
| `tdrive_cli` | CLI parser, JSON contract, exit codes, help and manifest |
| `daemon` | Local daemon framing and single-owner engine host |
| `auth` | Login/onboarding, session restore, drive encryption policy |
| `tdrive_ui` | Native Blood desktop shell, browser, activity and gallery views |
| `tdrive_engine` | Cross-package integration facade and end-to-end workflow tests |

## Build and test

```sh
cd blood
blood test
blood check

# CLI binary
blood build tdrive_cli.main -o /tmp/tdrive

# Desktop UI (needs the BLOOD_CC wrapper above)
blood build tdrive_ui.main -o /tmp/tdrive-ui
```

Run a single package's checks while iterating:

```sh
cd packages/projection
blood test
blood check
```

## Behaviour notes

- The remote operation semantics (replay log, projection validation, multipart
  manifest visibility, compare-and-swap revisions, trash/restore/hard delete,
  uncertain-send preservation) follow the architecture notes in
  `docs/architecture/`.
- The encrypted format follows the Go v1 layout: Argon2id-wrapped 32-byte
  master key, key-check marker, HKDF-SHA256 per-file key and chunked
  ChaCha20-Poly1305 with a 64-byte header.
- The CLI keeps the README's JSON envelope and exit-code contract.
- The UI is a native `pkg/ui` application over a state/effect reducer; it can
  run with in-memory sample data without a Telegram session.

## Android and mobile

`tdrive_ui` switches to a mobile shell automatically below 720 logical points:
compact top bar, full-width search, touch-sized file rows, two-column photo
grid, Activity and Settings tabs, and a bottom tab bar. Android hosts drive the
same Blood scene through `ui.android.Surface` (added as a dependency of
`tdrive_ui`).

The native `ui.android` C host and APK packaging steps are documented in
[android/README.md](android/README.md). An NDK is required to cross-compile the
APK; the mobile Blood layout itself is covered by `blood test` on a 412×915
viewport.

## Limitations

Blood is pre-alpha and its cryptography/TLS are unaudited. This rewrite is not a
production release: live Telegram MTProto authentication and a real socket
transport are represented by protocol state machines and test doubles, and the
desktop shell is exercised with in-memory data while the backend packages are
wired independently.
