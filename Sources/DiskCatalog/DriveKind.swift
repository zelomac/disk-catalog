import DiskArbitration
import Foundation

enum DriveKind {
    /// Choices offered in the Inspector.
    static let all = [
        "USB HD", "USB SSD", "USB flash drive",
        "Thunderbolt HD", "Thunderbolt SSD",
        "FireWire HD", "SD card", "Internal disk",
        "Network disk", "CD / DVD / Blu-ray", "Other",
    ]

    /// Shown for drives whose kind is not known yet.
    static let unknown = "External disk"

    /// A first guess from how the drive is connected. The user can change it.
    static func guess(for volumeURL: URL) -> String? {
        guard let session = DASessionCreate(kCFAllocatorDefault),
              let disk = DADiskCreateFromVolumePath(kCFAllocatorDefault, session, volumeURL as CFURL),
              let description = DADiskCopyDescription(disk) as? [String: Any]
        else { return nil }

        let connection = description[kDADiskDescriptionDeviceProtocolKey as String] as? String ?? ""
        let isInternal = description[kDADiskDescriptionDeviceInternalKey as String] as? Bool ?? false
        switch connection {
        case "USB": return "USB HD"
        case "Thunderbolt": return "Thunderbolt HD"
        case "FireWire": return "FireWire HD"
        case "Secure Digital": return "SD card"
        default: return isInternal ? "Internal disk" : nil
        }
    }
}
