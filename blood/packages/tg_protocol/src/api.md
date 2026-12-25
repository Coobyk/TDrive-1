# tdrive.tg_protocol

Telegram MTProto wire layer. Pure byte transforms and state machines; no
sockets, timers or logging. Shared errors use `tdrive.core.Error`.

## TL serialization (`tl.blood`)

- Writers take `mut std.bytes.Bytes`: `write_u32`, `write_i32`, `write_u64`,
  `write_i64`, `write_int128(Int128)`, `write_int256(Int256)`,
  `write_boxed_id`, `write_vector_header(count)`, `write_tl_bytes`,
  `write_tl_string`.
- `TlReader.new(data)` is a bounds-checked cursor: `read_u32/i32/u64/i64`,
  `read_int128/int256`, `read_boxed_id`, `read_vector_len`,
  `read_bytes`, `read_string`, `read_exact`, `remaining`.
- `TL_VECTOR_CONSTRUCTOR = 0x1cb5c415`; strings >= 254 bytes use `0xfe` plus a
  24-bit little-endian length. Padding must be zero or the read fails.

## Transport (`transport.blood`)

- `TransportKind { Abridged, Intermediate, Full }`.
- `encode_abridged_frame`, `encode_intermediate_frame`, `encode_full_frame`,
  `encode_frame(kind, payload)` produce standalone frames including markers.
- `StreamDecoder.new(kind, max_frame)` + `.push(data) -> Vec<Vec<u8>>` accepts
  arbitrary TCP splits; `.try_marker`, `.next_frame`, `.buffered`, `.compact`
  expose the steps. Bad markers, zero-length frames and frames above
  `max_frame` fail `tdrive.core.Error.Protocol`.
- Obfuscated2: `decode_obfuscated2(64 bytes) -> Obfuscated2Header`,
  `build_obfuscated2(entropy, kind, dc_id)` (deterministic, rejects the
  reserved prefixes and `.Full`), and `header.keys()` returning
  `Obfuscated2Keys { encrypt_key, encrypt_iv, decrypt_key, decrypt_iv }`.

## Envelopes, containers and RPC (`envelope.blood`)

- `MessageEnvelope`, `encode_envelope`, `decode_envelope`.
- `MessageIdGenerator.new/.next(now_secs)`, `is_content_related`.
- `ContainerItem`, `encode_container`, `decode_container` (`0x73f1f8dc`).
- `RpcResult`, `encode_rpc_result`, `decode_rpc_result` (`0xf35c6d01`).
- `RpcError`, `encode_rpc_error`, `decode_rpc_error` (`0x2144ca19`).
- `parse_flood_wait(message) -> Option<u64>` for `FLOOD_WAIT_x` and
  `FLOOD_PREMIUM_WAIT_x`; `RpcError.flood_wait_seconds`, `.is_flood_wait`,
  `.to_core()`.
- Idempotency: `stable_random_id(operation_id, step)`, `positive_random_id(8
  bytes)`, `is_valid_random_id`, `validate_idempotency_key`.
- `Dc { id, kind }`, `DcKind { Production, Test }`.

## Authentication and sessions (`auth.blood`)

- `AuthFlow.new()` with `AuthStage { Idle, AwaitingCode, AwaitingPassword,
  Authorized, Failed }`.
- Feed `AuthInput` events through `flow.apply(input) -> AuthAction`:
  `RequestCode`, `CodeSent`, `SignIn`, `CodeAccepted`, `PasswordRequired`,
  `CheckPassword`, `PasswordAccepted`, `Resend`, `Tick`, `Failed`.
  Actions: `SendCode`, `SubmitCode`, `CheckPassword`, `Authorized` or `None`.
- Code and password deadlines default to 300 s; `Resend` is capped at
  `MAX_CODE_RESENDS = 3` and then fails with `resend_exhausted`.
- `AuthFlow.summary()` returns only the stage name (no credentials).
- DH/key state: `AuthKeyState.new`, `.set_params`, `.derive`,
  `.ready`, `deterministic_auth_key(seed)` and `auth_key_id(key)`.
- Persistence: `SessionState.new(dc_id, auth_key_id, entropy, user_id, now)`,
  `encode_session`/`decode_session` using a versioned `TDSESS01` record.
  Auth key bytes are not part of the session record. The auth-key id is a
  SHA-256-derived fingerprint because `std.crypto` has no SHA-1.

## Constructor builders (`constructors.blood`)

Hex ids in `STANDARD_CONSTRUCTORS` are constants; each request has an
`encode_*` and `decode_*` pair:

- `auth.sendCode` (`0xa677244f`, with `encode_code_settings`)
- `auth.signIn` (`0x8d52a951`, phone-code flag 0)
- `auth.checkPassword` (`0xd18b4d16`, `inputCheckPasswordSRP`)
- `upload.saveFilePart` (`0xb304a621`)
- `upload.saveBigFilePart` (`0xde7b673d`)
- `messages.sendMedia` (`0x0330e77f`, with `InputFile` + uploaded document
  media and the supported flags 5/6/7/14/16)
- `messages.getHistory` (`0x4423e6c5`)
- `channels.getMessages` (`0xad8c9a23`)
- `channels.getDifference` (`0x03173d78`, wire name
  `updates.getChannelDifference`)
- `channels.joinChannel` (`0x24b524c5`)
- `parse_bool_result` for `boolTrue`/`boolFalse`.

## Limitations

- No AES-CTR/AES-IGE encryption: `Obfuscated2Header.keys()` derives key/iv
  material and leaves ciphertext handling to the caller.
- No SHA-1, so the auth key id uses a SHA-256-derived 64-bit fingerprint.
- `messages.sendMedia` only models `inputMediaUploadedDocument` with a single
  filename attribute; other media/flag combinations are rejected by the
  decoder.
- `updates.getChannelDifference` uses the empty channel-messages filter.
- The transport decoder does not perform MTProto's initial `ReReqPQ` handshake
  or TCP keepalive.

## Live transport primitives (new)

- `aes.blood` — pure-Blood AES-128/256 block cipher with IGE and big-endian
  CTR modes (`encrypt_block`, `decrypt_block`, `ige_encrypt`, `ige_decrypt`,
  `ctr_xor`). Tested against FIPS-197 and the IGE/CTR reference vectors.
- `crypto.blood` — auth-key exchange crypto: bigint `mod_pow`, big-endian
  conversion, `RSA_MODULUS_0/1` with fingerprints, `rsa_pad_encrypt_with`,
  `exchange_keys`, `nonce_hash1`, `server_salt`, and exchange-answer
  encrypt/decrypt.
- `handshake.blood` — unencrypted MTProto envelopes, `req_pq_multi`,
  `resPQ`, `p_q_inner_data_dc`, `req_DH_params`, `server_DH_params_ok`,
  `server_DH_inner_data`, `set_client_DH_params`, `dh_gen_*`, and deterministic
  `decompose_pq`.
- `mtproto_cipher.blood` — MTProto 2.0 message key/KDF derivation, encrypted
  message construction and verification.
