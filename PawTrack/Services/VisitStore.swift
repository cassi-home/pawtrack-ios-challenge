import Foundation

/// The on-disk serialization format for one visit's cached definition + runtime state.
///
/// A dedicated `Codable` DTO (rather than making `VisitState` itself `Codable`) keeps the
/// live model clean and lets the persisted format evolve independently — the same
/// DTO-vs-runtime boundary used throughout the app.
struct PersistedVisit: Codable {
    let visit: Visit
    let status: VisitStatus
    /// Keyed by `VisitStatus.rawValue` so it serializes as a JSON object, not an array.
    let statusTimestamps: [String: Date]
    /// Photo file *names* (not absolute URLs), so associations survive app-container path
    /// changes; rebuilt against the live photo directory at load.
    let photoFilenames: [String]

    init(from state: VisitState) {
        self.visit = state.visit
        self.status = state.status
        self.statusTimestamps = Dictionary(
            uniqueKeysWithValues: state.statusTimestamps.map { ($0.key.rawValue, $0.value) }
        )
        self.photoFilenames = state.capturedPhotoURLs.map(\.lastPathComponent)
    }

    /// Rebuilds a runtime `VisitState`, resolving photo filenames against `directory` and
    /// dropping any whose file no longer exists (closing the orphaned-photo seam).
    func makeState(resolvingPhotosIn directory: URL) -> VisitState {
        var state = VisitState(visit: visit)
        state.status = status
        state.statusTimestamps = Dictionary(
            uniqueKeysWithValues: statusTimestamps.compactMap { key, value in
                VisitStatus(rawValue: key).map { ($0, value) }
            }
        )
        let fileManager = FileManager.default
        state.capturedPhotoURLs = photoFilenames
            .map { directory.appendingPathComponent($0) }
            .filter { fileManager.fileExists(atPath: $0.path) }
        return state
    }
}

/// Persists the normalized visit snapshot as JSON in Documents so the app works after
/// relaunch without network. Modeled on `PhotoStore`: an injectable file location, all
/// I/O off the main actor, and best-effort semantics (a missing/corrupt file is not fatal).
struct VisitStore: Sendable {

    let fileURL: URL

    init(fileURL: URL = VisitStore.defaultURL) {
        self.fileURL = fileURL
    }

    static var defaultURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("visit_cache.json")
    }

    func save(_ snapshot: [PersistedVisit]) async throws {
        let fileURL = self.fileURL
        try await Task.detached(priority: .utility) {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try data.write(to: fileURL, options: .atomic)
        }.value
    }

    /// Loads the cached snapshot, returning `[]` when the file is absent or unreadable.
    func load() async -> [PersistedVisit] {
        let fileURL = self.fileURL
        return await Task.detached(priority: .utility) {
            guard let data = try? Data(contentsOf: fileURL) else { return [] }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return (try? decoder.decode([PersistedVisit].self, from: data)) ?? []
        }.value
    }
}
