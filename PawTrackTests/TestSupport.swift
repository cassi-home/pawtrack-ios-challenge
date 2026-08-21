import Foundation
@testable import PawTrack

/// A configurable `NetworkClient` stub so tests can drive success / empty / failure
/// paths without touching the bundled JSON.
final class StubNetworkClient: NetworkClient {
    enum Response {
        case success([Visit])
        case failure(Error)
    }

    var response: Response

    init(_ response: Response) {
        self.response = response
    }

    func fetchVisits() async throws -> [Visit] {
        switch response {
        case .success(let visits): return visits
        case .failure(let error): throw error
        }
    }
}

/// A `NetworkClient` stub that invokes `onFetch` (on the main actor) at the moment
/// `fetchVisits` runs, letting a test inspect view-model state mid-load.
final class ProbingNetworkClient: NetworkClient {
    private let visits: [Visit]
    var onFetch: (@MainActor () -> Void)?

    init(_ visits: [Visit]) { self.visits = visits }

    func fetchVisits() async throws -> [Visit] {
        await onFetch?()
        return visits
    }
}

/// Deterministic builders for test fixtures. All dates are UTC to match the view model's
/// default day-comparison calendar.
enum TestData {
    static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        utcCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// A window on 2026-04-`day` from `startHour` to `endHour` (UTC).
    static func window(day: Int = 3, startHour: Int, endHour: Int) -> ScheduledWindow {
        ScheduledWindow(start: date(2026, 4, day, startHour), end: date(2026, 4, day, endHour))
    }

    static func visit(
        id: String,
        status: VisitStatus = .upcoming,
        petName: String? = "Pet",
        window: ScheduledWindow? = nil,
        photos: [String] = []
    ) -> Visit {
        Visit(
            id: id,
            petName: petName,
            petType: "dog",
            ownerName: "Owner",
            address: "123 Street",
            scheduledWindow: window,
            status: status,
            notes: "",
            photos: photos,
            specialInstructions: nil
        )
    }
}
