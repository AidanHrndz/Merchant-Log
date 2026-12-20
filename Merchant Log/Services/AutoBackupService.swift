//
//  AutoBackupService.swift
//  Merchant Log
//
//  Automatic backup to a folder the merchant picks ONCE in the Files app.
//
//  Why a folder and not "iCloud sync"?
//    - It costs nothing and needs no account with us: the folder can be a USB drive,
//      Google Drive, Dropbox, OneDrive, iCloud Drive (free tier) or anything else the
//      Files app can see.
//    - It is offline-first. The app always works from its own database on the phone.
//      The backup copy is written to the folder immediately; if the folder lives in a
//      cloud app, that app uploads it whenever the internet is back.
//
//  What gets written, inside the chosen folder:
//      MerchantLog-Backup/
//          merchantlog.sqlite            newest copy of the whole database
//          photos/                       every photo (only new ones are copied each time)
//          history/merchantlog-<date>.sqlite   one copy per day, last 7 days kept
//
//  When it runs:
//      - once shortly after the app opens
//      - every 45 seconds while the app is open, IF something was saved since last time
//      - when the app goes to the background, IF something was saved
//      - when the user taps "Back Up Now"
//

import Foundation
import UIKit

enum AutoBackupService {

    // Same keys are read by SettingsView / ContentView with @AppStorage.
    static let bookmarkKey   = "autoBackupBookmark"
    static let folderNameKey = "autoBackupFolderName"
    static let lastRunKey    = "autoBackupLastSuccess"     // seconds since 1970
    static let lastErrorKey  = "autoBackupLastError"

    /// Name of the folder created INSIDE the folder the user picks.
    static let folderName = "MerchantLog-Backup"
    private static let historyDaysKept = 7
    private static let checkEverySeconds: UInt64 = 45
    private static let retryAfterFailureSeconds: TimeInterval = 300

    private static var lastBackedUpChangeCount: Int64 = -1   // -1 = nothing backed up yet this launch
    private static var isRunning       = false
    private static var retryNotBefore  = Date.distantPast
    private static var loopStarted     = false

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var isConfigured: Bool {
        UserDefaults.standard.data(forKey: bookmarkKey) != nil
    }

    // ── Setup ─────────────────────────────────────────────────────────────────

    /// Call once at launch (after the database is open).
    static func start() {
        guard !loopStarted else { return }
        loopStarted = true
        Task { @MainActor in
            while true {
                run(force: false)
                try? await Task.sleep(nanoseconds: checkEverySeconds * 1_000_000_000)
            }
        }
    }

    /// True if the folder (or the MerchantLog-Backup folder inside it) already holds a backup.
    /// Used to avoid overwriting an existing backup with an empty database on a new phone.
    static func hasBackup(in url: URL) -> Bool {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        return fm.fileExists(atPath: url.appendingPathComponent("merchantlog.sqlite").path)
            || fm.fileExists(atPath: url.appendingPathComponent(folderName)
                                        .appendingPathComponent("merchantlog.sqlite").path)
    }

