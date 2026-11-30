> Publication drafts for two separate posts. The repository is private during release preparation.

## r/ClaudeAI

**How I give a local coding agent an API key without pasting it into Claude**

When I paste an API key into a Claude conversation, the chat already contains the key, even if the next command fails. I built Keymole for the point where a local coding agent needs to run a program that reads a credential.

I save the key in the Mac menu bar app, then copy a prompt containing a temporary reference. The prompt asks Claude to run `keymole apply .env`. Before sending it, I replace that instruction with “Put the reference in `.env`. Skip `apply` and run `keymole run --env-file .env python3 app.py`.” The script receives the real key in its environment. The env file keeps the reference.

I still review the script before approving it. The default output filter masks only exact matches for the original key on stdout and stderr. An approved script can encode it or send it anywhere it can reach. If I ask the agent to use `keymole apply .env`, it writes the API key to disk in plaintext. A later file read can put it straight back into the conversation, even after the reference expires.

User authentication for decryption depends on enabling secondary approval when saving that key. Items saved with it off rely on Keychain access controls. Currently source installation only, for macOS 14+. [Build instructions](https://github.com/PTHy/keymole/blob/main/README.md)

## r/macapps

**Keymole, a menu bar app for using API keys with a local AI assistant**

Pasting an API key into an AI chat leaves the actual credential in the conversation. I wanted a place on my Mac to enter the key and a separate button to copy something I could share. In Keymole, Save puts the key in Keychain. Copy gives me a prompt with a reference and an expiry time.

The save-time setting matters. With secondary approval on, using the stored key requires user authentication to decrypt it. With approval off at save time, the key relies on Keychain access controls. Changing the setting later affects future saves.

The copied prompt asks the assistant to run `keymole apply .env`. To keep just the reference in the file, I change that instruction before sending it. For a Python script, I use “Leave the reference in `.env`, skip `apply`, and run `keymole run --env-file .env python3 app.py`.” The CLI masks exact matches for the original value on stdout and stderr by default. The program I approve can still encode the key or send it over the network. For software that needs a file, `keymole apply` writes plaintext there permanently. Expiry doesn't remove that copy.

The app requires macOS 14 or later. For now installation is from source with Swift 6.2 and a recent macOS SDK. [Installation and usage](https://github.com/PTHy/keymole/blob/main/README.md)
