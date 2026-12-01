import AppKit
import Combine
import OctoshotCore
import UserNotifications

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem?
    private let hotkeyManager = HotkeyManager()
    private var receivedAutomationURL = false
    private var diaryChanges: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = Updater.shared
        EmbeddedAIRegistrar.install()
        ScreenCaptureService.shared.capturableOwnWindowIDs = { PinnedScreenshotManager.visibleWindowIDs }
        NSApp.setActivationPolicy(.accessory)
        SettingsOpener.installAccessoryRestoreOnClose()
        setupStatusItem()
        UNUserNotificationCenter.current().delegate = self
        DiaryReportCoordinator.shared.reschedule()
        DiaryReportCoordinator.shared.startCapture()
        diaryChanges = DiaryReportCoordinator.shared.objectWillChange.sink { [weak self] in
            Task { @MainActor in self?.rebuildMenu() }
        }
        setupHelpMenu()
        applyMenuBarVisibility()
        setupHotkeys()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleHotkeysChanged),
            name: .octoshotHotkeysDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMenuBarVisibilityChanged),
            name: .octoshotMenuBarVisibilityDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(rebuildMenu),
            name: .octoshotRecentCapturesDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRecordingStateChanged),
            name: .octoshotRecordingStateDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRecordingStateChanged),
            name: .octoshotCaptureStateDidChange,
            object: nil
        )

        PermissionManager.installActivationRefresh()
        Task {
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !receivedAutomationURL else { return }
            if !OnboardingStore.isComplete {
                OnboardingPresenter.presentIfNeeded()
            } else {
                await PermissionManager.presentInitialGuidanceIfNeeded()
                ScreenshotHotkeyConflictPresenter.presentIfNeeded(origin: .launch)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        DiaryReportCoordinator.shared.stopCapture()
        hotkeyManager.unregisterAll()
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           response.notification.request.content.userInfo["diaryDate"] as? String == "deliveryDate" {
            let day = response.notification.date
            Task { @MainActor in DiaryReportCoordinator.shared.open(day: day) }
        }
        completionHandler()
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner])
    }

    @objc private func openTodayDiary() { DiaryReportCoordinator.shared.open(day: Date()) }
    @objc private func toggleDiaryPause() { DiaryReportCoordinator.shared.togglePause() }

    func application(_ application: NSApplication, open urls: [URL]) {
        if urls.contains(where: { $0.scheme?.lowercased() == "octoshot" }) { receivedAutomationURL = true }
        let caller = URLSchemeCaller.current()
        for url in urls {
            AgentURLRouter.handle(url, caller: caller)
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusItemImage()
        rebuildMenu()
    }

    @objc private func rebuildMenu() {
        let settings = AppSettings.shared
        let menu = NSMenu()

        menu.addItem(captureItem("Capture Area", shortcut: settings.hotkeyArea, action: #selector(captureArea)))
        menu.addItem(captureItem("Capture Window", shortcut: settings.hotkeyWindow, action: #selector(captureWindow)))
        menu.addItem(captureItem("Capture Fullscreen", shortcut: settings.hotkeyFullscreen, action: #selector(captureFullscreen)))
        menu.addItem(.separator())

        if CaptureCoordinator.shared.hasActiveCapture {
            let title = ScreenCaptureRecorder.shared.isRecording
                ? OctoshotL10n.text("Stop Recording")
                : OctoshotL10n.text("Cancel Capture")
            let stopItem = menuItem(title, action: #selector(recoverActiveCapture))
            stopItem.attributedTitle = NSAttributedString(
                string: title,
                attributes: [.foregroundColor: NSColor.systemRed]
            )
            menu.addItem(stopItem)
        } else {
            menu.addItem(menuItem("Record Fullscreen (Video)", action: #selector(recordFullscreenVideo)))
            menu.addItem(menuItem("Record Fullscreen (GIF)", action: #selector(recordFullscreenGIF)))
        }
        menu.addItem(.separator())

        menu.addItem(menuItem("Capture Formula (LaTeX)…", action: #selector(captureLaTeX)))
        menu.addItem(menuItem("Capture Figure / Table to Clips…", action: #selector(capturePaperClip)))
        menu.addItem(.separator())

        let recents = RecentCapturesStore.recentURLs()
        if !recents.isEmpty {
            let recentMenu = NSMenu()
            for url in recents {
                let item = NSMenuItem(title: url.lastPathComponent, action: #selector(openRecentCapture(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = url
                recentMenu.addItem(item)
            }
            let recentParent = NSMenuItem(title: "Recent Captures", action: nil, keyEquivalent: "")
            recentParent.submenu = recentMenu
            menu.addItem(recentParent)
        }

        let historyItem = menuItem(OctoshotL10n.historyMenuItem, action: #selector(openScreenshotHistory))
        historyItem.keyEquivalent = "y"
        historyItem.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(historyItem)

        menu.addItem(menuItem("Open Screenshots Folder", action: #selector(openScreenshotsFolder)))
        menu.addItem(menuItem("Clips Library…", action: #selector(openClipsBrowser)))
        menu.addItem(.separator())

        let settingsItem = menuItem("Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = .command
        menu.addItem(settingsItem)
        menu.addItem(menuItem(OctoshotL10n.text("Read today's diary"), action: #selector(openTodayDiary)))
        menu.addItem(NSMenuItem(title: DiaryReportCoordinator.shared.captureStatusText, action: nil, keyEquivalent: ""))
        if DiaryReportCoordinator.shared.settings.enabled {
            menu.addItem(menuItem(DiaryReportCoordinator.shared.pauseActionText, action: #selector(toggleDiaryPause)))
        }
        menu.addItem(menuItem("Help…", action: #selector(openHelp)))
        menu.addItem(menuItem(OctoshotL10n.checkForUpdates, action: #selector(checkForUpdates)))

        let versionItem = NSMenuItem(title: "Version \(AppVersion.display)", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)

        menu.addItem(.separator())
        menu.addItem(menuItem("Quit Octoshot", action: #selector(quit), keyEquivalent: "q"))

        statusItem?.menu = menu
    }

    private func captureItem(_ title: String, shortcut: HotkeyBinding, action: Selector) -> NSMenuItem {
        let shortcutLabel = HotkeyFormatter.displayString(for: shortcut)
        let item = NSMenuItem(title: "\(title)  \(shortcutLabel)", action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func updateStatusItemImage() {
        guard let button = statusItem?.button else { return }
        if ScreenCaptureRecorder.shared.isRecording {
            button.image = NSImage(systemSymbolName: "record.circle.fill", accessibilityDescription: "Recording")
            button.image?.isTemplate = true
            button.contentTintColor = .systemRed
            return
        }
        button.contentTintColor = nil
        if let image = NSImage(named: "MenuBarIcon") {
            image.isTemplate = true
            button.image = image
        } else {
            button.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Octoshot")
            button.image?.isTemplate = true
        }
    }

    @objc private func handleRecordingStateChanged() {
        updateStatusItemImage()
        rebuildMenu()
        applyMenuBarVisibility()
    }

    @objc private func recordFullscreenVideo() {
        CaptureCoordinator.shared.startFullscreenRecording(video: true)
    }

    @objc private func recordFullscreenGIF() {
        CaptureCoordinator.shared.startFullscreenRecording(video: false)
    }

    @objc private func recoverActiveCapture() {
        CaptureCoordinator.shared.recoverActiveCapture()
    }

    private func applyMenuBarVisibility() {
        if AppSettings.shared.showMenuBarIcon || CaptureCoordinator.shared.hasActiveCapture {
            statusItem?.isVisible = true
        } else {
            statusItem?.isVisible = false
        }
    }

    private func menuItem(_ title: String, action: Selector, keyEquivalent: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    private func setupHotkeys() {
        hotkeyManager.onHotkey = { [weak self] action in
            switch action {
            case .area: self?.captureArea()
            case .window: self?.captureWindow()
            case .fullscreen: self?.captureFullscreen()
            }
        }
        reregisterHotkeys()
    }

    @objc private func handleHotkeysChanged() {
        reregisterHotkeys()
        rebuildMenu()
    }

    @objc private func handleMenuBarVisibilityChanged() {
        applyMenuBarVisibility()
    }

    @objc private func captureArea() {
        CaptureCoordinator.shared.startAreaCapture()
    }

    @objc private func captureWindow() {
        CaptureCoordinator.shared.startWindowCapture()
    }

    @objc private func captureFullscreen() {
        CaptureCoordinator.shared.startFullscreenCapture()
    }

    @objc private func captureLaTeX() {
        FeatureCoordinator.shared.startLaTeXAreaCapture()
    }

    @objc private func capturePaperClip() {
        FeatureCoordinator.shared.startPaperClipAreaCapture()
    }

    @objc private func openRecentCapture(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func openScreenshotsFolder() {
        NSWorkspace.shared.open(AppSettings.shared.saveDirectory)
    }

    @objc private func openClipsBrowser() {
        ClipsBrowserWindowController.shared.show()
    }

    @objc private func openScreenshotHistory() {
        ScreenshotHistoryWindowController.shared.show()
    }

    private func reregisterHotkeys() {
        let settings = AppSettings.shared
        hotkeyManager.registerAll(
            area: settings.hotkeyArea,
            window: settings.hotkeyWindow,
            fullscreen: settings.hotkeyFullscreen
        )
    }

    @objc private func openSettings() {
        SettingsOpener.open()
    }

    @objc private func openHelp() {
        HelpOpener.open()
    }

    @objc private func checkForUpdates() {
        Updater.shared.checkForUpdates()
    }

    private func setupHelpMenu() {
        let helpMenu = NSMenu(title: "Help")
        let item = NSMenuItem(title: "Octoshot Help", action: #selector(openHelp), keyEquivalent: "?")
        item.keyEquivalentModifierMask = .command
        item.target = self
        helpMenu.addItem(item)
        NSApp.helpMenu = helpMenu
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
