import CoreGraphics
import Foundation
import OctoshotCore

@MainActor
final class DiaryCaptureTimer: DiaryCaptureScheduling {
    private final class Cancellation: DiaryCaptureCancellation {
        let task: Task<Void, Never>
        init(task: Task<Void, Never>) { self.task = task }
        func cancel() { task.cancel() }
        deinit { task.cancel() }
    }

    func schedule(after delay: TimeInterval, action: @escaping @MainActor () -> Void) -> DiaryCaptureCancellation {
        Cancellation(task: Task { @MainActor in
            do { try await Task.sleep(for: .seconds(delay)) }
            catch { return }
            guard !Task.isCancelled else { return }
            action()
        })
    }
}

enum DiarySessionLock {
    static func isLocked() -> Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any],
              session[kCGSessionOnConsoleKey as String] as? Bool == true,
              session[kCGSessionLoginDoneKey as String] as? Bool == true else { return true }
        return session["CGSSessionScreenIsLocked"] as? Bool ?? false
    }
}
