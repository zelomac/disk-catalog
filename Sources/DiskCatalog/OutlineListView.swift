import SwiftUI

/// All drives in one list. A folder's contents open in place under it (▸ / ▾).
/// Children are read from the catalog only when a folder is opened.
struct OutlineListView: View {
    let store: CatalogStore
    let actions: DriveActions
    @Binding var selected: CatalogNode?

    @ViewState private var expanded = Set<CatalogNode.ID>()
    @ViewState private var childCache: [CatalogNode.ID: [CatalogNode]] = [:]
    @ViewState private var selection = Set<CatalogNode.ID>()

    private struct Row: Identifiable {
        let node: CatalogNode
        let depth: Int
        var id: CatalogNode.ID { node.id }
    }

    /// The visible rows: drives, plus the contents of every opened folder.
    private var rows: [Row] {
        var result: [Row] = []
        func add(_ nodes: [CatalogNode], depth: Int) {
            for node in nodes {
                result.append(Row(node: node, depth: depth))
                if expanded.contains(node.id) {
                    add(childCache[node.id] ?? [], depth: depth + 1)
                }
            }
        }
        add(store.volumes.map { CatalogNode(volume: $0, item: nil) }, depth: 0)
        return result
    }

    var body: some View {
        let rows = rows
        VStack(spacing: 0) {
            Table(rows, selection: $selection) {
                TableColumn("Name") { row in nameCell(row) }
                    .width(min: 220, ideal: 360)
                TableColumn("Size") { row in
                    Text(Format.bytes(row.node.size)).foregroundStyle(.secondary)
                }
                .width(min: 70, ideal: 90)
                TableColumn("Free") { row in
                    Text(Format.bytes(row.node.free)).foregroundStyle(.secondary)
                }
                .width(min: 70, ideal: 90)
                TableColumn("Kind") { row in
                    Text(row.node.kind).foregroundStyle(.secondary)
                }
                .width(min: 70, ideal: 120)
                TableColumn("Tags") { row in TagDots(tags: row.node.tags) }
                    .width(min: 30, ideal: 50)
                TableColumn("Modified") { row in
                    Text(Format.date(row.node.modifiedAt)).foregroundStyle(.secondary)
                }
                .width(min: 100, ideal: 150)
            }
            .contextMenu(forSelectionType: CatalogNode.ID.self) { ids in
                if let node = rows.first(where: { ids.contains($0.id) })?.node {
                    NodeMenu(node: node, actions: actions)
                }
            } primaryAction: { ids in
                // Double-click opens or closes a folder, or reveals a file.
                guard let node = rows.first(where: { ids.contains($0.id) })?.node else { return }
                if node.isContainer { toggle(node) } else { actions.reveal(node) }
            }
            StatusBar(store: store, visibleCount: rows.count)
        }
        .onChange(of: selection) {
            selected = rows.first { selection.contains($0.id) }?.node
        }
        .onChange(of: store.revision) {
            // A drive was scanned or deleted: forget what was loaded.
            childCache = [:]
            expanded = []
            selection = []
        }
    }

    private func nameCell(_ row: Row) -> some View {
        HStack(spacing: 4) {
            Color.clear.frame(width: CGFloat(row.depth) * 16, height: 1)
            if row.node.isContainer {
                Button { toggle(row.node) } label: {
                    Image(systemName: expanded.contains(row.id) ? "chevron.down" : "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(expanded.contains(row.id) ? "Collapse" : "Expand")
            } else {
                Color.clear.frame(width: 12, height: 1)
            }
            NodeLabel(node: row.node, isOnline: actions.isOnline(row.node.volume))
        }
    }

    private func toggle(_ node: CatalogNode) {
        if expanded.contains(node.id) {
            expanded.remove(node.id)
        } else {
            if childCache[node.id] == nil { childCache[node.id] = store.children(of: node) }
            expanded.insert(node.id)
        }
    }
}

/// Icon and name, with a connected/not connected dot on drives.
struct NodeLabel: View {
    let node: CatalogNode
    let isOnline: Bool

    var body: some View {
        HStack(spacing: 6) {
            NodeIcon(node: node, size: 16)
            Text(node.name)
                .lineLimit(1)
                .truncationMode(.middle)
            if node.isDrive {
                Circle()
                    .fill(isOnline ? Color.green : Color.secondary.opacity(0.4))
                    .frame(width: 7, height: 7)
                    .help(isOnline ? "Connected" : "Not connected")
            }
        }
    }
}

/// The drive's own icon if it has one, otherwise a symbol.
struct NodeIcon: View {
    let node: CatalogNode
    let size: CGFloat

    var body: some View {
        if node.isDrive, let image = VolumeIcon.image(for: node.volume) {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            Image(systemName: node.systemImage)
                .font(.system(size: size * 0.8))
                .foregroundStyle(node.isContainer && !node.isDrive ? Color.accentColor : .secondary)
                .frame(width: size, height: size)
        }
    }
}

/// Right-click menu for a drive or item.
struct NodeMenu: View {
    let node: CatalogNode
    let actions: DriveActions

    var body: some View {
        let online = actions.isOnline(node.volume)
        Button("Reveal in Finder") { actions.reveal(node) }
            .disabled(!online)
        if node.isDrive {
            Button("Re-scan") { actions.rescan(node.volume) }
                .disabled(!online)
            Divider()
            Button("Delete Catalog…") { actions.delete(node.volume) }
        }
    }
}
