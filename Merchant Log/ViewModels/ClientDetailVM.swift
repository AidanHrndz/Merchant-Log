//
//  ClientDetailVM.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import Foundation
import Combine

class ClientDetailVM: ObservableObject {
    @Published var client: MLClientObject
    @Published var transactions: [MLTransactionObject] = []
    @Published var payments: [MLPaymentObject] = []
    @Published var categories: [MLCategoryObject] = []

    init(client: MLClientObject) {
        self.client = client
    }

    func load() {
        let clientId = client.clientId

        // Refresh client so balance is always current
        if let fresh = MLDatabaseBridge.fetchClient(byId: clientId) {
            client = fresh
        }

        transactions = MLDatabaseBridge.fetchTransactions(forClient: clientId)

        payments = MLDatabaseBridge.fetchPayments(forClient: clientId)

        categories = MLDatabaseBridge.fetchAllCategories()
    }

    func deleteTransaction(_ txn: MLTransactionObject) {
        MLDatabaseBridge.deleteTransaction(txn.transactionId)
        load()
    }

    func deletePayment(_ pay: MLPaymentObject) {
        MLDatabaseBridge.deletePayment(pay.paymentId)
        load()
    }

    // Category name lookup
    func categoryName(for id: Int64) -> String {
        categories.first(where: { $0.categoryId == id })?.name ?? "Uncategorized"
    }
}
