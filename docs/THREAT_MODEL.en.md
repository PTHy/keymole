# Keymole threat model

[한국어](THREAT_MODEL.md)

Keymole lets an LLM agent running on the same Mac work with secrets without handling their values directly. This document describes the protections Keymole provides and where they end.

## Assets and attacker

The assets are the secret values you save. The attacker is an agent that can run arbitrary commands under your account. Attackers with administrator privileges, a Mac already compromised by malware, and Secure Enclave vulnerabilities are outside the scope of this model.

## What Keymole protects against

| Attack | Defense |
|---|---|
| Extracting a secret saved with Approval from Keychain | Keymole encrypts the value with a Secure Enclave key. Decryption requires user authentication. |
| Modifying the Keymole binary or injecting a library | The Secure Enclave enforces authentication even if the code is modified. The Hardened Runtime blocks library injection. |
| Running `run` or `apply` without approval | If any secret involved is protected, Keymole requires authentication before using its value. Denying the request stops the operation. |
| Reading a value from command output | `run` masks exact values in stdout and stderr. Using a secret with `--no-masking` requires authentication regardless of its Approval setting. If the secret was saved with Approval off, an agent can use `apply` to write the value into a file and read it back without approval. |
| Leaving values in an AI conversation | `handoff` receives values through a secure input dialog instead of arguments and prints only reference keys and instructions. |
| Intercepting keystrokes during entry | Keymole enables secure input while the secret input field has focus. |

## What Keymole cannot prevent

- **Actions taken by an approved command.** The command can write a value to a file, encode it (for example, with base64) and print it, or send it over the network. Output masking catches only exact matches.
- **Reading a file after `apply`.** The real value remains in the file as plaintext after replacement. An agent that reads the file can see the value.
- **Approving without reviewing the dialog.** The dialog shows secret names, the command, and the paths of files loaded with `--env-file`. For commands longer than 160 characters, it shows the beginning and end and omits the middle. It does not show the contents of scripts or env files.
- **Misleading requests from a replacement Keymole binary.** The requesting program supplies the text in the approval dialog. If a program running under your account replaces the installed binary and gains access through the Keychain access dialog, it can ask for approval with a harmless-looking description. Deny unexpected Keychain access requests if you did not reinstall Keymole yourself.
- **Changes to the Approval setting.** Turning Approval off in the app requires authentication, but a program under the same account can change the user preference directly. Existing secrets keep their original protection. The main panel and handoff dialog show a warning while Approval is off. Handoff captures protection at request start and requires explicit confirmation for unprotected storage.
- **Listing or revoking reference keys.** `keymole list` and `security dump-keychain` can reveal reference keys and labels, and `keymole revoke` works without approval. These operations do not reveal secret values. Keep sensitive information out of labels.
- **Who opened a `handoff` dialog.** Any program under the same account can open it. The dialog only stores a value and prints a reference key, but do not enter anything if you did not request it.
- **Secrets saved with Approval off.** Keymole stores the value directly in the login keychain. Only Keychain access controls protect it.

- **Handoff request lifetime.** Each window expires after 5 minutes without saving. Match concurrent requests using the ID in the window and stderr; the ID does not authenticate the caller. Tool cancellation and output disconnection are not detected immediately, so a window can remain until expiry. An operation that has started saving is not retroactively canceled, and output failure after saving does not undo storage.
- **Skill installation paths.** Paths below the resolved home are checked using directory descriptors and symlink rejection; only exact known distribution files are updated. This is not a sandbox against every concurrent file change or directory move by a program under the same account. Multi-file write failures can leave a partial update.

## What expiration means

The lifetime determines how long the reference key works. A value already written into a file or passed to a program does not expire when the reference key does.
