import Foundation
import SQLite3

struct DatabaseError: Error, CustomStringConvertible {
    let description: String
}

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Thin wrapper over the system SQLite library. One instance per thread.
final class Database {
    private var db: OpaquePointer?

    static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DiskCatalog/catalog.sqlite")
    }

    init(url: URL = Database.defaultURL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard sqlite3_open(url.path, &db) == SQLITE_OK else {
            throw DatabaseError(description: "Cannot open catalog at \(url.path)")
        }
        sqlite3_busy_timeout(db, 5000)  // the UI and a running scan use separate connections
        try exec("PRAGMA journal_mode = WAL; PRAGMA foreign_keys = ON;")
        try createSchema()
    }

    deinit { sqlite3_close(db) }

    var lastInsertRowID: Int64 { sqlite3_last_insert_rowid(db) }

    func exec(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw lastError() }
    }

    func prepare(_ sql: String) throws -> Statement {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw lastError() }
        return Statement(stmt: stmt, database: self)
    }

    fileprivate func lastError() -> DatabaseError {
        DatabaseError(description: String(cString: sqlite3_errmsg(db)))
    }

    private func createSchema() throws {
        try exec("""
            CREATE TABLE IF NOT EXISTS volumes (
                id INTEGER PRIMARY KEY,
                uuid TEXT NOT NULL UNIQUE,
                name TEXT NOT NULL,
                capacity INTEGER,
                used INTEGER,
                format TEXT,
                scanned_at INTEGER,
                item_count INTEGER,
                note TEXT
            );
            CREATE TABLE IF NOT EXISTS items (
                id INTEGER PRIMARY KEY,
                volume_id INTEGER NOT NULL REFERENCES volumes(id) ON DELETE CASCADE,
                parent_id INTEGER,
                name TEXT NOT NULL,
                path TEXT NOT NULL,
                is_dir INTEGER NOT NULL,
                size INTEGER,
                modified_at INTEGER,
                created_at INTEGER,
                ext TEXT
            );
            CREATE INDEX IF NOT EXISTS items_volume_parent ON items(volume_id, parent_id);
            """)

        // Version 1: full-text index on item names. The trigram tokenizer matches any
        // part of a name ("p_93" finds "BCP_9331.CR2"), case-insensitively.
        if try userVersion() < 1 {
            try exec("""
                BEGIN;
                CREATE VIRTUAL TABLE IF NOT EXISTS items_fts USING fts5(
                    name, content='items', content_rowid='id', tokenize='trigram');
                CREATE TRIGGER IF NOT EXISTS items_ai AFTER INSERT ON items BEGIN
                    INSERT INTO items_fts(rowid, name) VALUES (new.id, new.name);
                END;
                CREATE TRIGGER IF NOT EXISTS items_ad AFTER DELETE ON items BEGIN
                    INSERT INTO items_fts(items_fts, rowid, name) VALUES ('delete', old.id, old.name);
                END;
                INSERT INTO items_fts(items_fts) VALUES ('rebuild');
                PRAGMA user_version = 1;
                COMMIT;
                """)
        }
    }

    private func userVersion() throws -> Int64 {
        let stmt = try prepare("PRAGMA user_version")
        return try stmt.step() ? stmt.int64(0) : 0
    }
}

final class Statement {
    private let stmt: OpaquePointer?
    private let database: Database

    fileprivate init(stmt: OpaquePointer?, database: Database) {
        self.stmt = stmt
        self.database = database
    }

    deinit { sqlite3_finalize(stmt) }

    func bind(_ index: Int32, _ value: Int64?) {
        if let value { sqlite3_bind_int64(stmt, index, value) } else { sqlite3_bind_null(stmt, index) }
    }

    func bind(_ index: Int32, _ value: String?) {
        if let value { sqlite3_bind_text(stmt, index, value, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, index) }
    }

    /// Runs the statement. Returns true if a row is available.
    @discardableResult
    func step() throws -> Bool {
        switch sqlite3_step(stmt) {
        case SQLITE_ROW: return true
        case SQLITE_DONE: return false
        default: throw database.lastError()
        }
    }

    func int64(_ column: Int32) -> Int64 { sqlite3_column_int64(stmt, column) }

    func optionalInt64(_ column: Int32) -> Int64? {
        sqlite3_column_type(stmt, column) == SQLITE_NULL ? nil : int64(column)
    }

    func text(_ column: Int32) -> String {
        sqlite3_column_text(stmt, column).map { String(cString: $0) } ?? ""
    }

    func reset() {
        sqlite3_reset(stmt)
        sqlite3_clear_bindings(stmt)
    }
}
