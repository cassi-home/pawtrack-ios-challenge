import Foundation

// Known values from pets.json: dog, cat. While visits.json included rabbit, it wasn't a valid entry.
enum PetType: String, Codable {
    case dog
    case cat
}

struct Pet: Codable {
    let name: String
    let type: PetType
    let breed: String
    let age: Int
    let weight: Int
    let temperament: String
    let feedingInstructions: String
    let vetContact: String
}
