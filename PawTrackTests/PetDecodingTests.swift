import XCTest
@testable import PawTrack

private func makePetJSON(_ overrides: [String: Any] = [:]) throws -> Data {
    var fields: [String: Any] = [
        "name": "Biscuit",
        "type": "dog",
        "breed": "Golden Retriever",
        "age": 3,
        "weight": 30,
        "temperament": "Friendly",
        "feedingInstructions": "1 cup twice daily",
        "vetContact": "Dr. Smith 555-0100"
    ]
    overrides.forEach { fields[$0] = $1 }
    return try JSONSerialization.data(withJSONObject: fields)
}

final class PetTypeDecodingTests: XCTestCase {
    private let decoder = JSONDecoder()

    func testDogDecodes() throws {
        let data = try makePetJSON()
        let pet = try decoder.decode(Pet.self, from: data)
        XCTAssertEqual(pet.type, .dog)
    }

    func testCatDecodes() throws {
        let data = try makePetJSON(["type": "cat"])
        let pet = try decoder.decode(Pet.self, from: data)
        XCTAssertEqual(pet.type, .cat)
    }

    func testUnknownTypeThrows() throws {
        let data = try makePetJSON(["type": "rabbit"])
        XCTAssertThrowsError(try decoder.decode(Pet.self, from: data)) { error in
            XCTAssertTrue(error is DecodingError)
        }
    }
}

final class PetDecodingTests: XCTestCase {
    private let decoder = JSONDecoder()

    func testValidPetDecodes() throws {
        let data = try makePetJSON()
        let pet = try decoder.decode(Pet.self, from: data)
        XCTAssertEqual(pet.name, "Biscuit")
        XCTAssertEqual(pet.type, .dog)
        XCTAssertEqual(pet.breed, "Golden Retriever")
        XCTAssertEqual(pet.age, 3)
        XCTAssertEqual(pet.weight, 30)
        XCTAssertEqual(pet.temperament, "Friendly")
        XCTAssertEqual(pet.feedingInstructions, "1 cup twice daily")
        XCTAssertEqual(pet.vetContact, "Dr. Smith 555-0100")
    }

    func testMissingRequiredFieldThrows() throws {
        let requiredFields = ["name", "type", "breed", "age", "weight", "temperament", "feedingInstructions", "vetContact"]
        for field in requiredFields {
            var overrides: [String: Any] = [:]
            overrides[field] = NSNull()
            // NSNull encodes as JSON null; for non-optional fields this must throw
            let data = try makePetJSON(overrides)
            XCTAssertThrowsError(
                try decoder.decode(Pet.self, from: data),
                "Expected DecodingError when \(field) is null"
            ) { error in
                XCTAssertTrue(error is DecodingError, "Unexpected error type for field '\(field)': \(error)")
            }
        }
    }
}
