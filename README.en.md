# Keymole

[한국어](README.md)

Keymole is a macOS menu bar app for using API keys without pasting them into an LLM chat. Save a secret to get a random reference key (`km_...`). Click the copy button to copy a prompt with the reference key and instructions for using it. The LLM sees only the reference key. `keymole apply` writes the real value into a file, and `keymole run` substitutes it just before starting a command. In Settings, choose a reference key lifetime of 1, 7, or 30 days. The default is 7 days. An expired key can no longer retrieve the value. Keymole deletes expired Keychain items when the app refreshes its list (every 30 seconds) and when you run `keymole list`.

Keymole uses only Apple frameworks (SwiftUI, Security, ServiceManagement, CryptoKit, and LocalAuthentication), with no external tools or third-party dependencies at runtime. It runs on macOS 14 Sonoma or later. Building requires Swift 6.2 and a recent macOS SDK. The app uses backgrounds and buttons supported on macOS 14.

## Installation

```bash
./scripts/install.sh
```

The installer takes these steps.

1. Builds a release with SwiftPM and copies the ad-hoc signed app, `Keymole.app`, to `/Applications`. If that folder is not writable, the installer uses `~/Applications`. Set `KEYMOLE_APP_DIR` to choose a different destination.
2. Creates the CLI symlink at `~/.local/bin/keymole`. If `~/.local/bin` is missing from your `PATH`, the installer prints instructions for adding it.
3. Installs the `keymole` skill for Claude Code and Codex. See LLM integration below.
4. Launches the app.

You can build with Command Line Tools (Swift 6.2) alone, without installing Xcode. To build just the app bundle, run `./scripts/build-app.sh`. The bundle appears at `build/Keymole.app`. Run tests with `./scripts/test.sh`. If you have installed the app and the CLI link is missing, open Settings and install it under **Terminal command**.

## Usage

On first launch, the panel opens automatically. A floating guide points to the input field, save button, and label without moving the panel contents. Click **Next** to try saving a secret, labeling it, and copying a prompt. These examples never write to Keychain or the clipboard. You can go back, advance, or skip the guide. To replay it, choose **Show guide again** in Settings. Closing and reopening the panel while the app is running preserves your place. Finishing or skipping clears all input and example data.

For the guide text and the conditions for advancing each step, see the [first-launch guide (Korean)](docs/ONBOARDING.md).

1. Click the Keymole icon in the menu bar.
2. Enter a secret and click the save icon on the right. The field shows “Saved.”
3. Optionally, enter a label directly below the field. Press Enter or move focus to save it. To edit it later, click the saved label or choose **Rename** from the reference key’s `…` menu.
4. Click the prompt icon on the right of the field. Keymole copies the reference key and instructions and displays “Prompt copied.” Paste the prompt into your AI chat.

   ```
   Use the Keymole reference key km_9pzvsCIcEWgdscHNJipWHS instead of the real secret (expires 2026-11-04 09:28 UTC).
   Write it into the file that needs the secret, confirm the file is git-ignored, then run `~/.local/bin/keymole apply <file>` to replace it with the real value.
   After replacement, do not open, print, or commit that file.
   The command may show a Touch ID or password prompt; wait for my approval. If the key expired or approval was denied, stop and tell me instead of retrying.
   Never ask me to paste the real secret value.
   Reply to me in English.
   ```

Keymole always writes the instructions in English for consistency across AI tools. The last line specifies the reply language. It requests Korean, English, Japanese, or Simplified Chinese when you select that app language. With **System**, it follows your Mac’s first preferred language, requesting Simplified Chinese for Chinese.

When the CLI is installed, the prompt uses `~/.local/bin/keymole`, so the command works even if that directory is missing from your `PATH`. Otherwise, the prompt uses the path to the app executable.

After pasting the prompt, tell the AI what you want it to do with the key. When an approval dialog appears for a protected key, check the key name, command, and env file paths. Authenticate with Touch ID or your password only if they match your request.

- The input field supports paste, select all, and arrow-key navigation. To copy or cut the value, reveal it first with the eye icon.
- Under **Language** in Settings, choose **System**, **한국어**, **English**, **日本語**, or **简体中文**. The default, **System**, follows your Mac’s first preferred language for Korean, English, Japanese, or Chinese, and uses English otherwise. Chinese is displayed in Simplified Chinese. An explicit selection overrides the system language and takes effect immediately. CLI guidance, help, and app errors follow the same setting. macOS authentication dialogs and system errors may follow the OS language.
- Click **Generate** to create a random secret. Choose its format and length in Settings.
- After saving, click **New secret** to enter another value.
- A saved key’s actions menu lets you copy its prompt, show and copy the real value, or delete it. Keymole hides a revealed value after 30 seconds. When you copy the real value, Keymole marks it so clipboard managers can skip recording it and clears it after 60 seconds if it is still on the clipboard.

## LLM integration: `keymole handoff`

