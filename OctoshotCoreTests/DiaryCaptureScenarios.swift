import Foundation
import CryptoKit
import OctoshotCore

enum DiaryCaptureAssertion: Error {
    case failed(String)
}

@MainActor
enum DiaryCaptureScenarios {
    static let names = ["disabled", "paused", "enabled", "disableAfterStart", "pauseAfterStart",
                        "pauseExpiry", "locked", "unavailable", "exclusions", "changedExclusions", "scheduler", "stop",
                        "agentPauseResume", "finishRetry", "purge"]

    static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try condition() else { throw DiaryCaptureAssertion.failed(message) }
    }

    final class Scheduler: DiaryCaptureScheduling {
        final class Ticket: DiaryCaptureCancellation {
            var cancelled = false
            let delay: TimeInterval
            let action: @MainActor () -> Void
            init(delay: TimeInterval, action: @escaping @MainActor () -> Void) {
                self.delay = delay
                self.action = action
            }
            func cancel() { cancelled = true }
        }
        var tickets: [Ticket] = []
        var pending: [Ticket] { tickets.filter { !$0.cancelled } }
        func schedule(after delay: TimeInterval, action: @escaping @MainActor () -> Void) -> DiaryCaptureCancellation {
            let ticket = Ticket(delay: delay, action: action)
            tickets.append(ticket)
            return ticket
        }
        func fire() throws {
            guard let ticket = pending.first else { throw DiaryCaptureAssertion.failed("No scheduled wake-up") }
            ticket.cancel()
            ticket.action()
        }
    }

    final class Source: DiaryActivitySource {
        var calls = 0
        var samples = MockDiaryActivitySource(samples: [])
        func nextSample() -> DiaryActivitySample? {
            calls += 1
            return samples.nextSample()
        }
    }

    final class Key: DiaryKeyProvider {
        private let memory = InMemoryDiaryKeyProvider()
        var failing = false
        func key() throws -> SymmetricKey {
            if failing { throw DiaryCaptureAssertion.failed("Injected encryption failure") }
            return memory.key()
        }
    }

    @MainActor
    final class Fixture {
        var settings = DiarySettings()
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        var locked = false
        var storeCreations = 0
        var errors = 0
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("DiaryCapture-\(UUID().uuidString)")
        let source = Source()
        let scheduler = Scheduler()
        let key = Key()
        private var database: DiaryStore?
        lazy var coordinator = DiaryCaptureCoordinator(
            loadSettings: { [unowned self] in self.settings }, saveSettings: { [unowned self] in self.settings = $0 },
            source: source, isLocked: { [unowned self] in self.locked },
            makeStore: { [unowned self] in
                self.storeCreations += 1
                if let database = self.database { return database }
                let database = try DiaryStore(directory: self.root, keyProvider: self.key, clock: { [unowned self] in self.now })
                self.database = database
                return database
            }, makeJanitor: { [unowned self] store, settings in
                try DiaryJanitor(store: store, policy: DiaryCleanupPolicy(retentionDays: settings.retentionDays,
                    failedFrameTTL: settings.failedFrameTTL), clock: { [unowned self] in self.now })
            }, clock: { [unowned self] in self.now }, scheduler: scheduler, pollingInterval: 15,
            onError: { [unowned self] _ in self.errors += 1 })

        func tick(after seconds: TimeInterval = 0, bundle: String = "test.editor", privateBrowsing: Bool = false,
                  secure: Bool = false, available: Bool = true) throws {
            now += seconds
            source.samples = MockDiaryActivitySource(samples: available ? [DiaryActivitySample(timestamp: now,
                appBundleID: bundle, appName: "Synthetic Editor", windowTitle: "Synthetic title",
                focusedText: "Synthetic text", isPrivateBrowsing: privateBrowsing, isSecureInput: secure)] : [])
            try coordinator.evaluate()
        }

        func windows() throws -> [DiaryWindowSkeleton] {
            try database?.fetch(range: Date(timeIntervalSince1970: 0)..<Date(timeIntervalSince1970: 4_000_000_000)) ?? []
        }

        func service() -> DiaryAgentService {
            DiaryAgentService(store: {
                guard let database = self.database else { throw DiaryCaptureAssertion.failed("No temporary database") }
                return database
            }, loadSettings: { self.settings }, saveSettings: { try self.coordinator.update($0) },
                clock: { self.now }, beforePurge: { try self.coordinator.finishSession() })
        }

        func close() throws {
            try coordinator.stop()
            database = nil
            if FileManager.default.fileExists(atPath: root.path) { try FileManager.default.removeItem(at: root) }
        }
    }

    static func run(_ name: String) throws {
        let fixture = Fixture()
        defer { try? fixture.close() }
        switch name {
        case "disabled", "paused":
            fixture.settings.enabled = name == "paused"
            fixture.settings.pausedUntil = fixture.now.addingTimeInterval(120)
            try fixture.tick()
            try check(fixture.source.calls == 0, "Gate must not call nextSample")
            try check(fixture.storeCreations == 0 && !FileManager.default.fileExists(atPath: fixture.root.path), "Gate opened storage")
            try check(try fixture.windows().isEmpty, "Gate wrote windows")
            try check(fixture.coordinator.state == (name == "paused" ? .paused : .disabled), "Wrong gate state")
            try check(fixture.scheduler.pending.count == (name == "paused" ? 1 : 0), "Wrong gate scheduling")
        case "enabled":
            fixture.settings.enabled = true
            try fixture.tick()
            try fixture.tick(after: 75)
            try fixture.coordinator.stop()
            try check(fixture.source.calls == 2, "Enabled source was not called")
            let windows = try fixture.windows()
            try check(windows.count == 1 && windows[0].entries.first?.windowTitle == "Synthetic title", "Store cannot read captured content")
            let response = fixture.service().handle(DiaryAgentRequest(action: .timeline,
                from: DiaryAgentJSON.timestamp(fixture.now.addingTimeInterval(-600)),
                to: DiaryAgentJSON.timestamp(fixture.now.addingTimeInterval(600))))
            try check(response.error == nil && response.timeline?.windows.first?.title == "Synthetic title", "CLI timeline cannot read captured windows")
            try check(windows[0].appDurations["test.editor"] == 75, "Incorrect captured duration")
        case "disableAfterStart", "pauseAfterStart":
            fixture.settings.enabled = true
            try fixture.tick()
            fixture.now += 75
            var settings = fixture.settings
            if name == "disableAfterStart" { settings.enabled = false }
            else { settings.pausedUntil = fixture.now.addingTimeInterval(120) }
            try fixture.coordinator.update(settings)
            let windows = try fixture.windows()
            try check(windows.count == 1 && windows[0].appDurations["test.editor"] == 75, "Gate did not finish immediately")
            try fixture.tick(after: 15)
            try check(fixture.source.calls == 1 && fixture.windows() == windows, "Sampling continued after gate closed")
        case "pauseExpiry":
            fixture.settings.enabled = true
            fixture.settings.pausedUntil = fixture.now.addingTimeInterval(120)
            try fixture.tick()
            try fixture.tick(after: 120)
            try check(fixture.source.calls == 1 && fixture.coordinator.state == .recording, "Expired pause did not resume")
        case "locked", "unavailable":
            fixture.settings.enabled = true
            try fixture.tick()
            fixture.locked = name == "locked"
            try fixture.tick(after: 75, available: false)
            try check(fixture.coordinator.state == .unavailable, "Unavailable state not exposed")
            try check(fixture.source.calls == (name == "locked" ? 1 : 2), "Locked gate called source")
            fixture.locked = false
            try fixture.tick(after: 300)
            try fixture.tick(after: 75)
            try fixture.coordinator.stop()
            try check(try fixture.windows().reduce(0) { $0 + ($1.appDurations["test.editor"] ?? 0) } == 150,
                      "Unavailable/locked time attributed to previous app")
        case "exclusions":
            fixture.settings.enabled = true
            fixture.settings.userExcludedBundleIDs = ["test.excluded"]
            try fixture.tick(bundle: "test.excluded")
            try fixture.tick(after: 75, privateBrowsing: true)
            try fixture.tick(after: 75, secure: true)
            try fixture.tick(after: 75, bundle: "com.1password.1password")
            try fixture.tick(after: 75, available: false)
            try fixture.coordinator.stop()
            try check(try fixture.windows().isEmpty, "Excluded/private/secure content became visible")
        case "changedExclusions":
            fixture.settings.enabled = true
            try fixture.tick()
            fixture.settings.userExcludedBundleIDs = ["test.editor"]
            try fixture.tick(after: 75)
            try fixture.tick(after: 75)
            try fixture.coordinator.stop()
            try check(try fixture.windows().reduce(0) { $0 + ($1.appDurations["test.editor"] ?? 0) } == 75,
                      "Current settings exclusion not applied")
        case "scheduler":
            fixture.settings.enabled = true
            fixture.settings.pausedUntil = fixture.now.addingTimeInterval(120)
            try fixture.tick()
            try check(fixture.scheduler.pending.first?.delay == 120, "Pause must wake at deadline, not poll")
            fixture.now += 120
            try fixture.scheduler.fire()
            try check(fixture.source.calls == 1 && fixture.scheduler.pending.first?.delay == 15, "Scheduled expiry failed")
            fixture.settings.enabled = false
            try fixture.coordinator.update(fixture.settings)
            try check(fixture.scheduler.pending.isEmpty && fixture.errors == 0, "Disable failed to cancel schedule")
        case "stop":
            fixture.settings.enabled = true
            try fixture.tick()
            fixture.now += 75
            try fixture.coordinator.stop()
            try check(fixture.scheduler.pending.isEmpty && fixture.source.calls == 1, "Stop left sampling scheduled")
            try check(try fixture.windows().count == 1, "Stop did not flush session")
        case "agentPauseResume":
            fixture.settings.enabled = true
            try fixture.tick()
            fixture.now += 75
            let service = fixture.service()
            let pause = service.handle(DiaryAgentRequest(action: .pause))
            try check(pause.error == nil && fixture.settings.pausedUntil == fixture.now.addingTimeInterval(3_600), "Agent pause did not persist default duration")
            try fixture.tick(after: 15)
            try check(fixture.source.calls == 1 && fixture.coordinator.state == .paused, "Agent pause did not stop source")
            let resume = service.handle(DiaryAgentRequest(action: .resume))
            try check(resume.error == nil && fixture.source.calls == 2 && fixture.settings.pausedUntil == nil, "Agent resume did not notify capture")
        case "finishRetry":
            fixture.settings.enabled = true
            try fixture.tick()
            fixture.now += 75
            fixture.key.failing = true
            var settings = fixture.settings
            settings.pausedUntil = fixture.now.addingTimeInterval(120)
            do {
                try fixture.coordinator.update(settings)
                throw DiaryCaptureAssertion.failed("Expected finish failure")
            } catch DiaryCaptureAssertion.failed(let reason) {
                try check(reason == "Injected encryption failure", "Unexpected finish failure")
            }
            try check(fixture.source.calls == 1 && fixture.coordinator.state == .paused, "Finish error bypassed pause")
            fixture.key.failing = false
            try fixture.tick(after: 120)
            try fixture.tick(after: 75)
            try fixture.coordinator.stop()
            try check(try fixture.windows().reduce(0) { $0 + ($1.appDurations["test.editor"] ?? 0) } == 150,
                      "Finish retry invented paused time or duplicated windows")
        case "purge":
            fixture.settings.enabled = true
            try fixture.tick()
            fixture.now += 75
            let response = fixture.service().handle(DiaryAgentRequest(action: .purge, confirmed: true))
            try check(response.error == nil && fixture.windows().isEmpty, "Purge failed")
            try fixture.tick(after: 75)
            try fixture.tick(after: 75)
            try fixture.coordinator.stop()
            try check(try fixture.windows().reduce(0) { $0 + ($1.appDurations["test.editor"] ?? 0) } == 75,
                      "Purge resurrected in-flight content")
        default: throw DiaryCaptureAssertion.failed("Unknown scenario: \(name)")
        }
    }
}
