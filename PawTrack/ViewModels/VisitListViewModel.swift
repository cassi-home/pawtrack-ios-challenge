import Foundation

@MainActor
final class VisitListViewModel: ObservableObject {

    @Published private(set) var visits: [Visit] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var lastUpdatedAt: Date?

    private let networkClient: NetworkClient

    init(networkClient: NetworkClient = MockNetworkClient()) {
        self.networkClient = networkClient
    }

    func fetchVisits() async {
        guard !isLoading else { return }

        isLoading = true
        errorMessage = nil

        do {
            visits = try await networkClient.fetchVisits()
            lastUpdatedAt = Date()
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    func retry() async {
        await fetchVisits()
    }

    func visits(withStatus status: VisitStatus) -> [Visit] {
        visits.filter { $0.status == status }
    }
}
