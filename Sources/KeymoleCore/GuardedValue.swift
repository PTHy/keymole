import CryptoKit
import Foundation
import LocalAuthentication
import Security

// Layout: marker | enclave key blob length (UInt16, big-endian) | enclave key blob | ephemeral public key | AES-GCM box.
// 0xFF never appears in UTF-8, so the marker cannot collide with a plain stored value.
enum GuardedValue {
    private static let marker = Data([0xFF, 0x02])
    private static let legacyMarker = Data([0xFF, 0x01])
    private static let publicKeyLength = 65

    static func isGuarded(_ stored: Data) -> Bool {
        stored.starts(with: marker) || stored.starts(with: legacyMarker)
    }

    static func seal(_ value: String) throws -> Data {
        var accessError: Unmanaged<CFError>?
        guard let access = SecAccessControlCreateWithFlags(
            nil,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage, .userPresence],
            &accessError
        ) else {
            throw KeymoleError.guardUnavailable(accessError?.takeRetainedValue().localizedDescription ?? "unknown")
        }
        do {
            let enclaveKey = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: access)
            let ephemeral = P256.KeyAgreement.PrivateKey()
            let shared = try ephemeral.sharedSecretFromKeyAgreement(with: enclaveKey.publicKey)
            guard let box = try AES.GCM.seal(Data(value.utf8), using: symmetricKey(from: shared)).combined else {
                throw KeymoleError.corruptedValue
            }
            let blob = enclaveKey.dataRepresentation
            let length = UInt16(blob.count)
            return marker + Data([UInt8(length >> 8), UInt8(length & 0xFF)]) + blob + ephemeral.publicKey.x963Representation + box
        } catch let error as KeymoleError {
            throw error
        } catch {
            throw KeymoleError.guardUnavailable(error.localizedDescription)
        }
    }

    static func open(_ stored: Data, context: LAContext) throws -> String {
        let bytes = Data(stored)
        let headerLength = marker.count + 2
        guard bytes.count > headerLength else { throw KeymoleError.corruptedValue }
        let blobLength = Int(bytes[marker.count]) << 8 | Int(bytes[marker.count + 1])
        let blobEnd = headerLength + blobLength
        let publicKeyEnd = blobEnd + publicKeyLength
        guard bytes.count > publicKeyEnd else { throw KeymoleError.corruptedValue }

        let enclaveKey: SecureEnclave.P256.KeyAgreement.PrivateKey
        let ephemeralKey: P256.KeyAgreement.PublicKey
        let box: AES.GCM.SealedBox
        do {
            enclaveKey = try SecureEnclave.P256.KeyAgreement.PrivateKey(
                dataRepresentation: bytes[headerLength..<blobEnd],
                authenticationContext: context
            )
            ephemeralKey = try P256.KeyAgreement.PublicKey(x963Representation: bytes[blobEnd..<publicKeyEnd])
            box = try AES.GCM.SealedBox(combined: bytes[publicKeyEnd...])
        } catch {
            throw KeymoleError.corruptedValue
        }

        let shared: SharedSecret
        do {
            shared = try enclaveKey.sharedSecretFromKeyAgreement(with: ephemeralKey)
        } catch {
            throw KeymoleError.approvalDenied(error.localizedDescription)
        }
        guard let plain = try? AES.GCM.open(box, using: symmetricKey(from: shared, legacy: bytes.starts(with: legacyMarker))) else {
            throw KeymoleError.corruptedValue
        }
        return String(decoding: plain, as: UTF8.self)
    }

    private static func symmetricKey(from shared: SharedSecret, legacy: Bool = false) -> SymmetricKey {
        shared.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(), sharedInfo: Data((legacy ? "keyhole" : "keymole").utf8), outputByteCount: 32)
    }
}

private final class Outcome: @unchecked Sendable {
    var error: Error?
}

public enum Approval {
    private static let reasonLimit = 160

    public static func request(reason: String) throws -> LAContext {
        let context = LAContext()
        let done = DispatchSemaphore(value: 0)
        let outcome = Outcome()
        evaluate(context, reason: reason) {
            outcome.error = $0
            done.signal()
        }
        done.wait()
        if let error = outcome.error { throw error }
        return context
    }

    public static func request(reason: String, completion: @escaping @Sendable (Error?) -> Void) {
        evaluate(LAContext(), reason: reason, completion: completion)
    }

    private static func evaluate(_ context: LAContext, reason: String, completion: @escaping @Sendable (Error?) -> Void) {
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
            completion(success ? nil : KeymoleError.approvalDenied(error?.localizedDescription ?? "unknown"))
        }
    }

    public static func isRequired(guarded: [SecretRef], all: [SecretRef], masked: Bool) -> Bool {
        !guarded.isEmpty || (!masked && !all.isEmpty)
    }

    public static func reason(action: String, refs: [SecretRef], masked: Bool = true) -> String {
        var lines = [L("시크릿 \(refs.count)개: ", "\(refs.count) secret(s): ", "シークレット \(refs.count) 個: ", "\(refs.count) 个密钥：") + describe(refs.map(\.displayName)), L("작업: ", "Action: ", "操作: ", "操作：") + action]
        if !masked { lines.append(L("출력을 가리지 않습니다.", "Output will not be masked.", "出力はマスクされません。", "输出不会被遮蔽。")) }
        return lines.joined(separator: "\n")
    }

    public static func describe(_ parts: [String]) -> String {
        let text = RefStore.visibleText(parts.joined(separator: " "))
        guard text.count > reasonLimit else { return text }
        let tailLength = reasonLimit / 3
        let headLength = reasonLimit - tailLength
        let omitted = text.count - reasonLimit
        return "\(text.prefix(headLength)) … " + L("(중간 \(omitted)자 생략)", "(\(omitted) characters omitted)", "（\(omitted) 文字省略）", "（省略 \(omitted) 个字符）") + " … \(text.suffix(tailLength))"
    }
}
