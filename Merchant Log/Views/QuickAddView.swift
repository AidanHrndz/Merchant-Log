//
//  QuickAddView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 7/2/26.
//

import SwiftUI

struct QuickAddView: View {
    @Environment(\.dismiss) private var dismiss
    let client: MLClientObject
    var onSave: () -> Void

    @State private var itemDescription:    String             = ""
    @State private var priceText:          String             = ""
    @State private var quantityText:       String             = "1"
    @State private var selectedCategoryId: Int64              = 0
    @State private var categories:         [MLCategoryObject] = []
    @State private var newCategoryName:    String             = ""
    @State private var showAddCategory:    Bool               = false
    @State private var hasDueDate:         Bool               = false
    @State private var dueDate:            Date               = Date().addingTimeInterval(86400 * 7)
    @State private var showError:          Bool               = false
    @State private var errorMessage:       String             = ""

    private var price:    Double { Double(priceText) ?? 0 }
    private var quantity: Int    { Int(quantityText) ?? 1 }
    private var total:    Double { price * Double(quantity) }
    private var canSave:  Bool   {
        !itemDescription.trimmingCharacters(in: .whitespaces).isEmpty && price > 0
    }

    var body: some View {
        NavigationView {
            Form {
                // Client banner
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Color.green.opacity(0.15))
                            Text(initials(client.name))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.green)
                        }
                        .frame(width: 36, height: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(client.name)
                                .fontWeight(.medium)
                            Text("Balance: \(client.currencySymbol)\(client.outstandingBalance, specifier: "%.2f")")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section(header: Text("Item Details")) {
                    HStack {
                        Text("Item")
                            .foregroundColor(.secondary)
                            .frame(width: 70, alignment: .leading)
                        TextField("e.g. Rice, Repair", text: $itemDescription)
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
                    if categories.isEmpty {
                        Text("No categories yet")
                            .foregroundColor(.secondary)
                            .font(.subheadline)
                    } else {
                        Picker("Category", selection: $selectedCategoryId) {
                            Text("None").tag(Int64(0))
                            ForEach(categories, id: \.categoryId) { cat in
                                Text(cat.name).tag(cat.categoryId)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    Button {
                        showAddCategory = true
                    } label: {
                        Label("Add Category", systemImage: "plus")
                            .font(.subheadline)
                    }
                }

                Section(header: Text("Due Date")) {
                    Toggle("Set a due date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker(
                            "Due date",
                            selection: $dueDate,
                            in: Date()...,
                            displayedComponents: [.date]
                        )
                        .datePickerStyle(.graphical)
                    }
                }
            }
            .navigationTitle("Add Transaction")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { loadCategories() }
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
            .alert("New Category", isPresented: $showAddCategory) {
                TextField("Category name", text: $newCategoryName)
                Button("Add") { saveCategory() }
                Button("Cancel", role: .cancel) { newCategoryName = "" }
            } message: {
                Text("Enter a name for the new category.")
            }
            .alert("Could not save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func loadCategories() {
        categories = MLDatabaseBridge.fetchAllCategories()
            as? [MLCategoryObject] ?? []
    }

    /// Creates the category and selects it for this transaction.
    /// If a category with that name already exists, just selects it.
    private func saveCategory() {
        let trimmed = newCategoryName.trimmingCharacters(in: .whitespaces)
        newCategoryName = ""
        guard !trimmed.isEmpty else { return }

        if let existing = categories.first(where: {
            $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }) {
            selectedCategoryId = existing.categoryId
            return
        }

        let cat      = MLCategoryObject()
        cat.name     = trimmed
        cat.colorHex = "#378ADD"
        if let saved = MLDatabaseBridge.insertCategory(cat) {
            loadCategories()
            selectedCategoryId = saved.categoryId
        } else {
            errorMessage = MLDatabaseBridge.lastError()
            showError    = true
        }
    }

    private func save() {
        let txn             = MLTransactionObject()
        txn.clientId        = client.clientId
        txn.itemDescription = itemDescription.trimmingCharacters(in: .whitespaces)
        txn.price           = price
        txn.quantity        = Int32(quantity)
        txn.categoryId      = selectedCategoryId
        txn.deliveredAt     = Int64(Date().timeIntervalSince1970)
        txn.createdAt       = Int64(Date().timeIntervalSince1970)
        txn.dueDate         = hasDueDate ? Int64(dueDate.timeIntervalSince1970) : 0

        guard let saved = MLDatabaseBridge.insertTransaction(txn) else {
            errorMessage = MLDatabaseBridge.lastError()
            showError    = true
            return
        }

        if hasDueDate {
            NotificationService.shared.scheduleDueDateReminder(
                transactionId:   saved.transactionId,
                clientName:      client.name,
                itemDescription: txn.itemDescription,
                amount:          txn.totalValue,
                currencySymbol:  client.currencySymbol,
                dueDate:         dueDate
            )
        }

        onSave()
        dismiss()
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(separator: " ")
        switch parts.count {
        case 0:  return "?"
        case 1:  return String(parts[0].prefix(1)).uppercased()
        default: return (String(parts[0].prefix(1)) + String(parts[1].prefix(1))).uppercased()
        }
    }
}
