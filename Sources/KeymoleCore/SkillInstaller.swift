import Foundation
import Darwin

public struct SkillInstaller {
    public struct Conflict: LocalizedError {
        public let path: String
        public var errorDescription: String? {
            L("안전하지 않은 경로나 사용자 파일을 변경하지 않았습니다: ", "Refused an unsafe path or a user-owned file: ", "安全でないパスまたはユーザーファイルの変更を拒否しました: ", "已拒绝修改不安全路径或用户文件：") + path
        }
    }

    public let home: URL
    public let files: [String: String]
    public let previousFiles: [String: String]
    private let canonical = ".agents/skills/keymole"
    private let linkTarget = "../../.agents/skills/keymole"

    public init(home: URL, files: [String: String], previousFiles: [String: String]) {
        self.home = home
        self.files = files
        self.previousFiles = previousFiles
    }

    public func install() throws { _ = try perform(install: true) }
    public var isInstalled: Bool { (try? perform(install: false)) == true }

    private func perform(install: Bool) throws -> Bool {
        let root = open(home.resolvingSymlinksInPath().path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard root >= 0 else { throw Conflict(path: home.path) }
        var directories = ["": root]
        defer { for fd in directories.values { close(fd) } }
        func checkDirectory(_ fd: Int32, _ path: String) throws {
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_uid == getuid(), info.st_mode & 0o022 == 0 else {
                throw Conflict(path: path)
            }
        }
        try checkDirectory(root, home.path)
        func exists(_ parent: Int32, _ name: String) throws -> Bool {
            var info = stat()
            if fstatat(parent, name, &info, AT_SYMLINK_NOFOLLOW) == 0 { return true }
            guard errno == ENOENT else { throw Conflict(path: name) }
            return false
        }
        let hasClaude = try exists(root, ".claude")
        let paths = [".agents", ".agents/skills", canonical, canonical + "/agents"]
            + (hasClaude ? [".claude", ".claude/skills"] : [])
        for path in paths {
            let parent = (path as NSString).deletingLastPathComponent
            guard let fd = directories[parent], try exists(fd, (path as NSString).lastPathComponent) else { continue }
            let child = openat(fd, (path as NSString).lastPathComponent, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard child >= 0 else { throw Conflict(path: path) }
            directories[path] = child
            try checkDirectory(child, path)
        }
        func readFile(_ path: String) throws -> String? {
            guard let parent = directories[(path as NSString).deletingLastPathComponent] else { return nil }
            let name = (path as NSString).lastPathComponent
            guard try exists(parent, name) else { return nil }
            let fd = openat(parent, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            guard fd >= 0 else { throw Conflict(path: path) }
            defer { close(fd) }
            var info = stat()
            guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
                  info.st_uid == getuid(), info.st_nlink == 1, info.st_size <= 1_000_000 else { throw Conflict(path: path) }
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while true {
                let count = read(fd, &buffer, buffer.count)
                if count < 0 && errno == EINTR { continue }
                guard count >= 0 else { throw Conflict(path: path) }
                if count == 0 { break }
                data.append(contentsOf: buffer.prefix(count))
                guard data.count <= 1_000_000 else { throw Conflict(path: path) }
            }
            guard let text = String(data: data, encoding: .utf8) else { throw Conflict(path: path) }
            return text
        }
        var originals: [String: String] = [:]
        for name in ["SKILL.md", "agents/openai.yaml"] {
            guard let text = files[name] else { throw Conflict(path: name) }
            if let existing = try readFile(canonical + "/" + name) {
                guard existing == text || existing == previousFiles[name] else { throw Conflict(path: name) }
                originals[name] = existing
            }
        }
        if directories[canonical] != nil && originals["SKILL.md"] == nil { throw Conflict(path: canonical) }
        var hasLink = false
        if let parent = directories[".claude/skills"], try exists(parent, "keymole") {
            var buffer = [CChar](repeating: 0, count: 4096)
            let count = readlinkat(parent, "keymole", &buffer, buffer.count)
            guard count > 0, count < buffer.count,
                  String(decoding: buffer.prefix(count).map { UInt8(bitPattern: $0) }, as: UTF8.self) == linkTarget else {
                throw Conflict(path: ".claude/skills/keymole")
            }
            hasLink = true
        }
        guard install else { return originals == files && (!hasClaude || hasLink) }
        for path in paths where directories[path] == nil {
            let parent = directories[(path as NSString).deletingLastPathComponent]!
            let name = (path as NSString).lastPathComponent
            guard mkdirat(parent, name, 0o700) == 0 else { throw Conflict(path: path) }
            let fd = openat(parent, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard fd >= 0 else { throw Conflict(path: path) }
            directories[path] = fd
            try checkDirectory(fd, path)
        }
        for name in ["SKILL.md", "agents/openai.yaml"] {
            let path = canonical + "/" + name
            guard try readFile(path) == originals[name] else { throw Conflict(path: path) }
            let parent = directories[(path as NSString).deletingLastPathComponent]!
            let temporary = ".keymole-" + UUID().uuidString
            let fd = openat(parent, temporary, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
            guard fd >= 0 else { throw Conflict(path: path) }
            defer { close(fd); unlinkat(parent, temporary, 0) }
            let data = Array(files[name]!.utf8)
            var offset = 0
            while offset < data.count {
                let count = data[offset...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
                if count < 0 && errno == EINTR { continue }
                guard count > 0 else { throw Conflict(path: path) }
                offset += count
            }
            guard fsync(fd) == 0, renameat(parent, temporary, parent, (path as NSString).lastPathComponent) == 0 else {
                throw Conflict(path: path)
            }
        }
        if hasClaude && !hasLink {
            guard symlinkat(linkTarget, directories[".claude/skills"]!, "keymole") == 0 else {
                throw Conflict(path: ".claude/skills/keymole")
            }
        }
        return true
    }
}
