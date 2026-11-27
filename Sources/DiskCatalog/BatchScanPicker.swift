import SwiftUI

/// Batch Scan: choose several connected drives and catalog them one after another.
struct BatchScanPicker: View {
    let drives: [MountedVolume]  // connected drives
    let catalogedKeys: Set<String>  // drives already in the catalog
    let start: ([MountedVolume], _ eject: Bool) -> Void

    @ViewState private var chosen: Set<String>?  // nil until the user changes it: all drives
    @ViewState private var eject = false

    var body: some View {
        // By default every external drive; the Mac's own disk only if ticked.
        let chosen = chosen ?? Set(drives.filter { !$0.isInternal }.map(\.catalogKey))
        VStack(alignment: .leading, spacing: 10) {
            Text("Batch Scan").font(.headline)
            if drives.isEmpty {
                Text("No external drives connected.")
                    .foregroundStyle(.secondary)
            } else {
                Text("Catalog these connected drives, one after another:")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                ForEach(drives) { drive in
                    Toggle(isOn: Binding(
                        get: { chosen.contains(drive.catalogKey) },
                        set: { on in
                            var updated = chosen
                            if on { updated.insert(drive.catalogKey) } else { updated.remove(drive.catalogKey) }
                            self.chosen = updated
                        }
                    )) {
                        HStack {
                            Text(drive.isInternal ? "\(drive.name) (this Mac)" : drive.name)
                            Text(catalogedKeys.contains(drive.catalogKey) ? "re-scan" : "new")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Divider()
                Toggle("Eject each drive when its scan is done", isOn: $eject)
            }
            HStack {
                Spacer()
                Button(chosen.count == 1 ? "Scan 1 Drive" : "Scan \(chosen.count) Drives") {
                    start(drives.filter { chosen.contains($0.catalogKey) }, eject)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(chosen.isEmpty || drives.isEmpty)
            }
        }
        .padding(16)
        .frame(width: 320)
    }
}
