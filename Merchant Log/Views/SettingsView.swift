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

    @State private var showNoPasscodeAlert  = false
    @State private var exportURL: URL?      = nil
    @State private var showExporter         = false
    @State private var showImporter         = false
    @State private var pendingRestore: URL? = nil
    @State private var showRestoreConfirm   = false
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

                Section(header: Text("Backup"),
                        footer: Text("A backup is a folder with all your clients, payments and photos. Save it to the Files app or iCloud Drive to keep your records safe if this phone is lost or reset.")) {
                    Button {
                        createBackup()
                    } label: {
                        Label("Back Up to Files…", systemImage: "square.and.arrow.up")
                    }
                    Button {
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
                if case .success(let urls) = result, let url = urls.first {
                    pendingRestore      = url
                    showRestoreConfirm  = true
                }
            }
            .alert("Replace all data?", isPresented: $showRestoreConfirm) {
                Button("Restore", role: .destructive) { performRestore() }
                Button("Cancel", role: .cancel) { pendingRestore = nil }
            } message: {
                Text("Everything currently in the app will be replaced by the backup. A safety copy of the current data is kept on this phone.")
            }
            .alert(noticeTitle, isPresented: $showNotice) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(noticeMessage)
            }
        }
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

    private func performRestore() {
        guard let url = pendingRestore else { return }
        pendingRestore = nil
        do {
            try BackupService.restore(from: url)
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
