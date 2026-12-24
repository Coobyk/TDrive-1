# tdrive.crypto_stream

TDrive v1 encrypted file stream (`TDRV1`). The format authority lives in
`src/root.blood`.

## Format

Header (64 bytes):

| Offset | Bytes | Meaning |
| ---: | ---: | --- |
| 0 | 5 | ASCII `TDRV1` |
| 5 | 1 | version, must be `1` |
| 6 | 16 | random per-file salt |
| 22 | 8 | plaintext chunk size (LE `u64`, must be `1_048_576`) |
| 30 | 34 | reserved, must be zero |

Body: zero or more chunks, each `ciphertext || 16-byte Poly1305 tag`.
Empty plaintext is the 64-byte header only. Chunk count is
`ceil(plaintext_len / 1_048_576)`; there is no trailing empty chunk.

## Key and nonce derivation (shared with `tdrive.vault`)

- File key: `HKDF-SHA256(salt, master_key, info = "tdrive/file/v1")`, where
  `salt` is the 16-byte header salt and `master_key` is the 32-byte vault
  master key. `hkdf_sha256_extract(salt, master_key)` followed by
  `hkdf_sha256_expand(..., "tdrive/file/v1", 32)`.
- Chunk nonce (96 bits): `salt[0..4] || chunk_index_be64`.
- Chunk AAD: the full 64-byte header followed by `chunk_index_be64`.
- Cipher: ChaCha20-Poly1305 (RFC 8439). The key is unique per random file
  salt, so the deterministic nonce is safe across chunks and files.

Implementations in `vault` must use the same HKDF info label and salt input.

## Public API

- `encode_header(salt) -> [u8; 64]` / `parse_header(stream) -> Header`
- `derive_file_key(master_key, salt) -> [u8; 32]`
- `chunk_nonce(salt, chunk_index) -> [u8; 12]`
- `chunk_aad(header, chunk_index) -> [u8; 72]`
- `plaintext_size(stored) -> u64` (validates the header and chunk framing)
- `stored_offset(plain_offset) -> u64` (matches `tdrive.core.stored_offset`)
- `encrypt_all(plain, master_key, salt) -> Vec<u8>`
- `decrypt_all(stored, master_key) -> Vec<u8>`
- `read_range(stored, start, len, master_key) -> Vec<u8>` — authenticates only
  the chunks intersecting the range; clamps to EOF.
- `ChunkEncoder.new(master_key, salt)`, `.header_bytes()`, `.encrypt(chunk)`
- `ChunkDecoder.new(master_key, header)`, `.decrypt(sealed_chunk)`

All failures use `tdrive.core.Error`: malformed framing is `InvalidInput`,
authentication failures (wrong key, tampered ciphertext/tag/header) are
`WrongPassword`, and oversized chunks are `TooLarge`.

Callers supply a fresh random 16-byte salt from their RNG so encryption stays
deterministic and testable (pass a fixed salt in tests).
