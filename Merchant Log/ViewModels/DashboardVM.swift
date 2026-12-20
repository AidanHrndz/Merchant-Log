//
//  DashboardVM.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import Foundation
import Combine

class DashboardVM: ObservableObject {
    // One entry per currency in use, so $ and pesos are never added together.
    @Published var currencyTotals: [MLCurrencyTotalObject] = []
    @Published var overdueCount: Int = 0
    @Published var currentClients: [MLClientObject]  = []
    @Published var warningClients: [MLClientObject]  = []
    @Published var overdueClients: [MLClientObject]  = []

    func load() {
        currencyTotals = MLDatabaseBridge.fetchCurrencyTotals()
        overdueCount   = Int(MLDatabaseBridge.fetchAnalytics().overdueCount)

        let all = MLDatabaseBridge.fetchClients(
            withName: "",
            city: "",
            includeArchived: false
        )

        // Only clients who actually owe money belong in a debt-age bucket.
        let owing = all.filter { $0.outstandingBalance > 0 }
        currentClients = owing.filter { $0.debtAge.rawValue == 0 }
        warningClients = owing.filter { $0.debtAge.rawValue == 1 }
        overdueClients = owing.filter { $0.debtAge.rawValue == 2 }
    }
}
