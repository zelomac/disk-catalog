import AppKit
import UniformTypeIdentifiers

/// One row in the list or column view: a cataloged drive, or a folder or file on it.
struct CatalogNode: Identifiable, Hashable {
    enum ID: Hashable {
        case volume(Int64)
        case item(Int64)
    }

    let volume: CatalogVolume
    let item: CatalogItem?  // nil for the drive itself

    var id: ID { item.map { .item($0.id) } ?? .volume(volume.id) }
    var isDrive: Bool { item == nil }
    var isContainer: Bool { item?.isDir ?? true }
    var name: String { item?.name ?? volume.name }
    var path: String { item?.path ?? "" }  // relative to the drive root
    /// Drives: space used on the disk at scan time (sparse files such as VM disks
    /// declare far more than they take). Folders and files: size as the Finder shows it.
    var size: Int64? { item == nil ? volume.used : item?.size }
    var free: Int64? { item == nil ? volume.free : nil }
    var modifiedAt: Date? { item?.modifiedAt }
    var tags: [FinderTag] { item?.tags ?? [] }

    @MainActor var kind: String {
        guard let item else { return volume.kind ?? DriveKind.unknown }
        if item.isDir { return "Folder" }
        return KindNames.name(forExtension: (item.name as NSString).pathExtension)
    }

    var systemImage: String {
        isDrive ? "externaldrive.fill" : (isContainer ? "folder.fill" : "doc")
    }
}

/// "mp3" -> "MP3 audio", cached because tables ask for it on every redraw.
@MainActor
enum KindNames {
    private static var cache: [String: String] = [:]

    static func name(forExtension ext: String) -> String {
        let key = ext.lowercased()
        if let cached = cache[key] { return cached }
        let name = key.isEmpty ? "Document"
            : (UTType(filenameExtension: key)?.localizedDescription ?? "\(key.uppercased()) file")
        cache[key] = name
        return name
    }
}

/// What the views can do with a drive or item, wired up by ContentView.
@MainActor
struct DriveActions {
    let roots: [String: URL]  // connected drives, keyed by volume UUID
    let rescan: (CatalogVolume) -> Void
    let delete: (CatalogVolume) -> Void

    func isOnline(_ volume: CatalogVolume) -> Bool { roots[volume.uuid] != nil }

    func reveal(_ node: CatalogNode) {
        guard let root = roots[node.volume.uuid] else { return }
        Finder.reveal(root: root, relativePath: node.path)
    }
}

extension CatalogStore {
    func children(of node: CatalogNode) -> [CatalogNode] {
        children(volume: node.volume.id, parent: node.item?.id)
            .map { CatalogNode(volume: node.volume, item: $0) }
    }
}

enum Format {
    static func bytes(_ value: Int64?) -> String {
        value.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? ""
    }

    static func date(_ value: Date?) -> String {
        value?.formatted(date: .abbreviated, time: .shortened) ?? ""
    }
}
