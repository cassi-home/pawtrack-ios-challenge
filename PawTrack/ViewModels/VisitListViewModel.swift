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
    private let visitStore: VisitStore

    /// The tail of the serialized persistence chain. Every write chains onto this, so
    /// writes apply in call order and any pending write is awaitable (see `enqueuePersist`).
    private var persistenceTask: Task<Void, Never>?

    /// The reference "today" used to filter to the day's visits. Injected (default
    /// `2026-04-03`, per project rules) so the mock data is usable and tests are deterministic.
    private let today: Date
    private let calendar: Calendar

    init(
        networkClient: NetworkClient = MockNetworkClient(),
        photoStore: PhotoStore = PhotoStore(),
        visitStore: VisitStore = VisitStore(),
        today: Date = VisitListViewModel.defaultToday,
        calendar: Calendar = VisitListViewModel.defaultCalendar
    ) {
        self.networkClient = networkClient
        self.photoStore = photoStore
        self.visitStore = visitStore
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

    /// Fetches, normalizes, and filters the day's visits, merging the sitter's persisted
    /// runtime state (offline-first). On a network failure, falls back to the cached
    /// snapshot so the app still works offline; only errors when there is nothing cached.
    func load() async {
        // Only show the full-screen loader on a first/empty/error load. When content is
        // already loaded (pull-to-refresh), keep it on screen so `.refreshable` owns the
        // refresh indicator instead of the list blanking to a spinner.
        if case .loaded = loadState {} else {
            loadState = .loading
        }
        do {
            let fetched = try await networkClient.fetchVisits()
            let merged = await mergedWithPersisted(normalize(fetched))
            loadState = merged.isEmpty ? .empty : .loaded(merged)
            enqueuePersist()
            await persistenceTask?.value
        } catch {
            // A failed pull-to-refresh must not tear down a list that's already on screen:
            // keep the authoritative in-memory state (which may hold a not-yet-persisted
            // transition) rather than round-tripping through a staler — or now-missing —
            // disk snapshot. Only a cold load falls back to the cache, then to an error.
            if case .loaded = loadState { return }
            let cached = await cachedStates()
            loadState = cached.isEmpty ? .error(Self.message(for: error)) : .loaded(cached)
        }
    }

    /// Overlays the sitter's runtime state (status, timestamps, photos) onto a freshly-fetched
    /// set. Local sitter state wins; the visit *definition* comes from the fetch. Visits no
    /// longer returned by the fetch drop out (server unassigned them).
    ///
    /// The overlay prefers the **in-memory** runtime state (authoritative and most recent),
    /// falling back to the on-disk snapshot only for a cold launch where nothing is loaded.
    /// This closes the refresh-vs-persist race: a pull-to-refresh can't clobber an in-flight
    /// transition by re-reading a stale snapshot from disk.
    private func mergedWithPersisted(_ fresh: [VisitState]) async -> [VisitState] {
        // When a list is already loaded (pull-to-refresh), the in-memory states are
        // authoritative and a superset of the snapshot — they were persisted from the same
        // set — so skip the disk read entirely. Only a cold load consults the on-disk cache.
        let saved: [String: VisitState]
        if case .loaded(let states) = loadState {
            saved = Dictionary(states.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        } else {
            saved = Dictionary(
                await visitStore.load().map { ($0.visit.id, $0.makeState(resolvingPhotosIn: photoStore.directory)) },
                uniquingKeysWith: { first, _ in first }
            )
        }
        return fresh.map { state in
            guard let prior = saved[state.id] else { return state }
            var merged = state // keep the fresh visit definition
            merged.status = prior.status
            merged.statusTimestamps = prior.statusTimestamps
            merged.capturedPhotoURLs = prior.capturedPhotoURLs
            return merged
        }
    }

    /// Rebuilds runtime states purely from the cached snapshot (offline path).
    private func cachedStates() async -> [VisitState] {
        await visitStore.load().map { $0.makeState(resolvingPhotosIn: photoStore.directory) }
    }

    /// Persists the current snapshot; best-effort, never fatal. An `.empty` result writes an
    /// empty snapshot so a server that has unassigned every visit clears the cache instead of
    /// letting stale visits resurface on the next offline launch. Non-authoritative states
    /// (`idle`/`loading`/`error`) leave whatever is on disk untouched.
    private func persist() async {
        let snapshot: [PersistedVisit]
        switch loadState {
        case .loaded(let states): snapshot = states.map { PersistedVisit(from: $0) }
        case .empty: snapshot = []
        default: return
        }
        try? await visitStore.save(snapshot)
    }

    /// Enqueues a serialized persistence write. Each write chains onto the previous one so
    /// they apply in call order (no racing `Task`s) and the latest is awaitable. Every
    /// mutation (`load`, `transition`, `addPhoto`) routes through here.
    private func enqueuePersist() {
        let previous = persistenceTask
        persistenceTask = Task { [weak self] in
            await previous?.value
            await self?.persist()
        }
    }

    /// Awaits any in-flight persistence write (used by tests, and by `load` to flush).
    func awaitPendingPersistence() async {
        await persistenceTask?.value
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
        enqueuePersist()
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
        enqueuePersist()
        await persistenceTask?.value // callers rely on the photo being persisted on return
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

    /// The calendar used to filter visits to "today". Uses the **device's local timezone**
    /// (`autoupdatingCurrent`) so day-filtering agrees with the local-time display in
    /// `ScheduledWindow.formatted` — a visit can't be filtered into one day but shown on another.
    /// `nonisolated` so it can be used as a default argument outside the main actor.
    nonisolated static let defaultCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    /// 2026-04-03 (the reference day the mock data is built around), resolved through
    /// `defaultCalendar` so "today" means Apr 3 in the sitter's local calendar.
    nonisolated static let defaultToday: Date = {
        var components = DateComponents()
        components.year = 2026
        components.month = 4
        components.day = 3
        return defaultCalendar.date(from: components) ?? Date(timeIntervalSince1970: 0)
    }()
}
