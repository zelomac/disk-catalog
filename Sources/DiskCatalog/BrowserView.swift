import SwiftUI

/// Browses a cataloged drive's folders from the catalog (works while the drive is disconnected).
struct BrowserView: View {
    let store: CatalogStore
    let volume: CatalogVolume
    let driveRoot: URL?  // nil while the drive is not connected

    @ViewState private var path: [CatalogItem] = []  // folders opened, from the root down
    @ViewState private var items: [CatalogItem] = []
    @ViewState private var selection = Set<CatalogItem.ID>()

    var body: some View {
        VStack(spacing: 0) {
            breadcrumb
            Divider()
            Table(items, selection: $selection) {
                TableColumn("Name") { item in
                    Label(item.name, systemImage: item.isDir ? "folder" : "doc")
                }
                TableColumn("Size") { item in
                    Text(item.size.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "--")
                        .foregroundStyle(.secondary)
                }
                .width(90)
                TableColumn("Modified") { item in
                    Text(item.modifiedAt?.formatted(date: .abbreviated, time: .shortened) ?? "")
                        .foregroundStyle(.secondary)
                }
                .width(170)
            }
            .contextMenu(forSelectionType: CatalogItem.ID.self) { ids in
                Button("Reveal in Finder") { reveal(ids) }
                    .disabled(driveRoot == nil || ids.isEmpty)
            } primaryAction: { ids in
                // Double-click (or Return) opens a folder, or reveals a file if the drive is connected.
                guard let id = ids.first, let item = items.first(where: { $0.id == id }) else { return }
                if item.isDir { path.append(item) } else { reveal(ids) }
            }
            StatusBar(store: store, visibleCount: items.count)
        }
        .navigationTitle(volume.name)
        .navigationSubtitle("\(volume.itemCount.formatted()) items")
        .task(id: path.last?.id) {
            selection = []
            items = store.children(volume: volume.id, parent: path.last?.id)
        }
    }

    private func reveal(_ ids: Set<CatalogItem.ID>) {
        guard let driveRoot, let item = items.first(where: { ids.contains($0.id) }) else { return }
        Finder.reveal(root: driveRoot, relativePath: item.path)
    }

    private var breadcrumb: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                Button(volume.name) { path = [] }
                ForEach(Array(path.enumerated()), id: \.element.id) { index, folder in
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button(folder.name) { path = Array(path.prefix(index + 1)) }
                }
            }
            .buttonStyle(.link)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }
}
