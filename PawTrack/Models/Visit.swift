import Foundation

// MARK: - Visit Status

/// The lifecycle of a visit. Raw values match the strings in `visits.json`.
///
/// A dedicated `unknown` case makes decoding resilient: an unrecognized status
/// string maps to `.unknown` instead of throwing and failing the whole decode.
enum VisitStatus: String, Codable, CaseIterable {
    case upcoming
    case enRoute = "en_route"
    case inProgress = "in_progress"
    case completed
    case cancelled
    case unknown

    /// Decodes an unrecognized raw value to `.unknown` rather than throwing.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = VisitStatus(rawValue: raw) ?? .unknown
    }

    // MARK: Transition Rules

    /// The ordered, actionable lifecycle a sitter walks a visit through.
    /// `cancelled`, `completed`, and `unknown` are intentionally excluded — they are terminal.
    static let activeSequence: [VisitStatus] = [.upcoming, .enRoute, .inProgress, .completed]

    /// The single next status a sitter may advance to, or `nil` if this status is terminal.
    var next: VisitStatus? {
        guard let index = VisitStatus.activeSequence.firstIndex(of: self),
              index + 1 < VisitStatus.activeSequence.count else {
            return nil
        }
        return VisitStatus.activeSequence[index + 1]
    }

    /// A visit at a terminal status has no further transitions.
    var isTerminal: Bool { next == nil }

    /// Transitions are strictly sequential — the only legal move is to `next`.
    func canTransition(to target: VisitStatus) -> Bool {
        next == target
    }

    /// Human-readable label for badges and detail UI.
    var displayName: String {
        switch self {
        case .upcoming: return "Upcoming"
        case .enRoute: return "En Route"
        case .inProgress: return "In Progress"
        case .completed: return "Completed"
        case .cancelled: return "Cancelled"
        case .unknown: return "Unknown"
        }
    }
}

// MARK: - Scheduled Window

struct ScheduledWindow: Codable, Equatable {
    let start: Date
    let end: Date

    /// A window is only meaningful when it starts before it ends.
    /// `v_006` in the mock data is inverted (17:00 → 15:30) and fails this check.
    var isValid: Bool { start < end }

    /// A formatted `9:00 AM – 10:00 AM` string, or `nil` when the window is invalid.
    var formatted: String? {
        guard isValid else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }
}

// MARK: - Visit (DTO)

/// A pure `Codable` data-transfer object mirroring one entry in `visits.json`.
///
/// `petName`, `scheduledWindow`, and `specialInstructions` are optional because the
/// mock data contains `null` for each — declaring them non-optional made the whole
/// `[Visit]` decode throw. Runtime/mutable state lives in `VisitState`, not here.
struct Visit: Codable, Identifiable, Equatable {
    let id: String
    let petName: String?
    let petType: String
    let ownerName: String
    let address: String
    let scheduledWindow: ScheduledWindow?
    let status: VisitStatus
    let notes: String
    let photos: [String]
    let specialInstructions: String?

    // MARK: Display Fallbacks

    /// Pet name for display, falling back when the source is `null`.
    var displayPetName: String {
        guard let petName, !petName.isEmpty else { return "Unnamed pet" }
        return petName
    }

    /// Address for display, falling back when the source is empty (`v_005`).
    var displayAddress: String {
        address.isEmpty ? "No address on file" : address
    }

    /// Formatted time window, or a fallback when it is missing (`v_007`) or invalid (`v_006`).
    var displayTimeWindow: String {
        scheduledWindow?.formatted ?? "Time unavailable"
    }
}
