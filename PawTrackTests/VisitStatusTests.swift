import XCTest
@testable import PawTrack

/// The transition rules are pure and fully unit-testable — no view model required.
final class VisitStatusTests: XCTestCase {

    func testNextFollowsTheActiveSequence() {
        XCTAssertEqual(VisitStatus.upcoming.next, .enRoute)
        XCTAssertEqual(VisitStatus.enRoute.next, .inProgress)
        XCTAssertEqual(VisitStatus.inProgress.next, .completed)
    }

    func testTerminalStatusesHaveNoNext() {
        XCTAssertNil(VisitStatus.completed.next)
        XCTAssertNil(VisitStatus.cancelled.next)
        XCTAssertNil(VisitStatus.unknown.next)
        XCTAssertTrue(VisitStatus.completed.isTerminal)
        XCTAssertTrue(VisitStatus.cancelled.isTerminal)
    }

    func testCanTransitionOnlyToImmediateNext() {
        XCTAssertTrue(VisitStatus.upcoming.canTransition(to: .enRoute))
        // No skipping steps.
        XCTAssertFalse(VisitStatus.upcoming.canTransition(to: .inProgress))
        XCTAssertFalse(VisitStatus.upcoming.canTransition(to: .completed))
        // No going backwards.
        XCTAssertFalse(VisitStatus.inProgress.canTransition(to: .enRoute))
        // Terminal can't advance.
        XCTAssertFalse(VisitStatus.completed.canTransition(to: .upcoming))
        XCTAssertFalse(VisitStatus.cancelled.canTransition(to: .completed))
    }

    /// Raw values must match the JSON strings exactly.
    func testRawValuesMatchJSON() {
        XCTAssertEqual(VisitStatus.enRoute.rawValue, "en_route")
        XCTAssertEqual(VisitStatus.inProgress.rawValue, "in_progress")
        XCTAssertEqual(VisitStatus(rawValue: "cancelled"), .cancelled)
    }
}
