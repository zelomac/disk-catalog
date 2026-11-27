import AppKit

enum Finder {
    /// Shows an item of a mounted drive in the Finder. If the item no longer exists
    /// (the catalog is older than the drive), shows the closest folder that does.
    static func reveal(root: URL, relativePath: String) {
        var url = relativePath.isEmpty ? root : root.appendingPathComponent(relativePath)
        while !FileManager.default.fileExists(atPath: url.path), url.path.count > root.path.count {
            url = url.deletingLastPathComponent()
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
