# Keymole

Keymole is a macOS menu bar app and CLI for storing secrets in Keychain and giving AI tools reference keys instead of raw values.

## Working conventions

- Respond to the user in Korean. Use Korean commit messages with `Add:`, `Fix:`, `Refactor:`, `Docs:`, `Etc:`, or `Chore:` prefixes.
- Locate relevant symbols with `rg`, then read narrow source ranges before editing. Keep changes within the requested scope.
- Base plans on source and settings you have inspected. Mark unverified assumptions and explain how to check them. Confirm a plan before large changes.
- Do not add unused abstractions, dependencies, comments, or speculative compatibility code.
- Before configuring, changing, or removing a branch upstream, show the current branch, current upstream, and exact proposed remote/branch, and obtain explicit approval. A push can use an explicit refspec without configuring upstream.

## Layout

- `Sources/Keymole/`: App target (AppKit lifecycle, panels, SwiftUI views, secure input, settings, CLI). Structure and panel flow: `Sources/Keymole/AGENTS.md`.
- `Sources/KeymoleCore/`: Keychain references, Secure Enclave encryption, approval, generation, masking, env parsing. File map and compatibility rules: `Sources/KeymoleCore/AGENTS.md`.
- `Tests/KeymoleCoreTests/`: Swift Testing coverage, including legacy item migration.
- `Resources/`: Bundle metadata and the selected mole icon.
- `scripts/`: Build, test, local installation, DMG packaging, and notarized releases.
- `docs/THREAT_MODEL.md`: Security guarantees and limitations. Keep user instructions in `README.md` consistent with implemented behavior. Update the Korean and English editions of each document together.
- `docs/ONBOARDING.md`: Approved guide copy and progression rules. Keep it aligned with `GuideStep.message` and README usage instructions.

## Compatibility and behavior

- Minimum runtime: macOS 14 Sonoma. Keep `Package.swift` and `LSMinimumSystemVersion` in `Resources/Info.plist` aligned. Use availability checks for newer APIs.
- Build tools: Swift 6.2 and a recent macOS SDK. Build scripts combine arm64 and x86_64 into a universal app and DMG. Verify both slices with lipo; Intel hardware execution is not yet verified.
- Current identifiers: app `Keymole`, CLI `keymole`, bundle `com.eoadal.keymole`, Keychain service `keymole`, reference prefix `km_`.
- Existing Keyhole identifiers appear only for data, settings, encryption, and installation compatibility. Preserve this behavior unless the user explicitly authorizes dropping it. Keep creation dates, lifetimes, protection metadata, and encrypted payloads intact during metadata migration.
- Saving and copying are separate actions. Prompt copying includes references and instructions, never the secret. Hidden input cannot be copied or cut. A label saves on Enter or focus loss; clicking the saved label or choosing the list row's rename action edits it again.
- First launch opens the panel and shows the coach bubble in a separate child panel, anchored to the current control. The guide must not change the main panel's layout or close it when guide buttons receive focus. Preserve previous/next/skip controls and settings replay. Every step must advance with Next alone, simulating save, label, and copy states without Keychain or clipboard writes. Completing or skipping clears all input and demo state; do not restore previous drafts. Keep guide copy to one or two lines; guide completion is stored in `didCompleteGuide`.
- UI, CLI, and error text go through `L(ko, en, ja, zhHans)` and follow the `appLanguage` setting (`system`, `ko`, `en`, `ja`, `zh-Hans`; system follows the first preferred language for Korean, English, Japanese, or Chinese, otherwise English; Chinese uses Simplified Chinese). The copied AI prompt stays in English and ends with an explicit reply-language line from `AppLanguage.replyLanguageName`.
- Use disposable test secrets and clean up only those test items. Do not print, dump, or commit real secrets, Keychain payloads, populated env files, signing credentials, or authentication tokens.
- Handoff snapshots protection and lifetime at request start, shows that protection state, and requires explicit confirmation for unprotected saves. Requests expire after five minutes and show an ID in the window and stderr; tool timeouts must exceed this deadline. Do not imply immediate caller cancellation detection.
- Skill installation must reject symlinks below the resolved home except the exact Claude link, validate conflicts before file writes, and preserve edited files. Use directory descriptors for writes and temporary homes for installer tests.
- Protected values require user presence. Do not bypass approval or silently downgrade protection when Secure Enclave is unavailable.
- `apply` writes plaintext into files. Output masking protects exact values only; preserve the limits documented in the threat model.

## Validation and delivery

- Run `./scripts/test.sh` for core, CLI, storage, or migration changes. This wrapper also supports Command Line Tools installations.
- Run `./scripts/build-app.sh` for release app compilation and signing; output: `build/Keymole.app`.
- Run `./scripts/build-dmg.sh` to build and package a DMG, or pass `--skip-build` to package the existing app. Verify bundle metadata and signatures when changing packaging.
- Run `git diff --check` and `bash -n` on changed shell scripts. Use focused validation for reversible UI-only edits.
- `./scripts/install.sh` replaces the installed app, creates the local CLI link, and launches the app. Run it when installation is part of the requested task.
- Local builds are ad-hoc signed unless `KEYMOLE_SIGN_IDENTITY` is set. `./scripts/release.sh` requires that identity and `KEYMOLE_NOTARY_PROFILE` for notarization. Never claim notarization or older-macOS runtime verification without performing it.
- Keep build artifacts and browser traces out of commits. Report what was verified and any remaining platform or distribution limits.
