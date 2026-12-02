import AppKit
import Observation
import SwiftUI

/// When an external drive is connected, shows a floating "Activity" panel with a
/// card for it: Rescan for a cataloged drive, Scan or Scan and Eject for a new one.
@MainActor
@Observable
final class ActivityCenter {
    /// Settings key: show the panel when a drive connects (on by default).
    static let showOnMountKey = "showActivityOnMount"
    /// Drives never to show a card for: catalog keys (volume UUIDs), one per line.
    /// Same key as the 0.2 re-scan bar, so choices made there carry over.
    static let neverKey = "neverOfferRescan"

    private(set) var cards: [MountedVolume] = []

    private let mounted: MountedVolumes
    let scan: ScanController
    private let store: CatalogStore
    @ObservationIgnored private var panel: NSPanel?

    init(mounted: MountedVolumes, scan: ScanController, store: CatalogStore) {
        self.mounted = mounted
        self.scan = scan
        self.store = store
        mounted.onMount = { [weak self] drive in self?.driveConnected(drive) }
        mounted.onUnmount = { [weak self] key in self?.driveDisconnected(key) }
    }

    // MARK: Events

    private func driveConnected(_ drive: MountedVolume) {
        let defaults = UserDefaults.standard
        let showOnMount = defaults.object(forKey: Self.showOnMountKey) as? Bool ?? true
        guard showOnMount, !neverShow(drive) else { return }
        if !cards.contains(where: { $0.catalogKey == drive.catalogKey }) {
            cards.append(drive)
        }
        showPanel()
    }

    private func driveDisconnected(_ key: String) {
        // Keep the card of the drive being scanned: "Scan and Eject" unmounts it on purpose.
        guard !isScanTarget(key) else { return }
        remove(key)
    }

    // MARK: Card actions

    /// The cataloged drive this card is about, or nil for a new drive.
    func catalogEntry(for drive: MountedVolume) -> CatalogVolume? {
        store.volumes.first { $0.uuid == drive.catalogKey }
    }

    func startScan(_ drive: MountedVolume, eject: Bool) {
        scan.start(drive, ejectWhenDone: eject, presentsSheet: false)
    }

    func ignore(_ drive: MountedVolume) {
        if isScanTarget(drive.catalogKey) { scan.dismiss() }
        remove(drive.catalogKey)
    }

    func neverShowAgain(_ drive: MountedVolume) {
        let defaults = UserDefaults.standard
        let current = defaults.string(forKey: Self.neverKey) ?? ""
        defaults.set(current + drive.catalogKey + "\n", forKey: Self.neverKey)
        ignore(drive)
    }

    /// True if this drive is the one the scan controller is working on or just finished.
    func isScanTarget(_ key: String) -> Bool {
        !scan.presentsSheet && scan.volume?.catalogKey == key
    }

    // MARK: Panel

    func showPanel() {
        if panel == nil { panel = makePanel() }
        panel?.orderFrontRegardless()
    }

    private func remove(_ key: String) {
        cards.removeAll { $0.catalogKey == key }
        if cards.isEmpty { panel?.orderOut(nil) }
    }

    private func neverShow(_ drive: MountedVolume) -> Bool {
        let never = UserDefaults.standard.string(forKey: Self.neverKey) ?? ""
        return never.split(separator: "\n").contains { $0 == drive.catalogKey }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 120),
            styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered, defer: false)
        panel.title = "Activity"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false  // stay visible while another app is in front
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let host = NSHostingController(rootView: ActivityView(activity: self))
        host.sizingOptions = [.preferredContentSize]
        panel.contentViewController = host
        // Top right of the main screen, below the menu bar.
        if let screen = NSScreen.main?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 500, y: screen.maxY - 20))
        }
        return panel
    }
}
