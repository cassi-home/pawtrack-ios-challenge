import ImageIO
import UIKit

/// Loads and caches images for the visit photo grid.
///
/// Rewritten from the original blocking, non-thread-safe version:
/// - Reads and **downsamples** off the main thread (`Task.detached`) so the UI never stalls.
/// - Decodes directly at a bounded pixel size via ImageIO (`CGImageSourceCreateThumbnail…`),
///   so a full-resolution camera photo (~12 MP ≈ 48 MB decoded) is never fully decompressed
///   into memory just to render a small grid tile.
/// - Caches into a **thread-safe, byte-bounded `NSCache`** keyed by URL. The cache is sized
///   by decoded bytes (`totalCostLimit`) and evicts automatically under memory pressure.
///
/// `NSCache` is internally thread-safe; the in-flight table below is guarded by a lock, so
/// the loader is safe to share and call concurrently. `@unchecked Sendable` reflects that
/// hand-verified guarantee.
final class ImageLoader: @unchecked Sendable {

    static let shared = ImageLoader()

    private let cache = NSCache<NSURL, UIImage>()

    /// Decodes currently in progress, keyed by URL. Concurrent requests for the same
    /// uncached URL (e.g. the grid laying out several tiles at once) join the one running
    /// decode instead of each spawning their own. Guarded by `lock`.
    private var inFlight: [NSURL: Task<UIImage?, Never>] = [:]
    private let lock = NSLock()

    /// Upper bound on the longer edge of a decoded thumbnail, in pixels. Sized for the
    /// 3-column grid (comfortably covers a large cell at 3× scale) while staying tiny
    /// relative to a native camera frame.
    private let maxPixelSize: Int

    /// - Parameters:
    ///   - totalCostLimit: approximate cap on cached decoded bytes (default 50 MB).
    ///   - maxPixelSize: longest-edge cap for decoded thumbnails (default 600 px).
    init(totalCostLimit: Int = 50 * 1024 * 1024, maxPixelSize: Int = 600) {
        cache.totalCostLimit = totalCostLimit
        self.maxPixelSize = maxPixelSize
    }

    /// Returns the image at `url`, from cache when present, otherwise downsampling it off
    /// the main thread and caching the result by its decoded byte cost. Returns `nil` when
    /// the file is missing or not a decodable image — the caller renders a placeholder.
    func image(for url: URL) async -> UIImage? {
        let key = url as NSURL
        if let cached = cache.object(forKey: key) {
            return cached
        }

        // Reuse an in-progress decode for this URL if one exists, otherwise start one and
        // register it so any concurrent caller joins it. Only the value is awaited outside
        // the lock, so the lock is never held across the (slow) decode.
        let task = decodeTask(for: url, key: key)
        let decoded = await task.value

        lock.withLock { inFlight[key] = nil }

        guard let image = decoded else { return nil }
        cache.setObject(image, forKey: key, cost: image.decodedByteCost)
        return image
    }

    /// Returns the running decode for `key`, or registers and returns a fresh one.
    private func decodeTask(for url: URL, key: NSURL) -> Task<UIImage?, Never> {
        lock.withLock {
            if let existing = inFlight[key] {
                return existing
            }
            let maxPixelSize = self.maxPixelSize
            let task = Task.detached(priority: .utility) { () -> UIImage? in
                ImageLoader.downsampledImage(at: url, maxPixelSize: maxPixelSize)
            }
            inFlight[key] = task
            return task
        }
    }

    /// Empties the in-memory cache.
    func clearCache() {
        cache.removeAllObjects()
    }

    /// Decodes `url` directly at a bounded pixel size using ImageIO. Never fully decodes the
    /// source; ImageIO produces the thumbnail from the compressed data at the requested size.
    private static func downsampledImage(at url: URL, maxPixelSize: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else {
            return nil
        }
        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, // bake in EXIF orientation
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}

private extension UIImage {
    /// Approximate decoded size in bytes (4 bytes/pixel), used as the NSCache cost.
    var decodedByteCost: Int {
        guard let cgImage else { return 1 }
        return cgImage.bytesPerRow * cgImage.height
    }
}
