import Foundation

/// Manages on-device caching of scene images and pre-fetched content.
final class CacheManager {
    static let shared = CacheManager()

    private let imageCache = NSCache<NSString, NSData>()
    private let fileManager = FileManager.default

    private var cacheDirectory: URL {
        fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("KodaImageCache", isDirectory: true)
    }

    private init() {
        imageCache.countLimit = 50        // Max 50 images in memory
        imageCache.totalCostLimit = 100 * 1024 * 1024  // 100 MB
        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Image caching

    func cacheImage(_ data: Data, for key: String) {
        let nsKey = key as NSString
        imageCache.setObject(data as NSData, forKey: nsKey, cost: data.count)
        // Also persist to disk
        let fileURL = cacheDirectory.appendingPathComponent(sanitizeKey(key))
        try? data.write(to: fileURL)
    }

    func cachedImage(for key: String) -> Data? {
        let nsKey = key as NSString
        if let cached = imageCache.object(forKey: nsKey) {
            return cached as Data
        }
        // Check disk
        let fileURL = cacheDirectory.appendingPathComponent(sanitizeKey(key))
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        // Warm memory cache
        imageCache.setObject(data as NSData, forKey: nsKey, cost: data.count)
        return data
    }

    func hasImage(for key: String) -> Bool {
        let nsKey = key as NSString
        if imageCache.object(forKey: nsKey) != nil { return true }
        let fileURL = cacheDirectory.appendingPathComponent(sanitizeKey(key))
        return fileManager.fileExists(atPath: fileURL.path)
    }

    // MARK: - Cache management

    func clearAll() {
        imageCache.removeAllObjects()
        clearDiskCache()
    }

    func clearDiskCache() {
        try? fileManager.removeItem(at: cacheDirectory)
        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func diskCacheSizeBytes() -> Int {
        guard let enumerator = fileManager.enumerator(
            at: cacheDirectory,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }
        return enumerator.compactMap {
            ($0 as? URL).flatMap {
                try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize
            }
        }.reduce(0, +)
    }

    var diskCacheSizeMB: Double {
        Double(diskCacheSizeBytes()) / (1024 * 1024)
    }

    // MARK: - Helpers

    private func sanitizeKey(_ key: String) -> String {
        key.components(separatedBy: CharacterSet.alphanumerics.inverted).joined(separator: "_")
    }
}
