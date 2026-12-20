//
//  BackupService.swift
//  Merchant Log
//
//  Full backup and restore of the merchant's data.
//
//  A backup is a plain FOLDER named "MerchantLog-Backup-<date>" containing:
//      merchantlog.sqlite   a consistent copy of the whole database
//      photos/              every profile, transaction and payment photo
//  The user saves it to the Files app (On My iPhone, iCloud Drive, a USB drive...).
//  Restoring means picking that folder again.
//

import Foundation

enum BackupError: LocalizedError {
    case database(String)
    case notABackup
    case unreadable

    var errorDescription: String? {
        switch self {
        case .database(let detail):
            return String(localized: "The database could not be copied: \(detail)")
        case .notABackup:
            return String(localized: "That folder does not contain a Merchant Log backup.")
        case .unreadable:
            return String(localized: "The backup could not be read. Your current data was kept.")
        }
    }
}

enum BackupService {

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private static var databaseURL: URL { documents.appendingPathComponent("merchantlog.sqlite") }

    // ── Create ────────────────────────────────────────────────────────────────

    /// Output: URL of a new folder in the temporary directory holding the database
    ///         copy and the photos. Hand it to the document picker to save it.
    static func makeBackupFolder() throws -> URL {
        let fm = FileManager.default

        let stamp        = DateFormatter()
        stamp.locale     = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd-HHmm"

        let folder = fm.temporaryDirectory
            .appendingPathComponent("MerchantLog-Backup-\(stamp.string(from: Date()))")
        try? fm.removeItem(at: folder)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        let dbCopy = folder.appendingPathComponent("merchantlog.sqlite")
        guard MLDatabaseBridge.backupDatabase(toPath: dbCopy.path) else {
            throw BackupError.database(MLDatabaseBridge.lastError())
        }

        let photos = documents.appendingPathComponent("photos")
        if fm.fileExists(atPath: photos.path) {
            try fm.copyItem(at: photos, to: folder.appendingPathComponent("photos"))
        }
        return folder
    }

    // ── Restore ───────────────────────────────────────────────────────────────

    /// Input:  the backup folder chosen in the Files picker.
    /// Effect: replaces the current database and merges the photos in.
    ///         The current database is first saved as "before-restore.sqlite" in the
    ///         app's Documents folder, and put back automatically if the backup
    ///         turns out to be unreadable.
    static func restore(from folder: URL) throws {
        let fm       = FileManager.default
        let accessed = folder.startAccessingSecurityScopedResource()
        defer { if accessed { folder.stopAccessingSecurityScopedResource() } }

        let sourceDB = folder.appendingPathComponent("merchantlog.sqlite")
        guard fm.fileExists(atPath: sourceDB.path) else { throw BackupError.notABackup }

        // 1. Safety copy of what is there now.
        let safety = documents.appendingPathComponent("before-restore.sqlite")
        MLDatabaseBridge.backupDatabase(toPath: safety.path)

        // 2. Swap the database file.
        MLDatabaseBridge.closeDatabase()
        removeDatabaseFiles()
        do {
            try fm.copyItem(at: sourceDB, to: databaseURL)
        } catch {
            revert(to: safety)
            throw error
        }
        guard MLDatabaseBridge.openDatabase(atPath: databaseURL.path) else {
            revert(to: safety)
            throw BackupError.unreadable
        }

        // 3. Bring the photos back (same file names, so database paths stay valid).
        let sourcePhotos = folder.appendingPathComponent("photos")
        if fm.fileExists(atPath: sourcePhotos.path) {
            let dest = documents.appendingPathComponent("photos")
            try fm.createDirectory(at: dest, withIntermediateDirectories: true)
            for name in try fm.contentsOfDirectory(atPath: sourcePhotos.path) {
                let target = dest.appendingPathComponent(name)
                try? fm.removeItem(at: target)
                try fm.copyItem(at: sourcePhotos.appendingPathComponent(name), to: target)
            }
        }

        // 4. Reminders belong to the old data; rebuild them from the restored data.
        NotificationService.shared.rescheduleAll()
    }

    private static func removeDatabaseFiles() {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(
                at: documents.appendingPathComponent("merchantlog.sqlite" + suffix))
        }
    }

    private static func revert(to safety: URL) {
        removeDatabaseFiles()
        try? FileManager.default.copyItem(at: safety, to: databaseURL)
        _ = MLDatabaseBridge.openDatabase(atPath: databaseURL.path)
    }
}
