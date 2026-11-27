import SwiftUI

/// Footer: items in the current view, then totals for the whole catalog.
struct StatusBar: View {
    let store: CatalogStore
    var visibleCount: Int? = nil

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
        }
    }

    private var text: String {
        let total = store.volumes.reduce(Int64(0)) { $0 + $1.itemCount }
        let disks = store.volumes.count
        var parts: [String] = []
        if let visibleCount { parts.append(plural(Int64(visibleCount), "item")) }
        parts.append("total \(plural(total, "item"))")
        parts.append(plural(Int64(disks), "disk"))
        return parts.joined(separator: ", ")
    }

    private func plural(_ count: Int64, _ word: String) -> String {
        "\(count.formatted()) \(word)\(count == 1 ? "" : "s")"
    }
}
