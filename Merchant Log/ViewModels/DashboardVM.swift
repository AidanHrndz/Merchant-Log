//
//  DashboardVM.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import Foundation
import Combine

class DashboardVM: ObservableObject {
    @Published var totalOutstanding: Double  = 0
    @Published var collectedThisMonth: Double = 0
    @Published var overdueCount: Int         = 0
    @Published var currentClients: [MLClientObject]  = []
    @Published var warningClients: [MLClientObject]  = []
    @Published var overdueClients: [MLClientObject]  = []

    func load() {
        let analytics = MLDatabaseBridge.fetchAnalytics()
        totalOutstanding   = analytics.totalOutstanding
        collectedThisMonth = analytics.collectedThisMonth
        overdueCount       = Int(analytics.overdueCount)

        let all = MLDatabaseBridge.fetchClients(
            withName: "",
            city: "",
            includeArchived: false
        )

        currentClients = all.filter { $0.debtAge.rawValue == 0 && $0.outstandingBalance > 0 }
        warningClients = all.filter { $0.debtAge.rawValue == 1 }
        overdueClients = all.filter { $0.debtAge.rawValue == 2 }
    }
}
