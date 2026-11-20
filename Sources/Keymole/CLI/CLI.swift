import Darwin
import CryptoKit
import Foundation
import KeymoleCore
import LocalAuthentication

@_silgen_name("_NSGetEnviron")
private func environmentPointer() -> UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?>

enum CLI {
    static let commands: Set<String> = ["run", "apply", "new", "list", "revoke", "doctor", "version", "help", "--help", "-h"]

    static let usage = """
    usage:
      keymole run [--no-masking] [--env-file FILE ...] [--] COMMAND [ARG ...]
          Replaces km_ (and legacy kh_) reference keys in arguments, environment variables,
          and env files with their real values, then runs COMMAND.
          Real values are concealed in its stdout and stderr unless --no-masking is set.
      keymole apply FILE [FILE ...]
          Permanently replaces km_ (and legacy kh_) reference keys inside the files with their real values.
      keymole new [LABEL]        (value is read from stdin, prints the reference key)
      keymole list [--json]      (reference keys that have not expired)
      keymole revoke TOKEN
      keymole doctor             (checks this Mac and the installation)
      keymole version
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
                let ref = try RefStore.create(
                    value: value,
                    label: args.count == 2 ? args[1] : "",
                    guarded: Preferences.guardSecrets,
                    lifetime: Preferences.lifetime
                )
                print(ref.token)
            case "list" where args.count == 1:
                let now = Date()
                for ref in try RefStore.list(now: now) {
                    let minutes = Int(ref.expiresAt.timeIntervalSince(now) / 60)
                    print("\(ref.token)\t\(ref.label)\t\(minutes / 60)h\(minutes % 60)m left")
                }
            case "list" where args.count == 2 && args[1] == "--json":
                try listJSON()
            case "apply" where args.count >= 2:
                try apply(Array(args.dropFirst()))
            case "revoke" where args.count == 2:
                guard try RefStore.delete(token: args[1]) else {
                    fail("keymole: " + L("등록되지 않은 참조 키입니다: ", "unknown reference key: ") + args[1])
                }
            case "doctor" where args.count == 1:
                doctor()
            case "version" where args.count == 1:
                print(Preferences.version)
            case "help", "--help", "-h":
                print(usage)
            default:
                fail(usage)
            }
            exit(0)
        } catch {
            fail("keymole: " + error.localizedDescription)
        }
    }

    private static func run(_ args: [String]) throws -> Never {
        var rest = args[...]
        var envFiles: [String] = []
        var masked = true
        while let first = rest.first {
            if first == "--env-file", rest.count >= 2 {
                envFiles.append(rest[rest.startIndex + 1])
                rest = rest.dropFirst(2)
            } else if first.hasPrefix("--env-file=") {
                envFiles.append(String(first.dropFirst("--env-file=".count)))
                rest = rest.dropFirst()
            } else if first == "--no-masking" {
                masked = false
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
        let inherited = ProcessInfo.processInfo.environment.filter { RefStore.containsReferences(in: $0.value) }
        let fileEntries = try envFiles.flatMap(parseEnvFile)
        let texts = inherited.map(\.value) + fileEntries.map(\.1) + Array(rest)
        let refs = try RefStore.refs(in: texts, now: now)
        let context = try approve(
            guarded: refs.guarded,
            all: refs.all,
            action: runAction(command: Array(rest), envFiles: envFiles),
            masked: masked
        )
        let values = try RefStore.resolveAll(refs.all, now: now, context: context)

        for (name, value) in inherited {
            setenv(name, RefStore.substitute(in: value, values: values), 1)
        }
        for (name, value) in fileEntries {
            setenv(name, RefStore.substitute(in: value, values: values), 1)
        }
        let originalCommand = String(rest.first!)
        let command = rest.map { RefStore.substitute(in: $0, values: values) }

        if masked, !values.isEmpty {
            runMasked(command, originalCommand: originalCommand, secrets: Array(values.values))
        }
        let cArgs = command.map { strdup($0) } + [nil]
        execvp(command[0], cArgs)
        fail("keymole: \(originalCommand): \(String(cString: strerror(errno)))")
    }

    private static func runMasked(_ command: [String], originalCommand: String, secrets: [String]) -> Never {
        var out: [Int32] = [0, 0]
        var err: [Int32] = [0, 0]
        guard pipe(&out) == 0, pipe(&err) == 0 else { fail("keymole: pipe: \(String(cString: strerror(errno)))") }
        for fd in [out[0], err[0]] { _ = fcntl(fd, F_SETFD, FD_CLOEXEC) }

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        posix_spawn_file_actions_adddup2(&actions, out[1], STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&actions, err[1], STDERR_FILENO)

        let cArgs = command.map { strdup($0) } + [nil]
        var child: pid_t = 0
        let status = posix_spawnp(&child, command[0], &actions, nil, cArgs, environmentPointer().pointee)
        guard status == 0 else { fail("keymole: \(originalCommand): \(String(cString: strerror(status)))") }
        close(out[1])
        close(err[1])

        signal(SIGPIPE, SIG_IGN)
        signal(SIGINT, SIG_IGN)
        let pid = child
        let forwarders = [SIGTERM, SIGHUP].map { number -> DispatchSourceSignal in
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
            source.setEventHandler { kill(pid, number) }
            source.resume()
            return source
        }

        let streams = DispatchGroup()
        for (input, output) in [(out[0], STDOUT_FILENO), (err[0], STDERR_FILENO)] {
            DispatchQueue.global().async(group: streams) { forwardMasked(from: input, to: output, secrets: secrets) }
        }

        var waitStatus: Int32 = 0
        while waitpid(child, &waitStatus, 0) == -1, errno == EINTR {}
        _ = streams.wait(timeout: .now() + 1)
        withExtendedLifetime(forwarders) {}

        let signalled = waitStatus & 0x7F
        exit(signalled == 0 ? (waitStatus >> 8) & 0xFF : 128 + signalled)
    }

    private static func forwardMasked(from input: Int32, to output: Int32, secrets: [String]) {
        var masker = OutputMasker(secrets: secrets)
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let count = read(input, &buffer, buffer.count)
            if count == -1, errno == EINTR { continue }
            guard count > 0 else { break }
            writeAll(masker.process(Array(buffer[..<count])), to: output)
        }
        writeAll(masker.finish(), to: output)
    }

    private static func writeAll(_ bytes: [UInt8], to fd: Int32) {
        var offset = 0
        while offset < bytes.count {
            let written = bytes[offset...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
            if written == -1, errno == EINTR { continue }
            guard written > 0 else { return }
            offset += written
        }
    }

    private static func apply(_ paths: [String]) throws {
        let now = Date()
        var sources: [(url: URL, text: String, count: Int)] = []
        for path in paths {
            let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
            let original = try String(contentsOf: url, encoding: .utf8)
            let count = RefStore.tokenCount(in: original)
            if count == 0 {
                print("\(path): " + L("참조 키 없음", "no reference keys"))
                continue
            }
            sources.append((url, original, count))
        }
        let refs = try RefStore.refs(in: sources.map(\.text), now: now)
        let context = try approve(
            guarded: refs.guarded,
            all: refs.all,
            action: "keymole apply \(Approval.describe(sources.map(\.url.path)))"
        )
        let values = try RefStore.resolveAll(refs.all, now: now, context: context)
        let pending = sources.map { source in
            (url: source.url, text: RefStore.substitute(in: source.text, values: values), count: source.count)
        }
        for item in pending {
            try replaceContents(of: item.url, with: item.text)
            print("\(item.url.path): " + L("참조 키 \(item.count)개를 실제 값으로 대치함", "replaced \(item.count) reference key(s) with real values"))
        }
    }

    private static func runAction(command: [String], envFiles: [String]) -> String {
        var action = "keymole run \(Approval.describe(command))"
        if !envFiles.isEmpty {
            let paths = envFiles.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
            action += "\n" + L("env 파일: ", "Env files: ") + Approval.describe(paths)
        }
        return action
    }

    private static func replaceContents(of url: URL, with text: String) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let mode = mode_t((attributes[.posixPermissions] as? NSNumber)?.uint16Value ?? 0o600) & 0o7777
        let temporary = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).keymole-\(UUID().uuidString)")
        let fd = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, mode)
        guard fd >= 0 else { throw posixError() }
        var succeeded = false
        defer {
            if !succeeded { unlink(temporary.path) }
        }
        guard fchmod(fd, mode) == 0 else { let error = posixError(); close(fd); throw error }
        let bytes = Array(text.utf8)
        var offset = 0
        while offset < bytes.count {
            let written = bytes[offset...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
            if written == -1, errno == EINTR { continue }
            guard written > 0 else { let error = posixError(); close(fd); throw error }
            offset += written
        }
        guard fsync(fd) == 0 else { let error = posixError(); close(fd); throw error }
        close(fd)
        guard rename(temporary.path, url.path) == 0 else { throw posixError() }
        succeeded = true
    }

    private static func posixError() -> Error {
        NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
    }

    private static func listJSON() throws {
        let formatter = ISO8601DateFormatter()
        let rows = try RefStore.list().map { ref -> [String: Any] in
            ["token": ref.token, "label": ref.label, "expiresAt": formatter.string(from: ref.expiresAt), "guarded": ref.isGuarded]
        }
        let data = try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
        print(String(decoding: data, as: UTF8.self))
    }

    private static func doctor() {
        var error: NSError?
        let canAuthenticate = LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        print("version: \(Preferences.version)")
        print("secure enclave: \(SecureEnclave.isAvailable ? "available" : "unavailable")")
        print("device authentication: \(canAuthenticate ? "available" : "unavailable")")
        print("second approval for new secrets: \(Preferences.guardSecrets ? "on" : "off")")
        print("reference key lifetime: \(Int(Preferences.lifetime / 3600))h")
        print("cli link: \(Preferences.isCLIInstalled ? "ok" : "missing") (\(Preferences.cliLink.path))")
        print("active reference keys: \((try? RefStore.list().count) ?? 0)")
    }

    private static func approve(guarded: [SecretRef], all: [SecretRef], action: String, masked: Bool = true) throws -> LAContext? {
        guard !guarded.isEmpty || (!masked && !all.isEmpty) else { return nil }
        return try Approval.request(reason: Approval.reason(action: action, refs: all, masked: masked))
    }

    private static func parseEnvFile(_ path: String) throws -> [(String, String)] {
        EnvFile.parse(try String(contentsOfFile: path, encoding: .utf8))
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(1)
    }
}
