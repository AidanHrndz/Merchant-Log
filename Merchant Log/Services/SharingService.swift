//
//  SharingService.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/27/26.
//

import UIKit
import MessageUI

class SharingService: NSObject, MFMessageComposeViewControllerDelegate {

    static let shared = SharingService()
    private override init() {}

    // ── PDF Statement ─────────────────────────────────────────────────────────
    // Generates a full client statement as a PDF and returns the file URL.

    func generateStatementPDF(
        client: MLClientObject,
        transactions: [MLTransactionObject],
        payments: [MLPaymentObject],
        categories: [MLCategoryObject]
    ) -> URL? {
        let pageWidth:  CGFloat = 612
        let pageHeight: CGFloat = 792
        let margin:     CGFloat = 48
        let pageRect = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)

        // Temp file path
        let filename = "Statement_\(client.name.replacingOccurrences(of: " ", with: "_")).pdf"
        let url      = FileManager.default
            .temporaryDirectory
            .appendingPathComponent(filename)

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        let data = renderer.pdfData { ctx in
            ctx.beginPage()

            var y: CGFloat = margin

            // ── Header ────────────────────────────────────────────────────────
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: UIColor.label
            ]
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13),
                .foregroundColor: UIColor.secondaryLabel
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12),
                .foregroundColor: UIColor.label
            ]
            let boldBodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: UIColor.label
            ]

            "Merchant Log — Client Statement".draw(
                at: CGPoint(x: margin, y: y), withAttributes: titleAttrs)
            y += 30

            let dateStr = DateFormatter.localizedString(
                from: Date(), dateStyle: .long, timeStyle: .none)
            "Generated: \(dateStr)".draw(
                at: CGPoint(x: margin, y: y), withAttributes: subAttrs)
            y += 24

            // Divider
            y = drawDivider(y: y, margin: margin, pageWidth: pageWidth)

            // ── Client info ───────────────────────────────────────────────────
            client.name.draw(at: CGPoint(x: margin, y: y), withAttributes: [
                .font: UIFont.systemFont(ofSize: 16, weight: .semibold),
                .foregroundColor: UIColor.label
            ])
            y += 22

            if !client.phone.isEmpty {
                "Phone: \(client.phone)".draw(
                    at: CGPoint(x: margin, y: y), withAttributes: subAttrs)
                y += 18
            }
            if !client.city.isEmpty {
                "City: \(client.city)".draw(
                    at: CGPoint(x: margin, y: y), withAttributes: subAttrs)
                y += 18
            }
            if !client.address.isEmpty {
                "Address: \(client.address)".draw(
                    at: CGPoint(x: margin, y: y), withAttributes: subAttrs)
                y += 18
            }
            y += 8

            // ── Balance summary ───────────────────────────────────────────────
            y = drawDivider(y: y, margin: margin, pageWidth: pageWidth)

            "Total Owed:    \(client.currencySymbol)\(String(format: "%.2f", client.totalOwed))".draw(
                at: CGPoint(x: margin, y: y), withAttributes: boldBodyAttrs)
            y += 20
            "Total Paid:    \(client.currencySymbol)\(String(format: "%.2f", client.totalPaid))".draw(
                at: CGPoint(x: margin, y: y), withAttributes: boldBodyAttrs)
            y += 20
            "Outstanding:   \(client.currencySymbol)\(String(format: "%.2f", client.outstandingBalance))".draw(
                at: CGPoint(x: margin, y: y), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 13, weight: .bold),
                    .foregroundColor: client.outstandingBalance > 0
                        ? UIColor.systemRed : UIColor.systemGreen
                ])
            y += 28

            // ── Transactions ──────────────────────────────────────────────────
            y = drawDivider(y: y, margin: margin, pageWidth: pageWidth)
            "Transactions".draw(at: CGPoint(x: margin, y: y), withAttributes: [
                .font: UIFont.systemFont(ofSize: 14, weight: .semibold),
                .foregroundColor: UIColor.label
            ])
            y += 22

            for txn in transactions {
                // Start a new page if we're running out of space
                if y > pageHeight - 100 {
                    ctx.beginPage()
                    y = margin
                }

                let date = dateShort(txn.deliveredAt)
                let catName = categories.first(where: {
                    $0.categoryId == txn.categoryId })?.name ?? ""
                let catStr  = catName.isEmpty ? "" : " [\(catName)]"
                let left    = "\(date)  \(txn.itemDescription)\(catStr)"
                let right   = "\(client.currencySymbol)\(String(format: "%.2f", txn.totalValue))"

                left.draw(at: CGPoint(x: margin, y: y), withAttributes: bodyAttrs)
                let rightWidth = right.size(withAttributes: bodyAttrs).width
                right.draw(
                    at: CGPoint(x: pageWidth - margin - rightWidth, y: y),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 12),
                        .foregroundColor: UIColor.systemRed
                    ])
                y += 18

                if txn.quantity > 1 {
                    "  Qty: \(txn.quantity) × \(client.currencySymbol)\(String(format: "%.2f", txn.price))".draw(
                        at: CGPoint(x: margin + 10, y: y), withAttributes: subAttrs)
                    y += 16
                }
            }
            y += 8

            // ── Payments ──────────────────────────────────────────────────────
            y = drawDivider(y: y, margin: margin, pageWidth: pageWidth)
            "Payments".draw(at: CGPoint(x: margin, y: y), withAttributes: [
                .font: UIFont.systemFont(ofSize: 14, weight: .semibold),
                .foregroundColor: UIColor.label
            ])
            y += 22

            for pay in payments {
                if y > pageHeight - 80 {
                    ctx.beginPage()
                    y = margin
                }
                let date  = dateShort(pay.paidAt)
                let base  = pay.note.isEmpty ? "Payment received" : pay.note
                let note  = pay.isAdjustment ? "Adjustment: \(base)" : base
                let sign  = pay.isAdjustment ? (pay.amount >= 0 ? "-" : "+") : "+"
                let left  = "\(date)  \(note)"
                let right = "\(sign)\(client.currencySymbol)\(String(format: "%.2f", abs(pay.amount)))"

                left.draw(at: CGPoint(x: margin, y: y), withAttributes: bodyAttrs)
                let rightWidth = right.size(withAttributes: bodyAttrs).width
                right.draw(
                    at: CGPoint(x: pageWidth - margin - rightWidth, y: y),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 12),
                        .foregroundColor: pay.isAdjustment ? UIColor.systemOrange : UIColor.systemGreen
                    ])
                y += 18
            }

            // ── Footer ────────────────────────────────────────────────────────
            y = max(y + 20, pageHeight - 60)
            drawDivider(y: y, margin: margin, pageWidth: pageWidth)
            "Generated by Merchant Log".draw(
                at: CGPoint(x: margin, y: y + 10), withAttributes: subAttrs)
        }

        do {
            try data.write(to: url)
            return url
        } catch {
            print("[SharingService] PDF write error: \(error)")
            return nil
        }
    }

    // ── Share sheet ───────────────────────────────────────────────────────────
    // Presents the iOS share sheet with the PDF attached.

    func shareStatement(pdfURL: URL, from viewController: UIViewController) {
        let ac = UIActivityViewController(
            activityItems: [pdfURL],
            applicationActivities: nil
        )
        viewController.present(ac, animated: true)
    }

    // ── SMS reminder ──────────────────────────────────────────────────────────
    // Opens the Messages app pre-filled with the client's balance.

    func sendSMSReminder(
        to phone: String,
        clientName: String,
        outstanding: Double,
        currencySymbol: String,
        from viewController: UIViewController
    ) {
        guard MFMessageComposeViewController.canSendText() else {
            print("[SharingService] SMS not available on this device")
            return
        }

        let amount  = String(format: "%@%.2f", currencySymbol, outstanding)
        let message = String(localized: "Hi \(clientName), this is a friendly reminder that you have an outstanding balance of \(amount). Please make a payment at your earliest convenience. Thank you!")

        let vc          = MFMessageComposeViewController()
        vc.recipients   = [phone]
        vc.body         = message
        vc.messageComposeDelegate = self
        viewController.present(vc, animated: true)
    }

    // MFMessageComposeViewControllerDelegate
    func messageComposeViewController(
        _ controller: MFMessageComposeViewController,
        didFinishWith result: MessageComposeResult
    ) {
        controller.dismiss(animated: true)
    }

    // ── CSV Export ────────────────────────────────────────────────────────────
    // Returns a CSV string of all transactions and payments for a client.

    func generateCSV(
        client: MLClientObject,
        transactions: [MLTransactionObject],
        payments: [MLPaymentObject],
        categories: [MLCategoryObject]
    ) -> URL? {
        var csv  = "Type,Date,Description,Category,Amount\n"

        for txn in transactions {
            let date    = dateShort(txn.deliveredAt)
            let cat     = categories.first(where: { $0.categoryId == txn.categoryId })?.name ?? ""
            let desc    = txn.itemDescription.replacingOccurrences(of: ",", with: ";")
            csv += "Transaction,\(date),\(desc),\(cat),\(String(format: "%.2f", txn.totalValue))\n"
        }

        for pay in payments {
            let date = dateShort(pay.paidAt)
            let note = (pay.note.isEmpty ? "Payment" : pay.note)
                .replacingOccurrences(of: ",", with: ";")
            // Adjustments are corrections, not money received: label them so the
            // spreadsheet can tell them apart (positive = lowers balance).
            let kind = pay.isAdjustment ? "Adjustment" : "Payment"
            csv += "\(kind),\(date),\(note),,\(String(format: "%.2f", pay.amount))\n"
        }

        let filename = "Export_\(client.name.replacingOccurrences(of: " ", with: "_")).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)

        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            print("[SharingService] CSV write error: \(error)")
            return nil
        }
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    @discardableResult
    private func drawDivider(y: CGFloat, margin: CGFloat, pageWidth: CGFloat) -> CGFloat {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y))
        path.addLine(to: CGPoint(x: pageWidth - margin, y: y))
        UIColor.separator.setStroke()
        path.lineWidth = 0.5
        path.stroke()
        return y + 12
    }

    private func dateShort(_ timestamp: Int64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let f    = DateFormatter()
        f.dateStyle = .short
        return f.string(from: date)
    }
}
