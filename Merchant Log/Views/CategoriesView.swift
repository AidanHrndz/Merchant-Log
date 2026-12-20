//
//  CategoriesView.swift
//  Merchant Log
//
//  Lists every category with how many sales it has and their value per currency.
//  Tap a category to see all its transactions across all clients
//  ("show all transactions for rice"). Swipe to rename or delete.
//  Deleting a category does NOT delete transactions; they just become uncategorized.
//

import SwiftUI

struct CategoriesView: View {
    @State private var rows: [CategoryRow]          = []
    @State private var categoryToRename: MLCategoryObject? = nil
    @State private var renameText: String           = ""
    @State private var showRename: Bool             = false
    @State private var categoryToDelete: MLCategoryObject? = nil
    @State private var showDeleteConfirm: Bool      = false
    @State private var errorMessage: String         = ""
    @State private var showError: Bool              = false

    struct CategoryRow: Identifiable {
        let category: MLCategoryObject
        let count: Int
        let totalsText: String
        var id: Int64 { category.categoryId }
    }

    var body: some View {
        NavigationView {
            Group {
                if rows.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "tag")
                            .font(.system(size: 52))
                            .foregroundColor(.secondary)
                        Text("No categories yet")
                            .font(.title3).fontWeight(.medium)
                        Text("Create one when you add a transaction")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                } else {
                    List {
                        ForEach(rows) { row in
                            NavigationLink(destination: CategoryTransactionsView(category: row.category)) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(row.category.name)
                                        .fontWeight(.medium)
                                    Text(row.count == 1
                                         ? String(localized: "1 transaction")
                                         : String(localized: "\(row.count) transactions"))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    if !row.totalsText.isEmpty {
                                        Text(row.totalsText)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    categoryToDelete  = row.category
                                    showDeleteConfirm = true
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    categoryToRename = row.category
                                    renameText       = row.category.name
                                    showRename       = true
                                } label: {
                                    Label("Rename", systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Categories")
            .onAppear { load() }
            .alert("Rename Category", isPresented: $showRename) {
                TextField("Name", text: $renameText)
                Button("Save") { rename() }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Delete Category?", isPresented: $showDeleteConfirm) {
                Button("Delete", role: .destructive) { deleteCategory() }
                Button("Cancel", role: .cancel) { categoryToDelete = nil }
            } message: {
                Text("Transactions in this category are kept, but become uncategorized.")
            }
            .alert("Could not save", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    // ── Data ──────────────────────────────────────────────────────────────────

    private func load() {
        let categories = MLDatabaseBridge.fetchAllCategories() as? [MLCategoryObject] ?? []
        var currencyOfClient: [Int64: String] = [:]
        var built: [CategoryRow] = []

        for category in categories {
            let txns = MLDatabaseBridge.fetchTransactions(forCategory: category.categoryId)
                as? [MLTransactionObject] ?? []

            var totals: [String: Double] = [:]
            for txn in txns {
                if currencyOfClient[txn.clientId] == nil {
                    currencyOfClient[txn.clientId] =
                        MLDatabaseBridge.fetchClient(byId: txn.clientId)?.currencySymbol ?? "$"
                }
                let symbol = currencyOfClient[txn.clientId] ?? "$"
                totals[symbol, default: 0] += txn.totalValue
            }
            let text = totals.keys.sorted()
                .map { "\($0)\(String(format: "%.2f", totals[$0] ?? 0))" }
                .joined(separator: "  ·  ")
            built.append(CategoryRow(category: category, count: txns.count, totalsText: text))
        }
        rows = built
    }

    private func rename() {
        let name = renameText.trimmingCharacters(in: .whitespaces)
        guard let category = categoryToRename, !name.isEmpty else { return }
        category.name = name
        if !MLDatabaseBridge.updateCategory(category) {
            errorMessage = MLDatabaseBridge.lastError()
            showError    = true
        }
        categoryToRename = nil
        load()
    }

    private func deleteCategory() {
        if let category = categoryToDelete {
            MLDatabaseBridge.deleteCategory(category.categoryId)
        }
        categoryToDelete = nil
        load()
    }
}

// ── All transactions in one category ─────────────────────────────────────────

struct CategoryTransactionsView: View {
    let category: MLCategoryObject
    @State private var entries: [Entry] = []

    struct Entry: Identifiable {
        let txn: MLTransactionObject
        let client: MLClientObject
        var id: Int64 { txn.transactionId }
    }

    var body: some View {
        Group {
            if entries.isEmpty {
                Text("No transactions in this category")
                    .foregroundColor(.secondary)
            } else {
                List(entries) { entry in
                    NavigationLink(destination: ClientDetailView(client: entry.client)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.txn.itemDescription)
                                    .fontWeight(.medium)
                                Text(entry.client.name)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(dateString(entry.txn.deliveredAt))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text("\(entry.client.currencySymbol)\(entry.txn.totalValue, specifier: "%.2f")")
                                .fontWeight(.semibold)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { load() }
    }

    private func load() {
        let txns = MLDatabaseBridge.fetchTransactions(forCategory: category.categoryId)
            as? [MLTransactionObject] ?? []
        var clients: [Int64: MLClientObject] = [:]
        var built: [Entry] = []
        for txn in txns {
            if clients[txn.clientId] == nil {
                clients[txn.clientId] = MLDatabaseBridge.fetchClient(byId: txn.clientId)
            }
            if let client = clients[txn.clientId] {
                built.append(Entry(txn: txn, client: client))
            }
        }
        entries = built
    }

    private func dateString(_ timestamp: Int64) -> String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(timestamp)))
    }
}
