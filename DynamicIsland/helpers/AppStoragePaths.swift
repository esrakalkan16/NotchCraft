import Foundation

enum AppStoragePaths {
    static let applicationSupport = userDirectory(.applicationSupportDirectory)
    static let caches = userDirectory(.cachesDirectory)
    static let temporary = FileManager.default.temporaryDirectory
        .appendingPathComponent(bundleIdentifier, isDirectory: true)

    private static func userDirectory(_ directory: FileManager.SearchPathDirectory) -> URL {
        FileManager.default.urls(for: directory, in: .userDomainMask).first?
            .appendingPathComponent(bundleIdentifier, isDirectory: true) ?? temporary
    }
}
