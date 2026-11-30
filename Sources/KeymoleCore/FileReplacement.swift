import Foundation

public enum FileReplacement {
    public struct Item {
        public let url: URL
        public let original: String
        public let replacement: String

        public init(url: URL, original: String, replacement: String) {
            self.url = url
            self.original = original
            self.replacement = replacement
        }
    }

    public static func replace(_ items: [Item]) throws {
        var staged: [(temporary: URL, target: URL)] = []
        do {
            for item in items {
                staged.append((try stage(item.replacement, beside: item.url), item.url))
            }
            for item in items {
                let current = try String(contentsOf: item.url, encoding: .utf8)
                guard current == item.original else { throw KeymoleError.fileChanged(item.url.path) }
            }
        } catch {
            for entry in staged { unlink(entry.temporary.path) }
            throw error
        }
        for (index, entry) in staged.enumerated() {
            guard rename(entry.temporary.path, entry.target.path) == 0 else {
                let error = posixError()
                for rest in staged[index...] { unlink(rest.temporary.path) }
                throw error
            }
        }
    }

    private static func stage(_ text: String, beside url: URL) throws -> URL {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let mode = mode_t((attributes[.posixPermissions] as? NSNumber)?.uint16Value ?? 0o600) & 0o7777
        let temporary = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).keymole-\(UUID().uuidString)")
        let fd = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, mode)
        guard fd >= 0 else { throw posixError() }
        var succeeded = false
        defer {
            close(fd)
            if !succeeded { unlink(temporary.path) }
        }
        guard fchmod(fd, mode) == 0 else { throw posixError() }
        let bytes = Array(text.utf8)
        var offset = 0
        while offset < bytes.count {
            let written = bytes[offset...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
            if written == -1, errno == EINTR { continue }
            guard written > 0 else { throw posixError() }
            offset += written
        }
        guard fsync(fd) == 0 else { throw posixError() }
        succeeded = true
        return temporary
    }

    private static func posixError() -> Error {
        NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
    }
}
