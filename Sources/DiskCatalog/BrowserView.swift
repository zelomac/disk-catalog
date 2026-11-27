import SwiftUI

/// Browses a cataloged drive's folders from the catalog (works while the drive is disconnected).
struct BrowserView: View {
    let store: CatalogStore
    let volume: CatalogVolume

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
            .contextMenu(forSelectionType: CatalogItem.ID.self) { _ in
            } primaryAction: { ids in
                // Double-click (or Return) opens a folder.
                if let id = ids.first, let item = items.first(where: { $0.id == id }), item.isDir {
                    path.append(item)
                }
            }
        }
        .navigationTitle(volume.name)
        .navigationSubtitle("\(volume.itemCount.formatted()) items")
        .task(id: path.last?.id) {
            selection = []
            items = store.children(volume: volume.id, parent: path.last?.id)
        }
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
