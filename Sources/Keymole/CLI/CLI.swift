import Darwin
import CryptoKit
import Foundation
import KeymoleCore
import LocalAuthentication

@_silgen_name("_NSGetEnviron")
private func environmentPointer() -> UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?>

enum CLI {
    static let commands: Set<String> = ["run", "apply", "new", "handoff", "install-skill", "list", "revoke", "doctor", "version", "help", "--help", "-h"]

    static var usage: String {
        L(
        """
        사용법:
              keymole run [--no-masking] [--env-file FILE ...] [--] COMMAND [ARG ...]
                  인자·환경 변수·env 파일의 km_ 및 기존 kh_ 참조 키를 실제 값으로 바꿔 COMMAND를 실행합니다.
                  --no-masking을 지정하지 않으면 표준 출력과 오류의 실제 값을 가립니다.
              keymole apply FILE [FILE ...]
                  파일의 km_ 및 기존 kh_ 참조 키를 실제 값으로 대치합니다. 파일에 실제 값이 저장됩니다.
              keymole new [LABEL]        (표준 입력에서 값을 읽고 참조 키 출력)
              keymole handoff [LABEL]    (보안 입력 창으로 값을 받아 LLM용 프롬프트 출력)
              keymole install-skill      (Claude Code·Codex용 keymole 스킬 설치)
              keymole list [--json]      (만료되지 않은 참조 키 목록)
              keymole revoke TOKEN
              keymole doctor             (Mac 환경과 설치 상태 확인)
              keymole version
        """,
        """
        usage:
              keymole run [--no-masking] [--env-file FILE ...] [--] COMMAND [ARG ...]
                  Replaces km_ (and legacy kh_) reference keys in arguments, environment variables,
                  and env files with their real values, then runs COMMAND.
                  Real values are concealed in its stdout and stderr unless --no-masking is set.
              keymole apply FILE [FILE ...]
                  Permanently replaces km_ (and legacy kh_) reference keys inside the files with their real values.
              keymole new [LABEL]        (value is read from stdin, prints the reference key)
              keymole handoff [LABEL]    (asks for the value in a secure window, prints the LLM prompt)
              keymole install-skill      (installs the keymole skill for Claude Code and Codex)
              keymole list [--json]      (reference keys that have not expired)
              keymole revoke TOKEN
              keymole doctor             (checks this Mac and the installation)
              keymole version
        """,
        """
        使い方:
              keymole run [--no-masking] [--env-file FILE ...] [--] COMMAND [ARG ...]
                  引数・環境変数・env ファイルの km_ と旧 kh_ 参照キーを実際の値に置換して COMMAND を実行します。
                  --no-masking を指定しない限り、標準出力と標準エラーの実際の値を隠します。
              keymole apply FILE [FILE ...]
                  ファイル内の km_ と旧 kh_ 参照キーを実際の値に置換します。ファイルに実際の値が保存されます。
              keymole new [LABEL]        (標準入力から値を読み取り、参照キーを出力)
              keymole handoff [LABEL]    (安全な入力画面で値を受け取り、LLM 用プロンプトを出力)
              keymole install-skill      (Claude Code・Codex 用 keymole スキルをインストール)
              keymole list [--json]      (有効期限内の参照キーを表示)
              keymole revoke TOKEN
              keymole doctor             (Mac の環境とインストール状況を確認)
              keymole version
        """,
        """
        用法：
              keymole run [--no-masking] [--env-file FILE ...] [--] COMMAND [ARG ...]
                  将参数、环境变量及 env 文件中的 km_ 和旧版 kh_ 引用密钥替换为实际值后运行 COMMAND。
                  除非指定 --no-masking，否则会遮蔽标准输出和标准错误中的实际值。
              keymole apply FILE [FILE ...]
                  将文件中的 km_ 和旧版 kh_ 引用密钥替换为实际值。实际值将写入文件。
              keymole new [LABEL]        (从标准输入读取值，输出引用密钥)
              keymole handoff [LABEL]    (通过安全窗口接收值，输出 LLM 提示词)
              keymole install-skill      (安装 Claude Code 和 Codex 的 keymole 技能)
              keymole list [--json]      (列出尚未过期的引用密钥)
              keymole revoke TOKEN
              keymole doctor             (检查 Mac 环境和安装状态)
              keymole version
        """
        )
    }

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
            case "handoff" where args.count <= 2:
                try handoff(label: args.count == 2 ? args[1] : "")
            case "install-skill" where args.count == 1:
                try LLMIntegration.install()
                print(L("스킬을 설치했습니다: ", "Installed the skill: ", "スキルをインストールしました: ", "技能已安装：") + LLMIntegration.skillDirectory.path)
            case "list" where args.count == 1:
                let now = Date()
                for ref in try RefStore.list(now: now) {
                    let minutes = Int(ref.expiresAt.timeIntervalSince(now) / 60)
                    print("\(ref.token)\t\(ref.label)\t" + L("\(minutes / 60)시간 \(minutes % 60)분 남음", "\(minutes / 60)h\(minutes % 60)m left", "残り \(minutes / 60) 時間 \(minutes % 60) 分", "剩余 \(minutes / 60) 小时 \(minutes % 60) 分钟"))
                }
            case "list" where args.count == 2 && args[1] == "--json":
                try listJSON()
            case "apply" where args.count >= 2:
                try apply(Array(args.dropFirst()))
            case "revoke" where args.count == 2:
                guard try RefStore.delete(token: args[1]) else {
                    fail("keymole: " + L("등록되지 않은 참조 키입니다: ", "unknown reference key: ", "未登録の参照キー: ", "未知引用密钥：") + args[1])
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
        let values = try RefStore.resolveAll(refs.all, now: Date(), context: context)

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
        let activity = StreamActivity()
        for (input, output) in [(out[0], STDOUT_FILENO), (err[0], STDERR_FILENO)] {
            DispatchQueue.global().async(group: streams) {
                forwardMasked(from: input, to: output, secrets: secrets, activity: activity)
            }
        }

        var waitStatus: Int32 = 0
        while waitpid(child, &waitStatus, 0) == -1, errno == EINTR {}
        while streams.wait(timeout: .now() + 0.2) == .timedOut, !activity.isIdle(for: 1) {}
        withExtendedLifetime(forwarders) {}

        let signalled = waitStatus & 0x7F
        exit(signalled == 0 ? (waitStatus >> 8) & 0xFF : 128 + signalled)
    }

