import Observation

/// State shared by the main window, the Activity panel and the menu bar item.
/// Owned by the app, so it keeps running when the window is closed.
@MainActor
@Observable
final class AppModel {
    let mounted = MountedVolumes()
    let scan = ScanController()
    let store = CatalogStore()
    let activity: ActivityCenter

    init() {
        activity = ActivityCenter(mounted: mounted, scan: scan, store: store)
        scan.onFinish = { [store] in store.reload() }
    }
}
