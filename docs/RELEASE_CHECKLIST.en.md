# Preparing macOS distribution

[한국어](RELEASE_CHECKLIST.md)

## Git and sensitive data

Run from the repository root in a new clone or development environment:

```sh
python3 scripts/setup-git-safety.py
python3 scripts/check-secrets.py --staged
python3 scripts/test-git-safety.py
```

Setup installs hooks in Git metadata shared by all worktrees. Existing hooks and edited hooks are not overwritten automatically. The pre-commit hook checks the complete index; the pre-push hook also checks unpublished commits. A missing scanner or a failed download or scan blocks the operation. Raw values and matching source context are never printed.

Keep env files, signing keys and certificates, authentication profiles, build products, local agent material and captures out of Git. `.gitignore` does not remove values from published history. Revoke and replace any real credential that entered history. Pattern scanning and GitHub push protection are safeguards, not guarantees against every arbitrary secret or intentional bypass.

## Build validation

```sh
./scripts/test.sh
./scripts/build-app.sh
lipo -archs build/Keymole.app/Contents/MacOS/Keymole
codesign --verify --deep --strict build/Keymole.app
./scripts/build-dmg.sh --skip-build
```

Products are written to `build/`. Verify both arm64 and x86_64 slices. Without a signing identity, the app is ad-hoc signed, not Developer ID signed or notarized for distribution. Execution on Intel hardware needs separate validation.

## Developer ID signing and notarization

1. Complete Apple Developer Program enrollment and payment, then verify membership approval.
2. Prepare a Developer ID Application certificate with its private key on this Mac. Do not put private keys or exported certificates in the repository.
3. Set `KEYMOLE_SIGN_IDENTITY` to the certificate name and `KEYMOLE_NOTARY_PROFILE` to a notarytool profile stored in Keychain. Keep authentication material in Keychain; do not pass passwords or API private keys through code, documentation, or command arguments.
4. Run `./scripts/release.sh` for tests, a universal build, app notarization and stapling, Gatekeeper validation, and DMG packaging.
5. Validate notarization, installation and launch before attaching `build/Keymole.dmg` to a GitHub Release. Check actual published releases immediately before choosing a version or tag.
6. After checking the public DMG URL, run `python3 site/set-install-mode.py dmg` to update all four landing pages. Keep source-install links until then.

The current script notarizes and staples the app, then packages that app in a DMG. Do not publish the development DMG produced before a Developer ID identity is available as the final distribution artifact.

References: [Apple enrollment requirements](https://developer.apple.com/programs/enroll/), [GitHub repository security settings](https://docs.github.com/en/rest/repos/repos#update-a-repository).
