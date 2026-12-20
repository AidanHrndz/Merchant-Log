//
//  ClientCleanup.swift
//  Merchant Log
//
//  Deleting a client cascades to their transactions and payments in SQLite, but the
//  database knows nothing about files or scheduled notifications. This removes both
//  so nothing is left behind (orphan photos waste space; stale reminders fire for
//  clients that no longer exist).
//

import Foundation

enum ClientCleanup {

    /// Input:  the client's id and (optionally) their profile photo path.
    /// Output: none. Cancels every reminder and deletes every photo file that belongs
    ///         to the client. Call BEFORE deleting the client row, while the
    ///         transactions and payments can still be read.
    static func removeFilesAndReminders(forClientId clientId: Int64, profilePhotoPath: String?) {
        let transactions = MLDatabaseBridge.fetchTransactions(forClient: clientId)
            as? [MLTransactionObject] ?? []
        let payments = MLDatabaseBridge.fetchPayments(forClient: clientId)
            as? [MLPaymentObject] ?? []

        for txn in transactions {
            NotificationService.shared.cancelReminder(for: txn.transactionId)
            if let path = txn.photoPath, !path.isEmpty {
                PhotoService.shared.deletePhoto(relativePath: path)
            }
        }
        for pay in payments {
            if let path = pay.photoPath, !path.isEmpty {
                PhotoService.shared.deletePhoto(relativePath: path)
            }
        }
        if let path = profilePhotoPath, !path.isEmpty {
            PhotoService.shared.deletePhoto(relativePath: path)
        }
    }
}
