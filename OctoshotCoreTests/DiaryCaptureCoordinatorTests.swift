import XCTest
@testable import OctoshotCore

@MainActor
final class DiaryCaptureCoordinatorTests: XCTestCase {
    func testDisabledDoesNotOpenStoreOrSample() throws { try DiaryCaptureScenarios.run("disabled") }
    func testPausedDoesNotOpenStoreOrSample() throws { try DiaryCaptureScenarios.run("paused") }
    func testEnabledPersistsReadableWindows() throws { try DiaryCaptureScenarios.run("enabled") }
    func testDisableFinishesAndStopsSampling() throws { try DiaryCaptureScenarios.run("disableAfterStart") }
    func testPauseFinishesAndStopsSampling() throws { try DiaryCaptureScenarios.run("pauseAfterStart") }
    func testPauseExpiresOnTick() throws { try DiaryCaptureScenarios.run("pauseExpiry") }
    func testLockSkipsSourceAndEndsAttribution() throws { try DiaryCaptureScenarios.run("locked") }
    func testNilSampleEndsAttribution() throws { try DiaryCaptureScenarios.run("unavailable") }
    func testExistingExclusionPolicySanitizesSamples() throws { try DiaryCaptureScenarios.run("exclusions") }
    func testExclusionsFollowCurrentSettings() throws { try DiaryCaptureScenarios.run("changedExclusions") }
    func testSchedulerResumesAtDeadlineAndCancels() throws { try DiaryCaptureScenarios.run("scheduler") }
    func testStopFlushesAndCancels() throws { try DiaryCaptureScenarios.run("stop") }
    func testAgentPauseAndResumeNotifyCapture() throws { try DiaryCaptureScenarios.run("agentPauseResume") }
    func testFinishFailureRetainsPauseBoundaryForRetry() throws { try DiaryCaptureScenarios.run("finishRetry") }
    func testPurgeDoesNotResurrectInFlightContent() throws { try DiaryCaptureScenarios.run("purge") }
}
