import Foundation

final class VisitStore {
    private let networkClient: NetworkClient
    private let fileManager: FileManager
    private let persistedVisitsURL: URL

    init(
        networkClient: NetworkClient = MockNetworkClient(),
        fileManager: FileManager = .default
    ) {
        self.networkClient = networkClient
        self.fileManager = fileManager
        self.persistedVisitsURL = Self.makePersistedVisitsURL(fileManager: fileManager)
    }

    func loadVisits() async throws -> [Visit] {
        let bundledVisits = try await networkClient.fetchVisits()
        let persistedVisits = try loadPersistedVisits()

        guard !persistedVisits.isEmpty else {
            return bundledVisits.sorted { $0.scheduledWindow.start < $1.scheduledWindow.start }
        }

        let persistedVisitsByID = Dictionary(uniqueKeysWithValues: persistedVisits.map { ($0.id, $0) })
        let bundledVisitIDs = Set(bundledVisits.map(\.id))

        let mergedVisits = bundledVisits.map { bundledVisit in
            persistedVisitsByID[bundledVisit.id] ?? bundledVisit
        } + persistedVisits.filter { persistedVisit in
            !bundledVisitIDs.contains(persistedVisit.id)
        }

        return mergedVisits.sorted { $0.scheduledWindow.start < $1.scheduledWindow.start }
    }

    func saveVisits(_ visits: [Visit]) throws {
        try ensurePersistenceDirectoryExists()

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        let data = try encoder.encode(visits)
        try data.write(to: persistedVisitsURL, options: .atomic)
    }

    func updateVisit(_ visit: Visit) async throws -> [Visit] {
        let currentVisits = try await loadVisits()
        let updatedVisits = currentVisits.map { existingVisit in
            existingVisit.id == visit.id ? visit : existingVisit
        }

        try saveVisits(updatedVisits)
        return updatedVisits
    }

    private func loadPersistedVisits() throws -> [Visit] {
        guard fileManager.fileExists(atPath: persistedVisitsURL.path) else {
            return []
        }

        let data = try Data(contentsOf: persistedVisitsURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([Visit].self, from: data)
    }

    private func ensurePersistenceDirectoryExists() throws {
        let directoryURL = persistedVisitsURL.deletingLastPathComponent()
        guard !fileManager.fileExists(atPath: directoryURL.path) else {
            return
        }

        try fileManager.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
    }

    private static func makePersistedVisitsURL(fileManager: FileManager) -> URL {
        let appSupportDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupportDirectory
            .appendingPathComponent("PawTrack", isDirectory: true)
            .appendingPathComponent("visits.json")
    }
}
