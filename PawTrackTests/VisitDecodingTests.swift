import XCTest
@testable import PawTrack

private func iso8601Decoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
}

private func makeWindowJSON(start: String, end: String) throws -> Data {
    let fields: [String: Any] = ["start": start, "end": end]
    return try JSONSerialization.data(withJSONObject: fields)
}

private func makeVisitJSON(_ overrides: [String: Any] = [:]) throws -> Data {
    var fields: [String: Any] = [
        "id": "v_001",
        "petName": "Biscuit",
        "petType": "dog",
        "ownerName": "Jane Doe",
        "address": "123 Main St",
        "scheduledWindow": [
            "start": "2026-04-03T09:00:00Z",
            "end": "2026-04-03T10:00:00Z"
        ],
        "status": "upcoming",
        "notes": "Ring doorbell",
        "photos": ["photo1.jpg"],
        "specialInstructions": NSNull()
    ]
    overrides.forEach { fields[$0] = $1 }
    return try JSONSerialization.data(withJSONObject: fields)
}

final class VisitStatusDecodingTests: XCTestCase {
    private let decoder = JSONDecoder()

    func testAllStatusesDecodeCorrectly() throws {
        let cases: [(String, VisitStatus)] = [
            ("upcoming", .upcoming),
            ("en_route", .enRoute),
            ("in_progress", .inProgress),
            ("completed", .completed),
            ("cancelled", .cancelled)
        ]
        for (raw, expected) in cases {
            let data = try JSONEncoder().encode(raw)
            let status = try decoder.decode(VisitStatus.self, from: data)
            XCTAssertEqual(status, expected, "Mismatch for raw value '\(raw)'")
        }
    }

    func testUnknownStatusThrows() throws {
        let data = try JSONEncoder().encode("walking")
        XCTAssertThrowsError(try decoder.decode(VisitStatus.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }
}

final class ScheduledWindowDecodingTests: XCTestCase {
    private let decoder = iso8601Decoder()

    func testValidWindowDecodes() throws {
        let data = try makeWindowJSON(start: "2026-04-03T09:00:00Z", end: "2026-04-03T10:00:00Z")
        let window = try decoder.decode(ScheduledWindow.self, from: data)
        XCTAssertLessThan(window.start, window.end)
    }

    func testEqualTimesThrows() throws {
        let data = try makeWindowJSON(start: "2026-04-03T09:00:00Z", end: "2026-04-03T09:00:00Z")
        XCTAssertThrowsError(try decoder.decode(ScheduledWindow.self, from: data)) { error in
            guard case DecodingError.dataCorrupted = error else {
                XCTFail("Expected .dataCorrupted, got \(error)")
                return
            }
        }
    }

    func testInvertedWindowThrows() throws {
        let data = try makeWindowJSON(start: "2026-04-03T17:00:00Z", end: "2026-04-03T15:30:00Z")
        XCTAssertThrowsError(try decoder.decode(ScheduledWindow.self, from: data)) { error in
            guard case DecodingError.dataCorrupted = error else {
                XCTFail("Expected .dataCorrupted, got \(error)")
                return
            }
        }
    }

    func testMissingStartThrows() throws {
        let data = try JSONSerialization.data(withJSONObject: ["end": "2026-04-03T10:00:00Z"])
        XCTAssertThrowsError(try decoder.decode(ScheduledWindow.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }

    func testMissingEndThrows() throws {
        let data = try JSONSerialization.data(withJSONObject: ["start": "2026-04-03T09:00:00Z"])
        XCTAssertThrowsError(try decoder.decode(ScheduledWindow.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }
}

final class VisitDecodingTests: XCTestCase {
    private let decoder = iso8601Decoder()

    func testValidVisitWithNullSpecialInstructions() throws {
        let data = try makeVisitJSON()
        let visit = try decoder.decode(Visit.self, from: data)
        XCTAssertEqual(visit.id, "v_001")
        XCTAssertEqual(visit.petName, "Biscuit")
        XCTAssertEqual(visit.petType, .dog)
        XCTAssertEqual(visit.ownerName, "Jane Doe")
        XCTAssertEqual(visit.address, "123 Main St")
        XCTAssertEqual(visit.status, .upcoming)
        XCTAssertNil(visit.specialInstructions)
    }

    func testValidVisitWithSpecialInstructions() throws {
        let data = try makeVisitJSON(["specialInstructions": "Use back door"])
        let visit = try decoder.decode(Visit.self, from: data)
        XCTAssertEqual(visit.specialInstructions, "Use back door")
    }

    func testEmptyPhotosArray() throws {
        let data = try makeVisitJSON(["photos": []])
        let visit = try decoder.decode(Visit.self, from: data)
        XCTAssertTrue(visit.photos.isEmpty)
    }

    func testNullPetNameThrows() throws {
        let data = try makeVisitJSON(["petName": NSNull()])
        XCTAssertThrowsError(try decoder.decode(Visit.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }

    func testUnknownPetTypeThrows() throws {
        let data = try makeVisitJSON(["petType": "rabbit"])
        XCTAssertThrowsError(try decoder.decode(Visit.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }

    func testInvertedScheduledWindowThrows() throws {
        let data = try makeVisitJSON(["scheduledWindow": [
            "start": "2026-04-03T17:00:00Z",
            "end": "2026-04-03T15:30:00Z"
        ]])
        XCTAssertThrowsError(try decoder.decode(Visit.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }

    func testNullScheduledWindowThrows() throws {
        let data = try makeVisitJSON(["scheduledWindow": NSNull()])
        XCTAssertThrowsError(try decoder.decode(Visit.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }

    func testMissingRequiredFieldThrows() throws {
        let requiredFields = ["id", "ownerName", "address"]
        for field in requiredFields {
            let data = try makeVisitJSON([field: NSNull()])
            XCTAssertThrowsError(
                try decoder.decode(Visit.self, from: data),
                "Expected DecodingError when \(field) is null"
            ) { error in
                XCTAssertTrue(error is DecodingError, "Unexpected error type for field '\(field)': \(error)")
            }
        }
    }
}
