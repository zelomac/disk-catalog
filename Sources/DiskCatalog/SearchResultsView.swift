import SwiftUI

/// Search results across all cataloged drives, with an optional extension filter.
struct SearchResultsView: View {
    let store: CatalogStore
    let query: String
    let driveRoots: [String: URL]  // connected drives, keyed by volume UUID
    @Binding var selected: CatalogNode?

    @ViewState private var extensionFilter = ""
    @ViewState private var results: [SearchResult] = []
    @ViewState private var selection = Set<SearchResult.ID>()

    private struct SearchKey: Hashable {
        let query: String
        let extensions: [String]
    }

    /// "jpg, .CR2 png" -> ["jpg", "cr2", "png"]
    private var extensions: [String] {
        extensionFilter
            .split(whereSeparator: { $0 == "," || $0.isWhitespace })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".")).lowercased() }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Extensions (e.g. jpg cr2)", text: $extensionFilter)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 240)
                Spacer()
                Text(summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
            Table(results.prefix(CatalogStore.searchLimit), selection: $selection) {
                TableColumn("Name") { item in
                    Label(item.name, systemImage: item.isDir ? "folder" : "doc")
                }
                TableColumn("Tags") { item in TagDots(tags: item.tags) }
                    .width(min: 30, ideal: 40)
                TableColumn("Drive") { item in
                    Text(item.volumeName).foregroundStyle(.secondary)
                }
                .width(min: 80, ideal: 110)
                TableColumn("Folder") { item in
                    Text(item.folder)
                        .foregroundStyle(.secondary)
                        .truncationMode(.middle)
                        .help(item.folder)
                }
                TableColumn("Size") { item in
                    Text(item.size.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "--")
                        .foregroundStyle(.secondary)
                }
                .width(80)
                TableColumn("Modified") { item in
                    Text(item.modifiedAt?.formatted(date: .abbreviated, time: .shortened) ?? "")
                        .foregroundStyle(.secondary)
                }
                .width(150)
            }
            .contextMenu(forSelectionType: SearchResult.ID.self) { ids in
                Button("Reveal in Finder") { reveal(ids) }
                    .disabled(root(for: ids) == nil)
            } primaryAction: { ids in
                reveal(ids)  // double-click, if the drive is connected
            }
            StatusBar(store: store, visibleCount: min(results.count, CatalogStore.searchLimit))
        }
        .onChange(of: selection) {
            selected = results.first { selection.contains($0.id) }.flatMap(node)
        }
        .navigationTitle("Search")
        .task(id: SearchKey(query: query, extensions: extensions)) {
            // Wait for a pause in typing before querying.
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
            results = store.search(query, extensions: extensions)
        }
    }

    /// The search result as a catalog node, for the Inspector.
    private func node(_ result: SearchResult) -> CatalogNode? {
        guard let volume = store.volumes.first(where: { $0.uuid == result.volumeUUID }) else { return nil }
        let item = CatalogItem(id: result.id, name: result.name, path: result.path, isDir: result.isDir,
                               size: result.size, modifiedAt: result.modifiedAt, createdAt: result.createdAt,
                               tags: result.tags)
        return CatalogNode(volume: volume, item: item)
    }

    private func root(for ids: Set<SearchResult.ID>) -> URL? {
        results.first { ids.contains($0.id) }.flatMap { driveRoots[$0.volumeUUID] }
    }

    private func reveal(_ ids: Set<SearchResult.ID>) {
        guard let item = results.first(where: { ids.contains($0.id) }),
              let root = driveRoots[item.volumeUUID] else { return }
        Finder.reveal(root: root, relativePath: item.path)
    }

    private var summary: String {
        if results.count > CatalogStore.searchLimit {
            return "Showing first \(CatalogStore.searchLimit.formatted()) results"
        }
        return results.count == 1 ? "1 result" : "\(results.count.formatted()) results"
    }
}
