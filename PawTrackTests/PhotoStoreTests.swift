import XCTest
import UIKit
@testable import PawTrack

final class PhotoStoreTests: XCTestCase {

    private var tempDirectory: URL!

    override func setUpWithError() throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PhotoStoreTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    private func makeImage(size: CGSize = CGSize(width: 8, height: 8)) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    /// save() writes a real file into the injected directory and returns a URL that exists.
    func testSaveWritesFileAndReturnsExistingURL() async throws {
        let store = PhotoStore(directory: tempDirectory)

        let url = try await store.save(makeImage(), for: "v_123")

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(url.deletingLastPathComponent().standardizedFileURL, tempDirectory.standardizedFileURL)
        XCTAssertEqual(url.pathExtension, "jpg")
        // Filename is traceable to the visit.
        XCTAssertTrue(url.lastPathComponent.hasPrefix("v_123_"))
    }

    /// Two saves for the same visit produce distinct files (unique UUID suffix).
    func testSavesAreUnique() async throws {
        let store = PhotoStore(directory: tempDirectory)

        let first = try await store.save(makeImage(), for: "v_1")
        let second = try await store.save(makeImage(), for: "v_1")

        XCTAssertNotEqual(first, second)
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: second.path))
    }
}
