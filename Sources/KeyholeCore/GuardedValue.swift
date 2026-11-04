import CryptoKit
import Foundation
import LocalAuthentication
import Security

// Layout: marker | enclave key blob length (UInt16, big-endian) | enclave key blob | ephemeral public key | AES-GCM box.
// 0xFF never appears in UTF-8, so the marker cannot collide with a plain stored value.
enum GuardedValue {
    private static let marker = Data([0xFF, 0x01])
    private static let publicKeyLength = 65

    static func isGuarded(_ stored: Data) -> Bool {
        stored.starts(with: marker)
    }

    static func seal(_ value: String) throws -> Data {
        var accessError: Unmanaged<CFError>?
        guard let access = SecAccessControlCreateWithFlags(
            nil,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage, .userPresence],
            &accessError
        ) else {
            throw KeyholeError.guardUnavailable(accessError?.takeRetainedValue().localizedDescription ?? "unknown")
        }
        do {
            let enclaveKey = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: access)
            let ephemeral = P256.KeyAgreement.PrivateKey()
            let shared = try ephemeral.sharedSecretFromKeyAgreement(with: enclaveKey.publicKey)
            guard let box = try AES.GCM.seal(Data(value.utf8), using: symmetricKey(from: shared)).combined else {
                throw KeyholeError.corruptedValue
            }
            let blob = enclaveKey.dataRepresentation
            let length = UInt16(blob.count)
            return marker + Data([UInt8(length >> 8), UInt8(length & 0xFF)]) + blob + ephemeral.publicKey.x963Representation + box
        } catch let error as KeyholeError {
            throw error
        } catch {
            throw KeyholeError.guardUnavailable(error.localizedDescription)
        }
    }

    static func open(_ stored: Data, context: LAContext) throws -> String {
        let bytes = Data(stored)
        let headerLength = marker.count + 2
        guard bytes.count > headerLength else { throw KeyholeError.corruptedValue }
        let blobLength = Int(bytes[marker.count]) << 8 | Int(bytes[marker.count + 1])
        let blobEnd = headerLength + blobLength
        let publicKeyEnd = blobEnd + publicKeyLength
        guard bytes.count > publicKeyEnd else { throw KeyholeError.corruptedValue }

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
            throw KeyholeError.corruptedValue
        }

        let shared: SharedSecret
        do {
            shared = try enclaveKey.sharedSecretFromKeyAgreement(with: ephemeralKey)
        } catch {
            throw KeyholeError.approvalDenied(error.localizedDescription)
        }
        guard let plain = try? AES.GCM.open(box, using: symmetricKey(from: shared)) else {
            throw KeyholeError.corruptedValue
        }
        return String(decoding: plain, as: UTF8.self)
    }

    private static func symmetricKey(from shared: SharedSecret) -> SymmetricKey {
        shared.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(), sharedInfo: Data("keyhole".utf8), outputByteCount: 32)
    }
}

public enum Approval {
    private static let reasonLimit = 160

    public static func request(reason: String) throws -> LAContext {
        let context = LAContext()
        let done = DispatchSemaphore(value: 0)
        var failure: Error?
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
            if !success { failure = error ?? KeyholeError.approvalDenied("unknown") }
            done.signal()
        }
        done.wait()
        if let failure { throw KeyholeError.approvalDenied(failure.localizedDescription) }
        return context
    }

    public static func describe(_ parts: [String]) -> String {
        let visible = String(String.UnicodeScalarView(parts.joined(separator: " ").unicodeScalars.map {
            CharacterSet.controlCharacters.contains($0) ? " " : $0
        }))
        let text = visible.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard text.count > reasonLimit else { return text }
        return "\(text.prefix(reasonLimit))… (뒤 \(text.count - reasonLimit)자 생략)"
    }
}