    /// Remember the folder the user picked (in the Files app) and make a first backup.
    static func setFolder(_ url: URL) throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        let bookmark = try url.bookmarkData(options: [],
                                            includingResourceValuesForKeys: nil,
                                            relativeTo: nil)
        let d = UserDefaults.standard
        d.set(bookmark,            forKey: bookmarkKey)
        d.set(url.lastPathComponent, forKey: folderNameKey)
        d.removeObject(forKey: lastErrorKey)
        retryNotBefore = .distantPast
        run(force: true)
    }

    /// Stop backing up automatically. Files already in the folder are left alone.
    static func clearFolder() {
        let d = UserDefaults.standard
        d.removeObject(forKey: bookmarkKey)
        d.removeObject(forKey: folderNameKey)
        d.removeObject(forKey: lastRunKey)
        d.removeObject(forKey: lastErrorKey)
    }

    // ── Run ───────────────────────────────────────────────────────────────────

    /// force = true  -> always back up (the "Back Up Now" button, first backup)
    /// force = false -> only if something was saved since the last backup
    static func run(force: Bool) {
        let defaults = UserDefaults.standard
        guard let bookmark = defaults.data(forKey: bookmarkKey) else { return }
        guard !isRunning else { return }
        if !force && Date() < retryNotBefore { return }

        let count = MLDatabaseBridge.changeCount()
        if !force && count == lastBackedUpChangeCount { return }

        isRunning = true

        // 1. A consistent snapshot of the database. Fast, and done here because the
        //    database connection lives on the main thread.
        let fm       = FileManager.default
        let snapshot = fm.temporaryDirectory
            .appendingPathComponent("autobackup-\(UUID().uuidString).sqlite")
        guard MLDatabaseBridge.backupDatabase(toPath: snapshot.path) else {
            finish(error: BackupError.database(MLDatabaseBridge.lastError()),
                   changeCount: nil, refreshedBookmark: nil)
            return
        }

        // 2. Copy files to the chosen folder on a background thread so the app
        //    never freezes, and ask iOS for a little extra time if we are leaving.
        let photosSource = documents.appendingPathComponent("photos")
        let name         = folderName
        let keep         = historyDaysKept

        var bgTask = UIBackgroundTaskIdentifier.invalid
        bgTask = UIApplication.shared.beginBackgroundTask(withName: "MerchantLogBackup") {
            UIApplication.shared.endBackgroundTask(bgTask)
            bgTask = .invalid
        }

        DispatchQueue.global(qos: .utility).async {
            var failure: Error?
            var refreshed: Data?
            do {
                refreshed = try writeBackup(snapshot: snapshot, bookmark: bookmark,
                                            photosSource: photosSource,
                                            folderName: name, historyDays: keep)
            } catch {
                failure = error
            }
            try? FileManager.default.removeItem(at: snapshot)

            DispatchQueue.main.async {
                finish(error: failure, changeCount: count, refreshedBookmark: refreshed)
                if bgTask != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTask)
                    bgTask = .invalid
                }
            }
        }
    }

    private static func finish(error: Error?, changeCount: Int64?, refreshedBookmark: Data?) {
        isRunning = false
        let d = UserDefaults.standard
        if let refreshedBookmark { d.set(refreshedBookmark, forKey: bookmarkKey) }
        if let error {
            d.set(error.localizedDescription, forKey: lastErrorKey)
            retryNotBefore = Date().addingTimeInterval(retryAfterFailureSeconds)
        } else {
            d.set(Date().timeIntervalSince1970, forKey: lastRunKey)
            d.removeObject(forKey: lastErrorKey)
            if let changeCount { lastBackedUpChangeCount = changeCount }
        }
    }

    // ── Writing (background thread) ───────────────────────────────────────────

    /// Returns a refreshed bookmark if the old one had gone stale, otherwise nil.
    nonisolated private static func writeBackup(snapshot: URL,
                                                bookmark: Data,
                                                photosSource: URL,
                                                folderName: String,
                                                historyDays: Int) throws -> Data? {
        let fm = FileManager.default

        var stale = false
        let root = try URL(resolvingBookmarkData: bookmark, options: [],
                           relativeTo: nil, bookmarkDataIsStale: &stale)
        let accessed = root.startAccessingSecurityScopedResource()
        defer { if accessed { root.stopAccessingSecurityScopedResource() } }

        // e.g. USB drive unplugged, or signed out of the cloud app
        guard fm.fileExists(atPath: root.path) else { throw BackupError.folderUnavailable }

        let refreshed: Data? = stale
            ? (try? root.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil))
            : nil

        let dest       = root.appendingPathComponent(folderName, isDirectory: true)
        let history    = dest.appendingPathComponent("history", isDirectory: true)
        let photosDest = dest.appendingPathComponent("photos",  isDirectory: true)
        try coordinatedCreateDirectory(dest)
        try coordinatedCreateDirectory(history)
        try coordinatedCreateDirectory(photosDest)

        // Photos first, so the database copy never points at a photo that is missing.
        // File names are unique (UUID), so a file that is already there never changes.
        if fm.fileExists(atPath: photosSource.path) {
            let have = Set((try? fm.contentsOfDirectory(atPath: photosDest.path)) ?? [])
            let mine = (try? fm.contentsOfDirectory(atPath: photosSource.path)) ?? []
            for file in mine where !file.hasPrefix(".") && !have.contains(file) {
                try coordinatedCopy(photosSource.appendingPathComponent(file),
                                    to: photosDest.appendingPathComponent(file))
            }
        }

        // One copy per day, last N days kept (protects against a bad day overwriting a good one).
        let day        = DateFormatter()
        day.locale     = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd"
        try coordinatedCopy(snapshot,
                            to: history.appendingPathComponent("merchantlog-\(day.string(from: Date())).sqlite"))

        let dated = ((try? fm.contentsOfDirectory(atPath: history.path)) ?? [])
            .filter { $0.hasPrefix("merchantlog-") && $0.hasSuffix(".sqlite") }
            .sorted()
        if dated.count > historyDays {
            for old in dated.prefix(dated.count - historyDays) {
                try? coordinatedRemove(history.appendingPathComponent(old))
            }
        }

        // Newest copy last: if this file is there and fresh, everything before it succeeded.
        try coordinatedCopy(snapshot, to: dest.appendingPathComponent("merchantlog.sqlite"))
        return refreshed
    }

    // ── Coordinated file operations ───────────────────────────────────────────
    // Folders inside Google Drive / Dropbox / iCloud Drive etc. must be written
    // through NSFileCoordinator so those apps notice the change and upload it.

    nonisolated private static func coordinatedCreateDirectory(_ url: URL) throws {
        let fm = FileManager.default
        var coordError: NSError?
        var failure: Error?
        NSFileCoordinator(filePresenter: nil)
            .coordinate(writingItemAt: url, options: [], error: &coordError) { target in
                do { try fm.createDirectory(at: target, withIntermediateDirectories: true) }
                catch { failure = error }
            }
        if let coordError { throw coordError }
        if let failure    { throw failure }
    }

    /// Copies `src` to `dest`. If `dest` exists it is replaced in one step, so the
    /// file in the folder is always either the old complete copy or the new one.
    nonisolated private static func coordinatedCopy(_ src: URL, to dest: URL) throws {
        let fm = FileManager.default
        var coordError: NSError?
        var failure: Error?
        NSFileCoordinator(filePresenter: nil)
            .coordinate(writingItemAt: dest, options: .forReplacing, error: &coordError) { target in
                do {
                    if fm.fileExists(atPath: target.path) {
                        let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                        try fm.copyItem(at: src, to: temp)
                        _ = try fm.replaceItemAt(target, withItemAt: temp)
                    } else {
                        try fm.copyItem(at: src, to: target)
                    }
                } catch { failure = error }
            }
        if let coordError { throw coordError }
        if let failure    { throw failure }
    }

    nonisolated private static func coordinatedRemove(_ url: URL) throws {
        let fm = FileManager.default
        var coordError: NSError?
        var failure: Error?
        NSFileCoordinator(filePresenter: nil)
            .coordinate(writingItemAt: url, options: .forDeleting, error: &coordError) { target in
                do { try fm.removeItem(at: target) } catch { failure = error }
            }
        if let coordError { throw coordError }
        if let failure    { throw failure }
    }
}
