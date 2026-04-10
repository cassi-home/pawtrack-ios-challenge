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

extension VisitStatus {
    static let orderedTransitionSteps: [VisitStatus] = [
        .upcoming,
        .enRoute,
        .inProgress,
        .completed
    ]

    var nextStatus: VisitStatus? {
        guard let currentIndex = Self.orderedTransitionSteps.firstIndex(of: self),
              currentIndex < Self.orderedTransitionSteps.count - 1 else {
            return nil
        }

        return Self.orderedTransitionSteps[currentIndex + 1]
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

struct VisitStatusTimestamps: Codable, Equatable {
    var enRouteAt: Date?
    var inProgressAt: Date?
    var completedAt: Date?

    static let empty = VisitStatusTimestamps(
        enRouteAt: nil,
        inProgressAt: nil,
        completedAt: nil
    )
}

struct VisitPhoto: Codable, Equatable, Identifiable {
    let id: String
    let localFilename: String
    let createdAt: Date?

    init(
        id: String = UUID().uuidString,
        localFilename: String,
        createdAt: Date? = Date()
    ) {
        self.id = id
        self.localFilename = localFilename
        self.createdAt = createdAt
    }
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
    let photos: [VisitPhoto]
    let specialInstructions: String?
    let statusTimestamps: VisitStatusTimestamps

    private enum CodingKeys: String, CodingKey {
        case id
        case petName
        case petType
        case ownerName
        case address
        case scheduledWindow
        case status
        case notes
        case photos
        case specialInstructions
        case statusTimestamps
    }

    init(
        id: String,
        petName: String?,
        petType: String,
        ownerName: String,
        address: String,
        scheduledWindow: ScheduledWindow,
        status: VisitStatus,
        notes: String,
        photos: [VisitPhoto],
        specialInstructions: String?,
        statusTimestamps: VisitStatusTimestamps = .empty
    ) {
        self.id = id
        self.petName = petName
        self.petType = petType
        self.ownerName = ownerName
        self.address = address
        self.scheduledWindow = scheduledWindow
        self.status = status
        self.notes = notes
        self.photos = photos
        self.specialInstructions = specialInstructions
        self.statusTimestamps = statusTimestamps
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(String.self, forKey: .id)
        petName = try container.decodeIfPresent(String.self, forKey: .petName)
        petType = try container.decode(String.self, forKey: .petType)
        ownerName = try container.decode(String.self, forKey: .ownerName)
        address = try container.decode(String.self, forKey: .address)
        scheduledWindow = try container.decode(ScheduledWindow.self, forKey: .scheduledWindow)
        status = try container.decode(VisitStatus.self, forKey: .status)
        notes = try container.decode(String.self, forKey: .notes)
        if let decodedPhotos = try? container.decode([VisitPhoto].self, forKey: .photos) {
            photos = decodedPhotos
        } else {
            let legacyPhotoFilenames = try container.decode([String].self, forKey: .photos)
            photos = legacyPhotoFilenames.map { filename in
                VisitPhoto(localFilename: filename, createdAt: nil)
            }
        }
        specialInstructions = try container.decodeIfPresent(String.self, forKey: .specialInstructions)
        statusTimestamps = try container.decodeIfPresent(VisitStatusTimestamps.self, forKey: .statusTimestamps) ?? .empty
    }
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

    func timestamp(for status: VisitStatus) -> Date? {
        switch status {
        case .upcoming:
            return nil
        case .enRoute:
            return statusTimestamps.enRouteAt
        case .inProgress:
            return statusTimestamps.inProgressAt
        case .completed:
            return statusTimestamps.completedAt
        }
    }

    func advancingToNextStatus(at date: Date = Date()) -> Visit? {
        guard let nextStatus = status.nextStatus else {
            return nil
        }

        var updatedTimestamps = statusTimestamps
        switch nextStatus {
        case .upcoming:
            break
        case .enRoute:
            updatedTimestamps.enRouteAt = date
        case .inProgress:
            updatedTimestamps.inProgressAt = date
        case .completed:
            updatedTimestamps.completedAt = date
        }

        return Visit(
            id: id,
            petName: petName,
            petType: petType,
            ownerName: ownerName,
            address: address,
            scheduledWindow: scheduledWindow,
            status: nextStatus,
            notes: notes,
            photos: photos,
            specialInstructions: specialInstructions,
            statusTimestamps: updatedTimestamps
        )
    }

    func appendingPhoto(_ photo: VisitPhoto) -> Visit {
        Visit(
            id: id,
            petName: petName,
            petType: petType,
            ownerName: ownerName,
            address: address,
            scheduledWindow: scheduledWindow,
            status: status,
            notes: notes,
            photos: photos + [photo],
            specialInstructions: specialInstructions,
            statusTimestamps: statusTimestamps
        )
    }
}
