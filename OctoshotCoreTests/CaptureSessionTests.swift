import XCTest
@testable import OctoshotCore

final class CaptureSessionTests: XCTestCase {
    func testCancellationInvalidatesPendingStartupAndFrames() throws {
        var session = CaptureSession()
        let sessionID = try XCTUnwrap(session.begin())
        XCTAssertTrue(session.isActive)
        XCTAssertTrue(session.isCurrent(sessionID))

        session.end()

        XCTAssertFalse(session.isActive)
        XCTAssertFalse(session.isCurrent(sessionID))
        XCTAssertNil(session.id)
    }

    func testLateResultCannotRejoinNewCapture() throws {
        var session = CaptureSession()
        let cancelledID = try XCTUnwrap(session.begin())
        session.end()
        let restartedID = try XCTUnwrap(session.begin())

        XCTAssertNotEqual(cancelledID, restartedID)
        XCTAssertFalse(session.isCurrent(cancelledID))
        XCTAssertTrue(session.isCurrent(restartedID))
    }

    func testRepeatedStartDoesNotReplaceActiveCapture() throws {
        var session = CaptureSession()
        let sessionID = try XCTUnwrap(session.begin())

        XCTAssertNil(session.begin())
        XCTAssertTrue(session.isCurrent(sessionID))
    }

    func testRepeatedCancellationIsSafeAndAllowsRestart() {
        var session = CaptureSession()
        session.end()
        session.end()

        XCTAssertNotNil(session.begin())
        session.end()
        session.end()
        XCTAssertFalse(session.isActive)
    }
}