Run `keymole handoff [LABEL]` to open a secure input dialog. Saving stores the value in Keychain and prints the same prompt as the app’s copy action to standard output. In Claude Code, running `!keymole handoff "OpenAI API key"` sends the output directly into the conversation without pasting. Canceling or saving an empty value stores nothing and exits with an error.

The dialog shows the Approval setting captured when the request starts. If it is off, you must check a confirmation after reading that the value will be stored as plaintext in Keychain and can be used without approval. Saving uses the protection setting and reference key lifetime captured when the request starts. The reference key lifetime is not displayed in the dialog. Protection failures never fall back to plaintext.

Each request expires after 5 minutes, closes without saving, and exits with an error. Set your AI tool’s command timeout to at least 6 minutes. For concurrent requests, match the request ID in the window with stderr. Tool cancellation and output disconnection are not detected immediately. Cancel a leftover window yourself or wait for expiry; do not enter values for a task that has ended.

Never pass a secret value as a command argument: arguments remain in AI conversations, shell history, and process listings.

Install from **LLM integration** in Settings or run `keymole install-skill`. This writes the skill to `~/.agents/skills/keymole` and creates a link at `~/.claude/skills/keymole` if `~/.claude` exists. An AI that reads the skill runs `keymole handoff` when it needs a secret instead of asking you to paste it. An existing custom skill with the same name is left untouched. After installing from a DMG, install the skill from Settings.

The installer anchors operations to the resolved home directory and rejects directory and file symlinks below it, except the Claude skill link to the exact expected target. Directories must belong to you and must not be writable by other users. Both files and Claude link conflicts are checked before writing. Only exact known distributions of the marked skill and known metadata are updated; edited files are preserved with a conflict error. Replacement uses validated directory descriptors. The whole installation is not a multi-file transaction, so an I/O failure may leave a partial update.

## Write real values into files with `keymole apply`

The LLM writes only the reference key into the file and runs `keymole apply <file>`. Keymole replaces the reference key with the real value and saves the file, so the LLM can populate the file without ever seeing the value. The replacement is permanent. The file still contains the plaintext value after the reference key expires.

- You can pass multiple files at once. If any reference key is unknown or expired, Keymole leaves every file untouched.
- Keymole stages each replacement in a temporary file beside its target, then checks whether any original changed while waiting for approval. If an original changed or a temporary file could not be written, all originals stay intact. Once those checks pass, Keymole renames the staged files into place. In the rare event that a rename fails, some files may already have been replaced.
- Output reports the number of substitutions per file without printing the real values.
- Keymole preserves the original file permissions. For a symbolic link, it updates the file the link points to.

## Run a command without changing files with `keymole run`

| Where reference keys are replaced | Example |
|---|---|
| Command argument | `keymole run curl -H "Authorization: Bearer km_..." https://...` |
| Environment variable passed as an argument | `keymole run env API_KEY=km_... python main.py` |
| Environment variable inherited from the parent shell | `API_KEY=km_... keymole run python main.py` |
| Env file | `keymole run --env-file .env npm start` with `API_KEY=km_...` in `.env` |

> **Caution.** While a process runs, other processes under the same account can see its command-line arguments with `ps`. Prefer environment variables or an env file for secrets.

Env files accept one `NAME=value` per line, optionally prefixed with `export`. Keymole skips blank lines and lines starting with `#`. Outside quotes, a `#` following whitespace starts a comment. If a name appears more than once, the last value wins. Multiline values and escape sequences such as `\n` are unsupported. An unclosed quote produces an error with the line number and prevents the command from starting.

If a command contains an unknown or expired reference key, Keymole exits with an error before starting the command. Once the command runs, Keymole returns its exit code.

When a command uses a reference key, Keymole replaces the real value in stdout and stderr with `<concealed by keymole>`. Masking connects the command’s output to pipes, which can affect color and interactive behavior. To run with unmasked output, use `keymole run --no-masking ...`. Using a secret with this option always requires approval, regardless of how the secret was stored.

## CLI

| Command | Behavior |
|---|---|
| `keymole run [--no-masking] [--env-file FILE ...] [--] COMMAND ...` | Replaces reference keys with real values and runs COMMAND. Masks the values in output by default. |
| `keymole apply FILE ...` | Permanently replaces reference keys in files with their real values. |
| `keymole new [LABEL]` | Stores a value from standard input and prints its reference key. |
| `keymole handoff [LABEL]` | Saves a value from a secure input dialog and prints the AI prompt. |
| `keymole install-skill` | Installs the `keymole` skill for Claude Code and Codex. |
| `keymole list [--json]` | Lists unexpired reference keys, their labels, and their remaining lifetimes. |
| `keymole revoke TOKEN` | Revokes a reference key immediately. |
| `keymole doctor` | Checks Secure Enclave availability, authentication methods, settings, and CLI and LLM skill installation. |
| `keymole version` | Prints the version. |

## Approval

The **Approval** switch in Settings determines how Keymole protects each secret when you save it. It is on by default. Turning it off requires Touch ID or your password, and the main panel shows a warning while it is off.

