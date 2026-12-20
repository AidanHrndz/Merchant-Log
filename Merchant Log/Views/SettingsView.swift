//
//  SettingsView.swift
//  Merchant Log
//
//  Security switch, backup and restore.
//

import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @AppStorage("requireAuth") private var requireAuth: Bool = false

    // Written by AutoBackupService (same keys), so this screen updates by itself.
    @AppStorage("autoBackupFolderName") private var backupFolderName = ""
    @AppStorage("autoBackupLastSuccess") private var lastBackupTime: Double = 0
    @AppStorage("autoBackupLastError")  private var lastBackupError = ""

    // One folder picker serves two jobs.
    private enum ImporterMode { case restore, backupFolder }

    @State private var importerMode: ImporterMode = .restore
    @State private var showNoPasscodeAlert  = false
    @State private var exportURL: URL?      = nil
    @State private var showExporter         = false
    @State private var showImporter         = false
    @State private var pendingRestore: URL? = nil
    @State private var showRestoreConfirm   = false
    @State private var showStopConfirm      = false
    @State private var folderWithBackup: URL? = nil      // picked folder that already has a backup
    @State private var showExistingBackup   = false
    @State private var useFolderAfterRestore = false
    @State private var noticeTitle          = ""
    @State private var noticeMessage        = ""
    @State private var showNotice           = false

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Security"),
                        footer: Text("Asks for Face ID or your passcode every time the app opens.")) {
                    Toggle("Require Face ID / passcode", isOn: $requireAuth)
                }

                automaticBackupSection

                Section(header: Text("Manual Backup"),
                        footer: Text("A backup is a folder with all your clients, payments and photos. Save it to the Files app or iCloud Drive to keep your records safe if this phone is lost or reset.")) {
                    Button {
                        createBackup()
                    } label: {
                        Label("Back Up to Files…", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        importerMode = .restore
                        showImporter = true
                    } label: {
                        Label("Restore from Backup…", systemImage: "arrow.counterclockwise")
                    }
                }

                Section(header: Text("About")) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(appVersion).foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            // Block turning the lock on when the device has no passcode to unlock with.
            .onChange(of: requireAuth) { _, enabled in
                if enabled && !DeviceAuth.isAvailable() {
                    requireAuth = false
                    showNoPasscodeAlert = true
                }
            }
            .alert("Set a passcode first", isPresented: $showNoPasscodeAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Turn on a passcode in the iPhone Settings app, then try again.")
            }
            .sheet(isPresented: $showExporter) {
                if let url = exportURL {
                    FolderExporter(url: url) { saved in
                        showExporter = false
                        if saved {
                            notice(String(localized: "Backup saved"),
                                   String(localized: "Keep that folder somewhere safe."))
                        }
                    }
                }
            }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [.folder],
                          allowsMultipleSelection: false) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                switch importerMode {
                case .restore:
                    pendingRestore     = url
                    showRestoreConfirm = true
                case .backupFolder:
                    if AutoBackupService.hasBackup(in: url) {
                        // Never silently overwrite an existing backup (e.g. on a new phone
                        // that has no data yet). Let the merchant decide.
                        folderWithBackup    = url
                        showExistingBackup  = true
                    } else {
                        startAutoBackup(in: url)
                    }
                }
            }
            .alert("Replace all data?", isPresented: $showRestoreConfirm) {
                Button("Restore", role: .destructive) { performRestore() }
                Button("Cancel", role: .cancel) { pendingRestore = nil; useFolderAfterRestore = false }
            } message: {
                Text("Everything currently in the app will be replaced by the backup. A safety copy of the current data is kept on this phone.")
            }
            .alert("This folder already has a backup", isPresented: $showExistingBackup) {
                Button("Restore From It") {
                    pendingRestore         = folderWithBackup
                    useFolderAfterRestore  = true
                    showRestoreConfirm     = true
                }
                Button("Replace It With This Phone's Data", role: .destructive) {
                    if let url = folderWithBackup { startAutoBackup(in: url) }
                }
                Button("Cancel", role: .cancel) { folderWithBackup = nil }
            } message: {
                Text("If this is a new phone, choose Restore From It to bring your data back. Replacing overwrites that backup with what is on this phone.")
            }
            .alert("Stop automatic backup?", isPresented: $showStopConfirm) {
                Button("Stop", role: .destructive) { AutoBackupService.clearFolder() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The copy already in your folder stays there, but it will no longer be updated.")
            }
            .alert(noticeTitle, isPresented: $showNotice) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(noticeMessage)
            }
        }
    }

    // ── Automatic backup ──────────────────────────────────────────────────────

    @ViewBuilder
    private var automaticBackupSection: some View {
        if backupFolderName.isEmpty {
            Section(header: Text("Automatic Backup"),
                    footer: Text("Your data is only on this phone right now. Choose a folder in the Files app (a USB drive, Google Drive, Dropbox, OneDrive, iCloud Drive or any storage you already use). Merchant Log saves a fresh copy there by itself every time something changes and keeps the last 7 days. It works offline: the copy is written right away and your storage app uploads it when the internet comes back.")) {
                Button {
                    importerMode = .backupFolder
                    showImporter = true
                } label: {
                    Label("Choose Backup Folder…", systemImage: "externaldrive.badge.plus")
                }
            }
        } else {
            Section(header: Text("Automatic Backup"),
                    footer: Text("A fresh copy is saved here automatically whenever you change something. On a new phone, install the app, choose Restore from Backup and pick this folder.")) {
                HStack {
                    Text("Folder")
                    Spacer()
                    Text(backupFolderName)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                HStack {
                    Text("Last backup")
                    Spacer()
                    Text(lastBackupDescription)
                        .foregroundColor(.secondary)
                }
                if !lastBackupError.isEmpty {
                    Label(lastBackupError, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundColor(.red)
                }
                Button {
                    AutoBackupService.run(force: true)
                } label: {
                    Label("Back Up Now", systemImage: "arrow.triangle.2.circlepath")
                }
                Button {
                    importerMode = .backupFolder
                    showImporter = true
                } label: {
                    Label("Change Folder…", systemImage: "folder")
                }
                Button(role: .destructive) {
                    showStopConfirm = true
                } label: {
                    Label("Stop Automatic Backup", systemImage: "xmark.circle")
                }
            }
        }
    }

    private var lastBackupDescription: String {
        guard lastBackupTime > 0 else { return String(localized: "Not yet") }
        return RelativeDateTimeFormatter().localizedString(
            for: Date(timeIntervalSince1970: lastBackupTime), relativeTo: Date())
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    private func createBackup() {
        do {
            exportURL    = try BackupService.makeBackupFolder()
            showExporter = true
        } catch {
            notice(String(localized: "Backup failed"), error.localizedDescription)
        }
    }

    private func startAutoBackup(in url: URL) {
        do {
            try AutoBackupService.setFolder(url)
        } catch {
            notice(String(localized: "Backup failed"), error.localizedDescription)
        }
    }

    private func performRestore() {
        guard let url = pendingRestore else { return }
        pendingRestore = nil
        let keepUsingFolder = useFolderAfterRestore
        useFolderAfterRestore = false
        do {
            try BackupService.restore(from: url)
            if keepUsingFolder { startAutoBackup(in: url) }
            notice(String(localized: "Restore complete"),
                   String(localized: "Your clients, payments and photos are back."))
        } catch {
            notice(String(localized: "Restore failed"), error.localizedDescription)
        }
    }

    private func notice(_ title: String, _ message: String) {
        noticeTitle   = title
        noticeMessage = message
        showNotice    = true
    }
}

// Presents the system "Save to Files" sheet for a folder.
// onFinish(true) = saved, onFinish(false) = cancelled.
struct FolderExporter: UIViewControllerRepresentable {
    let url: URL
    let onFinish: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker      = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onFinish: (Bool) -> Void
        init(onFinish: @escaping (Bool) -> Void) { self.onFinish = onFinish }

        func documentPicker(_ controller: UIDocumentPickerViewController,
                            didPickDocumentsAt urls: [URL]) {
            onFinish(true)
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onFinish(false)
        }
    }
}
