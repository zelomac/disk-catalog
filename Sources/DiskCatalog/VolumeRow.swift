import SwiftUI

/// Sidebar row for a cataloged drive.
struct VolumeRow: View {
    let volume: CatalogVolume
    let isOnline: Bool

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isOnline ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
                .help(isOnline ? "Connected" : "Not connected")
            VStack(alignment: .leading, spacing: 1) {
                Text(volume.name)
                Text(details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var details: String {
        let size = ByteCountFormatter.string(fromByteCount: volume.capacity, countStyle: .file)
        guard let scanned = volume.scannedAt else { return size }
        return "\(size) · scanned \(scanned.formatted(date: .abbreviated, time: .omitted))"
    }
}
