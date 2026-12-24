# tdrive.auth public API

All types live in `namespace tdrive.auth`; shared state uses `tdrive.core`
(`AuthState`, `Credentials`, `User`, `VaultStatus`, `VaultState`).

## Onboarding

- `CredentialStore`, `credential_view`, `save_credentials`,
  `stored_credentials_valid`, `verify_stored_api_hash`, `clear_credentials`.
  The store keeps only a SHA-256 digest of the API hash; `redact_credentials`
  and `credential_view` never return it.
- `AuthMachine`, `new_machine`, `start_with_credentials`, `start_from_store`,
  `request_code`, `resend_code`, `require_password`, `submit_code`,
  `submit_password`, `retry_after_failure`, `cancel_login`, `sign_out_machine`.
  `AuthState` progresses `Unconfigured -> WaitingPhone -> WaitingCode ->
  WaitingPassword -> SignedIn`; wrong codes/passwords stay retryable until the
  attempt cap, expiry is terminal, and `AuthEvent`/`event_name` carry fixed
  labels with no secret payload.

## Session and logout

- `SessionStore`, `save_session`, `validate_session`, `restore_session`,
  `clear_session`, `switch_account`, `session_matches`. Restore signs in
  without prompting and rejects expired, malformed or other-account records.
- `LocalJournal`, `journal_add`, `PendingWork`, `LogoutOptions`,
  `begin_logout`, `retry_logout_cleanup`. Logout drains pending work, cancels
  the lifecycle epoch, clears the session and journal and removes biometric
  enrollment. Any failed step leaves `cleanup_pending` and `retryable` set;
  retry resumes only unfinished steps.

## Personal drive

- `OwnedChannel`, `DriveCandidate`, `PersonalDriveSetup`,
  `prepare_drive_setup`, `rank_channels`, `discover_drive_candidates`,
  `select_existing_drive`, `begin_create_drive`, `commit_created_drive`,
  `create_empty_drive`, `setup_summary`. Ranking recommends only a default
  `TDrive`-titled channel, and creation retains a pending channel so a retry
  adopts it instead of creating a duplicate.

## Encryption policy and biometrics

- `VaultPolicy`, `new_vault_policy`, `vault_status`, `status_for_drive`,
  `setup_password`, `unlock_vault`, `lock_vault`, `change_password`,
  `after_restart`, `mark_backgrounded`. All mutations require a ready
  `BackendStartup`; while starting they record a pending action and fail with
  `BackendNotReady`. `status_for_drive` only reports encryption for the
  personal drive, never the browsed shared drive.
- `BiometricScope`, `BiometricState`, `biometric_scope_valid`,
  `biometric_item_id`, `biometric_scope_digest`, `begin_biometric_enrollment`,
  `complete_biometric_enrollment`, `enroll_biometric`, `begin_biometric_unlock`,
  `complete_biometric_unlock`, `biometric_delete`, `biometric_status`.
  Enrollment verifies the password afresh even while the vault is locked.
  Lock, backgrounding and logout advance the cancellation epoch so in-flight
  requests fail with `BiometricCancelled`. A failed native deletion leaves
  logout cleanup pending.

## Startup readiness

- `BackendStartup`, `StartupPhase`, `StartupEvent`, `begin_wait`,
  `current_wait_outcome`, `publish_startup`, `fail_startup`, `cancel_startup`,
  `emit_login_success`, `set_active_account`, `is_backend_ready`.
  Login-success events emitted during startup are queued per account and are
  resumed only by `publish_startup`. Failure or cancellation drops queued
  events and releases waiters with the matching outcome.
