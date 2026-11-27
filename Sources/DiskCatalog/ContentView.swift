import SwiftUI

struct ContentView: View {
    @ViewState private var mounted = MountedVolumes()
    @ViewState private var scan = ScanController()
    @ViewState private var store = CatalogStore()
    @ViewState private var selectedVolumeID: CatalogVolume.ID?
    @ViewState private var searchText = ""

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedVolumeID) {
                Section("Catalog") {
                    ForEach(store.volumes) { volume in
                        VolumeRow(volume: volume, isOnline: onlineKeys.contains(volume.uuid))
                            .tag(volume.id)
                    }
                }
            }
            .overlay {
                if store.volumes.isEmpty {
                    ContentUnavailableView(
                        "No Cataloged Drives",
                        systemImage: "externaldrive",
                        description: Text("Use Catalog Drive to add one.")
                    )
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)
        } detail: {
            if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                SearchResultsView(store: store, query: searchText)
            } else if let volume = store.volumes.first(where: { $0.id == selectedVolumeID }) {
                BrowserView(store: store, volume: volume)
                    .id(volume.id)
            } else {
                ContentUnavailableView("Select a Drive", systemImage: "sidebar.left")
            }
        }
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search all drives")
        .toolbar {
            Menu("Catalog Drive…", systemImage: "plus") {
                if mounted.volumes.isEmpty {
                    Text("No external drives connected")
                }
                ForEach(mounted.volumes) { volume in
                    Button(volume.name) { scan.start(volume) }
                }
            }
            .help("Catalog a connected drive")
        }
        .sheet(isPresented: Binding(
            get: { scan.volume != nil },
            set: { if !$0 { scan.dismiss() } }
        )) {
            ScanSheet(scan: scan)
        }
        .onChange(of: scan.isScanning) { _, scanning in
            if !scanning { store.reload() }
        }
    }

    private var onlineKeys: Set<String> {
        Set(mounted.volumes.map(\.catalogKey))
    }
}
