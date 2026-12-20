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

    /// Permanently deletes a client AND everything attached to them:
    /// transactions, payments (database cascade), scheduled reminders and photo files.
    /// Callers must confirm with the user first; this cannot be undone.
    func delete(_ client: MLClientObject) {
        ClientCleanup.removeFilesAndReminders(forClientId: client.clientId,
                                              profilePhotoPath: client.photoPath)
        MLDatabaseBridge.deleteClient(client.clientId)
        load()
    }
}
