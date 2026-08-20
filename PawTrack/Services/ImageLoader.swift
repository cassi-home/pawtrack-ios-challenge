import UIKit

/// Loads and caches images for the visit photo grid.
///
/// Rewritten from the original blocking, non-thread-safe version:
/// - Reads and decodes **off the main thread** (`Task.detached`) so the UI never stalls.
/// - Caches into a **thread-safe, byte-bounded `NSCache`** keyed by URL. The cache is
///   sized by decoded bytes (`totalCostLimit`) and evicts automatically under memory
///   pressure — no manual purging, no unbounded growth.
///
/// `NSCache` is internally thread-safe, so the loader is safe to share and call
/// concurrently; `@unchecked Sendable` reflects that hand-verified guarantee.
final class ImageLoader: @unchecked Sendable {

    static let shared = ImageLoader()

    private let cache = NSCache<NSURL, UIImage>()

    /// - Parameter totalCostLimit: approximate cap on cached decoded bytes (default 50 MB).
    init(totalCostLimit: Int = 50 * 1024 * 1024) {
        cache.totalCostLimit = totalCostLimit
    }

    /// Returns the image at `url`, from cache when present, otherwise reading and
    /// decoding it off the main thread and caching the result by its decoded byte cost.
    /// Returns `nil` when the file is missing or not a decodable image — the caller
    /// renders a graceful placeholder in that case.
    func image(for url: URL) async -> UIImage? {
        let key = url as NSURL
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let decoded = await Task.detached(priority: .utility) { () -> UIImage? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return UIImage(data: data)
        }.value

        guard let image = decoded else { return nil }
        cache.setObject(image, forKey: key, cost: image.decodedByteCost)
        return image
    }

    /// Empties the in-memory cache.
    func clearCache() {
        cache.removeAllObjects()
    }
}

private extension UIImage {
    /// Approximate decoded size in bytes (4 bytes/pixel), used as the NSCache cost.
    var decodedByteCost: Int {
        guard let cgImage else { return 1 }
        return cgImage.bytesPerRow * cgImage.height
    }
}
