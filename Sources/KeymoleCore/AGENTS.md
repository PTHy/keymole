# KeymoleCore

UI-free library shared by the app and CLI. Storage, crypto, approval policy, substitution, parsing, and multi-file replacement live here and are covered by `Tests/KeymoleCoreTests/`. The CLI target still owns argument parsing, the `LAContext` prompt call, and the masked `run` pipe (`runMasked`, `forwardMasked`), which have no automated tests.

## Files

| File | Main symbols | Role |
|---|---|---|
| `RefStore.swift` | `SecretRef`, `KeymoleError`, `RefStore` | Keychain CRUD under service `keymole`, `km_` token format, lifetimes, reference substitution, the copied AI prompt |
| `GuardedValue.swift` | `GuardedValue`, `Approval` | Secure Enclave P-256 key agreement + AES-GCM for protected values; `Approval.isRequired` policy, `LAContext` approval and reason text |
| `SecretGenerator.swift` | `SecretFormat`, `SecretGenerator` | Random secret generation and length rules |
| `OutputMasker.swift` | `OutputMasker` | Masks exact secret values in `run` output |
| `EnvFile.swift` | `EnvFile.parse` | `.env` parsing for `run --env-file` (inline comments, last duplicate wins, unclosed quotes throw) |
| `FileReplacement.swift` | `FileReplacement` | `apply` file writes: stage every temp file, verify originals are unchanged, then rename |
| `HandoffRequest.swift` | `HandoffRequest` | Captured protection and lifetime, request ID, monotonic five-minute expiry and confirmation policy |
| `SkillInstaller.swift` | `SkillInstaller` | Descriptor-based skill installation, path checks and known-file conflict policy |
| `Localization.swift` | `AppLanguage` | Language setting and the reply-language line for the AI prompt |

## Compatibility rules

- Legacy `keyhole` data: `RefStore` still lists, renames, and deletes items under service `keyhole` and migrates them on rename or resolve (`migrateLegacyItem`). `GuardedValue` still decrypts the legacy marker and HKDF info. Do not remove either path without explicit approval.
- Migration must preserve creation date, lifetime, protection metadata, and the encrypted payload byte-for-byte (`MigrationTests`, `LabelTests`).
- Never downgrade protection when Secure Enclave is unavailable; fail instead.
- `OutputMasker` only matches exact values; keep `docs/THREAT_MODEL.md` in sync with its limits.

## Validation

Run `./scripts/test.sh` after any change here.
