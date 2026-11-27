import Foundation
import Observation

struct CatalogVolume: Identifiable, Hashable {
    let id: Int64
    let uuid: String
    let name: String
    let capacity: Int64
    let used: Int64
    let format: String
    let scannedAt: Date?
    let itemCount: Int64
    let filesSize: Int64  // total size of the cataloged files
    var note: String?  // the user's comments about this drive
    var kind: String?  // "USB HD", "SD card"… nil if unknown
    var iconData: Data?  // PNG captured at scan time

    var free: Int64 { capacity - used }
}

struct CatalogItem: Identifiable, Hashable {
    let id: Int64
    let name: String
    let path: String  // relative to the drive root
    let isDir: Bool
    let size: Int64?
    let modifiedAt: Date?
    let createdAt: Date?
    var tags: [FinderTag] = []
}

struct SearchResult: Identifiable, Hashable {
    let id: Int64
    let name: String
    let path: String  // relative to the drive root
    let isDir: Bool
    let size: Int64?
    let modifiedAt: Date?
    let createdAt: Date?
    var tags: [FinderTag] = []
    let volumeName: String
    let volumeUUID: String

    /// Parent folder, relative to the drive root.
    var folder: String { (path as NSString).deletingLastPathComponent }
}

/// Read access to the catalog for the UI (main thread).
@MainActor
@Observable
final class CatalogStore {
    private(set) var volumes: [CatalogVolume] = []
    /// Bumped whenever the catalog is reloaded (scan, delete), so views can drop
    /// what they loaded. Editing a comment does not bump it.
    private(set) var revision = 0
    private(set) var errorMessage: String?
    private let db: Database?

    init() {
        do {
            db = try Database()
        } catch {
            db = nil
            errorMessage = String(describing: error)
        }
        reload()
    }

    func reload() {
        guard let db else { return }
        do {
            let stmt = try db.prepare("""
                SELECT v.id, v.uuid, v.name, v.capacity, v.used, v.format, v.scanned_at, v.item_count,
                    (SELECT ifnull(sum(size), 0) FROM items
                     WHERE volume_id = v.id AND parent_id IS NULL),
                    v.note, v.kind, v.icon
                FROM volumes v ORDER BY v.name COLLATE NOCASE
                """)
            var result: [CatalogVolume] = []
            while try stmt.step() {
                result.append(CatalogVolume(
                    id: stmt.int64(0), uuid: stmt.text(1), name: stmt.text(2),
                    capacity: stmt.int64(3), used: stmt.int64(4), format: stmt.text(5),
                    scannedAt: stmt.optionalInt64(6).map(date), itemCount: stmt.int64(7),
                    filesSize: stmt.int64(8), note: stmt.optionalText(9), kind: stmt.optionalText(10),
                    iconData: stmt.optionalData(11)))
            }
            volumes = result
            revision += 1
        } catch {
            errorMessage = String(describing: error)
        }
    }

    /// Removes a drive's catalog (its items go with it). The drive itself is not touched.
    func deleteVolume(_ id: Int64) {
        guard let db else { return }
        do {
            try db.exec("BEGIN IMMEDIATE")
            let stmt = try db.prepare("DELETE FROM volumes WHERE id = ?")
            stmt.bind(1, id)
            try stmt.step()
            try db.exec("COMMIT")
        } catch {
            try? db.exec("ROLLBACK")
            errorMessage = String(describing: error)
        }
        reload()
    }

    /// Saves the comments for a drive. Kept across re-scans.
    func setNote(_ note: String, volumeID: Int64) {
        guard let db else { return }
        let value = note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : note
        do {
            let stmt = try db.prepare("UPDATE volumes SET note = ? WHERE id = ?")
            stmt.bind(1, value)
            stmt.bind(2, volumeID)
            try stmt.step()
            if let index = volumes.firstIndex(where: { $0.id == volumeID }) {
                volumes[index].note = value
            }
        } catch {
            errorMessage = String(describing: error)
        }
    }

    /// Changes the kind of a drive. Kept across re-scans.
    /// Stores a drive's icon (for drives cataloged before icons were kept).
    func setIcon(_ data: Data, volumeID: Int64) {
        guard let db else { return }
        do {
            let stmt = try db.prepare("UPDATE volumes SET icon = ? WHERE id = ?")
            stmt.bind(1, data)
            stmt.bind(2, volumeID)
            try stmt.step()
            if let index = volumes.firstIndex(where: { $0.id == volumeID }) {
                volumes[index].iconData = data
            }
        } catch {
            errorMessage = String(describing: error)
        }
    }

