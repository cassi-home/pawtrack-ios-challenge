import Foundation

// MARK: - View Model

@MainActor
@Observable
class VisitListViewModel {

    // MARK: - Properties

    var visits: [Visit] = []
    var isLoading: Bool = false
    var error: (any Error)?

    private let repository: any VisitRepository
    private let scheduler: any PollingScheduler
    private var pollingTask: Task<Void, Never>?

    // MARK: - Init

    init(
        repository: any VisitRepository = FileVisitRepository(),
        scheduler: any PollingScheduler = IntervalScheduler(duration: .seconds(30))
    ) {
        self.repository = repository
        self.scheduler = scheduler
    }

    // MARK: - Public Methods

    func fetchVisits() async {
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            visits = try await repository.fetchVisits()
        } catch is CancellationError {
            // Cancellation is expected during stopPolling — not a user-facing error.
        } catch {
            self.error = error
        }
    }

    func updateVisitStatus(_ status: VisitStatus, forVisitWithId id: String) async {
        do {
            try await repository.updateStatus(status, forVisitWithId: id)
            if let index = visits.firstIndex(where: { $0.id == id }) {
                visits[index].status = status
            }
        } catch {
            self.error = error
        }
    }

    func addPhoto(_ photoPath: String, toVisitWithId id: String) async {
        do {
            try await repository.addPhoto(photoPath, toVisitWithId: id)
            if let index = visits.firstIndex(where: { $0.id == id }) {
                visits[index].photos.append(photoPath)
            }
        } catch {
            self.error = error
        }
    }

    func startPolling() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            guard let self else { return }
            await fetchVisits()
            while !Task.isCancelled {
                do {
                    try await scheduler.tick()
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                await fetchVisits()
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }
}
