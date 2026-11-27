import SwiftUI

/// Finder-style columns: drives first, then the contents of each selected folder.
struct ColumnBrowserView: View {
    let store: CatalogStore
    let actions: DriveActions
    @Binding var selected: CatalogNode?

    @ViewState private var trail: [CatalogNode] = []  // the selected node in each column
    @ViewState private var childCache: [CatalogNode.ID: [CatalogNode]] = [:]

    private var columns: [[CatalogNode]] {
        var result = [store.volumes.map { CatalogNode(volume: $0, item: nil) }]
        for node in trail where node.isContainer {
            result.append(childCache[node.id] ?? [])
        }
        return result
    }

    var body: some View {
        let columns = columns
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(columns.indices, id: \.self) { index in
                            column(columns[index], index: index)
                                .frame(width: 240)
                                .id(index)
                            Divider()
                        }
                    }
                }
                .onChange(of: trail) {
                    selected = trail.last
                    withAnimation { proxy.scrollTo(columns.count - 1, anchor: .trailing) }
                }
            }
            StatusBar(store: store, visibleCount: columns.last?.count ?? 0)
        }
        .onChange(of: store.revision) {
            trail = []
            childCache = [:]
        }
    }

    private func column(_ nodes: [CatalogNode], index: Int) -> some View {
        List(selection: selectionBinding(index, nodes: nodes)) {
            ForEach(nodes) { node in
                HStack {
                    NodeLabel(node: node, isOnline: actions.isOnline(node.volume))
                    Spacer(minLength: 4)
                    if !node.tags.isEmpty { TagDots(tags: node.tags) }
                    if node.isContainer {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .tag(node.id)
                .contextMenu { NodeMenu(node: node, actions: actions) }
            }
        }
        .listStyle(.plain)
    }

    /// Selecting in column `index` keeps the columns to its left and opens the new choice.
    private func selectionBinding(_ index: Int, nodes: [CatalogNode]) -> Binding<CatalogNode.ID?> {
        Binding(
            get: { index < trail.count ? trail[index].id : nil },
            set: { id in
                guard let id, let node = nodes.first(where: { $0.id == id }) else { return }
                if node.isContainer, childCache[node.id] == nil {
                    childCache[node.id] = store.children(of: node)
                }
                trail = Array(trail.prefix(index)) + [node]
            }
        )
    }
}
