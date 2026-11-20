import Foundation

let arguments = Array(CommandLine.arguments.dropFirst())
if let first = arguments.first, CLI.commands.contains(first) {
    _ = Preferences.store
    CLI.main(arguments)
}
MainActor.assumeIsolated { KeymoleApp.run() }
