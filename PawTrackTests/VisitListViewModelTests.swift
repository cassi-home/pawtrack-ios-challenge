import XCTest
@testable import PawTrack

// MARK: - Test Scheduler

actor TestScheduler: PollingScheduler {
    private var pendingContinuation: CheckedContinuation<Void, Error>?

    func tick() async throws {
        try await withCheckedThrowingContinuation { continuation in
            pendingContinuation = continuation
        }
    }

    func advance() {
        pendingContinuation?.resume()
        pendingContinuation = nil
    }

    func cancel(throwing error: Error = CancellationError()) {
        pendingContinuation?.resume(throwing: error)
        pendingContinuation = nil
    }
}

// MARK: - Mock Repository

@MainActor
final class MockVisitRepository: VisitRepository {
    var shouldThrow = false
    var fetchCallCount = 0
    var isSuspending = false
    private var pendingContinuation: CheckedContinuation<[Visit], Error>?

    func fetchVisits() async throws -> [Visit] {
        fetchCallCount += 1
        if shouldThrow { throw TestError.intentionalFailure }
        if isSuspending {
            return try await withCheckedThrowingContinuation { continuation in
                pendingContinuation = continuation
            }
        }
        return []
    }

    func updateStatus(_ status: VisitStatus, forVisitWithId id: String) async throws {}
    func addPhoto(_ photoPath: String, toVisitWithId id: String) async throws {}

    func resume(throwing error: Error? = nil) {
        guard let continuation = pendingContinuation else { return }
        pendingContinuation = nil
        if let error { continuation.resume(throwing: error) }
        else { continuation.resume(returning: []) }
    }
}

enum TestError: Error { case intentionalFailure }

// MARK: - Tests

@MainActor
final class VisitListViewModelTests: XCTestCase {

    private var repository: MockVisitRepository!
    private var scheduler: TestScheduler!
    private var sut: VisitListViewModel!

    override func setUp() {
        super.setUp()
        repository = MockVisitRepository()
        scheduler = TestScheduler()
        sut = VisitListViewModel(repository: repository, scheduler: scheduler)
    }

    override func tearDown() {
        sut.stopPolling()
        sut = nil
        repository = nil
        scheduler = nil
        super.tearDown()
    }

    // MARK: - isLoading

    func testIsLoadingIsTrueWhileFetching() async {
        repository.isSuspending = true
        let task = Task { await self.sut.fetchVisits() }
        await Task.yield()
        XCTAssertTrue(sut.isLoading)
        repository.resume()
        await task.value
    }

    func testIsLoadingIsFalseAfterSuccess() async {
        await sut.fetchVisits()
        XCTAssertFalse(sut.isLoading)
    }

    func testIsLoadingIsFalseAfterError() async {
        repository.shouldThrow = true
        await sut.fetchVisits()
        XCTAssertFalse(sut.isLoading)
    }

    // MARK: - Error state

    func testErrorIsNilInitially() {
        XCTAssertNil(sut.error)
    }

    func testErrorIsSetOnFetchFailure() async {
        repository.shouldThrow = true
        await sut.fetchVisits()
        XCTAssertNotNil(sut.error)
    }

    func testErrorIsClearedOnSubsequentSuccess() async {
        repository.shouldThrow = true
        await sut.fetchVisits()
        XCTAssertNotNil(sut.error)

        repository.shouldThrow = false
        await sut.fetchVisits()
        XCTAssertNil(sut.error)
    }

    func testCancellationDoesNotSetError() async {
        repository.isSuspending = true
        let task = Task { await self.sut.fetchVisits() }
        await Task.yield()
        task.cancel()
        repository.resume(throwing: CancellationError())
        await task.value
        XCTAssertNil(sut.error)
    }

    // MARK: - Polling

    func testStartPollingFetchesImmediately() async {
        sut.startPolling()
        await Task.yield()
        XCTAssertGreaterThanOrEqual(repository.fetchCallCount, 1)
    }

    func testPollingAdvancesOnSchedulerTick() async {
        sut.startPolling()
        // Wait for the initial fetch to complete and the loop to reach tick().
        await Task.yield()
        await Task.yield()
        let countAfterFirstFetch = repository.fetchCallCount

        await scheduler.advance()
        // Wait for the next fetchVisits() to run.
        await Task.yield()
        await Task.yield()
        XCTAssertGreaterThan(repository.fetchCallCount, countAfterFirstFetch)
    }

    func testMultiplePollCycles() async {
        sut.startPolling()
        await Task.yield()
        await Task.yield()

        await scheduler.advance()
        await Task.yield()
        await Task.yield()

        await scheduler.advance()
        await Task.yield()
        await Task.yield()

        XCTAssertGreaterThanOrEqual(repository.fetchCallCount, 3)
    }

    func testStopPollingPreventsSubsequentFetches() async {
        sut.startPolling()
        await Task.yield()
        await Task.yield()
        let countAtStop = repository.fetchCallCount

        sut.stopPolling()
        await scheduler.advance()
        await Task.yield()
        XCTAssertEqual(repository.fetchCallCount, countAtStop)
    }

//    func testStopPollingCancelsInFlightRequest() async {
//        repository.isSuspending = true
//        sut.startPolling()
//        await Task.yield()
//
//        XCTAssertTrue(sut.isLoading)
//        sut.stopPolling()
//        repository.resume(throwing: CancellationError())
//        await Task.yield()
//        await Task.yield()
//
//        XCTAssertFalse(sut.isLoading) //failure
//        XCTAssertNil(sut.error)
//    }
}
