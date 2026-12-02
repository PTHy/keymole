import Foundation
import KeymoleCore

enum LLMIntegration {
    private static let marker = "<!-- managed by Keymole -->"
    private static var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    static var skillDirectory: URL { home.appendingPathComponent(".agents/skills/keymole") }
    private static var installer: SkillInstaller {
        SkillInstaller(home: home,
                       files: ["SKILL.md": skill, "agents/openai.yaml": openAIMetadata],
                       previousFiles: ["SKILL.md": previousSkill, "agents/openai.yaml": openAIMetadata])
    }
    static var isInstalled: Bool { installer.isInstalled }
    static func install() throws { try installer.install() }

    private static var skill: String {
        previousSkill.replacingOccurrences(
            of: "The command waits until they save or cancel, so give it a timeout of at least 5 minutes if your shell tool has one.",
            with: "The window shows the protection setting fixed for this request; saving without approval protection requires an explicit confirmation. Each request expires after 5 minutes with an error and no save, so give your shell tool a timeout of at least 6 minutes. The window and stderr show the same request ID to distinguish concurrent requests. Tool cancellation is not detected immediately: cancel the matching window if it remains open, or wait for expiry."
        ).replacingOccurrences(of: "(cancelled or empty)", with: "(cancelled, expired, or empty)")
    }

    private static let previousSkill = """
    ---
    name: keymole
    description: Get secrets (API keys, tokens, passwords, credentials, .env values) from the user through Keymole without ever seeing the value. Use whenever a task needs a secret, the user mentions an API key, token, password, or credential, or you would otherwise ask the user to paste a secret.
    ---
    \(marker)

    # Keymole

    Keymole stores secrets in the macOS Keychain and gives you a reference key (`km_...`) instead of the real value.

    ## Getting a secret

    1. Run `keymole handoff "<short label>"`, for example `keymole handoff "OpenAI API key"`. If `keymole` is not on PATH, use `~/.local/bin/keymole`.
    2. A secure input window opens on the user's screen. Tell the user to enter the value there. The command waits until they save or cancel, so give it a timeout of at least 5 minutes if your shell tool has one.
    3. On success it prints a reference key and instructions. Follow those instructions exactly.
    4. If it exits with an error (cancelled or empty), stop and tell the user. Do not retry on your own.

    ## Rules

    - Never ask the user to paste a secret into the chat, and never put a secret value in a command argument.
    - Run `keymole list` to see unexpired reference keys and their labels. Reuse a matching key instead of asking again.
    - Touch ID or password prompts belong to the user. Wait for their approval.
    - After `keymole apply` writes real values into a file, do not open, print, or commit that file.

    """

    private static let openAIMetadata = """
    interface:
      display_name: "Keymole"
      short_description: "Get secrets from the user without seeing them"
      default_prompt: "Use $keymole to get the API key this task needs."

    """
}
