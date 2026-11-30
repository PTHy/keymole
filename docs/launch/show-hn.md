# Show HN: Keymole – Give a local coding agent a reference to an API key

> Draft for publication. The repository is private while we prepare it for release.

Pasting an API key into an AI chat puts the credential in the conversation before the agent has even run a command. I built Keymole so I could enter the key in a Mac menu bar app and paste a short-lived reference into the chat.

I paste the copied prompt as it is. The agent writes the reference into `.env` and runs `keymole apply .env` to replace it with the real value. If I want to keep real values out of files, I can instead ask the agent to use `keymole run --env-file .env python3 app.py`. That method leaves the reference in the file and passes the value to the child through its environment. Each key gets its protection policy at save time. With secondary approval enabled, decryption requires user authentication. With it disabled, the item relies on Keychain access controls.

The trust decision is still about the program you run. `keymole run` masks exact matches for the original value on stdout and stderr by default. An approved program can encode the value, write it to disk, or send it over the network. `keymole apply` writes plaintext into a file, where it persists after the reference expires.

Keymole targets macOS 14+. Installation currently requires building from source with Swift 6.2 and a recent macOS SDK. [Source installation](https://github.com/PTHy/keymole/blob/main/README.md) · [Threat model](https://github.com/PTHy/keymole/blob/main/docs/THREAT_MODEL.md)
