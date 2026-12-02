import AppKit
import SwiftUI

/// Content of the floating Activity panel: one card per connected drive.
struct ActivityView: View {
    let activity: ActivityCenter

    var body: some View {
        VStack(spacing: 0) {
            if activity.cards.isEmpty {
                Text("No drive activity. Cards appear here when you connect a drive.")
                    .foregroundStyle(.secondary)
                    .padding(20)
            }
            ForEach(activity.cards) { drive in
                ActivityCard(activity: activity, drive: drive)
                if drive.id != activity.cards.last?.id { Divider() }
            }
        }
        .frame(width: 480)
    }
}

private struct ActivityCard: View {
    let activity: ActivityCenter
    let drive: MountedVolume

    var body: some View {
        let entry = activity.catalogEntry(for: drive)
        let scan = activity.scan
        let isTarget = activity.isScanTarget(drive.catalogKey)

        HStack(alignment: .top, spacing: 12) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: drive.url.path))
                .resizable()
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 6) {
                if let entry {
                    Text("“\(drive.name)” is connected. Rescan it to update its catalog?")
                    Text("Last scanned: \(entry.scannedAt?.formatted(date: .long, time: .shortened) ?? "never")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("“\(drive.name)” is connected. It is not in the catalog yet.")
                    Text("\(drive.format) · \(Format.bytes(drive.capacity))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if isTarget, case .scanning(let progress) = scan.state {
                    ThinProgressBar(fraction: progress.fraction)
                    HStack {
                        Text("\(progress.itemCount.formatted()) items")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Cancel") { scan.cancel() }
                    }
                } else if isTarget {
                    HStack(alignment: .firstTextBaseline) {
                        Text(outcome(scan))
                            .font(.callout)
                        Spacer()
                        Button("Close") { activity.ignore(drive) }
                    }
                } else {
                    HStack {
                        Button("Don't show again for this drive") { activity.neverShowAgain(drive) }
                            .buttonStyle(.link)
                            .font(.caption)
                        Spacer()
                        Button("Ignore") { activity.ignore(drive) }
                        if entry != nil {
                            Button("Rescan") { activity.startScan(drive, eject: false) }
                                .buttonStyle(.borderedProminent)
                                .disabled(scan.isScanning)
                        } else {
                            Button("Scan and Eject") { activity.startScan(drive, eject: true) }
                                .disabled(scan.isScanning)
                            Button("Scan") { activity.startScan(drive, eject: false) }
                                .buttonStyle(.borderedProminent)
                                .disabled(scan.isScanning)
                        }
                    }
                }
            }
        }
        .controlSize(.small)
        .padding(14)
    }

    private func outcome(_ scan: ScanController) -> String {
        if case .cancelled = scan.state { return "Cancelled. The previous catalog was kept." }
        guard let outcome = scan.outcomes.last else { return "" }
        guard let result = outcome.result else { return "Scan failed: \(outcome.error ?? "")" }
        var text = "Done: \(result.itemCount.formatted()) items cataloged."
        if let eject = outcome.ejectMessage { text += " " + eject }
        return text
    }
}
