import SwiftUI

struct ContentView: View {
    @ViewState private var mounted = MountedVolumes()
    @ViewState private var scan = ScanController()
    @ViewState private var store = CatalogStore()
    @ViewState private var selectedVolumeID: CatalogVolume.ID?
    @ViewState private var searchText = ""
    @ViewState private var volumeToDelete: CatalogVolume?

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedVolumeID) {
                Section("Catalog") {
                    ForEach(store.volumes) { volume in
                        let drive = mountedDrives[volume.uuid]
                        VolumeRow(volume: volume, isOnline: drive != nil)
                            .tag(volume.id)
                            .contextMenu {
                                Button("Re-scan") { if let drive { scan.start(drive) } }
                                    .disabled(drive == nil)
                                Button("Reveal in Finder") {
                                    if let drive { Finder.reveal(root: drive.url, relativePath: "") }
                                }
                                .disabled(drive == nil)
                                Divider()
                                Button("Delete Catalog…") { volumeToDelete = volume }
                            }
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
                SearchResultsView(store: store, query: searchText,
                                  driveRoots: mountedDrives.mapValues(\.url))
            } else if let volume = store.volumes.first(where: { $0.id == selectedVolumeID }) {
                BrowserView(store: store, volume: volume, driveRoot: mountedDrives[volume.uuid]?.url)
                    .id(volume.id)
            } else {
                VStack(spacing: 0) {
                    ContentUnavailableView("Select a Drive", systemImage: "sidebar.left")
                        .frame(maxHeight: .infinity)
                    StatusBar(store: store)
                }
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
        .confirmationDialog(
            "Delete the catalog of “\(volumeToDelete?.name ?? "")”?",
            isPresented: Binding(get: { volumeToDelete != nil }, set: { if !$0 { volumeToDelete = nil } }),
            presenting: volumeToDelete
        ) { volume in
            Button("Delete Catalog", role: .destructive) {
                if selectedVolumeID == volume.id { selectedVolumeID = nil }
                store.deleteVolume(volume.id)
            }
        } message: { _ in
            Text("Only the catalog is removed. Nothing on the drive is touched, and you can catalog it again later.")
        }
    }

    /// Connected drives, keyed like their catalog (volume UUID).
    private var mountedDrives: [String: MountedVolume] {
        Dictionary(mounted.volumes.map { ($0.catalogKey, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
