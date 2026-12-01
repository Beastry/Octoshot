import Foundation

@MainActor
public protocol DiaryCaptureCancellation: AnyObject {
    func cancel()
}

@MainActor
public protocol DiaryCaptureScheduling {
    func schedule(after delay: TimeInterval, action: @escaping @MainActor () -> Void) -> DiaryCaptureCancellation
}

@MainActor
public final class DiaryCaptureCoordinator {
    public enum State: Equatable { case disabled, paused, recording, unavailable }

    public private(set) var state: State = .disabled
    private let loadSettings: () -> DiarySettings
    private let saveSettings: (DiarySettings) throws -> Void
    private let source: DiaryActivitySource
    private let isLocked: () -> Bool
    private let makeStore: () throws -> DiaryStore
    private let makeJanitor: (DiaryStore, DiarySettings) throws -> DiaryJanitor
    private let clock: () -> Date
    private let scheduler: DiaryCaptureScheduling
    private let pollingInterval: TimeInterval
    private let onStateChange: (State) -> Void
    private let onError: (Error) -> Void
    private var scheduled: DiaryCaptureCancellation?
    private var recorder: DiaryRecorder?
    private var recorderSettings: DiarySettings?
    private var janitor: DiaryJanitor?
    private var nextCleanup: Date?
    private var finishingAt: Date?

    public init(loadSettings: @escaping () -> DiarySettings,
                saveSettings: @escaping (DiarySettings) throws -> Void,
                source: DiaryActivitySource, isLocked: @escaping () -> Bool,
                makeStore: @escaping () throws -> DiaryStore,
                makeJanitor: @escaping (DiaryStore, DiarySettings) throws -> DiaryJanitor,
                clock: @escaping () -> Date = Date.init,
                scheduler: DiaryCaptureScheduling, pollingInterval: TimeInterval = 15,
                onStateChange: @escaping (State) -> Void = { _ in },
                onError: @escaping (Error) -> Void = { _ in }) {
        precondition(pollingInterval.isFinite && pollingInterval > 0)
        self.loadSettings = loadSettings
        self.saveSettings = saveSettings
        self.source = source
        self.isLocked = isLocked
        self.makeStore = makeStore
        self.makeJanitor = makeJanitor
        self.clock = clock
        self.scheduler = scheduler
        self.pollingInterval = pollingInterval
        self.onStateChange = onStateChange
        self.onError = onError
    }

    public func update(_ settings: DiarySettings) throws {
        try settings.validate()
        try saveSettings(settings)
        try evaluate()
    }

    public func evaluate() throws {
        scheduled?.cancel()
        scheduled = nil
        let settings = loadSettings()
        let now = clock()
        defer {
            if settings.enabled {
                let delay = settings.isPaused(at: now)
                    ? max(0, settings.pausedUntil!.timeIntervalSince(now)) : pollingInterval
                schedule(after: delay)
            }
        }
        guard settings.enabled, !settings.isPaused(at: now) else {
            setState(settings.enabled ? .paused : .disabled)
            try finish(at: now)
            return
        }
        try settings.validate()
        if finishingAt != nil || recorderSettings.map({ $0 != settings }) == true { try finish(at: now) }
        guard !isLocked() else {
            setState(.unavailable)
            try recorder?.recordUnavailable(at: now)
            return
        }
        do {
            if recorder == nil {
                let store = try makeStore()
                let janitor = try makeJanitor(store, settings)
                recorder = DiaryRecorder(source: source, store: store, janitor: janitor,
                    exclusion: DiaryExclusionPolicy(userExcludedBundleIDs: settings.userExcludedBundleIDs),
                    aggregator: DiaryWindowAggregator(interval: settings.windowInterval,
                        dwellThreshold: settings.dwell, clock: clock), clock: clock)
                recorderSettings = settings
                self.janitor = janitor
            }
            guard let recorder else { return }
            if try recorder.recordNext() {
                setState(.recording)
            } else {
                try recorder.recordUnavailable(at: now)
                setState(.unavailable)
            }
            if nextCleanup == nil || now >= nextCleanup! {
                try janitor?.runCleanup(now: now)
                nextCleanup = now.addingTimeInterval(3_600)
            }
        } catch {
            setState(.unavailable)
            try? recorder?.recordUnavailable(at: now)
            throw error
        }
    }

    public func stop() throws {
        scheduled?.cancel()
        scheduled = nil
        setState(.disabled)
        try finish(at: clock())
    }

    public func finishSession() throws {
        try finish(at: clock())
    }

    private func finish(at date: Date) throws {
        if finishingAt == nil { finishingAt = date }
        try recorder?.finish(at: finishingAt)
        recorder = nil
        recorderSettings = nil
        janitor = nil
        nextCleanup = nil
        finishingAt = nil
    }

    private func schedule(after delay: TimeInterval) {
        scheduled = scheduler.schedule(after: delay) { [weak self] in
            guard let self else { return }
            do { try self.evaluate() }
            catch { self.onError(error) }
        }
    }

    private func setState(_ value: State) {
        guard state != value else { return }
        state = value
        onStateChange(value)
    }
}
