import XCTest
import UIKit
@testable import PawTrack

@MainActor
final class VisitPersistenceTests: XCTestCase {

    private let today = TestData.date(2026, 4, 3)

    private func makeTempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PersistTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func smallImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
    }

    // MARK: - Store round-trip

    func testStoreRoundTrip() async throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = VisitStore(fileURL: dir.appendingPathComponent("cache.json"))

        var state = VisitState(visit: TestData.visit(id: "v_1"))
        state.status = .enRoute
        let stamp = TestData.date(2026, 4, 3, 9, 0)
        state.statusTimestamps = [.enRoute: stamp]
        state.capturedPhotoURLs = [dir.appendingPathComponent("v_1_abc.jpg")]

        try await store.save([PersistedVisit(from: state)])
        let loaded = await store.load()

        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.visit.id, "v_1")
        XCTAssertEqual(loaded.first?.status, .enRoute)
        XCTAssertEqual(loaded.first?.statusTimestamps["en_route"], stamp)
        XCTAssertEqual(loaded.first?.photoFilenames, ["v_1_abc.jpg"])
    }

    func testLoadMissingFileReturnsEmpty() async {
        let store = VisitStore(fileURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("missing-\(UUID().uuidString).json"))
        let loaded = await store.load()
        XCTAssertTrue(loaded.isEmpty)
    }

    // MARK: - Photo rebuild

    func testPersistedPhotoWithMissingFileIsDropped() {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        var state = VisitState(visit: TestData.visit(id: "a"))
        state.capturedPhotoURLs = [dir.appendingPathComponent("ghost.jpg")] // never written
        let rebuilt = PersistedVisit(from: state).makeState(resolvingPhotosIn: dir)

        XCTAssertTrue(rebuilt.capturedPhotoURLs.isEmpty)
    }

    // MARK: - Offline-first via the view model

    func testRuntimeStateAndPhotoSurviveReloadOffline() async throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = VisitStore(fileURL: dir.appendingPathComponent("cache.json"))
        let photoStore = PhotoStore(directory: dir.appendingPathComponent("photos", isDirectory: true))
        let visit = TestData.visit(id: "a", status: .upcoming)

        // Session A: load, advance, capture a photo.
        let sessionA = VisitListViewModel(
            networkClient: StubNetworkClient(.success([visit])),
            photoStore: photoStore, visitStore: store, today: today, calendar: TestData.utcCalendar
        )
        await sessionA.load()
        sessionA.transition("a", to: .enRoute, at: TestData.date(2026, 4, 3, 9, 0))
        _ = await sessionA.addPhoto(smallImage(), to: "a") // addPhoto awaits persistence

        // Session B: network is down — must run from cache.
        let sessionB = VisitListViewModel(
            networkClient: StubNetworkClient(.failure(NetworkError.fileNotFound)),
            photoStore: photoStore, visitStore: store, today: today, calendar: TestData.utcCalendar
        )
        await sessionB.load()

        let state = sessionB.state(for: "a")
        XCTAssertEqual(state?.status, .enRoute)
        XCTAssertEqual(state?.statusTimestamps[.enRoute], TestData.date(2026, 4, 3, 9, 0))
        let url = try XCTUnwrap(state?.capturedPhotoURLs.first)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    }

    func testLocalStateWinsOverServerOnRefetch() async throws {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = VisitStore(fileURL: dir.appendingPathComponent("cache.json"))
        let photoStore = PhotoStore(directory: dir.appendingPathComponent("photos", isDirectory: true))
        let serverVisit = TestData.visit(id: "a", status: .upcoming)

        let sessionA = VisitListViewModel(
            networkClient: StubNetworkClient(.success([serverVisit])),
            photoStore: photoStore, visitStore: store, today: today, calendar: TestData.utcCalendar
        )
        await sessionA.load()
        sessionA.transition("a", to: .enRoute, at: TestData.date(2026, 4, 3, 9, 0))
        await sessionA.awaitPendingPersistence()

        // Session B re-fetches the SAME visit at the server's original status.
        let sessionB = VisitListViewModel(
            networkClient: StubNetworkClient(.success([serverVisit])),
            photoStore: photoStore, visitStore: store, today: today, calendar: TestData.utcCalendar
        )
        await sessionB.load()

        // Local (sitter) status wins over the server's .upcoming.
        XCTAssertEqual(sessionB.state(for: "a")?.status, .enRoute)
    }

    /// A failed pull-to-refresh must not tear down a list that's already on screen — even if
    /// the on-disk cache has since vanished. The sitter keeps looking at their visits.
    func testFailedRefreshKeepsLoadedListEvenIfCacheIsGone() async {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let cacheURL = dir.appendingPathComponent("cache.json")
        let store = VisitStore(fileURL: cacheURL)
        let stub = StubNetworkClient(.success([TestData.visit(id: "a", status: .upcoming)]))
        let vm = VisitListViewModel(
            networkClient: stub, photoStore: PhotoStore(directory: dir),
            visitStore: store, today: today, calendar: TestData.utcCalendar
        )

        await vm.load() // → .loaded([a])
        await vm.awaitPendingPersistence()

        // The cache disappears and the next fetch fails.
        try? FileManager.default.removeItem(at: cacheURL)
        stub.response = .failure(NetworkError.fileNotFound)
        await vm.load() // failed refresh

        guard case .loaded(let states) = vm.loadState else {
            return XCTFail("a failed refresh should keep the loaded list, was \(vm.loadState)")
        }
        XCTAssertEqual(states.map(\.id), ["a"])
    }

    /// When the server has unassigned every visit (a successful *empty* response), the cache
    /// is cleared so stale visits can't resurface on the next offline launch.
    func testEmptyServerResponseClearsCache() async {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = VisitStore(fileURL: dir.appendingPathComponent("cache.json"))
        let photoStore = PhotoStore(directory: dir)

        let sessionA = VisitListViewModel(
            networkClient: StubNetworkClient(.success([TestData.visit(id: "a")])),
            photoStore: photoStore, visitStore: store, today: today, calendar: TestData.utcCalendar
        )
        await sessionA.load()
        await sessionA.awaitPendingPersistence()
        let afterA = await store.load()
        XCTAssertEqual(afterA.map(\.visit.id), ["a"]) // cached

        let sessionB = VisitListViewModel(
            networkClient: StubNetworkClient(.success([])),
            photoStore: photoStore, visitStore: store, today: today, calendar: TestData.utcCalendar
        )
        await sessionB.load()
        await sessionB.awaitPendingPersistence()

        guard case .empty = sessionB.loadState else { return XCTFail("expected empty") }
        let afterB = await store.load()
        XCTAssertTrue(afterB.isEmpty, "empty server response should clear the cache")
    }

    func testOfflineWithNoCacheProducesError() async {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let vm = VisitListViewModel(
            networkClient: StubNetworkClient(.failure(NetworkError.fileNotFound)),
            photoStore: PhotoStore(directory: dir),
            visitStore: VisitStore(fileURL: dir.appendingPathComponent("cache.json")),
            today: today, calendar: TestData.utcCalendar
        )
        await vm.load()
        guard case .error = vm.loadState else { return XCTFail("expected error with no cache") }
    }
}
