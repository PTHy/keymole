import Foundation
import Testing
@testable import KeymoleCore

@Suite struct SkillInstallerTests {
    private let files = ["SKILL.md": "<!-- managed by Keymole -->\nnew", "agents/openai.yaml": "new metadata"]
    private let previous = ["SKILL.md": "<!-- managed by Keymole -->\nold", "agents/openai.yaml": "old metadata"]

    private func withHome(_ body: (URL) throws -> Void) throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: home) }
        try body(home)
    }

    private func installer(_ home: URL) -> SkillInstaller {
        SkillInstaller(home: home, files: files, previousFiles: previous)
    }

    @Test func installsAndUpgradesKnownFilesOnly() throws {
        try withHome { home in
            try FileManager.default.createDirectory(at: home.appendingPathComponent(".claude"), withIntermediateDirectories: true)
            let old = SkillInstaller(home: home, files: previous, previousFiles: [:])
            try old.install()
            #expect(old.isInstalled)
            try installer(home).install()
            try installer(home).install()
            #expect(installer(home).isInstalled)
            let link = home.appendingPathComponent(".claude/skills/keymole")
            #expect(link.resolvingSymlinksInPath() == home.appendingPathComponent(".agents/skills/keymole").resolvingSymlinksInPath())
        }
    }

    @Test(arguments: [".agents", ".agents/skills", ".agents/skills/keymole", ".agents/skills/keymole/agents", ".claude", ".claude/skills"])
    func rejectsSymlinkDirectories(path: String) throws {
        try withHome { home in
            let target = home.appendingPathComponent("outside")
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            let sentinel = target.appendingPathComponent("openai.yaml")
            try "untouched".write(to: sentinel, atomically: true, encoding: .utf8)
            let link = home.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
            #expect(throws: SkillInstaller.Conflict.self) { try installer(home).install() }
            #expect(!installer(home).isInstalled)
            #expect(try String(contentsOf: sentinel, encoding: .utf8) == "untouched")
        }
    }

    @Test(arguments: ["SKILL.md", "agents/openai.yaml"])
    func preservesEditedFilesAndRejectsLeafLinks(name: String) throws {
        try withHome { home in
            try installer(home).install()
            let file = home.appendingPathComponent(".agents/skills/keymole/" + name)
            let edited = "<!-- managed by Keymole -->\nuser content"
            try edited.write(to: file, atomically: true, encoding: .utf8)
            #expect(throws: SkillInstaller.Conflict.self) { try installer(home).install() }
            #expect(try String(contentsOf: file, encoding: .utf8) == edited)
            try FileManager.default.removeItem(at: file)
            let target = home.appendingPathComponent("user-file")
            try edited.write(to: target, atomically: true, encoding: .utf8)
            try FileManager.default.createSymbolicLink(at: file, withDestinationURL: target)
            #expect(throws: SkillInstaller.Conflict.self) { try installer(home).install() }
            #expect(try String(contentsOf: target, encoding: .utf8) == edited)
        }
    }

    @Test func detectsClaudeConflictBeforeWritingCanonicalFiles() throws {
        try withHome { home in
            let link = home.appendingPathComponent(".claude/skills/keymole")
            try FileManager.default.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "missing-target")
            #expect(throws: SkillInstaller.Conflict.self) { try installer(home).install() }
            #expect(!FileManager.default.fileExists(atPath: home.appendingPathComponent(".agents").path))
        }
    }

    @Test func rejectsWritableParentAndHardLinkedFile() throws {
        try withHome { home in
            try installer(home).install()
            let agents = home.appendingPathComponent(".agents")
            try FileManager.default.setAttributes([.posixPermissions: 0o777], ofItemAtPath: agents.path)
            #expect(throws: SkillInstaller.Conflict.self) { try installer(home).install() }
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: agents.path)
            let file = home.appendingPathComponent(".agents/skills/keymole/agents/openai.yaml")
            try FileManager.default.linkItem(at: file, to: home.appendingPathComponent("alias"))
            #expect(throws: SkillInstaller.Conflict.self) { try installer(home).install() }
        }
    }
}
