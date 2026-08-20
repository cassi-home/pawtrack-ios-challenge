import UIKit

enum PhotoStoreError: Error {
    case encodingFailed
}

/// Persists captured photos to disk and hands back lightweight file `URL`s.
///
/// Photos are written as JPEGs to `Documents/VisitPhotos/`, **not held in memory** — the
/// model stores only the returned `URL`s (see `VisitState.capturedPhotoURLs`), and the
/// grid renders them lazily through `ImageLoader`. This is the memory-safe pattern the
/// standards call for ("store stable identifiers, not full objects").
///
/// Documents (not Caches) is chosen deliberately: the OS won't purge proof-of-service
/// photos mid-session. The base directory is injectable so tests can use a temp folder.
struct PhotoStore: Sendable {

    let directory: URL

    init(directory: URL = PhotoStore.defaultDirectory) {
        self.directory = directory
    }

    static var defaultDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("VisitPhotos", isDirectory: true)
    }

    /// Writes `image` as a JPEG and returns its file URL. File I/O runs off the main
    /// actor. Filenames are `{visitId}_{uuid}.jpg` so they're unique and traceable.
    @discardableResult
    func save(_ image: UIImage, for visitID: String, compressionQuality: CGFloat = 0.8) async throws -> URL {
        let directory = self.directory
        return try await Task.detached(priority: .utility) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

            guard let data = image.jpegData(compressionQuality: compressionQuality) else {
                throw PhotoStoreError.encodingFailed
            }

            let url = directory.appendingPathComponent("\(visitID)_\(UUID().uuidString).jpg")
            try data.write(to: url, options: .atomic)
            return url
        }.value
    }
}
