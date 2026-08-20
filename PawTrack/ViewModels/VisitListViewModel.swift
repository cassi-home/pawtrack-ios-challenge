import Foundation
import Observation
import UIKit

// MARK: - Load State

/// The mutually-exclusive states the visit list can be in. Modeling this as an enum
/// (rather than separate `isLoading` / `error` / `visits` flags) makes invalid
/// combinations unrepresentable and drives a clean switch in the view.
enum LoadState {
    case idle
    case loading
    case loaded([VisitState])
    case empty
    case error(String)
}

// MARK: - View Model

/// Owns the visit list and its load lifecycle. `@Observable` lets SwiftUI track reads
/// automatically, and `@MainActor` guarantees all state mutation happens on the main
/// thread — fixing the previous off-main-actor delegate callbacks.
@Observable
@MainActor
final class VisitListViewModel {

    private(set) var loadState: LoadState = .idle

    private let networkClient: NetworkClient
    private let photoStore: PhotoStore

    /// The reference "today" used to filter to the day's visits. Injected (default
    /// `2026-04-03`, per project rules) so the mock data is usable and tests are deterministic.
    private let today: Date
    private let calendar: Calendar

    init(
        networkClient: NetworkClient = MockNetworkClient(),
        photoStore: PhotoStore = PhotoStore(),
        today: Date = VisitListViewModel.defaultToday,
        calendar: Calendar = VisitListViewModel.defaultCalendar
    ) {
        self.networkClient = networkClient
        self.photoStore = photoStore
        self.today = today
        self.calendar = calendar
    }

    // MARK: - Loading

    /// Loads only if the list hasn't loaded yet, so returning from detail doesn't refetch.
    /// Pull-to-refresh calls `load()` directly to force a reload.
    func loadIfNeeded() async {
        if case .idle = loadState {
            await load()
        }
    }

    /// Fetches, normalizes, and filters the day's visits. Used for both first load and
    /// pull-to-refresh. On success sets `.loaded` (or `.empty`); on failure sets `.error`.
    func load() async {
        loadState = .loading
        do {
            let fetched = try await networkClient.fetchVisits()
            let states = normalize(fetched)
            loadState = states.isEmpty ? .empty : .loaded(states)
        } catch {
            loadState = .error(Self.message(for: error))
        }
    }

    // MARK: - Detail Access & Transitions

    /// Looks up the live `VisitState` for a visit id. The detail screen reads through
    /// this so it always reflects the single source of truth held here.
    func state(for id: String) -> VisitState? {
        guard case .loaded(let states) = loadState else { return nil }
        return states.first { $0.id == id }
    }

    /// Advances a visit to `target`, but only if it's a legal sequential step
    /// (`VisitStatus.canTransition`). Records the moment the new status was reached.
    /// Illegal transitions (skips, or advancing a terminal visit) are ignored.
    func transition(_ id: String, to target: VisitStatus, at date: Date = Date()) {
        guard case .loaded(var states) = loadState,
              let index = states.firstIndex(where: { $0.id == id }),
              states[index].status.canTransition(to: target) else { return }
        states[index].status = target
        states[index].statusTimestamps[target] = date
        loadState = .loaded(states)
    }

    /// Saves a captured photo to disk via `PhotoStore` and associates its file URL with
    /// the visit. Only the lightweight URL is kept in the model — never the `UIImage`.
    /// Returns `true` on success. The `await` hops off the main actor for disk I/O inside
    /// `PhotoStore`, then resumes here to mutate state.
    @discardableResult
    func addPhoto(_ image: UIImage, to id: String) async -> Bool {
        guard let url = try? await photoStore.save(image, for: id) else { return false }
        guard case .loaded(var states) = loadState,
              let index = states.firstIndex(where: { $0.id == id }) else { return false }
        states[index].capturedPhotoURLs.append(url)
        loadState = .loaded(states)
        return true
    }

    // MARK: - Normalization

    /// Dedups by id, filters to today's visits, and wraps each in a `VisitState`.
    private func normalize(_ visits: [Visit]) -> [VisitState] {
        deduped(visits)
            .filter { isScheduledToday($0) }
            .map(VisitState.init)
    }

    /// Removes duplicate ids, keeping the first occurrence (`v_003` appears twice).
    private func deduped(_ visits: [Visit]) -> [Visit] {
        var seen = Set<String>()
        return visits.filter { seen.insert($0.id).inserted }
    }

    /// A visit belongs to today if its window starts today. Visits whose window is
    /// missing (`v_007`) or invalid (`v_006`) can't be date-filtered, so they are kept
    /// — a sitter is still assigned that work; better shown than silently dropped.
    private func isScheduledToday(_ visit: Visit) -> Bool {
        guard let window = visit.scheduledWindow, window.isValid else { return true }
        return calendar.isDate(window.start, inSameDayAs: today)
    }

    // MARK: - Helpers

    private static func message(for error: Error) -> String {
        switch error {
        case NetworkError.fileNotFound:
            return "Couldn't find visit data."
        case NetworkError.decodingFailed:
            return "Visit data was in an unexpected format."
        default:
            return "Something went wrong. Please try again."
        }
    }

    /// 2026-04-03 in UTC — the reference day the mock data is built around.
    /// `nonisolated` so it can be used as a default argument outside the main actor.
    nonisolated static let defaultCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }()

    nonisolated static let defaultToday: Date = {
        var components = DateComponents()
        components.year = 2026
        components.month = 4
        components.day = 3
        return defaultCalendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }()
}
