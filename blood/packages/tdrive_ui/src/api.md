# tdrive_ui public API

The desktop shell is a pure reducer (`State`, `Msg`, `Effects`) plus a `draw`
function over `ui.app.run`.

## Entry points

- `tdrive_ui.main() -> u8` — opens the native window. `0` clean exit, `2` if the
  window cannot be opened. It restores the saved theme, forks the live Telegram
  worker in `tdrive_ui.live` and starts at the sign-in screen.
- `tdrive_ui.view.draw(s: tdrive_ui.state.State, mut v: ui.View<tdrive_ui.state.Msg>)`
  — renders auth, vault unlock, the three-pane browser, gallery, activity,
  settings, details, dialogs and toasts.
- `tdrive_ui.state.update(mut s: tdrive_ui.state.State, move msg: Msg) -> Effects`
  — the pure reducer. It mutates presentation state and returns integration
  intents in `Effects`; it performs no I/O.
- `tdrive_ui.sample.sample_state() -> State` — sample drives, folders, files,
  transfers and gallery items (used by tests and previews).
- `tdrive_ui.live` — the background worker: queues commands, owns the MTProto
  connection/session/projector and publishes login, drive, listing, gallery and
  search events.
- `tdrive_ui.desktop` — glue between reducer effects and worker commands, plus
  theme preference persistence (`load_theme` / `save_theme`).

## Screens

`tdrive_ui.state.screen(s)` derives one of `Startup`, `SignIn`, `VaultUnlock`
or `Main` from `AuthState` and `VaultStatus`.

## Effects

`Effects` carries integration intents for the host: `load` (folder request),
`auth_start` / `auth_code_submit` / `auth_password_submit`, `sign_out`,
`refresh`, `vault_unlock`, `search`, `retry`, `cancel`, `begin_upload`,
`create_folder`, `rename`, `delete`, `join`, `gallery_load`, `preview`,
`save_prefs` and `quit`.

## Navigation and data helpers

- `tdrive_ui.state.breadcrumb(path) -> Vec<Crumb>` builds root-to-leaf crumbs.
- `visible_entries(s)` filters the active drive by folder, search and sort.
- `go_to`, `open_folder`, `go_back`, `go_forward`, `go_parent` maintain path
  history and reset selection.
- `gallery_page_items(s)` and `gallery_total_pages(s)` page the timeline.

## Keyboard

Up/Down move selection, Enter opens a folder or previews a file, Backspace goes
to the parent folder, Delete asks for confirmation, Alt+Left/Right walk history
and Cmd+N opens the new-folder dialog.
