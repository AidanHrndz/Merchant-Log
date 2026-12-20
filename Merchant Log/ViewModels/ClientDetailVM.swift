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
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else {
            return transactions
        }
        let query = searchText.lowercased()
        return transactions.filter { txn in
            txn.itemDescription.lowercased().contains(query) ||
            categoryName(for: txn.categoryId).lowercased().contains(query)
        }
    }

    func deleteTransaction(_ txn: MLTransactionObject) {
        MLDatabaseBridge.deleteTransaction(txn.transactionId)
        load()
    }

    func deletePayment(_ pay: MLPaymentObject) {
        MLDatabaseBridge.deletePayment(pay.paymentId)
        load()
    }

    func categoryName(for id: Int64) -> String {
        categories.first(where: { $0.categoryId == id })?.name ?? ""
    }
}
