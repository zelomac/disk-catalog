import AppKit
import Foundation
import Observation

struct MountedVolume: Identifiable, Hashable {
    var id: URL { url }
    let url: URL
    let name: String
    let uuid: String?
    let capacity: Int64
    let available: Int64
    let format: String
    var isInternal = false  // the Mac's own startup disk

    /// Key that links this drive to its catalog. Volumes without a UUID fall back to their name.
    var catalogKey: String { uuid ?? "name:\(name)" }
}

/// Lists the Mac's internal disk and mounted external volumes, and refreshes when drives are mounted or unmounted.
@MainActor
@Observable
final class MountedVolumes {
    private(set) var volumes: [MountedVolume] = []
    /// Called when an external drive (one that passes the filter below) is mounted.
    @ObservationIgnored var onMount: ((MountedVolume) -> Void)?
    /// Called with the catalog key of a drive that was unmounted.
    @ObservationIgnored var onUnmount: ((String) -> Void)?

    init() {
        refresh()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didMountNotification, object: nil, queue: .main) { [weak self] note in
            let url = note.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL
            MainActor.assumeIsolated { self?.mounted(url) }
        }
        center.addObserver(forName: NSWorkspace.didUnmountNotification, object: nil, queue: .main) { [weak self] note in
            let url = note.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL
            MainActor.assumeIsolated { self?.unmounted(url) }
        }
    }

    private func mounted(_ url: URL?) {
        refresh()
        guard let url else { return }
        let path = url.standardizedFileURL.path
        if let drive = volumes.first(where: { !$0.isInternal && $0.url.standardizedFileURL.path == path }) {
            onMount?(drive)
        }
    }

    private func unmounted(_ url: URL?) {
        let gone = volumes.filter { !$0.isInternal && $0.url.standardizedFileURL.path == url?.standardizedFileURL.path }
        refresh()
        for drive in gone { onUnmount?(drive.catalogKey) }
    }

    func refresh() {
        volumes = Self.scan()
    }

    private static let keys: [URLResourceKey] = [
        .volumeNameKey, .volumeUUIDStringKey, .volumeTotalCapacityKey,
        .volumeAvailableCapacityKey, .volumeLocalizedFormatDescriptionKey,
        .volumeIsInternalKey, .volumeIsRootFileSystemKey, .volumeIsBrowsableKey,
        .volumeIsLocalKey,
    ]

    private static func scan() -> [MountedVolume] {
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        let external = urls.compactMap { url -> MountedVolume? in
            guard let v = try? url.resourceValues(forKeys: Set(keys)),
                  v.volumeIsRootFileSystem != true,
                  v.volumeIsInternal != true,
                  v.volumeIsBrowsable == true,
                  v.volumeIsLocal == true
            else { return nil }
            return volume(url, v)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }

        // The startup disk ("/") goes last. Its system and data parts share one UUID.
        let root = URL(fileURLWithPath: "/")
        guard let v = try? root.resourceValues(forKeys: Set(keys)) else { return external }
        var startup = volume(root, v)
        startup.isInternal = true
        return external + [startup]
    }

    private static func volume(_ url: URL, _ v: URLResourceValues) -> MountedVolume {
        MountedVolume(
            url: url,
            name: v.volumeName ?? url.lastPathComponent,
            uuid: v.volumeUUIDString,
            capacity: Int64(v.volumeTotalCapacity ?? 0),
            available: Int64(v.volumeAvailableCapacity ?? 0),
            format: v.volumeLocalizedFormatDescription ?? "Unknown"
        )
    }
}
