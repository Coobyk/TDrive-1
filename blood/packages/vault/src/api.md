# tdrive.vault

Password vault primitives, in-memory key lifecycle, per-file key derivation,
drive policy separation and the biometric enrollment contract.

## Envelope and KDF layout

- KDF metadata is strict JSON (max 1,024 bytes): `kdf`, `memory` (KiB), `time`,
  `parallelism`, `key_len` and `salt_len`. Unknown/duplicate fields and trailing
  documents are rejected. Omitting `kdf` selects Argon2id. Serialization is
  deterministic and always emits `kdf: "argon2id"`.
- Bounds are validated before Argon2id runs: memory 16-256 MiB, iterations
  1-10, lanes 1-16, salt 16-64 bytes, key length exactly 32.
- Wrapped master key: `24-byte nonce | 32-byte ciphertext | 16-byte tag`.
- Key check: `24-byte nonce | 19-byte marker | 16-byte tag`, where the marker
  is `tdrive-key-check-v1`, encrypted under the master key with a nonce
  separate from the wrapped master key.
- ChaCha20-Poly1305 uses a 12-byte nonce derived from the stored 24-byte nonce
  as the first 12 bytes of
  `SHA-256("tdrive-vault-envelope-nonce-v1" || nonce24)`.
- Every unwrap/verification failure maps to `tdrive.core.Error.WrongPassword`;
  a wrong password is not distinguishable from tampered key material.

## Public API

### KDF parameters (`params.blood`)

- `KdfParams.default()`, `KdfParams.is_valid()`, `KdfParams.validate()`
- `KdfParams.encode()`, `KdfParams.parse(json)`
- `derive_kek(password, salt, params) -> [u8; 32]`

### Envelopes (`envelope.blood`)

- `wrap_master_key(master, kek, nonce24) -> Vec<u8>`
- `unwrap_master_key(wrapped, kek) -> [u8; 32]`
- `encode_key_check(master, nonce24) -> Vec<u8>`
- `verify_key_check(master, blob) -> bool`
- `envelope_nonce(nonce24) -> [u8; 12]`
- `wipe_bytes(bytes)`, `wipe_key(key)` (best effort)

### Session and leases (`session.blood`)

- `validate_new_password(password)`
- `validate_vault_material(config)`
- `build_vault_config(master, password, salt, params, wrap_nonce, check_nonce, hint)`
- `VaultSession.new(config)`, `.unlock(password)`, `.lock()`,
  `.change_password(current, new, new_salt, new_params, wrap_nonce, check_nonce)`,
  `.verify_key(key)`, `.loaded_key()`, `.is_unlocked()`, `.acquire_lease()`
- `KeyLease.key()`, `.is_closed()`, `.close()`

`change_password` re-wraps the same 32-byte master key under a new salt and KEK
and does not rotate the content key. The vault configuration is retained while
locked; locking zeros the in-memory master key and does not revoke leases
already handed to other consumers.

### Per-file keys (`keys.blood`)

- `derive_file_key(master, file_salt) -> Option<[u8; 32]>` (HKDF-SHA256, info
  `tdrive/file/v1`, 16-byte salt, 32-byte key)
- `encode_file_key_check(file_key, nonce24)`, `verify_file_key_check(file_key, blob)`

### Drive policy (`policy.blood`)

- `can_read_encrypted(policy_drive, active_drive, state) -> bool`
- `authorize_encrypted_read(policy_drive, active_drive, encrypted, state)`
- `authorize_encrypted_upload(policy_drive, target_drive, encrypted, state)`

Encrypted content is readable only when the active drive is the personal policy
drive and the vault is unlocked. Unencrypted reads need no vault access.

### Biometric enrollment (`biometric.blood`)

- `config_digest(canonical_config) -> [u8; 32]`
- `BiometricScope.valid()`, `.item_id()` (stable, excludes config digest),
  `.secret_digest()` (binds account, drive and config)
- `encode_biometric_secret(scope, key) -> Vec<u8>`
- `decode_biometric_secret(scope, payload) -> [u8; 32]`
- `BiometricEnrollment.new(scope)`, `.begin_prompt()`, `.cancel_pending()`,
  `.is_current_epoch(epoch)`, `.can_accept_result(epoch)`,
  `.invalidate_on_config(new_config_digest)`

The 64-byte native payload is `scope digest | 32-byte master key`. Keys and
passwords are never placed in error messages or logs.
