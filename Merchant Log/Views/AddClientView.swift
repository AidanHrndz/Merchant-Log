//
//  AddClientView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import SwiftUI

struct AddClientView: View {
    @Environment(\.dismiss) private var dismiss
    var onSave: () -> Void

    @State private var name: String          = ""
    @State private var city: String          = ""
    @State private var address: String       = ""
    @State private var phone: String         = ""
    @State private var notes: String         = ""
    @State private var currencySymbol: String = "$"
    @State private var showError: Bool       = false
    @State private var errorMessage: String  = ""

    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationView {
            Form {
                // ── Basic info ────────────────────────────────────
                Section(header: Text("Client Info")) {
                    HStack {
                        Text("Name")
                            .foregroundColor(.secondary)
                            .frame(width: 80, alignment: .leading)
                        TextField("Required", text: $name)
                    }
                    HStack {
                        Text("City")
                            .foregroundColor(.secondary)
                            .frame(width: 80, alignment: .leading)
                        TextField("Optional", text: $city)
                    }
                    HStack {
                        Text("Address")
                            .foregroundColor(.secondary)
                            .frame(width: 80, alignment: .leading)
                        TextField("Optional", text: $address)
                    }
                    HStack {
                        Text("Phone")
                            .foregroundColor(.secondary)
                            .frame(width: 80, alignment: .leading)
                        TextField("Optional", text: $phone)
                            .keyboardType(.phonePad)
                    }
                }

                // ── Currency ──────────────────────────────────────
                Section(header: Text("Currency")) {
                    HStack {
                        Text("Symbol")
                            .foregroundColor(.secondary)
                            .frame(width: 80, alignment: .leading)
                        TextField("$", text: $currencySymbol)
                            .frame(width: 50)
                    }
                }

                // ── Notes ─────────────────────────────────────────
                Section(header: Text("Notes")) {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                }
            }
            .navigationTitle("New Client")
            .navigationBarTitleDisplayMode(.inline)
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

    private func save() {
        let client          = MLClientObject()
        client.name         = name.trimmingCharacters(in: .whitespaces)
        client.city         = city.trimmingCharacters(in: .whitespaces)
        client.address      = address.trimmingCharacters(in: .whitespaces)
        client.phone        = phone.trimmingCharacters(in: .whitespaces)
        client.notes        = notes.trimmingCharacters(in: .whitespaces)
        client.currencySymbol = currencySymbol.isEmpty ? "$" : currencySymbol
        client.isArchived   = false

        guard let saved = MLDatabaseBridge.insertClient(client) else {
            errorMessage = MLDatabaseBridge.lastError()
            showError    = true
            return
        }

        print("[AddClient] Saved client id=\(saved.clientId) name=\(saved.name)")
        onSave()
        dismiss()
    }
}
