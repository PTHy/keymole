import Foundation

public struct OutputMasker {
    public static let replacement = Array("<concealed by keymole>".utf8)

    private let secrets: [[UInt8]]
    private var pending: [UInt8] = []

    public init(secrets: [String]) {
        self.secrets = Set(secrets).filter { !$0.isEmpty }.map { Array($0.utf8) }.sorted { $0.count > $1.count }
    }

    public mutating func process(_ chunk: [UInt8]) -> [UInt8] {
        scan(pending + chunk, holdPartial: true)
    }

    public mutating func finish() -> [UInt8] {
        scan(pending, holdPartial: false)
    }

    private mutating func scan(_ input: [UInt8], holdPartial: Bool) -> [UInt8] {
        var output: [UInt8] = []
        output.reserveCapacity(input.count)
        var index = 0
        pending = []
        while index < input.count {
            let remaining = input[index...]
            if holdPartial, secrets.contains(where: { $0.count > remaining.count && $0.starts(with: remaining) }) {
                pending = Array(remaining)
                break
            }
            if let secret = secrets.first(where: { remaining.starts(with: $0) }) {
                output += Self.replacement
                index += secret.count
            } else {
                output.append(input[index])
                index += 1
            }
        }
        return output
    }
}
