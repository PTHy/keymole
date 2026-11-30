# Show HN: Keymole – Give a local coding agent a reference to an API key

> Draft for publication. The repository is private while we prepare it for release.

Pasting an API key into an AI chat puts the credential in the conversation before the agent has even run a command. I built Keymole so I could enter the key in a Mac menu bar app and paste a short-lived reference into the chat.

The copied prompt asks the agent to run `keymole apply .env`. When I want the env file to keep the reference, I replace that instruction before sending it: “Put the reference in `.env`. Skip `apply` and run `keymole run --env-file .env python3 app.py`.” The CLI resolves it locally and passes the real value to the child through its environment. The file still contains the reference. Each key gets its protection policy at save time. With secondary approval enabled, decryption requires user authentication. With it disabled, the item relies on Keychain access controls.

The trust decision is still about the program you run. Keymole masks exact matches for the original value on stdout and stderr by default. An approved program can encode the value, write it to disk, or send it over the network. A separate command, `keymole apply`, deliberately writes plaintext into a file, where it persists after the reference expires.

Keymole targets macOS 14+. Installation currently requires building from source with Swift 6.2 and a recent macOS SDK. [Source installation](https://github.com/PTHy/keymole/blob/main/README.md) · [Threat model](https://github.com/PTHy/keymole/blob/main/docs/THREAT_MODEL.md)
