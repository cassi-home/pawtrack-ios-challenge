import Foundation

// MARK: - Protocol

protocol PollingScheduler {
    func tick() async throws
}

// MARK: - Production Implementation

struct IntervalScheduler: PollingScheduler {
    let duration: Duration

    func tick() async throws {
        try await Task.sleep(for: duration)
    }
}
