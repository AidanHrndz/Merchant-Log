//
//  AddPaymentView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import SwiftUI

struct AddPaymentView: View {
    @Environment(\.dismiss) private var dismiss
    let client: MLClientObject
    var onSave: () -> Void

    @State private var amountText: String   = ""
    @State private var note: String         = ""
    @State private var showError: Bool      = false
    @State private var errorMessage: String = ""
    @State private var showOverpayAlert: Bool = false
    @State private var selectedPhoto: UIImage? = nil
    @State private var savedPhotoPath: String? = nil

    private var amount: Double { Double(amountText) ?? 0 }
    private var canSave: Bool  { amount > 0 }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Payment Amount")) {
                    HStack {
                        Text(client.currencySymbol)
                            .foregroundColor(.secondary)
                            .font(.title3)
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.title3)
                    }
                    .padding(.vertical, 4)
                }

                Section(header: Text("Outstanding Balance")) {
                    HStack {
                        Text("Currently owed")
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(client.currencySymbol)\(client.outstandingBalance, specifier: "%.2f")")
                            .fontWeight(.semibold)
                            .foregroundColor(client.outstandingBalance > 0 ? .red : .green)
                    }
                    if amount > 0 {
                        HStack {
                            Text("After this payment")
                                .foregroundColor(.secondary)
                            Spacer()
                            let remaining = client.outstandingBalance - amount
                            Text("\(client.currencySymbol)\(remaining, specifier: "%.2f")")
                                .fontWeight(.semibold)
                                .foregroundColor(remaining <= 0 ? .green : .red)
                        }
                    }
                }

                Section(header: Text("Note (Optional)")) {
                    TextEditor(text: $note)
                        .frame(minHeight: 80)
                        .overlay(
                            Group {
                                if note.isEmpty {
                                    Text("e.g. Partial payment after delivery")
                                        .foregroundColor(.secondary.opacity(0.6))
                                        .padding(.top, 8)
                                        .padding(.leading, 4)
                                        .allowsHitTesting(false)
                                }
                            },
                            alignment: .topLeading
                        )
                }

                Section(header: Text("Photo (Optional)")) {
                    PhotoPickerView(
                        selectedImage: $selectedPhoto,
                        existingPath: savedPhotoPath
                    ) { path in
                        savedPhotoPath = path
                    } onPhotoRemoved: {
                        savedPhotoPath = nil
                    }
                }
            }
            .navigationTitle("Add Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { checkAndSave() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .alert("Overpayment", isPresented: $showOverpayAlert) {
                Button("Save Anyway") { save() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This payment exceeds the outstanding balance of \(client.currencySymbol)\(client.outstandingBalance, specifier: "%.2f"). Do you want to save it anyway?")
            }
            .alert("Could not save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func checkAndSave() {
        if amount > client.outstandingBalance && client.outstandingBalance > 0 {
            showOverpayAlert = true
        } else {
            save()
        }
    }

    private func save() {
        let payment          = MLPaymentObject()
        payment.clientId     = client.clientId
        payment.amount       = amount
        payment.note         = note.trimmingCharacters(in: .whitespaces)
        payment.paidAt       = Int64(Date().timeIntervalSince1970)
        payment.photoPath    = savedPhotoPath

        guard MLDatabaseBridge.insertPayment(payment) != nil else {
            errorMessage = MLDatabaseBridge.lastError()
            showError    = true
            return
        }

        onSave()
        dismiss()
    }
}
