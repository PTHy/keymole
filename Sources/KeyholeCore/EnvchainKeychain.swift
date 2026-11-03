import Foundation
import Security

public struct EnvchainEntry: Hashable, Identifiable, Sendable {
    public let namespace: String
    public let name: String
    public var id: String { "\(namespace)/\(name)" }

    public init(namespace: String, name: String) {
        self.namespace = namespace
        self.name = name
    }
}

public enum KeyholeError: LocalizedError, Equatable {
    case invalidNamespace
    case invalidName
    case emptyValue
    case keychain(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .invalidNamespace:
            return "네임스페이스는 영문, 숫자, '_', '-', '.'만 사용할 수 있습니다."
        case .invalidName:
            return "환경변수 이름은 영문 또는 '_'로 시작하고 영문, 숫자, '_'만 사용할 수 있습니다."
        case .emptyValue:
            return "값이 비어 있습니다."
        case .keychain(let status):
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "unknown"
            return "키체인 오류 (\(status)): \(message)"
        }
    }
}

public enum EnvchainKeychain {
    public static let servicePrefix = "envchain-"
    public static let itemDescription = "envchain"

    public static func serviceName(for namespace: String) -> String {
        servicePrefix + namespace
    }

    public static func isValidNamespace(_ value: String) -> Bool {
        value.range(of: #"^[A-Za-z0-9_.\-]+$"#, options: .regularExpression) != nil
    }

    public static func isValidName(_ value: String) -> Bool {
        value.range(of: #"^[A-Za-z_][A-Za-z0-9_]*$"#, options: .regularExpression) != nil
    }

    public static func envchainPath() -> String? {
        var candidates = ["/opt/homebrew/bin/envchain", "/usr/local/bin/envchain"]
        if let path = ProcessInfo.processInfo.environment["PATH"] {
            candidates += path.split(separator: ":").map { "\($0)/envchain" }
        }
        let fm = FileManager.default
        for candidate in candidates where fm.isExecutableFile(atPath: candidate) {
            return URL(fileURLWithPath: candidate).resolvingSymlinksInPath().path
        }
        return nil
    }

    public static func list() throws -> [EnvchainEntry] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrDescription as String: itemDescription,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess else { throw KeyholeError.keychain(status) }
        let items = result as? [[String: Any]] ?? []
        let entries = items.compactMap { attrs -> EnvchainEntry? in
            guard let service = attrs[kSecAttrService as String] as? String,
                  service.hasPrefix(servicePrefix),
                  let account = attrs[kSecAttrAccount as String] as? String
            else { return nil }
            return EnvchainEntry(namespace: String(service.dropFirst(servicePrefix.count)), name: account)
        }
        return Array(Set(entries)).sorted { ($0.namespace, $0.name) < ($1.namespace, $1.name) }
    }

    public static func save(namespace: String, name: String, value: String) throws {
        guard isValidNamespace(namespace) else { throw KeyholeError.invalidNamespace }
        guard isValidName(name) else { throw KeyholeError.invalidName }
        guard !value.isEmpty else { throw KeyholeError.emptyValue }

        let service = serviceName(for: namespace)
        let data = Data(value.utf8)
        let lookup: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: name,
        ]

        let updateStatus = SecItemUpdate(
            lookup as CFDictionary,
            [
                kSecValueData as String: data,
                kSecAttrDescription as String: itemDescription,
            ] as CFDictionary
        )
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw KeyholeError.keychain(updateStatus) }

        var attrs = lookup
        attrs[kSecAttrLabel as String] = service
        attrs[kSecAttrDescription as String] = itemDescription
        attrs[kSecValueData as String] = data
        attrs[kSecAttrAccess as String] = try makeAccess(descriptor: service)

        let addStatus = SecItemAdd(attrs as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw KeyholeError.keychain(addStatus) }
    }

    public static func delete(_ entry: EnvchainEntry) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName(for: entry.namespace),
            kSecAttrAccount as String: entry.name,
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecInvalidOwnerEdit, try unsetWithEnvchain(entry) { return }
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeyholeError.keychain(status)
        }
    }

    private static func unsetWithEnvchain(_ entry: EnvchainEntry) throws -> Bool {
        guard isValidNamespace(entry.namespace), isValidName(entry.name),
              let path = envchainPath() else { return false }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = ["--unset", entry.namespace, entry.name]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return false }
        return try !list().contains(entry)
    }

    private static func makeAccess(descriptor: String) throws -> SecAccess {
        var apps: [SecTrustedApplication] = []
        var selfApp: SecTrustedApplication?
        if SecTrustedApplicationCreateFromPath(nil, &selfApp) == errSecSuccess, let selfApp {
            apps.append(selfApp)
        }
        if let path = envchainPath() {
            var app: SecTrustedApplication?
            if SecTrustedApplicationCreateFromPath(path, &app) == errSecSuccess, let app {
                apps.append(app)
            }
        }
        var access: SecAccess?
        let status = SecAccessCreate(descriptor as CFString, apps as CFArray, &access)
        guard status == errSecSuccess, let access else { throw KeyholeError.keychain(status) }
        return access
    }
}
