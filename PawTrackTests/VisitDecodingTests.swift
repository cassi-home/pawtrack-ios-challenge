import XCTest
@testable import PawTrack

/// Verifies the model decodes the deliberately messy shapes present in `visits.json`
/// without throwing, and that data-quality issues surface as expected.
final class VisitDecodingTests: XCTestCase {

    private func decode(_ json: String) throws -> [Visit] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([Visit].self, from: Data(json.utf8))
    }

    /// Null petName / scheduledWindow / specialInstructions must decode to nil, not throw.
    func testNullFieldsDecodeToNil() throws {
        let json = """
        [{
          "id": "v_004", "petName": null, "petType": "rabbit", "ownerName": "Tom",
          "address": "320 Birch Lane", "scheduledWindow": null, "status": "upcoming",
          "notes": "Feed pellets.", "photos": [], "specialInstructions": null
        }]
        """
        let visits = try decode(json)
        let visit = try XCTUnwrap(visits.first)
        XCTAssertNil(visit.petName)
        XCTAssertNil(visit.scheduledWindow)
        XCTAssertNil(visit.specialInstructions)
        XCTAssertEqual(visit.displayPetName, "Unnamed pet")
        XCTAssertEqual(visit.displayTimeWindow, "Time unavailable")
    }

    /// Every known status string maps to its case; an unrecognized string falls back to
    /// `.unknown` instead of failing the whole decode.
    func testStatusMappingAndUnknownFallback() throws {
        let json = """
        [
          {"id":"a","petName":"A","petType":"dog","ownerName":"O","address":"X","scheduledWindow":null,"status":"en_route","notes":"","photos":[],"specialInstructions":null},
          {"id":"b","petName":"B","petType":"dog","ownerName":"O","address":"X","scheduledWindow":null,"status":"in_progress","notes":"","photos":[],"specialInstructions":null},
          {"id":"c","petName":"C","petType":"dog","ownerName":"O","address":"X","scheduledWindow":null,"status":"teleporting","notes":"","photos":[],"specialInstructions":null}
        ]
        """
        let visits = try decode(json)
        XCTAssertEqual(visits.map(\.status), [.enRoute, .inProgress, .unknown])
    }

    /// An empty address falls back to a friendly string.
    func testEmptyAddressFallback() throws {
        let json = """
        [{"id":"v_005","petName":"Bella","petType":"dog","ownerName":"Aisha","address":"","scheduledWindow":null,"status":"upcoming","notes":"","photos":[],"specialInstructions":null}]
        """
        let visit = try XCTUnwrap(try decode(json).first)
        XCTAssertEqual(visit.displayAddress, "No address on file")
    }

    /// An inverted window (start >= end, like v_006) decodes but is flagged invalid.
    func testInvertedWindowIsInvalid() throws {
        let json = """
        [{"id":"v_006","petName":"Whiskers","petType":"cat","ownerName":"James","address":"88 Pine","scheduledWindow":{"start":"2026-04-03T17:00:00Z","end":"2026-04-03T15:30:00Z"},"status":"upcoming","notes":"","photos":[],"specialInstructions":null}]
        """
        let visit = try XCTUnwrap(try decode(json).first)
        let window = try XCTUnwrap(visit.scheduledWindow)
        XCTAssertFalse(window.isValid)
        XCTAssertNil(window.formatted)
        XCTAssertEqual(visit.displayTimeWindow, "Time unavailable")
    }

    /// The formatted window must render in the device's local timezone (the `…Z` timestamps are
    /// treated as true instants), so the sitter sees their own wall-clock time. Asserted against
    /// a `.current`-zone reference formatter so it holds deterministically on any test host.
    func testFormattedWindowUsesDeviceLocalTimezone() {
        let window = ScheduledWindow(
            start: TestData.date(2026, 4, 3, 9),
            end: TestData.date(2026, 4, 3, 10)
        )
        let reference = DateFormatter()
        reference.dateStyle = .none
        reference.timeStyle = .short
        reference.timeZone = .current // device-local
        let expected = "\(reference.string(from: window.start)) – \(reference.string(from: window.end))"

        XCTAssertEqual(window.formatted, expected)
    }

    func testValidWindowIsValid() throws {
        let json = """
        [{"id":"v_001","petName":"Biscuit","petType":"dog","ownerName":"Sarah","address":"742","scheduledWindow":{"start":"2026-04-03T09:00:00Z","end":"2026-04-03T10:00:00Z"},"status":"upcoming","notes":"","photos":[],"specialInstructions":null}]
        """
        let visit = try XCTUnwrap(try decode(json).first)
        let window = try XCTUnwrap(visit.scheduledWindow)
        XCTAssertTrue(window.isValid)
        XCTAssertNotNil(window.formatted)
    }
}
