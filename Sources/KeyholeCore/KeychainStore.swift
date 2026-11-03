import Foundation
import Security

public struct SecretEntry: Hashable, Identifiable, Sendable {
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
    case namespaceNotFound(String)
    case keychain(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .invalidNamespace:
            return "네임스페이스는 영문, 숫자, '_', '-', '.'만 사용할 수 있습니다."
        case .invalidName:
            return "환경변수 이름은 영문 또는 '_'로 시작하고 영문, 숫자, '_'만 사용할 수 있습니다."
        case .emptyValue:
            return "값이 비어 있습니다."
        case .namespaceNotFound(let namespace):
            return "네임스페이스 '\(namespace)'에 저장된 항목이 없습니다."
        case .keychain(let status):
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "unknown"
            return "키체인 오류 (\(status)): \(message)"
        }
    }
}

public enum KeychainStore {
    public static let servicePrefix = "keyhole-"
    public static let itemDescription = "keyhole"

    public static func serviceName(for namespace: String) -> String {
        servicePrefix + namespace
    }

    public static func isValidNamespace(_ value: String) -> Bool {
        value.range(of: #"^[A-Za-z0-9_.\-]+$"#, options: .regularExpression) != nil
    }

    public static func isValidName(_ value: String) -> Bool {
        value.range(of: #"^[A-Za-z_][A-Za-z0-9_]*$"#, options: .regularExpression) != nil
    }

    public static func list(namespace: String? = nil) throws -> [SecretEntry] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrDescription as String: itemDescription,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        if let namespace {
            query[kSecAttrService as String] = serviceName(for: namespace)
        }
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess else { throw KeyholeError.keychain(status) }
        let items = result as? [[String: Any]] ?? []
        let entries = items.compactMap { attrs -> SecretEntry? in
            guard let service = attrs[kSecAttrService as String] as? String,
                  service.hasPrefix(servicePrefix),
                  let account = attrs[kSecAttrAccount as String] as? String
            else { return nil }
            return SecretEntry(namespace: String(service.dropFirst(servicePrefix.count)), name: account)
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

        let updateStatus = SecItemUpdate(lookup as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw KeyholeError.keychain(updateStatus) }

        var attrs = lookup
        attrs[kSecAttrLabel as String] = service
        attrs[kSecAttrDescription as String] = itemDescription
        attrs[kSecValueData as String] = data
        let addStatus = SecItemAdd(attrs as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw KeyholeError.keychain(addStatus) }
    }

    public static func delete(_ entry: SecretEntry) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName(for: entry.namespace),
            kSecAttrAccount as String: entry.name,
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeyholeError.keychain(status)
        }
    }

    public static func environment(for namespace: String) throws -> [(name: String, value: String)] {
        guard isValidNamespace(namespace) else { throw KeyholeError.invalidNamespace }
        let entries = try list(namespace: namespace)
        guard !entries.isEmpty else { throw KeyholeError.namespaceNotFound(namespace) }
        return try entries.map { entry in
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: serviceName(for: namespace),
                kSecAttrAccount as String: entry.name,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne,
            ]
            var result: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &result)
            guard status == errSecSuccess, let data = result as? Data else {
                throw KeyholeError.keychain(status)
            }
            return (entry.name, String(decoding: data, as: UTF8.self))
        }
    }
}