| Approval when saved | Storage | When used with `keymole run` or `keymole apply` |
|---|---|---|
| On | Encrypts the value with a Secure Enclave key | Shows the requested action and requires Touch ID or your password |
| Off | Stores the value directly in Keychain | Uses the value without approval by default |

- Each secret keeps the protection it had when saved. Changing the switch affects only future saves.
- When approval is required, Keymole asks once per invocation. The dialog shows the secret labels and requested action. Denying or canceling the request prevents the command from running and leaves files untouched.
- The decryption key stays inside the Secure Enclave and requires user authentication. Extracting the Keychain item or modifying the Keymole binary cannot yield a protected value without approval. The program requesting approval supplies the dialog text, so if the installed binary has been replaced, its description of the action cannot be trusted.
- If the Secure Enclave is unavailable, saving a protected secret fails without storing an unencrypted value. Protected secrets cannot be used where the approval dialog is unavailable, such as an SSH session.

## Storage

Keymole stores each value as a generic password in the login keychain, with `keymole` as the service, the reference key as the account, and the label as the comment. The expiration time is the Keychain item’s creation time plus the lifetime chosen when it was saved. Keymole deletes expired items when the app refreshes its list (every 30 seconds) and when you run `keymole list`. An expired reference key cannot retrieve the value, even if the app is closed and the item is still in Keychain.

Only the Keymole app that created the item is registered as a trusted app, so `keymole run` can read the item without a separate Keychain access dialog. Local builds are ad-hoc signed. If you rebuild and reinstall the app yourself and macOS asks for Keychain access, click **Always Allow** once. If you did not reinstall it, deny the request. Another program may have replaced Keymole.

While the secret input field has focus, Keymole enables macOS secure input mode (`EnableSecureEventInput`) to prevent other programs from intercepting keystrokes. It disables secure input as soon as saving locks the field or the menu closes. Apps that intercept keystrokes, such as text expanders and keyboard macro tools, may stop working while secure input is active.

## Limitations and precautions

- The LLM knows the reference key, so it can run commands that print the value, such as `keymole run echo km_...` or `keymole run printenv`. Default masking hides the exact value, but encoded values and output from `--no-masking` can enter the agent’s context.
- A file modified by `keymole apply` contains real values. If the agent reads it again with `cat` or an editing tool, includes it in `git diff`, or commits it, the values can enter the agent’s context or the repository. Add target files to `.gitignore` before applying replacements.
- Approval controls when a secret can be retrieved. An approved command can still print the value. Review the command in the dialog before approving it.
- The switch is an ordinary user preference. A program running under the same account can turn it off with `defaults write`. Secrets saved afterward will lack this protection. Previously protected secrets retain it. See the [threat model](docs/THREAT_MODEL.en.md).
- `keymole list` and `security dump-keychain` can reveal the list of reference keys. A reference key is distinct from the value it identifies. Using a protected secret still requires approval, even if the reference key is known.
- Before approving an agent’s request, review its `keymole run` invocation and any commands it plans to execute after `keymole apply`.
- Output masking catches only exact matches. An approved command can encode a value before printing it, write it to a file, or send it over the network.
- Launch at login uses `SMAppService`. Install the app in the Applications folder before enabling it. macOS may ask you to approve it under **Login Items** in System Settings.

## Build a DMG

Run `./scripts/build-dmg.sh` to build the release app and create `build/Keymole-<version>-<architecture>.dmg`. Open the DMG and drag Keymole to Applications to install it. Install the CLI under **Terminal command** and the LLM skill under **LLM integration** in the app’s settings.

The universal app includes arm64 and x86_64 slices; execution on Intel hardware has not yet been verified. Packaging also creates an identical copy named `build/Keymole.dmg`. Since `release.sh` uses this packaging step too, attach `Keymole.dmg` containing the notarized app to the GitHub Release for distribution. The landing page uses `releases/latest/download/Keymole.dmg`.

The default build uses ad-hoc signing. To sign with Developer ID and notarize for external distribution, set `KEYMOLE_SIGN_IDENTITY` and `KEYMOLE_NOTARY_PROFILE`, then run `./scripts/release.sh`.

## Compatibility with existing Keyhole data

The bundle ID is `com.eoadal.keymole`, the Keychain service is `keymole`, and the reference key prefix is `km_`. On first launch, Keymole copies all settings from the previous bundle ID `local.keymole.Keymole` and four settings from `local.keyhole.Keyhole`. Launch at login is tied to the bundle ID and must be enabled again. The list includes items from the old `keyhole` service. When you read a value or save a label, Keymole migrates the item to the new service, preserving its payload and creation time. Existing `kh_` reference keys and the old encryption format remain readable. New values use the Keymole encryption identifier.

If the old CLI symlink exists, the installer also points `keyhole` to the new executable so existing prompts keep working. Because the app name and signature have changed, macOS may ask you to allow access to old items again. You may need to set up launch at login again in the new app.

## License

Keymole is distributed under the [MIT License](LICENSE).
