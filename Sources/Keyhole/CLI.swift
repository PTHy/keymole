import Darwin
import Foundation
import KeyholeCore

enum CLI {
    static let commands: Set<String> = ["run", "list", "set", "delete", "help", "--help", "-h"]

    static let usage = """
    usage:
      keyhole run NAMESPACE [--] COMMAND [ARG ...]
      keyhole list [NAMESPACE]
      keyhole set NAMESPACE NAME      (value is read from stdin)
      keyhole delete NAMESPACE NAME
    """

    static func main(_ args: [String]) -> Never {
        do {
            switch args.first {
            case "run":
                try run(Array(args.dropFirst()))
            case "list" where args.count <= 2:
                for entry in try KeychainStore.list(namespace: args.count == 2 ? args[1] : nil) {
                    print("\(entry.namespace)\t\(entry.name)")
                }
            case "set" where args.count == 3:
                let input = FileHandle.standardInput.readDataToEndOfFile()
                var value = String(decoding: input, as: UTF8.self)
                if value.hasSuffix("\n") { value.removeLast() }
                try KeychainStore.save(namespace: args[1], name: args[2], value: value)
            case "delete" where args.count == 3:
                try KeychainStore.delete(SecretEntry(namespace: args[1], name: args[2]))
            case "help", "--help", "-h":
                print(usage)
            default:
                fail(usage)
            }
            exit(0)
        } catch {
            fail("keyhole: " + (error.localizedDescription))
        }
    }

    private static func run(_ args: [String]) throws -> Never {
        guard let namespace = args.first else { fail(usage) }
        var command = Array(args.dropFirst())
        if command.first == "--" { command.removeFirst() }
        guard !command.isEmpty else { fail(usage) }

        for (name, value) in try KeychainStore.environment(for: namespace) {
            setenv(name, value, 1)
        }
        let cArgs = command.map { strdup($0) } + [nil]
        execvp(command[0], cArgs)
        fail("keyhole: \(command[0]): \(String(cString: strerror(errno)))")
    }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(1)
    }
}
