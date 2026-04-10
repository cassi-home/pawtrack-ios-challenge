import UIKit

/// Loads images from URLs for display in visit photo galleries.
final class ImageLoader {
    static let shared = ImageLoader()

    private let cache = NSCache<NSURL, UIImage>()

    private init() {}

    /// Loads an image from the given URL, returning a cached version if available.
    func loadImage(from url: URL) -> UIImage? {
        if let cachedImage = cache.object(forKey: url as NSURL) {
            return cachedImage
        }

        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
            return nil
        }

        cache.setObject(image, forKey: url as NSURL)
        return image
    }

    /// Clears the in-memory image cache.
    func clearCache() {
        cache.removeAllObjects()
    }
}
