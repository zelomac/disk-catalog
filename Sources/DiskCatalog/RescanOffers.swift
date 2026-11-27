import SwiftUI

/// Shown above the list when cataloged drives are connected: offers to re-scan
/// them so their catalog stays up to date.
struct RescanOffers: View {
    let volumes: [CatalogVolume]  // cataloged drives that are connected and not dismissed
    let rescan: (CatalogVolume, _ eject: Bool) -> Void
    let dismiss: (CatalogVolume) -> Void
    let neverAgain: (CatalogVolume) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(volumes) { volume in
                HStack(spacing: 10) {
                    NodeIcon(node: CatalogNode(volume: volume, item: nil), size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("“\(volume.name)” is connected. Re-scan it to update its catalog?")
                            .lineLimit(2)
                        Text("Last scanned: \(volume.scannedAt?.formatted(date: .long, time: .shortened) ?? "never")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button("Don't Show Again") { neverAgain(volume) }
                    Button("Rescan and Eject") { rescan(volume, true) }
                    Button("Rescan") { rescan(volume, false) }
                        .buttonStyle(.borderedProminent)
                    Button { dismiss(volume) } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.borderless)
                    .help("Not now")
                    .accessibilityLabel("Not now")
                }
                .controlSize(.small)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                Divider()
            }
        }
        .background(.bar)
    }
}
