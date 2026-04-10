import Foundation

@MainActor
final class VisitListViewModel: ObservableObject {

    @Published private(set) var visits: [Visit] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var lastUpdatedAt: Date?
    @Published var searchText = ""

    @Published var selectedStatusFilter: VisitStatus?

    private let networkClient: NetworkClient

    init(networkClient: NetworkClient = MockNetworkClient()) {
        self.networkClient = networkClient
        self.selectedStatusFilter = nil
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

    var displayedVisits: [Visit] {
        let statusFilteredVisits: [Visit]
        if let selectedStatusFilter {
            statusFilteredVisits = visits.filter { $0.status == selectedStatusFilter }
        } else {
            statusFilteredVisits = visits
        }

        let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        let filteredVisits: [Visit]
        if trimmedQuery.isEmpty {
            filteredVisits = statusFilteredVisits
        } else {
            filteredVisits = statusFilteredVisits.filter { visit in
                visit.displayPetName.localizedCaseInsensitiveContains(trimmedQuery) ||
                visit.displayAddress.localizedCaseInsensitiveContains(trimmedQuery)
            }
        }

        return filteredVisits.sorted { $0.scheduledWindow.start < $1.scheduledWindow.start }
    }

    var availableStatusFilters: [VisitStatus?] {
        [nil] + VisitStatus.allCases
    }

    func setSelectedStatusFilter(_ status: VisitStatus?) {
        selectedStatusFilter = status
    }

    func visits(withStatus status: VisitStatus) -> [Visit] {
        visits.filter { $0.status == status }
    }
}
