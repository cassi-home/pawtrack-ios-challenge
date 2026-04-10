import Foundation

protocol NetworkClient {
    func fetchVisits() async throws -> [Visit]
}

private struct LossyDecodable<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        value = try? container.decode(Value.self)
    }
}

enum NetworkError: LocalizedError {
    case fileNotFound(String)
    case decodingFailed(Error)
    case unknown(Error)

    var errorDescription: String? {
        switch self {
        case let .fileNotFound(resourceName):
            return "Missing bundled resource: \(resourceName)."
        case .decodingFailed:
            return "Unable to decode visit data."
        case .unknown:
            return "Something went wrong while loading visits."
        }
    }
}

/// Reads bundled JSON to simulate visit fetches for the take-home app.
final class MockNetworkClient: NetworkClient {

    func fetchVisits() async throws -> [Visit] {
        try await Task.sleep(for: .milliseconds(500))

        do {
            return try loadVisitsFromBundle()
        } catch let error as NetworkError {
            throw error
        } catch {
            throw NetworkError.unknown(error)
        }
    }

    private func loadVisitsFromBundle() throws -> [Visit] {
        guard let url = Bundle.main.url(forResource: "visits", withExtension: "json") else {
            throw NetworkError.fileNotFound("visits.json")
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            let decodedVisits = try decoder.decode([LossyDecodable<Visit>].self, from: data)
            let validVisits = decodedVisits.compactMap(\ .value)

            var seenVisitIDs = Set<String>()
            var duplicateVisitIDs = Set<String>()
            let visits = validVisits.filter { visit in
                let inserted = seenVisitIDs.insert(visit.id).inserted
                if !inserted {
                    duplicateVisitIDs.insert(visit.id)
                }
                return inserted
            }

            return visits
        } catch let error as DecodingError {
            throw NetworkError.decodingFailed(error)
        } catch {
            throw NetworkError.unknown(error)
        }
    }
}
