import Foundation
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
    private var work: Task<ScanResult, Error>?

    var isScanning: Bool {
        if case .scanning = state { return true }
        return false
    }

    func start(_ volume: MountedVolume) {
        self.volume = volume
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
                state = .finished(try await work.value)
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

    private func report(_ progress: ScanProgress) {
        if isScanning { state = .scanning(progress) }
    }
}
