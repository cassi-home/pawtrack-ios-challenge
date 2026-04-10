import UIKit

final class PhotoStore {
    private let fileManager: FileManager
    private let photosDirectoryURL: URL

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.photosDirectoryURL = Self.makePhotosDirectoryURL(fileManager: fileManager)
    }

    func savePhoto(from image: UIImage) throws -> VisitPhoto {
        guard let imageData = image.jpegData(compressionQuality: 0.85) else {
            throw PhotoStoreError.failedToEncodeImage
        }

        try ensurePhotosDirectoryExists()

        let filename = UUID().uuidString + ".jpg"
        let fileURL = photosDirectoryURL.appendingPathComponent(filename)

        try imageData.write(to: fileURL, options: .atomic)

        return VisitPhoto(localFilename: filename)
    }

    func loadImage(for photo: VisitPhoto) -> UIImage? {
        let fileURL = photosDirectoryURL.appendingPathComponent(photo.localFilename)
        guard let data = try? Data(contentsOf: fileURL) else {
            return nil
        }

        return UIImage(data: data)
    }

    private func ensurePhotosDirectoryExists() throws {
        guard !fileManager.fileExists(atPath: photosDirectoryURL.path) else {
            return
        }

        try fileManager.createDirectory(
            at: photosDirectoryURL,
            withIntermediateDirectories: true
        )
    }

    private static func makePhotosDirectoryURL(fileManager: FileManager) -> URL {
        let appSupportDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupportDirectory
            .appendingPathComponent("PawTrack", isDirectory: true)
            .appendingPathComponent("Photos", isDirectory: true)
    }
}

enum PhotoStoreError: LocalizedError {
    case failedToEncodeImage

    var errorDescription: String? {
        switch self {
        case .failedToEncodeImage:
            return "Unable to process the selected image."
        }
    }
}
