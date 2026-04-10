import Foundation

enum VisitStatus: String, Codable, CaseIterable, Identifiable {
    case upcoming
    case enRoute = "en_route"
    case inProgress = "in_progress"
    case completed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .upcoming:
            return "Upcoming"
        case .enRoute:
            return "En Route"
        case .inProgress:
            return "In Progress"
        case .completed:
            return "Completed"
        }
    }
}

struct ScheduledWindow: Codable, Equatable {
    let start: Date
    let end: Date
}

extension ScheduledWindow {
    var timeRangeText: String {
        Self.timeFormatter.string(from: start) + " – " + Self.timeFormatter.string(from: end)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()
}

struct Visit: Codable, Identifiable, Equatable {
    let id: String
    let petName: String?
    let petType: String
    let ownerName: String
    let address: String
    let scheduledWindow: ScheduledWindow
    let status: VisitStatus
    let notes: String
    let photos: [String]
    let specialInstructions: String?
}

extension Visit {
    var displayPetName: String {
        let trimmedName = petName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmedName.isEmpty ? "Unknown Pet" : trimmedName
    }
    var displayAddress: String {
        let trimmedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedAddress.isEmpty ? "Address unavailable" : trimmedAddress
    }
}
