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
        let center = UNUserNotificationCenter.current()

        // Cancel any existing notifications for this transaction
        cancelReminder(for: transactionId)

        let amountStr = String(format: "%@%.2f", currencySymbol, amount)

        // ── 1 day before ─────────────────────────────────────────────────────
        let dayBefore = dueDate.addingTimeInterval(-86400)
        if dayBefore > Date() {
            let content         = UNMutableNotificationContent()
            content.title       = "Payment due tomorrow"
            content.body        = "\(clientName) owes \(amountStr) for \(itemDescription)"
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
        if dueDate > Date() {
            let content         = UNMutableNotificationContent()
            content.title       = "Payment due today"
            content.body        = "\(clientName) owes \(amountStr) for \(itemDescription)"
            content.sound       = .default
            content.userInfo    = ["transactionId": transactionId]

            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: dueDate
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

    // ── Helpers ───────────────────────────────────────────────────────────────

    private func notificationId(_ transactionId: Int64, suffix: String) -> String {
        "ml_txn_\(transactionId)_\(suffix)"
    }
}
