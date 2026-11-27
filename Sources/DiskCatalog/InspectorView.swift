import SwiftUI

/// Right-hand panel: details of the selected drive, folder or file,
/// and the comments of a drive.
struct InspectorView: View {
    let store: CatalogStore
    let node: CatalogNode?
    let actions: DriveActions

    var body: some View {
        if let node {
            // Read the drive from the store, so edited comments show up at once.
            let volume = store.volumes.first { $0.id == node.volume.id } ?? node.volume
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        Image(systemName: node.systemImage)
                            .font(.largeTitle)
                            .foregroundStyle(node.isContainer && !node.isDrive ? Color.accentColor : .secondary)
                        Text(node.name)
                            .font(.headline)
                            .lineLimit(3)
                            .textSelection(.enabled)
                    }
                    Section("General") {
                        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 4) {
                            if node.isDrive {
                                GridRow {
                                    Text("Kind:")
                                        .foregroundStyle(.secondary)
                                        .gridColumnAlignment(.trailing)
                                    KindPicker(store: store, volume: volume)
                                }
                            }
                            ForEach(details(node, volume: volume), id: \.label) { detail in
                                GridRow {
                                    Text(detail.label)
                                        .foregroundStyle(.secondary)
                                        .gridColumnAlignment(.trailing)
                                    Text(detail.value)
                                        .textSelection(.enabled)
                                }
                            }
                        }
                        .font(.callout)
                    }
                    if node.isDrive {
                        Section("Comments") {
                            CommentsEditor(store: store, volume: volume)
                        }
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            ContentUnavailableView("No Selection", systemImage: "info.circle",
                                   description: Text("Select a drive, folder or file."))
        }
    }

    private struct Detail {
        let label: String
        let value: String
    }

    private func details(_ node: CatalogNode, volume: CatalogVolume) -> [Detail] {
        let status = actions.isOnline(volume) ? "Connected" : "Not connected"
        if node.isDrive {
            return [
                Detail(label: "Format:", value: volume.format),
                Detail(label: "Capacity:", value: Format.bytes(volume.capacity)),
                Detail(label: "Available:", value: Format.bytes(volume.free)),
                Detail(label: "Used:", value: exactBytes(volume.used)),
                Detail(label: "Cataloged:", value: exactBytes(volume.filesSize)),
                Detail(label: "Total count:", value: "\(volume.itemCount.formatted()) items"),
                Detail(label: "Status:", value: status),
                Detail(label: "Scanned:", value: volume.scannedAt?.formatted(date: .long, time: .shortened) ?? "–"),
            ]
        }
        let item = node.item
        return [
            Detail(label: "Kind:", value: node.kind),
            Detail(label: "Size:", value: node.size.map(exactBytes) ?? "–"),
            Detail(label: "Drive:", value: volume.name),
            Detail(label: "Path:", value: "/" + node.path),
            Detail(label: "Created:", value: item?.createdAt?.formatted(date: .long, time: .shortened) ?? "–"),
            Detail(label: "Modified:", value: item?.modifiedAt?.formatted(date: .long, time: .shortened) ?? "–"),
            Detail(label: "Status:", value: status),
        ]
    }

    /// "632,589,385,728 bytes (632.59 GB)"
    private func exactBytes(_ value: Int64) -> String {
        "\(value.formatted()) bytes (\(Format.bytes(value)))"
    }
}

/// Lets the user say what kind of drive this is.
private struct KindPicker: View {
    let store: CatalogStore
    let volume: CatalogVolume

    var body: some View {
        let current = volume.kind ?? DriveKind.unknown
        let choices = DriveKind.all.contains(current) ? DriveKind.all : [current] + DriveKind.all
        Picker("Kind", selection: Binding(
            get: { current },
            set: { store.setKind($0, volumeID: volume.id) }
        )) {
            ForEach(choices, id: \.self) { Text($0).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }
}

/// Free-text comments for a drive, saved as you type.
private struct CommentsEditor: View {
    let store: CatalogStore
    let volume: CatalogVolume

    @ViewState private var text = ""

    var body: some View {
        TextEditor(text: $text)
            .font(.callout)
            .frame(minHeight: 120)
            .scrollContentBackground(.hidden)
            .padding(4)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            .task(id: volume.id) { text = volume.note ?? "" }
            .onChange(of: text) {
                if text != (volume.note ?? "") { store.setNote(text, volumeID: volume.id) }
            }
    }
}

/// A titled group in the Inspector.
private struct Section<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content
        }
    }
}
