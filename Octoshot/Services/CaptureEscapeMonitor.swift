import AppKit
import OctoshotCore

@MainActor
final class CaptureEscapeMonitor {
    private var localMonitor: Any?
    private var globalMonitor: Any?

    func start(onEscape: @escaping () -> Void) {
        stop()
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == HotkeyKeyCode.escape else { return event }
            onEscape()
            return nil
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == HotkeyKeyCode.escape else { return }
            onEscape()
        }
    }

    func stop() {
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        localMonitor = nil
        globalMonitor = nil
    }
}
