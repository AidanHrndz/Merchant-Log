//
//  EditBalanceView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 7/5/26.
//

import SwiftUI

struct EditBalanceView: View {
    @Environment(\.dismiss) private var dismiss
    let client: MLClientObject
    var onSave: () -> Void

    @State private var adjustmentText: String = ""
    @State private var note:           String = "Balance correction"
    @State private var isSubtraction:  Bool   = false
    @State private var showError:      Bool   = false
    @State private var errorMessage:   String = ""

    private var amount: Double { Double(adjustmentText) ?? 0 }
    private var canSave: Bool  { amount > 0 }

    private var resultingBalance: Double {
        if isSubtraction {
            return client.outstandingBalance + amount
        } else {
            return client.outstandingBalance - amount
        }
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Current Balance")) {
                    HStack {
                        Text("Outstanding")
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(client.currencySymbol)\(client.outstandingBalance, specifier: "%.2f")")
                            .fontWeight(.semibold)
                            .foregroundColor(
                                client.outstandingBalance > 0 ? .red : .green
                            )
                    }
                }

                Section(header: Text("Adjustment")) {
                    Picker("Type", selection: $isSubtraction) {
                        Text("Remove from balance (payment)").tag(false)
                        Text("Add to balance (undo/correction)").tag(true)
                    }
                    .pickerStyle(.menu)

                    HStack {
                        Text(isSubtraction ? "Add" : "Remove")
                            .foregroundColor(.secondary)
                            .frame(width: 60, alignment: .leading)
                        Text(client.currencySymbol)
                            .foregroundColor(.secondary)
                        TextField("0.00", text: $adjustmentText)
                            .keyboardType(.decimalPad)
                    }
                }

                if amount > 0 {
                    Section(header: Text("Result")) {
                        HStack {
                            Text("New balance")
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(client.currencySymbol)\(resultingBalance, specifier: "%.2f")")
                                .fontWeight(.semibold)
                                .foregroundColor(resultingBalance > 0 ? .red : .green)
                        }
                    }
                }

                Section(header: Text("Note")) {
                    TextField("Reason for adjustment", text: $note)
                }
            }
            .navigationTitle("Edit Balance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .alert("Could not save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func save() {
        let payment      = MLPaymentObject()
        payment.clientId = client.clientId
        payment.note     = note.trimmingCharacters(in: .whitespaces)
        payment.paidAt   = Int64(Date().timeIntervalSince1970)
        payment.isAdjustment = true   // a correction, not money received

        // Subtracting means adding to what they owe (negative payment)
        // Adding means reducing what they owe (positive payment)
        payment.amount   = isSubtraction ? -amount : amount

        guard MLDatabaseBridge.insertPayment(payment) != nil else {
            errorMessage = MLDatabaseBridge.lastError()
            showError    = true
            return
        }

        onSave()
        dismiss()
    }
}
