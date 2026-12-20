//
//  PhotoService.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import UIKit
import ImageIO

class PhotoService {

    static let shared = PhotoService()
    private init() {}

    // Thumbnails are redrawn from the full image, which is slow in long lists.
    // File names are unique UUIDs so a cached entry never goes stale.
    private let thumbCache = NSCache<NSString, UIImage>()

    // Longest side, in pixels, that a stored photo is scaled down to. A 12 MP camera
    // shot is ~4000 px; receipts and delivery proof stay readable at 1600.
    private let maxStoredDimension: CGFloat = 1600

    // ── Save ──────────────────────────────────────────────────────────────────
    // Compresses and saves an image to the app's Documents folder.
    // Returns the relative filename (not full path) to store in the database.

    func savePhoto(_ image: UIImage, folder: String = "photos") -> String? {
        let fm       = FileManager.default
        let docs     = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir      = docs.appendingPathComponent(folder)

        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let filename = "\(UUID().uuidString).jpg"
        let fileURL  = dir.appendingPathComponent(filename)

        // Compress to keep storage reasonable
        guard let data = downscaled(image).jpegData(compressionQuality: 0.7) else { return nil }

        do {
            try data.write(to: fileURL)
            return "\(folder)/\(filename)"
        } catch {
            print("[PhotoService] Save error: \(error)")
            return nil
        }
    }

    // ── Load ──────────────────────────────────────────────────────────────────
    // Pass the relative path stored in the database, get back a UIImage.

    func loadPhoto(relativePath: String) -> UIImage? {
        let docs    = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = docs.appendingPathComponent(relativePath)
        return UIImage(contentsOfFile: fileURL.path)
    }

    // ── Delete ────────────────────────────────────────────────────────────────

    func deletePhoto(relativePath: String) {
        let docs    = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = docs.appendingPathComponent(relativePath)
        try? FileManager.default.removeItem(at: fileURL)
    }

    // ── Thumbnail ─────────────────────────────────────────────────────────────
    // Returns a small version for list views — avoids loading full images.

    func thumbnail(relativePath: String, size: CGFloat = 60) -> UIImage? {
        let key = "\(relativePath)|\(Int(size))" as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        guard let image = loadPhoto(relativePath: relativePath) else { return nil }
        let scale  = size / max(image.size.width, image.size.height)
        let newSize = CGSize(
            width:  image.size.width  * scale,
            height: image.size.height * scale
        )
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let result = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        thumbCache.setObject(result, forKey: key)
        return result
    }

    // Scales an image down so its longest side is at most `maxStoredDimension`.
    // Smaller images are returned unchanged.
    private func downscaled(_ image: UIImage) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxStoredDimension else { return image }
        let factor  = maxStoredDimension / longest
        let newSize = CGSize(width: image.size.width * factor, height: image.size.height * factor)
        let format  = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
