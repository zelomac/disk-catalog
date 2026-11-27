import AppKit
import Observation

/// Runs one scan at a time off the main thread and publishes its state to the UI.
@MainActor
@Observable
final class ScanController {
    enum State {
        case scanning(ScanProgress)
        case finished(ScanResult)
        case cancelled
        case failed(String)
    }

    private(set) var volume: MountedVolume?
    private(set) var state: State = .cancelled
    /// After "Rescan and Eject": what happened when ejecting, for the sheet.
    private(set) var ejectOutcome: String?
    private var work: Task<ScanResult, Error>?

    var isScanning: Bool {
        if case .scanning = state { return true }
        return false
    }

    func start(_ volume: MountedVolume, ejectWhenDone: Bool = false) {
        self.volume = volume
        ejectOutcome = nil
        state = .scanning(ScanProgress(itemCount: 0, currentFolder: "", fraction: 0))
        let icon = VolumeIcon.pngData(for: volume.url)  // AppKit drawing: do it here, on the main thread
        let work = Task.detached(priority: .userInitiated) { [weak self] in
            try Scanner.scan(volume, icon: icon) { progress in
                Task { @MainActor in self?.report(progress) }
            }
        }
        self.work = work
        Task {
            do {
                let result = try await work.value
                if ejectWhenDone { ejectOutcome = await Self.eject(volume.url) }
                state = .finished(result)
            } catch is CancellationError {
                state = .cancelled
            } catch {
                state = .failed(String(describing: error))
            }
        }
    }

    func cancel() { work?.cancel() }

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
                return "The drive was ejected. You can unplug it."
            } catch {
                return "Could not eject the drive: \(error.localizedDescription)"
            }
        }.value
    }

    private func report(_ progress: ScanProgress) {
        if isScanning { state = .scanning(progress) }
    }
}
