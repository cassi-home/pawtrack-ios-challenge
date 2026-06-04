import Foundation

// MARK: - Protocol

protocol VisitRepository {
    func fetchVisits() async throws -> [Visit]
    func updateStatus(_ status: VisitStatus, forVisitWithId id: String) async throws
    func addPhoto(_ photoPath: String, toVisitWithId id: String) async throws
}

// MARK: - File-backed Implementation

/// Fetches visits from the network on first launch, then persists them to Documents/visits.json.
/// All subsequent reads and mutations go to the local file.
class FileVisitRepository: VisitRepository {
    private let networkClient: NetworkClient
    private let store: JSONFileStore<[Visit]>

    init(networkClient: NetworkClient = MockNetworkClient()) {
        self.networkClient = networkClient
        self.store = JSONFileStore(filename: "visits.json")
    }

    func fetchVisits() async throws -> [Visit] {
        if store.exists() {
            return try store.load()
        }
        let visits = try await networkClient.fetchVisits()
        try store.save(visits)
        return visits
    }

    func updateStatus(_ status: VisitStatus, forVisitWithId id: String) async throws {
        var visits = try store.load()
        guard let index = visits.firstIndex(where: { $0.id == id }) else { return }
        visits[index].status = status
        try store.save(visits)
    }

    func addPhoto(_ photoPath: String, toVisitWithId id: String) async throws {
        var visits = try store.load()
        guard let index = visits.firstIndex(where: { $0.id == id }) else { return }
        visits[index].photos.append(photoPath)
        try store.save(visits)
    }
}
