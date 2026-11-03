import Foundation
import KeyholeCore

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let usage = """
usage:
  keyhole-cli list
  keyhole-cli set NAMESPACE NAME   (value is read from stdin)
  keyhole-cli delete NAMESPACE NAME
  keyhole-cli ref NAMESPACE NAME
"""

let args = Array(CommandLine.arguments.dropFirst())
do {
    switch (args.first, args.count) {
    case ("list", 1):
        for entry in try EnvchainKeychain.list() {
            print("\(entry.namespace)\t\(entry.name)")
        }
    case ("set", 3):
        let input = FileHandle.standardInput.readDataToEndOfFile()
        var value = String(decoding: input, as: UTF8.self)
        if value.hasSuffix("\n") { value.removeLast() }
        try EnvchainKeychain.save(namespace: args[1], name: args[2], value: value)
    case ("delete", 3):
        try EnvchainKeychain.delete(EnvchainEntry(namespace: args[1], name: args[2]))
    case ("ref", 3):
        print(Reference.text(for: EnvchainEntry(namespace: args[1], name: args[2]), style: .commandAndGuidance))
    default:
        fail(usage)
    }
} catch {
    fail(error.localizedDescription)
}
