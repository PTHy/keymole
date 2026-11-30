import Foundation

public enum EnvFile {
    public static func parse(_ text: String, path: String = ".env") throws -> [(String, String)] {
        var entries: [(String, String)] = []
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        for (index, rawLine) in lines.enumerated() {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            if line.hasPrefix("export"), let next = line.dropFirst(6).first, next == " " || next == "\t" {
                line = line.dropFirst(6).trimmingCharacters(in: .whitespaces)
            }
            guard let eq = line.firstIndex(of: "=") else { continue }
            let name = line[..<eq].trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            guard let value = parseValue(line[line.index(after: eq)...]) else {
                throw KeymoleError.invalidEnvLine(path: path, line: index + 1)
            }
            entries.removeAll { $0.0 == name }
            entries.append((name, value))
        }
        return entries
    }

    private static func parseValue(_ raw: Substring) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if let quote = trimmed.first, quote == "\"" || quote == "'" {
            let body = trimmed.dropFirst()
            guard let close = body.firstIndex(of: quote) else { return nil }
            let rest = body[body.index(after: close)...].trimmingCharacters(in: .whitespaces)
            guard rest.isEmpty || rest.hasPrefix("#") else { return nil }
            return String(body[..<close])
        }
        var previous: Character?
        for index in raw.indices {
            if raw[index] == "#", let previous, previous == " " || previous == "\t" {
                return raw[..<index].trimmingCharacters(in: .whitespaces)
            }
            previous = raw[index]
        }
        return trimmed
    }
}
