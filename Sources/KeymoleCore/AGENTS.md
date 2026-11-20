# KeymoleCore

UI-free library shared by the app and CLI. Everything security-relevant lives here and is covered by `Tests/KeymoleCoreTests/`.

## Files

| File | Main symbols | Role |
|---|---|---|
| `RefStore.swift` | `SecretRef`, `KeymoleError`, `RefStore` | Keychain CRUD under service `keymole`, `km_` token format, lifetimes, reference substitution, the copied AI prompt |
| `GuardedValue.swift` | `GuardedValue`, `Approval` | Secure Enclave P-256 key agreement + AES-GCM for protected values; `LAContext` approval and reason text |
| `SecretGenerator.swift` | `SecretFormat`, `SecretGenerator` | Random secret generation and length rules |
| `OutputMasker.swift` | `OutputMasker` | Masks exact secret values in `run` output |
| `EnvFile.swift` | `EnvFile.parse` | `.env` parsing for `apply` |
| `Localization.swift` | `AppLanguage` | Language setting and the reply-language line for the AI prompt |

## Compatibility rules

- Legacy `keyhole` data: `RefStore` still lists, renames, and deletes items under service `keyhole` and migrates them on rename or resolve (`migrateLegacyItem`). `GuardedValue` still decrypts the legacy marker and HKDF info. Do not remove either path without explicit approval.
- Migration must preserve creation date, lifetime, protection metadata, and the encrypted payload byte-for-byte (`MigrationTests`, `LabelTests`).
- Never downgrade protection when Secure Enclave is unavailable; fail instead.
- `OutputMasker` only matches exact values; keep `docs/THREAT_MODEL.md` in sync with its limits.

## Validation

Run `./scripts/test.sh` after any change here.
