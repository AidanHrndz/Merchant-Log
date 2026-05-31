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
        guard let data = image.jpegData(compressionQuality: 0.7) else { return nil }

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
        guard let image = loadPhoto(relativePath: relativePath) else { return nil }
        let scale  = size / max(image.size.width, image.size.height)
        let newSize = CGSize(
            width:  image.size.width  * scale,
            height: image.size.height * scale
        )
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
