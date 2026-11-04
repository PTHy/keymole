import Darwin
import Foundation
import KeyholeCore
import LocalAuthentication

enum CLI {
    static let commands: Set<String> = ["run", "apply", "new", "list", "revoke", "help", "--help", "-h"]

    static let usage = """
    usage:
      keyhole run [--env-file FILE ...] [--] COMMAND [ARG ...]
          Replaces kh_ reference keys in arguments, environment variables,
          and env files with their real values, then runs COMMAND.
      keyhole apply FILE [FILE ...]
          Permanently replaces kh_ reference keys inside the files with their real values.
      keyhole new [LABEL]        (value is read from stdin, prints the reference key)
      keyhole list               (reference keys created in the last 24 hours)
      keyhole revoke TOKEN
    """

    static func main(_ args: [String]) -> Never {
        do {
            switch args.first {
            case "run":
                try run(Array(args.dropFirst()))
            case "new" where args.count <= 2:
                let input = FileHandle.standardInput.readDataToEndOfFile()
                var value = String(decoding: input, as: UTF8.self)
                if value.hasSuffix("\n") { value.removeLast() }
                print(try RefStore.create(value: value, label: args.count == 2 ? args[1] : "", guarded: GuardSetting.isOn).token)
            case "list" where args.count == 1:
                let now = Date()
                for ref in try RefStore.list(now: now) {
                    let minutes = Int(ref.expiresAt.timeIntervalSince(now) / 60)
                    print("\(ref.token)\t\(ref.label)\t\(minutes / 60)h\(minutes % 60)m left")
                }
            case "apply" where args.count >= 2:
                try apply(Array(args.dropFirst()))
            case "revoke" where args.count == 2:
                guard try RefStore.delete(token: args[1]) else {
                    fail("keyhole: 등록되지 않은 참조 키입니다: \(args[1])")
                }
            case "help", "--help", "-h":
                print(usage)
            default:
                fail(usage)
            }
            exit(0)
        } catch {
            fail("keyhole: " + error.localizedDescription)
        }
    }

    private static func run(_ args: [String]) throws -> Never {
        var rest = args[...]
        var envFiles: [String] = []
        while let first = rest.first {
            if first == "--env-file", rest.count >= 2 {
                envFiles.append(rest[rest.startIndex + 1])
                rest = rest.dropFirst(2)
            } else if first.hasPrefix("--env-file=") {
                envFiles.append(String(first.dropFirst("--env-file=".count)))
                rest = rest.dropFirst()
            } else if first == "--" {
                rest = rest.dropFirst()
                break
            } else {
                break
            }
        }
        guard !rest.isEmpty else { fail(usage) }

        let now = Date()
        let inherited = ProcessInfo.processInfo.environment.filter { $0.value.contains(RefStore.tokenPrefix) }
        let fileEntries = try envFiles.flatMap(parseEnvFile)
        let context = try approve(
            inherited.map(\.value) + fileEntries.map(\.1) + Array(rest),
            action: "keyhole run \(Approval.describe(Array(rest)))",
            now: now
        )

        for (name, value) in inherited {
            setenv(name, try RefStore.substitute(in: value, now: now, context: context), 1)
        }
        for (name, value) in fileEntries {
            setenv(name, try RefStore.substitute(in: value, now: now, context: context), 1)
        }
        let originalCommand = String(rest.first!)
        let command = try rest.map { try RefStore.substitute(in: $0, now: now, context: context) }

        let cArgs = command.map { strdup($0) } + [nil]
        execvp(command[0], cArgs)
        fail("keyhole: \(originalCommand): \(String(cString: strerror(errno)))")
    }

    private static func apply(_ paths: [String]) throws {
        let now = Date()
        var sources: [(url: URL, text: String, count: Int)] = []
        for path in paths {
            let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
            let original = try String(contentsOf: url, encoding: .utf8)
            let count = RefStore.tokenCount(in: original)
            if count == 0 {
                print("\(path): 참조 키 없음")
                continue
            }
            sources.append((url, original, count))
        }
        let context = try approve(
            sources.map(\.text),
            action: "keyhole apply \(Approval.describe(sources.map(\.url.path)))",
            now: now
        )
        let pending = try sources.map { source in
            (url: source.url, text: try RefStore.substitute(in: source.text, now: now, context: context), count: source.count)
        }
        for item in pending {
            let attributes = try FileManager.default.attributesOfItem(atPath: item.url.path)
            try Data(item.text.utf8).write(to: item.url, options: .atomic)
            if let permissions = attributes[.posixPermissions] {
                try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: item.url.path)
            }
            print("\(item.url.path): 참조 키 \(item.count)개를 실제 값으로 대치함")
        }
    }

    private static func approve(_ texts: [String], action: String, now: Date) throws -> LAContext? {
        guard try RefStore.needsApproval(texts, now: now) else { return nil }
        return try Approval.request(reason: "다음 작업에 시크릿을 사용합니다: \(action)")
    }

    private static func parseEnvFile(_ path: String) throws -> [(String, String)] {
        let text = try String(contentsOfFile: path, encoding: .utf8)
        return text.split(whereSeparator: \.isNewline).compactMap { rawLine in
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { return nil }
            if line.hasPrefix("export ") { line = String(line.dropFirst(7)) }
            guard let eq = line.firstIndex(of: "=") else { return nil }
            let name = line[..<eq].trimmingCharacters(in: .whitespaces)
            var value = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            if value.count >= 2, let q = value.first, q == "\"" || q == "'", value.last == q {
                value = String(value.dropFirst().dropLast())
            }
            return name.isEmpty ? nil : (name, value)
        }
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(1)
    }
}
