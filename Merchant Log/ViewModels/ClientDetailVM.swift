//
//  ClientDetailVM.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import Foundation
import Combine

class ClientDetailVM: ObservableObject {
    @Published var client:       MLClientObject
    @Published var transactions: [MLTransactionObject] = []
    @Published var payments:     [MLPaymentObject]     = []
    @Published var categories:   [MLCategoryObject]    = []
    @Published var searchText:   String                = ""
    /// 0 = show every category; otherwise only transactions of this category.
    @Published var categoryFilter: Int64               = 0

    init(client: MLClientObject) {
        self.client = client
    }

    func load() {
        let clientId = client.clientId

        if let fresh = MLDatabaseBridge.fetchClient(byId: clientId) {
            client = fresh
        }

        transactions = MLDatabaseBridge.fetchTransactions(forClient: clientId)
            as? [MLTransactionObject] ?? []

        payments = MLDatabaseBridge.fetchPayments(forClient: clientId)
            as? [MLPaymentObject] ?? []

        categories = MLDatabaseBridge.fetchAllCategories()
            as? [MLCategoryObject] ?? []
    }

    // Filtered transactions based on search text
    var filteredTransactions: [MLTransactionObject] {
        var base = transactions
        if categoryFilter != 0 {
            base = base.filter { $0.categoryId == categoryFilter }
        }
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else {
            return base
        }
        let query = searchText.lowercased()
        return base.filter { txn in
            txn.itemDescription.lowercased().contains(query) ||
            categoryName(for: txn.categoryId).lowercased().contains(query)
        }
    }

    /// True while a search or category filter is narrowing the list.
    var isFiltering: Bool {
        categoryFilter != 0 || !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Only the categories this client actually has transactions in (filter chips).
    var usedCategories: [MLCategoryObject] {
        let ids = Set(transactions.map { $0.categoryId })
        return categories.filter { ids.contains($0.categoryId) }
    }

    func deleteTransaction(_ txn: MLTransactionObject) {
        NotificationService.shared.cancelReminder(for: txn.transactionId)
        if let path = txn.photoPath, !path.isEmpty {
            PhotoService.shared.deletePhoto(relativePath: path)
        }
        MLDatabaseBridge.deleteTransaction(txn.transactionId)
        load()
    }

    func deletePayment(_ pay: MLPaymentObject) {
        if let path = pay.photoPath, !path.isEmpty {
            PhotoService.shared.deletePhoto(relativePath: path)
        }
        MLDatabaseBridge.deletePayment(pay.paymentId)
        load()
    }

    func categoryName(for id: Int64) -> String {
        categories.first(where: { $0.categoryId == id })?.name ?? ""
    }
}
