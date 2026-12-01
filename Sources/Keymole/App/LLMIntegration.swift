import Foundation
import KeymoleCore

enum LLMIntegration {
    struct Conflict: LocalizedError {
        let path: String
        var errorDescription: String? {
            L("직접 만든 파일이 있어 덮어쓰지 않았습니다: ", "Left an existing file you created untouched: ", "既存のユーザー作成ファイルは上書きしませんでした: ", "未覆盖您创建的现有文件：") + path
        }
    }

    private static let marker = "<!-- managed by Keymole -->"
    private static var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    static var skillDirectory: URL { home.appendingPathComponent(".agents/skills/keymole") }
    private static var claudeRoot: URL { home.appendingPathComponent(".claude") }
    private static var claudeLink: URL { claudeRoot.appendingPathComponent("skills/keymole") }
    private static let claudeLinkTarget = "../../.agents/skills/keymole"

    private static var files: [String: String] {
        ["SKILL.md": skill, "agents/openai.yaml": openAIMetadata]
    }

    static var isInstalled: Bool {
        let manager = FileManager.default
        for (name, text) in files {
            let url = skillDirectory.appendingPathComponent(name)
            guard (try? String(contentsOf: url, encoding: .utf8)) == text else { return false }
        }
        guard manager.fileExists(atPath: claudeRoot.path) else { return true }
        return (try? manager.destinationOfSymbolicLink(atPath: claudeLink.path)) == claudeLinkTarget
    }

    static func install() throws {
        let manager = FileManager.default
        let skillFile = skillDirectory.appendingPathComponent("SKILL.md")
        if manager.fileExists(atPath: skillDirectory.path) {
            let existing = try? String(contentsOf: skillFile, encoding: .utf8)
            guard existing?.contains(marker) == true else { throw Conflict(path: skillDirectory.path) }
        }
        for (name, text) in files {
            let url = skillDirectory.appendingPathComponent(name)
            try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }

        guard manager.fileExists(atPath: claudeRoot.path) else { return }
        if let destination = try? manager.destinationOfSymbolicLink(atPath: claudeLink.path) {
            if destination == claudeLinkTarget { return }
            guard claudeLink.resolvingSymlinksInPath() == skillDirectory.resolvingSymlinksInPath() else {
                throw Conflict(path: claudeLink.path)
            }
            try manager.removeItem(at: claudeLink)
        } else if manager.fileExists(atPath: claudeLink.path) {
            throw Conflict(path: claudeLink.path)
        }
        try manager.createDirectory(at: claudeLink.deletingLastPathComponent(), withIntermediateDirectories: true)
        try manager.createSymbolicLink(atPath: claudeLink.path, withDestinationPath: claudeLinkTarget)
    }

    private static let skill = """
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
