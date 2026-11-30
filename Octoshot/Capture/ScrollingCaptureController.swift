import AppKit
import SwiftUI
import OctoshotCore

@MainActor
final class ScrollingCaptureController: NSObject, NSWindowDelegate, ObservableObject {
    static let shared = ScrollingCaptureController()

    private var region: CGRect = .zero
    @Published private(set) var frames: [NSImage] = []
    private var panel: NSPanel?
    private var scrollMonitor: Any?
    private var autoScrollTimer: Timer?
    private var session = CaptureSession()
    private let escapeMonitor = CaptureEscapeMonitor()

    var isCapturing: Bool { session.isActive }

    func start(region: CGRect) {
        guard let sessionID = session.begin() else { return }
        self.region = region
        frames = []
        showPanel()
        escapeMonitor.start { [weak self] in self?.cancel() }
        notifyCaptureChanged()
        Task {
            guard session.isCurrent(sessionID) else { return }
            if let first = try? await ScreenCaptureService.shared.captureRegion(globalRect: region, showsCursor: AppSettings.shared.captureShowCursor) {
                guard session.isCurrent(sessionID) else { return }
                frames.append(first)
                installMonitors()
                if AppSettings.shared.scrollCaptureAutoScroll {
                    startAutoScroll()
                }
            } else if session.isCurrent(sessionID) {
                teardown()
            }
        }
    }

    private func showPanel() {
        let view = ScrollCapturePanelView(
            controller: self,
            onDone: { [weak self] in self?.finish() },
            onCancel: { [weak self] in self?.cancel() }
        )
        let hosting = NSHostingController(rootView: view)
        let panel = NSPanel(contentViewController: hosting)
        panel.title = OctoshotL10n.text("Scrolling Capture")
        panel.styleMask = [.titled, .closable, .nonactivatingPanel]
        FullScreenOverlaySupport.configureFloatingOverlayPanel(panel)
        panel.setContentSize(NSSize(width: 380, height: 250))
        panel.center()
        panel.orderFrontRegardless()
        panel.makeKey()
        self.panel = panel
        panel.delegate = self
    }

    private func installMonitors() {
        scrollMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel]) { [weak self] _ in
            Task { @MainActor in await self?.captureFrame() }
        }
    }

    private func startAutoScroll() {
        guard AXIsProcessTrusted() else {
            let alert = NSAlert()
            alert.messageText = "Accessibility permission needed"
            alert.informativeText = "Auto-scroll needs Accessibility access to post scroll events. Enable Octoshot in Privacy & Security → Accessibility, or scroll manually."
            alert.addButton(withTitle: "Open Settings")
            alert.addButton(withTitle: "OK")
            if alert.runModal() == .alertFirstButtonReturn {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
            return
        }
        autoScrollTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self] _ in
            guard let self else { return }
            let event = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: -3, wheel2: 0, wheel3: 0)
            event?.post(tap: .cghidEventTap)
            Task { @MainActor in await self.captureFrame() }
        }
    }

    private func captureFrame() async {
        guard let sessionID = session.id else { return }
        guard let image = try? await ScreenCaptureService.shared.captureRegion(globalRect: region, showsCursor: AppSettings.shared.captureShowCursor) else { return }
        guard session.isCurrent(sessionID) else { return }
        if let last = frames.last, imagesSimilar(last, image) { return }
        frames.append(image)
    }

    private func imagesSimilar(_ a: NSImage, _ b: NSImage) -> Bool {
        a.size == b.size && a.tiffRepresentation == b.tiffRepresentation
    }

    private func finish() {
        guard isCapturing else { return }
        let stitched = ScrollStitcher.stitch(frames: frames)
        teardown()
        guard let stitched else { return }
        CaptureCoordinator.shared.presentCapturedImage(stitched, captureAnchor: CGPoint(x: region.midX, y: region.midY))
    }

    func cancel() {
        teardown()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        cancel()
        return false
    }

    private func notifyCaptureChanged() {
        NotificationCenter.default.post(name: .octoshotCaptureStateDidChange, object: nil)
    }

    private func teardown() {
        session.end()
        escapeMonitor.stop()
        if let scrollMonitor { NSEvent.removeMonitor(scrollMonitor) }
        scrollMonitor = nil
        autoScrollTimer?.invalidate()
        autoScrollTimer = nil
        panel?.orderOut(nil)
        panel = nil
        frames = []
        notifyCaptureChanged()
    }
}

private struct ScrollCapturePanelView: View {
    @ObservedObject var controller: ScrollingCaptureController
    let onDone: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(OctoshotL10n.text("Scroll the content behind this panel, then click Done. Esc cancels without saving."))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(OctoshotL10n.format("Frames: %d", controller.frames.count))
                .monospacedDigit()
            if let img = controller.frames.last {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            HStack {
                Button(OctoshotL10n.text("Cancel Capture (Esc)"), action: onCancel)
                Spacer()
                Button(OctoshotL10n.text("Done"), action: onDone)
                    .keyboardShortcut(.defaultAction)
                    .disabled(controller.frames.isEmpty)
            }
        }
        .padding()
    }
}
