import SwiftUI

struct ContentView: View {
    @ViewState private var mounted = MountedVolumes()
    @ViewState private var scan = ScanController()

    var body: some View {
        Group {
            if mounted.volumes.isEmpty {
                ContentUnavailableView(
                    "No External Drives",
                    systemImage: "externaldrive",
                    description: Text("Connect a drive to see it here.")
                )
            } else {
                List(mounted.volumes) { volume in
                    HStack {
                        Image(systemName: "externaldrive.fill")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading) {
                            Text(volume.name).font(.headline)
                            Text("\(volume.format) · \(size(volume.capacity - volume.available)) used of \(size(volume.capacity))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Catalog") { scan.start(volume) }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Mounted Drives")
        .toolbar {
            Button("Refresh", systemImage: "arrow.clockwise") { mounted.refresh() }
        }
        .sheet(isPresented: Binding(
            get: { scan.volume != nil },
            set: { if !$0 { scan.dismiss() } }
        )) {
            ScanSheet(scan: scan)
        }
    }

    private func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