    func setKind(_ kind: String, volumeID: Int64) {
        guard let db else { return }
        do {
            let stmt = try db.prepare("UPDATE volumes SET kind = ? WHERE id = ?")
            stmt.bind(1, kind)
            stmt.bind(2, volumeID)
            try stmt.step()
            if let index = volumes.firstIndex(where: { $0.id == volumeID }) {
                volumes[index].kind = kind
            }
        } catch {
            errorMessage = String(describing: error)
        }
    }

    /// Contents of one folder (`parent` nil = drive root), folders first, then by name.
    func children(volume: Int64, parent: Int64?) -> [CatalogItem] {
        guard let db else { return [] }
        do {
            let stmt = try db.prepare("""
                SELECT id, name, path, is_dir, size, modified_at, created_at, tags FROM items
                WHERE volume_id = ? AND parent_id IS ?
                ORDER BY is_dir DESC, name COLLATE NOCASE
                """)
            stmt.bind(1, volume)
            stmt.bind(2, parent)
            var result: [CatalogItem] = []
            while try stmt.step() {
                result.append(CatalogItem(
                    id: stmt.int64(0), name: stmt.text(1), path: stmt.text(2),
                    isDir: stmt.int64(3) != 0, size: stmt.optionalInt64(4),
                    modifiedAt: stmt.optionalInt64(5).map(date),
                    createdAt: stmt.optionalInt64(6).map(date),
                    tags: FinderTag.parse(stmt.optionalText(7))))
            }
            return result
        } catch {
            errorMessage = String(describing: error)
            return []
        }
    }

    static let searchLimit = 1000

    /// Finds items on all drives whose name contains every word of `text`,
    /// optionally limited to some extensions. Returns at most `searchLimit` + 1
    /// rows, so the caller can tell the list was cut.
    func search(_ text: String, extensions: [String]) -> [SearchResult] {
        guard let db else { return [] }
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        var conditions: [String] = []
        var values: [String] = []

        // The trigram index needs at least 3 characters; shorter words use LIKE.
        let indexed = words.filter { $0.count >= 3 }
        if !indexed.isEmpty {
            conditions.append("i.id IN (SELECT rowid FROM items_fts WHERE items_fts MATCH ?)")
            values.append(indexed.map { "\"\($0.replacingOccurrences(of: "\"", with: "\"\""))\"" }
                .joined(separator: " "))
        }
        for word in words where word.count < 3 {
            conditions.append("i.name LIKE ? ESCAPE '\\'")
            let escaped = word.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "%", with: "\\%")
                .replacingOccurrences(of: "_", with: "\\_")
            values.append("%\(escaped)%")
        }
        if !extensions.isEmpty {
            conditions.append("i.ext IN (\(Array(repeating: "?", count: extensions.count).joined(separator: ", ")))")
            values += extensions
        }
        guard !conditions.isEmpty else { return [] }

        do {
            let stmt = try db.prepare("""
                SELECT i.id, i.name, i.path, i.is_dir, i.size, i.modified_at, v.name, v.uuid, i.created_at, i.tags
                FROM items i JOIN volumes v ON v.id = i.volume_id
                WHERE \(conditions.joined(separator: " AND "))
                ORDER BY i.name COLLATE NOCASE
                LIMIT \(Self.searchLimit + 1)
                """)
            for (index, value) in values.enumerated() {
                stmt.bind(Int32(index + 1), value)
            }
            var result: [SearchResult] = []
            while try stmt.step() {
                result.append(SearchResult(
                    id: stmt.int64(0), name: stmt.text(1), path: stmt.text(2),
                    isDir: stmt.int64(3) != 0, size: stmt.optionalInt64(4),
                    modifiedAt: stmt.optionalInt64(5).map(date),
                    createdAt: stmt.optionalInt64(8).map(date),
                    tags: FinderTag.parse(stmt.optionalText(9)),
                    volumeName: stmt.text(6), volumeUUID: stmt.text(7)))
            }
            return result
        } catch {
            errorMessage = String(describing: error)
            return []
        }
    }

    private func date(_ seconds: Int64) -> Date {
        Date(timeIntervalSince1970: TimeInterval(seconds))
    }
}
