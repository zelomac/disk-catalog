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
}

struct CatalogItem: Identifiable, Hashable {
    let id: Int64
    let name: String
    let isDir: Bool
    let size: Int64?
    let modifiedAt: Date?
}

/// Read access to the catalog for the UI (main thread).
@MainActor
@Observable
final class CatalogStore {
    private(set) var volumes: [CatalogVolume] = []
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
                SELECT id, uuid, name, capacity, used, format, scanned_at, item_count
                FROM volumes ORDER BY name COLLATE NOCASE
                """)
            var result: [CatalogVolume] = []
            while try stmt.step() {
                result.append(CatalogVolume(
                    id: stmt.int64(0), uuid: stmt.text(1), name: stmt.text(2),
                    capacity: stmt.int64(3), used: stmt.int64(4), format: stmt.text(5),
                    scannedAt: stmt.optionalInt64(6).map(date), itemCount: stmt.int64(7)))
            }
            volumes = result
        } catch {
            errorMessage = String(describing: error)
        }
    }

    /// Contents of one folder (`parent` nil = drive root), folders first, then by name.
    func children(volume: Int64, parent: Int64?) -> [CatalogItem] {
        guard let db else { return [] }
        do {
            let stmt = try db.prepare("""
                SELECT id, name, is_dir, size, modified_at FROM items
                WHERE volume_id = ? AND parent_id IS ?
                ORDER BY is_dir DESC, name COLLATE NOCASE
                """)
            stmt.bind(1, volume)
            stmt.bind(2, parent)
            var result: [CatalogItem] = []
            while try stmt.step() {
                result.append(CatalogItem(
                    id: stmt.int64(0), name: stmt.text(1), isDir: stmt.int64(2) != 0,
                    size: stmt.optionalInt64(3), modifiedAt: stmt.optionalInt64(4).map(date)))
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
