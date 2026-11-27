import SwiftUI

struct ScanSheet: View {
    let scan: ScanController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cataloging \(scan.volume?.name ?? "")").font(.headline)

            switch scan.state {
            case .scanning(let progress):
                ThinProgressBar(fraction: progress.fraction)
                Text("\(progress.itemCount.formatted()) items")
                Text(progress.currentFolder.isEmpty ? " " : progress.currentFolder)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            case .finished(let result):
                Label("Done: \(result.itemCount.formatted()) items cataloged.", systemImage: "checkmark.circle")
                if result.unreadableFolders > 0 {
                    Text("\(result.unreadableFolders) folders could not be read and were skipped.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let ejectOutcome = scan.ejectOutcome {
                    Text(ejectOutcome)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            case .cancelled:
                Text("Cancelled. The previous catalog of this drive was kept.")
            case .failed(let message):
                Label("Scan failed: \(message)", systemImage: "exclamationmark.triangle")
            }

            HStack {
                Spacer()
                if scan.isScanning {
                    Button("Cancel") { scan.cancel() }
                        .keyboardShortcut(.cancelAction)
                } else {
                    Button("Done") { scan.dismiss() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 420)
        .interactiveDismissDisabled(scan.isScanning)
    }
}
