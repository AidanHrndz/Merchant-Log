//
//  EditTransactionView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 7/2/26.
//

import SwiftUI

struct EditTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    let transaction: MLTransactionObject
    let client: MLClientObject
    var onSave: () -> Void

    @State private var itemDescription:    String = ""
    @State private var priceText:          String = ""
    @State private var quantityText:       String = ""
    @State private var selectedCategoryId: Int64  = 0
    @State private var categories:         [MLCategoryObject] = []
    @State private var hasDueDate:         Bool   = false
    @State private var dueDate:            Date   = Date()
    @State private var selectedPhoto:      UIImage? = nil
    @State private var savedPhotoPath:     String?  = nil
    @State private var showError:          Bool   = false
    @State private var errorMessage:       String = ""

    private var price:    Double { Double(priceText) ?? 0 }
    private var quantity: Int    { Int(quantityText) ?? 1 }
    private var total:    Double { price * Double(quantity) }
    private var canSave:  Bool   {
        !itemDescription.trimmingCharacters(in: .whitespaces).isEmpty && price > 0
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Item Details")) {
                    HStack {
                        Text("Item")
                            .foregroundColor(.secondary)
                            .frame(width: 70, alignment: .leading)
                        TextField("Description", text: $itemDescription)
                    }
                    HStack {
                        Text("Price")
                            .foregroundColor(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(client.currencySymbol)
                            .foregroundColor(.secondary)
                        TextField("0.00", text: $priceText)
                            .keyboardType(.decimalPad)
                    }
                    HStack {
                        Text("Qty")
                            .foregroundColor(.secondary)
                            .frame(width: 70, alignment: .leading)
                        TextField("1", text: $quantityText)
                            .keyboardType(.numberPad)
                    }
                    if price > 0 {
                        HStack {
                            Text("Total")
                                .foregroundColor(.secondary)
                                .frame(width: 70, alignment: .leading)
                            Text("\(client.currencySymbol)\(total, specifier: "%.2f")")
                                .fontWeight(.semibold)
                        }
                    }
                }

                Section(header: Text("Category")) {
                    if !categories.isEmpty {
                        Picker("Category", selection: $selectedCategoryId) {
                            Text("None").tag(Int64(0))
                            ForEach(categories, id: \.categoryId) { cat in
                                Text(cat.name).tag(cat.categoryId)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }

                Section(header: Text("Due Date")) {
                    Toggle("Set a due date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker(
                            "Due date",
                            selection: $dueDate,
                            displayedComponents: [.date]
                        )
                        .datePickerStyle(.graphical)
                    }
                }

                Section(header: Text("Photo")) {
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
            .navigationTitle("Edit Transaction")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { populateFields() }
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

    private func populateFields() {
        itemDescription    = transaction.itemDescription
        priceText          = String(format: "%.2f", transaction.price)
        quantityText       = "\(transaction.quantity)"
        selectedCategoryId = transaction.categoryId
        savedPhotoPath     = transaction.photoPath

        if transaction.dueDate > 0 {
            hasDueDate = true
            dueDate    = Date(timeIntervalSince1970: TimeInterval(transaction.dueDate))
        }

        if let path = transaction.photoPath {
            selectedPhoto = PhotoService.shared.loadPhoto(relativePath: path)
        }

        categories = MLDatabaseBridge.fetchAllCategories()
            as [MLCategoryObject]
    }

    private func save() {
        transaction.itemDescription = itemDescription.trimmingCharacters(in: .whitespaces)
        transaction.price           = price
        transaction.quantity        = Int32(quantity)
        transaction.categoryId      = selectedCategoryId
        transaction.photoPath       = savedPhotoPath
        transaction.dueDate         = hasDueDate
            ? Int64(dueDate.timeIntervalSince1970) : 0

        guard MLDatabaseBridge.updateTransaction(transaction) else {
            errorMessage = MLDatabaseBridge.lastError()
            showError    = true
            return
        }

        if hasDueDate {
            NotificationService.shared.scheduleDueDateReminder(
                transactionId:   transaction.transactionId,
                clientName:      client.name,
                itemDescription: transaction.itemDescription,
                amount:          transaction.totalValue,
                currencySymbol:  client.currencySymbol,
                dueDate:         dueDate
            )
        } else {
            NotificationService.shared.cancelReminder(
                for: transaction.transactionId
            )
        }

        onSave()
        dismiss()
    }
}
