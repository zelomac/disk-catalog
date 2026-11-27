import SwiftUI

struct ScanSheet: View {
    let scan: ScanController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)

            switch scan.state {
            case .scanning(let progress):
                ThinProgressBar(fraction: progress.fraction)
                Text("\(progress.itemCount.formatted()) items")
                Text(progress.currentFolder.isEmpty ? " " : progress.currentFolder)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            case .finished, .cancelled:
                if case .cancelled = scan.state {
                    Text(scan.total > 1
                         ? "Cancelled. Drives finished before that were saved; the one being scanned kept its previous catalog."
                         : "Cancelled. The previous catalog of this drive was kept.")
                }
                ForEach(scan.outcomes) { outcome in
                    OutcomeRow(outcome: outcome, showName: scan.total > 1)
                }
            }

            HStack {
                Spacer()
                if scan.isScanning {
                    Button(scan.total > 1 ? "Cancel All" : "Cancel") { scan.cancel() }
                        .keyboardShortcut(.cancelAction)
                } else {
                    Button("Done") { scan.dismiss() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 440)
        .interactiveDismissDisabled(scan.isScanning)
    }

    private var title: String {
        let name = scan.volume?.name ?? ""
        if scan.total > 1 {
            return scan.isScanning
                ? "Cataloging \(scan.position) of \(scan.total): \(name)"
                : "Batch Scan of \(scan.total) drives"
        }
        return "Cataloging \(name)"
    }
}

private struct OutcomeRow: View {
    let outcome: ScanController.Outcome
    let showName: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let result = outcome.result {
                Label(showName ? "\(outcome.name): \(result.itemCount.formatted()) items cataloged."
                               : "Done: \(result.itemCount.formatted()) items cataloged.",
                      systemImage: "checkmark.circle")
                if result.unreadableFolders > 0 {
                    caption("\(result.unreadableFolders) folders could not be read and were skipped.")
                }
            } else {
                Label("\(showName ? outcome.name + ": " : "")Scan failed: \(outcome.error ?? "")",
                      systemImage: "exclamationmark.triangle")
            }
            if let ejectMessage = outcome.ejectMessage {
                caption(ejectMessage)
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.leading, 22)
    }
}
