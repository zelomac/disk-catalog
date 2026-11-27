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

    /// Key that links this drive to its catalog. Volumes without a UUID fall back to their name.
    var catalogKey: String { uuid ?? "name:\(name)" }
}

/// Lists mounted external volumes and refreshes when drives are mounted or unmounted.
@MainActor
@Observable
final class MountedVolumes {
    private(set) var volumes: [MountedVolume] = []

    init() {
        refresh()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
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
        return urls.compactMap { url -> MountedVolume? in
            guard let v = try? url.resourceValues(forKeys: Set(keys)),
                  v.volumeIsRootFileSystem != true,
                  v.volumeIsInternal != true,
                  v.volumeIsBrowsable == true,
                  v.volumeIsLocal == true
            else { return nil }
            return MountedVolume(
                url: url,
                name: v.volumeName ?? url.lastPathComponent,
                uuid: v.volumeUUIDString,
                capacity: Int64(v.volumeTotalCapacity ?? 0),
                available: Int64(v.volumeAvailableCapacity ?? 0),
                format: v.volumeLocalizedFormatDescription ?? "Unknown"
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
