import AppKit
import Observation

/// Scans one drive, or several in a row (Batch Scan), off the main thread,
/// and publishes progress and results to the UI.
@MainActor
@Observable
final class ScanController {
    enum State {
        case scanning(ScanProgress)
        case finished
        case cancelled
    }

    /// What happened to one drive.
    struct Outcome: Identifiable {
        let id = UUID()
        let name: String
        let result: ScanResult?  // nil if the scan failed
        let error: String?
        let ejectMessage: String?  // after "Rescan and Eject"
    }

    private(set) var volume: MountedVolume?  // the drive being scanned; nil when no sheet is shown
    private(set) var state: State = .finished
    private(set) var position = 0  // 1-based index of the drive being scanned
    private(set) var total = 0
    private(set) var outcomes: [Outcome] = []
    /// False when the scan was started from the Activity panel, which shows its own progress.
    private(set) var presentsSheet = true
    /// Called when a scan (or a batch) ends, so the catalog can be reloaded.
    @ObservationIgnored var onFinish: (() -> Void)?
    private var work: Task<ScanResult, Error>?
    private var cancelRequested = false

    var isScanning: Bool {
        if case .scanning = state { return true }
        return false
    }

    func start(_ volume: MountedVolume, ejectWhenDone: Bool = false, presentsSheet: Bool = true) {
        start([volume], ejectWhenDone: ejectWhenDone, presentsSheet: presentsSheet)
    }

    /// Scans the drives one after another. A failure moves on to the next drive;
    /// Cancel stops the whole queue.
    func start(_ volumes: [MountedVolume], ejectWhenDone: Bool = false, presentsSheet: Bool = true) {
        guard !volumes.isEmpty, !isScanning else { return }
        self.presentsSheet = presentsSheet
        outcomes = []
        total = volumes.count
        cancelRequested = false
        state = .scanning(ScanProgress(itemCount: 0, currentFolder: "", fraction: 0))
        Task {
            for (index, volume) in volumes.enumerated() {
                if cancelRequested { break }
                self.volume = volume
                position = index + 1
                state = .scanning(ScanProgress(itemCount: 0, currentFolder: "", fraction: 0))
                let icon = VolumeIcon.pngData(for: volume.url)  // AppKit drawing: main thread
                // The controller lives as long as the app, so holding it here is fine.
                let work = Task.detached(priority: .userInitiated) {
                    try Scanner.scan(volume, icon: icon) { progress in
                        Task { @MainActor in self.report(progress) }
                    }
                }
                self.work = work
                do {
                    let result = try await work.value
                    let ejectMessage = ejectWhenDone && !volume.isInternal ? await Self.eject(volume.url) : nil
                    outcomes.append(Outcome(name: volume.name, result: result, error: nil,
                                            ejectMessage: ejectMessage))
                } catch is CancellationError {
                    cancelRequested = true
                } catch {
                    outcomes.append(Outcome(name: volume.name, result: nil,
                                            error: String(describing: error), ejectMessage: nil))
                }
            }
            state = cancelRequested ? .cancelled : .finished
            onFinish?()
        }
    }

    func cancel() {
        cancelRequested = true
        work?.cancel()
    }

    func dismiss() {
        guard !isScanning else { return }
        volume = nil
        work = nil
    }

    /// Unmounts and ejects a drive (like the Finder's Eject). Never touches its files.
    private nonisolated static func eject(_ url: URL) async -> String {
        await Task.detached {
            do {
                try NSWorkspace.shared.unmountAndEjectDevice(at: url)
                return "Ejected. You can unplug it."
            } catch {
                return "Could not eject: \(error.localizedDescription)"
            }
        }.value
    }

    private func report(_ progress: ScanProgress) {
        if isScanning { state = .scanning(progress) }
    }
}
