import SwiftUI

struct ContentView: View {
    enum ViewMode: String {
        case list, columns
    }

    @ViewState private var mounted = MountedVolumes()
    @ViewState private var scan = ScanController()
    @ViewState private var store = CatalogStore()
    @ViewState private var searchText = ""
    @ViewState private var volumeToDelete: CatalogVolume?
    @ViewState private var selected: CatalogNode?
    @AppStorage("viewMode") private var viewMode = ViewMode.list
    @AppStorage("showInspector") private var showInspector = true
    /// Drives whose re-scan offer was closed for now (until the app quits).
    @ViewState private var dismissedOffers = Set<String>()
    /// Drives the user never wants a re-scan offer for: volume UUIDs, one per line.
    @AppStorage("neverOfferRescan") private var neverOfferRescan = ""
    @ViewState private var showBatchScan = false

    var body: some View {
        NavigationStack {
            Group {
                if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    SearchResultsView(store: store, query: searchText,
                                      driveRoots: mountedDrives.mapValues(\.url), selected: $selected)
                } else if store.volumes.isEmpty {
                    VStack(spacing: 0) {
                        ContentUnavailableView(
                            "No Cataloged Drives",
                            systemImage: "externaldrive",
                            description: Text("Click + to catalog a connected drive.")
                        )
                        .frame(maxHeight: .infinity)
                        StatusBar(store: store)
                    }
                } else {
                    VStack(spacing: 0) {
                        if !rescanOffers.isEmpty {
                            RescanOffers(
                                volumes: rescanOffers,
                                rescan: { volume, eject in
                                    dismissedOffers.insert(volume.uuid)
                                    if let drive = mountedDrives[volume.uuid] {
                                        scan.start(drive, ejectWhenDone: eject)
                                    }
                                },
                                dismiss: { dismissedOffers.insert($0.uuid) },
                                neverAgain: { neverOfferRescan += $0.uuid + "\n" }
                            )
                        }
                        if viewMode == .list {
                            OutlineListView(store: store, actions: actions, selected: $selected)
                        } else {
                            ColumnBrowserView(store: store, actions: actions, selected: $selected)
                        }
                    }
                }
            }
            .navigationTitle("Disk Catalog")
            .searchable(text: $searchText, placement: .toolbar, prompt: "Search all drives")
            .inspector(isPresented: $showInspector) {
                InspectorView(store: store, node: selected, actions: actions)
                    .inspectorColumnWidth(min: 260, ideal: 300, max: 420)
            }
        }
        .onChange(of: viewMode) { selected = nil }
        .onChange(of: searchText.isEmpty) { selected = nil }
        .onChange(of: store.revision) { selected = nil }
        .task(id: mounted.volumes.map(\.catalogKey)) {
            // Fill in the kind and icon of connected drives cataloged before these existed.
            for volume in store.volumes {
                guard let drive = mountedDrives[volume.uuid] else { continue }
                if volume.kind == nil, let kind = DriveKind.guess(for: drive.url) {
                    store.setKind(kind, volumeID: volume.id)
                }
                if volume.iconData == nil, let icon = VolumeIcon.pngData(for: drive.url) {
                    store.setIcon(icon, volumeID: volume.id)
                }
            }
        }
        .toolbar {
            Menu("Catalog Drive…", systemImage: "plus") {
                if !mounted.volumes.contains(where: { !$0.isInternal }) {
                    Text("No external drives connected")
                }
                ForEach(mounted.volumes) { volume in
                    Button(volume.isInternal ? "\(volume.name) (this Mac)" : volume.name) { scan.start(volume) }
                }
            }
            .help("Catalog a connected drive")

            Button("Batch Scan…", systemImage: "square.stack.3d.down.right") { showBatchScan = true }
                .help("Catalog several connected drives in a row")
                .popover(isPresented: $showBatchScan, arrowEdge: .bottom) {
                    BatchScanPicker(
                        drives: mounted.volumes,
                        catalogedKeys: Set(store.volumes.map(\.uuid)),
                        start: { drives, eject in
                            showBatchScan = false
                            dismissedOffers.formUnion(drives.map(\.catalogKey))
                            scan.start(drives, ejectWhenDone: eject)
                        }
                    )
                }

            Picker("View", selection: $viewMode) {
                Label("List", systemImage: "list.bullet").tag(ViewMode.list)
                Label("Columns", systemImage: "rectangle.split.3x1").tag(ViewMode.columns)
            }
            .pickerStyle(.segmented)
            .help("Show as list or columns")

            Button("Inspector", systemImage: "sidebar.right") { showInspector.toggle() }
                .help("Show or hide the Inspector")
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
                store.deleteVolume(volume.id)
            }
        } message: { _ in
            Text("Only the catalog is removed. Nothing on the drive is touched, and you can catalog it again later.")
        }
    }

    private var actions: DriveActions {
        let drives = mountedDrives
        return DriveActions(
            roots: drives.mapValues(\.url),
            rescan: { volume in if let drive = drives[volume.uuid] { scan.start(drive) } },
            delete: { volume in volumeToDelete = volume }
        )
    }

    /// Cataloged drives that are connected, minus those the user closed or turned off.
    private var rescanOffers: [CatalogVolume] {
        let never = Set(neverOfferRescan.split(separator: "\n").map(String.init))
        return store.volumes.filter { volume in
            mountedDrives[volume.uuid].map { !$0.isInternal } == true
                && !dismissedOffers.contains(volume.uuid)
                && !never.contains(volume.uuid)
        }
    }

    /// Connected drives, keyed like their catalog (volume UUID).
    private var mountedDrives: [String: MountedVolume] {
        Dictionary(mounted.volumes.map { ($0.catalogKey, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
