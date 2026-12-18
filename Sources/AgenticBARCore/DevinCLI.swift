import Foundation

/// Looks for a `devin` executable on PATH and in the usual install locations.
/// The check never logs the path it found.
public enum DevinCLI {
    public static func isInstalled(path: String? = nil,
                                   homeDirectory: String? = nil,
                                   isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }) -> Bool {
        let path = path ?? ProcessInfo.processInfo.environment["PATH"] ?? ""
        let home = homeDirectory ?? FileManager.default.homeDirectoryForCurrentUser.path
        var directories = path.split(separator: ":").map(String.init)
        directories.append((home as NSString).appendingPathComponent(".local/bin"))
        directories.append("/opt/homebrew/bin")
        directories.append("/usr/local/bin")

        var seen = Set<String>()
        for directory in directories where seen.insert(directory).inserted {
            let candidate = (directory as NSString).appendingPathComponent("devin")
            if isExecutable(candidate) { return true }
        }
        return false
    }
}
