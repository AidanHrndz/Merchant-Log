//
//  ClientListVM.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import Foundation
import Combine

class ClientListVM: ObservableObject {
    @Published var clients: [MLClientObject] = []
    @Published var searchName: String = ""
    @Published var searchCity: String = ""
    @Published var showArchived: Bool = false

    func load() {
        clients = MLDatabaseBridge.fetchClients(
            withName: searchName,
            city: searchCity,
            //includeArchived: showArchived
            includeArchived: false
        )
    }

    func archive(_ client: MLClientObject) {
        MLDatabaseBridge.archiveClient(client.clientId, archived: true)
        load()
    }

    func delete(_ client: MLClientObject) {
        MLDatabaseBridge.deleteClient(client.clientId)
        load()
    }
}
