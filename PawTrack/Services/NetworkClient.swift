import Foundation

// MARK: - Protocol

protocol NetworkClient {
    func fetchVisits() async throws -> [Visit]
}

// MARK: - Errors

enum NetworkError: Error {
    case fileNotFound
    case decodingFailed(Error)
    case unknown(Error)
}

// MARK: - Mock Implementation

/// Reads visit data from bundled JSON files to simulate network responses.
/// Replace this with a real API client in production.
class MockNetworkClient: NetworkClient {

    func fetchVisits() async throws -> [Visit] {
        // Simulate network latency
        try await Task.sleep(nanoseconds: 500_000_000)

        guard let url = Bundle.main.url(forResource: "visits", withExtension: "json") else {
            throw NetworkError.fileNotFound
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            guard let rawArray = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                throw NetworkError.decodingFailed(
                    DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Expected a JSON array"))
                )
            }

            return rawArray.compactMap { element in
                guard let elementData = try? JSONSerialization.data(withJSONObject: element) else { return nil }
                return try? decoder.decode(Visit.self, from: elementData)
            }
        } catch let error as NetworkError {
            throw error
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }
}
