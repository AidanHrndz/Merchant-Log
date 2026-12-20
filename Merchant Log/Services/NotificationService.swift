//
//  NotificationService.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import Foundation
import UserNotifications

class NotificationService {

    static let shared = NotificationService()
    private init() {}

    // ── Permission ────────────────────────────────────────────────────────────

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if let error = error {
                print("[Notifications] Permission error: \(error)")
            } else {
                print("[Notifications] Permission granted: \(granted)")
            }
        }
    }

    // ── Schedule a due date reminder ──────────────────────────────────────────
    // Call this whenever a transaction with a due date is saved.
    // Schedules two notifications:
    //   1. One day before the due date
    //   2. On the due date itself

    func scheduleDueDateReminder(
        transactionId: Int64,
        clientName: String,
        itemDescription: String,
        amount: Double,
        currencySymbol: String,
        dueDate: Date
    ) {
        // Permission is requested the first time a reminder is actually needed, not at
        // launch, so the system prompt appears with context.
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            let schedule = {
                self.addDueDateRequests(
                    transactionId: transactionId, clientName: clientName,
                    itemDescription: itemDescription, amount: amount,
                    currencySymbol: currencySymbol, dueDate: dueDate)
            }
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                schedule()
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    if granted { schedule() }
                }
            default:
                break   // denied: nothing can be delivered
            }
        }
    }

    // Reminders fire at 9:00 AM local time on the day, not at whatever time of day
    // the date happened to be picked.
    private func morning(of day: Date) -> Date {
        Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
    }

    private func addDueDateRequests(
        transactionId: Int64,
        clientName: String,
        itemDescription: String,
        amount: Double,
        currencySymbol: String,
        dueDate: Date
    ) {
        let center = UNUserNotificationCenter.current()

        // Cancel any existing notifications for this transaction
        cancelReminder(for: transactionId)

        let amountStr = String(format: "%@%.2f", currencySymbol, amount)

        // ── 1 day before ─────────────────────────────────────────────────────
        let dayBefore = morning(of: dueDate.addingTimeInterval(-86400))
        if dayBefore > Date() {
            let content         = UNMutableNotificationContent()
            content.title       = String(localized: "Payment due tomorrow")
            content.body        = String(localized: "\(clientName) owes \(amountStr) for \(itemDescription)")
            content.sound       = .default
            content.userInfo    = ["transactionId": transactionId]

            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: dayBefore
            )
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: components,
                repeats: false
            )
            let request = UNNotificationRequest(
                identifier: notificationId(transactionId, suffix: "before"),
                content: content,
                trigger: trigger
            )
            center.add(request) { error in
                if let error = error {
                    print("[Notifications] Schedule error: \(error)")
                }
            }
        }

        // ── On due date ───────────────────────────────────────────────────────
        let dueMorning = morning(of: dueDate)
        if dueMorning > Date() {
            let content         = UNMutableNotificationContent()
            content.title       = String(localized: "Payment due today")
            content.body        = String(localized: "\(clientName) owes \(amountStr) for \(itemDescription)")
            content.sound       = .default
            content.userInfo    = ["transactionId": transactionId]

            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: dueMorning
            )
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: components,
                repeats: false
            )
            let request = UNNotificationRequest(
                identifier: notificationId(transactionId, suffix: "due"),
                content: content,
                trigger: trigger
            )
            center.add(request) { error in
                if let error = error {
                    print("[Notifications] Schedule error: \(error)")
                }
            }
        }
    }

    // ── Schedule overdue alert ─────────────────────────────────────────────────
    // Call this from the dashboard or on app launch to fire for past-due accounts.

    func scheduleOverdueAlert(
        transactionId: Int64,
        clientName: String,
        itemDescription: String,
        amount: Double,
        currencySymbol: String
    ) {
        let center  = UNUserNotificationCenter.current()
        let id      = notificationId(transactionId, suffix: "overdue")

        // Only schedule once — don't spam
        center.getPendingNotificationRequests { requests in
            guard !requests.contains(where: { $0.identifier == id }) else { return }

            let content         = UNMutableNotificationContent()
            content.title       = "Overdue payment"
            let amountStr       = String(format: "%@%.2f", currencySymbol, amount)
            content.body        = "\(clientName) has an overdue balance of \(amountStr) for \(itemDescription)"
            content.sound       = .default
            content.userInfo    = ["transactionId": transactionId]

            // Fire 5 seconds from now (gives the app time to background)
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: 5,
                repeats: false
            )
            let request = UNNotificationRequest(
                identifier: id,
                content: content,
                trigger: trigger
            )
            center.add(request) { error in
                if let error = error {
                    print("[Notifications] Overdue alert error: \(error)")
                }
            }
        }
    }

    // ── Cancel ────────────────────────────────────────────────────────────────

    func cancelReminder(for transactionId: Int64) {
        let center = UNUserNotificationCenter.current()
        let ids = [
            notificationId(transactionId, suffix: "before"),
            notificationId(transactionId, suffix: "due"),
            notificationId(transactionId, suffix: "overdue")
        ]
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    // ── Badge reset ───────────────────────────────────────────────────────────

    func clearBadge() {
        UNUserNotificationCenter.current().setBadgeCount(0) { error in
            if let error = error {
                print("[Notifications] Badge clear error: \(error)")
            }
        }
    }

    // ── Rebuild all reminders ─────────────────────────────────────────────────
    // Used after restoring a backup: pending reminders belonged to the old data.
    // Output: one set of reminders for every future due date of every active client
    //         that still owes money.

    func rescheduleAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()

        let clients = MLDatabaseBridge.fetchClients(withName: "", city: "", includeArchived: false)
        for client in clients where client.outstandingBalance > 0 {
            let txns = MLDatabaseBridge.fetchTransactions(forClient: client.clientId)
                as? [MLTransactionObject] ?? []
            for txn in txns where txn.dueDate > 0 {
                let due = Date(timeIntervalSince1970: TimeInterval(txn.dueDate))
                guard due > Date() else { continue }
                scheduleDueDateReminder(
                    transactionId:   txn.transactionId,
                    clientName:      client.name,
                    itemDescription: txn.itemDescription,
                    amount:          txn.totalValue,
                    currencySymbol:  client.currencySymbol,
                    dueDate:         due
                )
            }
        }
    }

    // ── Cancel every reminder of one client ───────────────────────────────────

    func cancelAllReminders(forClientId clientId: Int64) {
        let txns = MLDatabaseBridge.fetchTransactions(forClient: clientId)
            as? [MLTransactionObject] ?? []
        for txn in txns { cancelReminder(for: txn.transactionId) }
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private func notificationId(_ transactionId: Int64, suffix: String) -> String {
        "ml_txn_\(transactionId)_\(suffix)"
    }
}
