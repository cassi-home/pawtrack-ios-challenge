import XCTest
import UIKit
@testable import PawTrack

@MainActor
final class VisitListViewModelTests: XCTestCase {

    private let today = TestData.date(2026, 4, 3)

    private func makeViewModel(
        _ response: StubNetworkClient.Response,
        photoStore: PhotoStore = PhotoStore(),
        today: Date? = nil
    ) -> VisitListViewModel {
        // Each VM gets an isolated temp cache file so the offline snapshot can't leak
        // between tests or touch the real Documents directory.
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("VMTest-\(UUID().uuidString).json")
        return VisitListViewModel(
            networkClient: StubNetworkClient(response),
            photoStore: photoStore,
            visitStore: VisitStore(fileURL: cacheURL),
            today: today ?? self.today,
            calendar: TestData.utcCalendar
        )
    }

    private func loadedStates(_ vm: VisitListViewModel) -> [VisitState]? {
        if case .loaded(let states) = vm.loadState { return states }
        return nil
    }

    // MARK: - Load States

    func testInitialStateIsIdle() {
        let vm = makeViewModel(.success([]))
        guard case .idle = vm.loadState else { return XCTFail("expected idle") }
    }

    func testLoadSuccessProducesLoaded() async {
        let vm = makeViewModel(.success([TestData.visit(id: "a")]))
        await vm.load()
        XCTAssertEqual(loadedStates(vm)?.map(\.id), ["a"])
    }

    func testLoadEmptyProducesEmpty() async {
        let vm = makeViewModel(.success([]))
        await vm.load()
        guard case .empty = vm.loadState else { return XCTFail("expected empty") }
    }

    func testLoadFailureProducesError() async {
        let vm = makeViewModel(.failure(NetworkError.fileNotFound))
        await vm.load()
        guard case .error = vm.loadState else { return XCTFail("expected error") }
    }

    /// A refresh (calling `load()` while already `.loaded`) must not transiently flip to
    /// `.loading` — that would unmount the list and defeat `.refreshable`'s own spinner.
    func testRefreshDoesNotBlankAlreadyLoadedList() async {
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("VMTest-\(UUID().uuidString).json")
        let probing = ProbingNetworkClient([TestData.visit(id: "a")])
        let vm = VisitListViewModel(
            networkClient: probing,
            visitStore: VisitStore(fileURL: cacheURL),
            today: today,
            calendar: TestData.utcCalendar
        )

        await vm.load() // first load → .loaded

        var stateDuringRefetch: LoadState?
        probing.onFetch = { stateDuringRefetch = vm.loadState }
        await vm.load() // refresh

        guard case .loaded = stateDuringRefetch else {
            return XCTFail("list should stay loaded during refresh, was \(String(describing: stateDuringRefetch))")
        }
    }

    // MARK: - Normalization

    func testDuplicateIdsAreDedupedKeepingFirst() async {
        let vm = makeViewModel(.success([
            TestData.visit(id: "v_003", petName: "Duke"),
            TestData.visit(id: "v_003", petName: "Duke Copy"),
        ]))
        await vm.load()
        let states = loadedStates(vm)
        XCTAssertEqual(states?.count, 1)
        XCTAssertEqual(states?.first?.visit.petName, "Duke") // first kept
    }

    // MARK: - Date Filtering

    func testKeepsTodaysVisitsAndDropsOtherDays() async {
        let vm = makeViewModel(.success([
            TestData.visit(id: "today", window: TestData.window(day: 3, startHour: 9, endHour: 10)),
            TestData.visit(id: "tomorrow", window: TestData.window(day: 4, startHour: 9, endHour: 10)),
            TestData.visit(id: "noWindow", window: nil),
            TestData.visit(id: "invalid", window: TestData.window(day: 3, startHour: 17, endHour: 15)),
        ]))
        await vm.load()
        let ids = loadedStates(vm)?.map(\.id)
        // today's visit kept; other-day dropped; missing/invalid windows kept (can't be filtered).
        XCTAssertEqual(ids, ["today", "noWindow", "invalid"])
    }

    func testFilterIsDateDrivenNotHardcoded() async {
        // Same fixtures, but "today" is 2026-04-04 → only the tomorrow visit is now today's.
        let vm = makeViewModel(.success([
            TestData.visit(id: "apr3", window: TestData.window(day: 3, startHour: 9, endHour: 10)),
            TestData.visit(id: "apr4", window: TestData.window(day: 4, startHour: 9, endHour: 10)),
            TestData.visit(id: "noWindow", window: nil),
        ]), today: TestData.date(2026, 4, 4))
        await vm.load()
        let ids = loadedStates(vm)?.map(\.id)
        XCTAssertEqual(ids, ["apr4", "noWindow"])
    }

    // MARK: - Transitions

    func testTransitionAdvancesAndRecordsTimestamp() async {
        let vm = makeViewModel(.success([TestData.visit(id: "a", status: .upcoming)]))
        await vm.load()
        let stamp = TestData.date(2026, 4, 3, 9, 30)

        vm.transition("a", to: .enRoute, at: stamp)

        let state = vm.state(for: "a")
        XCTAssertEqual(state?.status, .enRoute)
        XCTAssertEqual(state?.statusTimestamps[.enRoute], stamp)
    }

    func testIllegalTransitionIsIgnored() async {
        let vm = makeViewModel(.success([TestData.visit(id: "a", status: .upcoming)]))
        await vm.load()

        vm.transition("a", to: .completed) // skips steps

        XCTAssertEqual(vm.state(for: "a")?.status, .upcoming)
        XCTAssertTrue(vm.state(for: "a")?.statusTimestamps.isEmpty ?? false)
    }

    // MARK: - Photos

    func testAddPhotoSavesAndAssociatesURLWithVisit() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VMPhotoTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let vm = makeViewModel(
            .success([TestData.visit(id: "a"), TestData.visit(id: "b")]),
            photoStore: PhotoStore(directory: tempDir)
        )
        await vm.load()

        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { _ in }
        let saved = await vm.addPhoto(image, to: "a")

        XCTAssertTrue(saved)
        let url = try XCTUnwrap(vm.state(for: "a")?.capturedPhotoURLs.first)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        // Associated with the right visit only.
        XCTAssertEqual(vm.state(for: "b")?.capturedPhotoURLs.count, 0)
    }
}
