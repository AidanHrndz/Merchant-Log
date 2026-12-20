//
//  Merchant_LogApp.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

//import SwiftUI
//
//@main
//struct Merchant_LogApp: App {
//    var body: some Scene {
//        WindowGroup {
//            ContentView()
//        }
//    }
//}

//import SwiftUI
//
//@main
//struct MerchantLogApp: SwiftUI.App {
//
//    init() {
//        openDatabase()
//    }
//
//    var body: some Scene {
//        WindowGroup {
//            ContentView()
//        }
//    }
//
//    private func openDatabase() {
//        // Store the DB in the app's Documents folder —
//        // persists across launches, excluded from iCloud by default.
//        let docs = FileManager.default
//            .urls(for: .documentDirectory, in: .userDomainMask)[0]
//        let dbPath = docs.appendingPathComponent("merchantlog.sqlite").path
//
//        let ok = MLDatabaseBridge.openDatabase(atPath: dbPath)
//        if !ok {
//            // In production you'd show an alert; for now log it.
//            print("[MerchantLog] Database failed to open: \(MLDatabaseBridge.lastError())")
//        } else {
//            print("[MerchantLog] Database ready at \(dbPath)")
//        }
//    }
//}

import SwiftUI

@main
struct MerchantLogApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        openDatabase()
        AutoBackupService.start()
        // Notification permission is now requested the first time a due date is set
        // (see NotificationService.scheduleDueDateReminder), not at launch.
    }

    var body: some Scene {
        WindowGroup {
            AuthGateView {
                ContentView()
            }
            // Save a fresh backup copy the moment the merchant leaves the app.
            .onChange(of: scenePhase) { _, phase in
                if phase == .inactive || phase == .background {
                    AutoBackupService.run(force: false)
                }
            }
        }
    }

    private func openDatabase() {
        let docs = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dbPath = docs.appendingPathComponent("merchantlog.sqlite").path

        let ok = MLDatabaseBridge.openDatabase(atPath: dbPath)
        if ok {
            print("[MerchantLog] ✅ Database ready at \(dbPath)")
        } else {
            print("[MerchantLog] ❌ Database failed: \(MLDatabaseBridge.lastError())")
        }
    }
}