    private static func forwardMasked(from input: Int32, to output: Int32, secrets: [String], activity: StreamActivity) {
        var masker = OutputMasker(secrets: secrets)
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let count = read(input, &buffer, buffer.count)
            if count == -1, errno == EINTR { continue }
            guard count > 0 else { break }
            activity.writing { writeAll(masker.process(Array(buffer[..<count])), to: output) }
        }
        activity.writing { writeAll(masker.finish(), to: output) }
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
                print("\(path): " + L("참조 키 없음", "no reference keys", "参照キーなし", "没有引用密钥"))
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
        let values = try RefStore.resolveAll(refs.all, now: Date(), context: context)
        try FileReplacement.replace(sources.map { source in
            FileReplacement.Item(url: source.url, original: source.text, replacement: RefStore.substitute(in: source.text, values: values))
        })
        for source in sources {
            print("\(source.url.path): " + L("참조 키 \(source.count)개를 실제 값으로 대치함", "replaced \(source.count) reference key(s) with real values", "\(source.count) 個の参照キーを実際の値に置換しました", "已将 \(source.count) 个引用密钥替换为实际值"))
        }
    }

    private static func runAction(command: [String], envFiles: [String]) -> String {
        var action = "keymole run \(Approval.describe(command))"
        if !envFiles.isEmpty {
            let paths = envFiles.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
            action += "\n" + L("env 파일: ", "Env files: ", "env ファイル: ", "env 文件：") + Approval.describe(paths)
        }
        return action
    }

    private static func listJSON() throws {
        let formatter = ISO8601DateFormatter()
        let rows = try RefStore.list().map { ref -> [String: Any] in
            ["token": ref.token, "label": ref.label, "expiresAt": formatter.string(from: ref.expiresAt), "guarded": ref.isGuarded]
        }
        let data = try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
        print(String(decoding: data, as: UTF8.self))
    }

    private static func handoff(label: String) throws {
        let request = HandoffRequest(guarded: Preferences.guardSecrets, lifetime: Preferences.lifetime)
        fputs("keymole handoff: \(request.id)\n", stderr)
        let value = MainActor.assumeIsolated { HandoffDialog.ask(label: label, request: request) }
        guard !request.isExpired() else { fail("keymole: " + L("입력 요청이 만료되었습니다. 저장하지 않았습니다.", "Input request expired. Nothing was saved.", "入力リクエストの期限が切れました。保存していません。", "输入请求已过期，未保存任何内容。")) }
        guard let value else { fail("keymole: " + L("입력을 취소했습니다. 저장하지 않았습니다.", "Input cancelled. Nothing was saved.", "入力をキャンセルしました。保存していません。", "已取消输入，未保存任何内容。")) }
        guard !value.isEmpty else { fail("keymole: " + L("값이 비어 있어 저장하지 않았습니다.", "The value was empty. Nothing was saved.", "値が空です。保存していません。", "输入值为空，未保存任何内容。")) }
        let ref = try RefStore.create(
            value: value,
            label: label,
            guarded: request.guarded,
            lifetime: request.lifetime
        )
        let command = MainActor.assumeIsolated { RefViewModel.cliCommand() }
        print(RefStore.prompt(for: ref, command: command))
    }

    private static func doctor() {
        var error: NSError?
        let canAuthenticate = LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        print(L("버전", "version", "バージョン", "版本") + ": \(Preferences.version)")
        let available = L("사용 가능", "available", "利用可能", "可用")
        let unavailable = L("사용 불가", "unavailable", "利用不可", "不可用")
        let ok = L("정상", "ok", "正常", "正常")
        let missing = L("없음", "missing", "未設定", "缺失")
        print(L("Secure Enclave", "secure enclave", "Secure Enclave", "Secure Enclave") + ": \(SecureEnclave.isAvailable ? available : unavailable)")
        print(L("기기 인증", "device authentication", "デバイス認証", "设备认证") + ": \(canAuthenticate ? available : unavailable)")
        print(L("새 시크릿의 2차 승인", "second approval for new secrets", "新しいシークレットの追加認証", "新密钥的二次认证") + ": " + (Preferences.guardSecrets ? L("켜짐", "on", "オン", "开启") : L("꺼짐", "off", "オフ", "关闭")))
        print(L("참조 키 유효 시간", "reference key lifetime", "参照キーの有効期間", "引用密钥有效期") + ": " + L("\(Int(Preferences.lifetime / 3600))시간", "\(Int(Preferences.lifetime / 3600))h", "\(Int(Preferences.lifetime / 3600)) 時間", "\(Int(Preferences.lifetime / 3600)) 小时"))
        print(L("CLI 연결", "cli link", "CLI リンク", "CLI 链接") + ": \(Preferences.isCLIInstalled ? ok : missing) (\(Preferences.cliLink.path))")
        print(L("LLM 스킬", "llm skill", "LLM スキル", "LLM 技能") + ": \(LLMIntegration.isInstalled ? ok : missing) (\(LLMIntegration.skillDirectory.path))")
        print(L("유효한 참조 키", "active reference keys", "有効な参照キー", "有效引用密钥") + ": \((try? RefStore.list().count) ?? 0)")
    }

    private static func approve(guarded: [SecretRef], all: [SecretRef], action: String, masked: Bool = true) throws -> LAContext? {
        guard Approval.isRequired(guarded: guarded, all: all, masked: masked) else { return nil }
        return try Approval.request(reason: Approval.reason(action: action, refs: all, masked: masked))
    }

    private static func parseEnvFile(_ path: String) throws -> [(String, String)] {
        try EnvFile.parse(try String(contentsOfFile: path, encoding: .utf8), path: path)
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(1)
    }
}

private final class StreamActivity: @unchecked Sendable {
    private let lock = NSLock()
    private var activeWrites = 0
    private var lastActivity = DispatchTime.now()

    func writing(_ body: () -> Void) {
        lock.withLock { activeWrites += 1 }
        body()
        lock.withLock {
            activeWrites -= 1
            lastActivity = .now()
        }
    }

    func isIdle(for seconds: Double) -> Bool {
        lock.withLock {
            activeWrites == 0 && DispatchTime.now().uptimeNanoseconds - lastActivity.uptimeNanoseconds > UInt64(seconds * 1_000_000_000)
        }
    }
}
