import Foundation

struct ScanProgress: Sendable {
    var itemCount: Int
    var currentFolder: String
    var fraction: Double  // estimated, 0...0.99 while scanning
}

struct ScanResult: Sendable {
    var itemCount: Int
    var unreadableFolders: Int
}

/// Walks a mounted volume (read-only) and stores its items in the catalog.
/// The whole re-scan runs in one transaction: if it fails or is cancelled,
/// the previous catalog of that volume stays as it was.
enum Scanner {
    private static let skippedFolders: Set<String> = [
        ".Spotlight-V100", ".fseventsd", ".Trashes", ".TemporaryItems", ".DocumentRevisions-V100",
    ]

    /// Top-level folders of the startup disk that hold macOS itself, devices, or
    /// other mounted drives (/Volumes, /System/Volumes). Apps, Library and Users are kept.
    private static let startupDiskSkips: Set<String> = [
        "System", "Volumes", "private", "dev", "cores", "bin", "sbin", "usr",
        ".vol", ".nofollow", ".resolve", "Network",
    ]

    /// Cloud folders inside a user's Library: Google Drive, Dropbox, OneDrive
    /// (CloudStorage) and iCloud Drive (Mobile Documents). Their files live online,
    /// and listing them can stall the scan while the cloud service answers.
    private static let cloudFolders: Set<String> = ["CloudStorage", "Mobile Documents"]

    private static func isCloudFolder(_ url: URL) -> Bool {
        cloudFolders.contains(url.lastPathComponent)
            && url.deletingLastPathComponent().lastPathComponent == "Library"
    }

    private static let keys: [URLResourceKey] = [
        .isDirectoryKey, .fileSizeKey, .contentModificationDateKey, .creationDateKey,
    ]

    /// Counts folders the enumerator could not read. Only touched on the scanning thread.
    private final class ErrorCounter: @unchecked Sendable {
        var count = 0
    }

    static func scan(_ volume: MountedVolume, icon: Data?,
                     progress: @Sendable (ScanProgress) -> Void) throws -> ScanResult {
        let db = try Database()
        try db.exec("BEGIN IMMEDIATE")
        do {
            let result = try scan(volume, icon: icon, into: db, progress: progress)
            try db.exec("COMMIT")
            return result
        } catch {
            try? db.exec("ROLLBACK")
            throw error
        }
    }

    private static func scan(_ volume: MountedVolume, icon: Data?, into db: Database,
                             progress: @Sendable (ScanProgress) -> Void) throws -> ScanResult {
        let uuid = volume.catalogKey
        let upsert = try db.prepare("""
            INSERT INTO volumes (uuid, name, capacity, used, format, kind, icon) VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(uuid) DO UPDATE SET name = excluded.name, capacity = excluded.capacity,
                used = excluded.used, format = excluded.format,
                kind = coalesce(volumes.kind, excluded.kind),  -- keep the user's choice
                icon = coalesce(excluded.icon, volumes.icon)
            RETURNING id, item_count
            """)
        upsert.bind(1, uuid)
        upsert.bind(2, volume.name)
        upsert.bind(3, volume.capacity)
        upsert.bind(4, volume.capacity - volume.available)
        upsert.bind(5, volume.format)
        upsert.bind(6, DriveKind.guess(for: volume.url))
        upsert.bind(7, icon)
        guard try upsert.step() else { throw DatabaseError(description: "Volume upsert returned no id") }
        let volumeID = upsert.int64(0)
        let previousItemCount = upsert.optionalInt64(1) ?? 0  // 0 on a first scan
        upsert.reset()

        // The total is unknown until the walk ends, so progress is an estimate:
        // a re-scan compares with the previous item count, a first scan compares
        // the bytes seen so far with the drive's used space.
        let usedBytes = volume.capacity - volume.available
        var bytesSeen: Int64 = 0
        func estimatedFraction(_ count: Int) -> Double {
            let fraction = previousItemCount > 0
                ? Double(count) / Double(previousItemCount)
                : Double(bytesSeen) / Double(max(usedBytes, 1))
            return min(fraction, 0.99)
        }

        let clear = try db.prepare("DELETE FROM items WHERE volume_id = ?")
        clear.bind(1, volumeID)
        try clear.step()

        let insert = try db.prepare("""
            INSERT INTO items (volume_id, parent_id, name, path, is_dir, size, modified_at, created_at, ext, tags)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """)

        let errors = ErrorCounter()
        let rootPath = volume.url.standardizedFileURL.path
        guard let enumerator = FileManager.default.enumerator(
            at: volume.url, includingPropertiesForKeys: keys, options: [],
            errorHandler: { url, error in
                errors.count += 1
                NSLog("DiskCatalog: cannot read %@: %@", url.path, error.localizedDescription)
                return true
            })
        else { throw DatabaseError(description: "Cannot read \(volume.url.path)") }

        var folderIDs: [String: Int64] = [:]  // relative folder path -> item id
        var count = 0
        var currentFolder = ""

        for case let url as URL in enumerator {
            if Task.isCancelled { throw CancellationError() }

            let name = url.lastPathComponent
            let values = try? url.resourceValues(forKeys: Set(keys))
            let isDir = values?.isDirectory ?? false

            if isDir && (skippedFolders.contains(name)
                || (volume.isInternal && enumerator.level == 1 && startupDiskSkips.contains(name))
                || (volume.isInternal && isCloudFolder(url))) {
                enumerator.skipDescendants()
                continue
            }
            // Finder metadata and AppleDouble files ("._name" on non-Mac drives) are noise.
            if name == ".DS_Store" || name.hasPrefix("._") { continue }

            let path = relativePath(of: url, root: rootPath)
            let parentPath = (path as NSString).deletingLastPathComponent
            let ext = isDir ? "" : (name as NSString).pathExtension.lowercased()

            insert.bind(1, volumeID)
            insert.bind(2, parentPath.isEmpty ? nil : folderIDs[parentPath])
            insert.bind(3, name)
            insert.bind(4, path)
            insert.bind(5, isDir ? 1 : 0)
            let size = isDir ? nil : values?.fileSize.map(Int64.init)
            bytesSeen += size ?? 0
            insert.bind(6, size)
            insert.bind(7, values?.contentModificationDate.map { Int64($0.timeIntervalSince1970) })
            insert.bind(8, values?.creationDate.map { Int64($0.timeIntervalSince1970) })
            insert.bind(9, ext.isEmpty ? nil : ext)
            insert.bind(10, FinderTag.read(path: url.path))
            try insert.step()
            insert.reset()

            if isDir {
                folderIDs[path] = db.lastInsertRowID
                currentFolder = path
            }
            count += 1
            if count % 500 == 0 {
                progress(ScanProgress(itemCount: count, currentFolder: currentFolder,
                                      fraction: estimatedFraction(count)))
            }
        }

        try db.updateFolderSizes(volumeID: volumeID)

        let finish = try db.prepare("UPDATE volumes SET scanned_at = ?, item_count = ? WHERE id = ?")
        finish.bind(1, Int64(Date().timeIntervalSince1970))
        finish.bind(2, Int64(count))
        finish.bind(3, volumeID)
        try finish.step()

        return ScanResult(itemCount: count, unreadableFolders: errors.count)
    }

    private static func relativePath(of url: URL, root: String) -> String {
        var path = url.standardizedFileURL.path
        if path.hasPrefix(root) { path.removeFirst(root.count) }
        return path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}
