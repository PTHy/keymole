import Foundation

let arguments = Array(CommandLine.arguments.dropFirst())
if let first = arguments.first, CLI.commands.contains(first) {
    CLI.main(arguments)
}
MainActor.assumeIsolated { KeyholeApp.run() }
