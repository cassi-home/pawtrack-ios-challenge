import Foundation

enum VisitStatus: String, Codable {
    case upcoming
    case enRoute = "en_route"
    case inProgress = "in_progress"
    case completed
    case cancelled
}

struct ScheduledWindow: Codable {
    let start: Date
    let end: Date

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        start = try container.decode(Date.self, forKey: .start)
        end = try container.decode(Date.self, forKey: .end)
        guard end > start else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath,
                debugDescription: "ScheduledWindow end must be after start"
            ))
        }
    }
}

struct Visit: Codable, Identifiable {
    let id: String
    let petName: String
    let petType: PetType
    let ownerName: String
    let address: String
    let scheduledWindow: ScheduledWindow
    var status: VisitStatus
    let notes: String
    var photos: [String]
    let specialInstructions: String?      // null in majority of entries
}
