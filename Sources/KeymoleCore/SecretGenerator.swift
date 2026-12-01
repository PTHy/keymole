import Foundation
import Security

public enum SecretFormat: String, CaseIterable, Identifiable, Sendable {
    case hex
    case base64
    case base64url
    case alphanumeric

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .hex: return "hex"
        case .base64: return "base64"
        case .base64url: return "base64url"
        case .alphanumeric: return L("영문+숫자", "letters+digits", "英数字", "字母和数字")
        }
    }

    public var shortTitle: String {
        switch self {
        case .hex: return "hex"
        case .base64: return "base64"
        case .base64url: return "b64url"
        case .alphanumeric: return L("영숫자", "alnum", "英数字", "字母数字")
        }
    }
}

public enum SecretGenerator {
    public static let byteOptions = [16, 32, 64]

    private static let alphanumerics = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")

    public static func generate(format: SecretFormat, bytes: Int) -> String {
        switch format {
        case .hex:
            return randomBytes(bytes).map { String(format: "%02x", $0) }.joined()
        case .base64:
            return randomBytes(bytes).base64EncodedString()
        case .base64url:
            return randomBytes(bytes).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        case .alphanumeric:
            return randomAlphanumeric(count: bytes)
        }
    }

    public static func length(format: SecretFormat, bytes: Int) -> Int {
        switch format {
        case .hex: return bytes * 2
        case .base64: return (bytes + 2) / 3 * 4
        case .base64url: return (bytes * 4 + 2) / 3
        case .alphanumeric: return bytes
        }
    }

    public static func randomAlphanumeric(count: Int) -> String {
        var result = ""
        while result.count < count {
            for byte in randomBytes(count) where byte < 248 && result.count < count {
                result.append(alphanumerics[Int(byte) % alphanumerics.count])
            }
        }
        return result
    }

    static func randomBytes(_ count: Int) -> Data {
        var data = Data(count: count)
        let status = data.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, count, $0.baseAddress!) }
        precondition(status == errSecSuccess, "SecRandomCopyBytes failed")
        return data
    }
}
