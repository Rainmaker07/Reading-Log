import ImageIO
import UIKit

/// Covers decoded once at the size they are shown, instead of on every redraw.
enum CoverImages {
    private static let small = cache(), large = cache()

    private static func cache() -> NSCache<NSData, UIImage> {
        let cache = NSCache<NSData, UIImage>()
        cache.countLimit = 150
        return cache
    }

    static func image(_ data: Data, width: CGFloat) -> UIImage? {
        let isSmall = width <= 60
        let cache = isSmall ? small : large
        let key = data as NSData
        if let known = cache.object(forKey: key) { return known }
        // Tall enough for a cover at three pixels a point.
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: isSmall ? 270 : 540]
        guard let source = CGImageSourceCreateWithData(key, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = UIImage(cgImage: thumbnail)
        cache.setObject(image, forKey: key)
        return image
    }
}
