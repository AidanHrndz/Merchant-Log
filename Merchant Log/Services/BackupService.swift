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

// nonisolated: the automatic backup throws these from a background thread.
nonisolated enum BackupError: LocalizedError {
    case database(String)
    case notABackup
    case unreadable
    case folderUnavailable

    var errorDescription: String? {
        switch self {
        case .database(let detail):
            return String(localized: "The database could not be copied: \(detail)")
        case .notABackup:
            return String(localized: "That folder does not contain a Merchant Log backup.")
        case .unreadable:
            return String(localized: "The backup could not be read. Your current data was kept.")
        case .folderUnavailable:
            return String(localized: "The backup folder can't be reached. Reconnect the drive or choose the folder again.")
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

        // The user may pick the backup folder itself, or the folder that was chosen for
        // automatic backup (which holds a "MerchantLog-Backup" folder inside it).
        var backupRoot = folder
        if !fm.fileExists(atPath: backupRoot.appendingPathComponent("merchantlog.sqlite").path) {
            let nested = folder.appendingPathComponent(AutoBackupService.folderName)
            if fm.fileExists(atPath: nested.appendingPathComponent("merchantlog.sqlite").path) {
                backupRoot = nested
            }
        }
        let sourceDB = backupRoot.appendingPathComponent("merchantlog.sqlite")
        guard fm.fileExists(atPath: sourceDB.path) else { throw BackupError.notABackup }

        // 1. Safety copy of what is there now.
        let safety = documents.appendingPathComponent("before-restore.sqlite")
        MLDatabaseBridge.backupDatabase(toPath: safety.path)

        // 2. Swap the database file.
        MLDatabaseBridge.closeDatabase()
        removeDatabaseFiles()
        do {
            try coordinatedRead(sourceDB) { try fm.copyItem(at: $0, to: databaseURL) }
        } catch {
            revert(to: safety)
            throw error
        }
        guard MLDatabaseBridge.openDatabase(atPath: databaseURL.path) else {
            revert(to: safety)
            throw BackupError.unreadable
        }

        // 3. Bring the photos back (same file names, so database paths stay valid).
        let sourcePhotos = backupRoot.appendingPathComponent("photos")
        if fm.fileExists(atPath: sourcePhotos.path) {
            let dest = documents.appendingPathComponent("photos")
            try fm.createDirectory(at: dest, withIntermediateDirectories: true)
            for name in try fm.contentsOfDirectory(atPath: sourcePhotos.path) {
                let target = dest.appendingPathComponent(name)
                try? fm.removeItem(at: target)
                try coordinatedRead(sourcePhotos.appendingPathComponent(name)) {
                    try fm.copyItem(at: $0, to: target)
                }
            }
        }

        // 4. Reminders belong to the old data; rebuild them from the restored data.
        NotificationService.shared.rescheduleAll()
    }

    /// Reads a file through the file coordinator. For a file that lives in a cloud
    /// folder (Google Drive, Dropbox, iCloud Drive...) this makes iOS download it first.
    private static func coordinatedRead(_ url: URL, _ body: (URL) throws -> Void) throws {
        var coordError: NSError?
        var failure: Error?
        NSFileCoordinator(filePresenter: nil)
            .coordinate(readingItemAt: url, options: [], error: &coordError) { readable in
                do { try body(readable) } catch { failure = error }
            }
        if let coordError { throw coordError }
        if let failure    { throw failure }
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
