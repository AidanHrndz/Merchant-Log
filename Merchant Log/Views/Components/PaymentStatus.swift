//
//  PaymentStatus.swift
//  Merchant Log
//
//  How a client is colored in the app, based on their LAST PAYMENT
//  (only while they owe money; the engine decides, see computePaymentStatus):
//      green  = paid within the last 7 days, or owes nothing
//      yellow = last payment 8–14 days ago
//      red    = last payment more than 14 days ago
//

import SwiftUI

extension MLClientObject {

    /// Green / yellow (orange, easier to read than pure yellow) / red.
    var statusColor: Color {
        switch debtAge.rawValue {
        case 1:  return .orange
        case 2:  return .red
        default: return .green
        }
    }

    /// Whole days since the last real payment, nil if they never paid.
    var daysSinceLastPayment: Int? {
        guard lastPaymentAt > 0 else { return nil }
        let last = Date(timeIntervalSince1970: TimeInterval(lastPaymentAt))
        let days = Calendar.current.dateComponents([.day], from: last, to: Date()).day ?? 0
        return max(0, days)
    }

    /// "Paid today", "Last paid 12 days ago", "Never paid"
    var lastPaymentText: String {
        guard let days = daysSinceLastPayment else { return String(localized: "Never paid") }
        switch days {
        case 0:  return String(localized: "Paid today")
        case 1:  return String(localized: "Paid yesterday")
        default: return String(localized: "Last paid \(days) days ago")
        }
    }
}
