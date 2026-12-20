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
    @State private var selectedPhoto: UIImage?   = nil
    @State private var savedPhotoPath: String?   = nil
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

                // ── Photo ─────────────────────────────────────────
                Section(header: Text("Photo (Optional)")) {
                    PhotoPickerView(
                        selectedImage: $selectedPhoto,
                        existingPath: savedPhotoPath
                    ) { path in
                        savedPhotoPath = path
                    } onPhotoRemoved: {
                        savedPhotoPath = nil
                    }
                }

                // ── Currency ──────────────────────────────────────
                Section(header: Text("Currency")) {
                Picker("Currency", selection: $currencySymbol) {
                        ForEach(Currency.all, id: \.symbol) { currency in
                            HStack {
                                Text(currency.symbol)
                                    .fontWeight(.semibold)
                                    .frame(width: 30)
                                Text(currency.name)
                                    .foregroundColor(.secondary)
                            }
                            .tag(currency.symbol)
                        }
                    }
                    .pickerStyle(.menu)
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
                    Button("Cancel") {
                        // Don't leave a photo file behind for a client that was never saved.
                        if let path = savedPhotoPath {
                            PhotoService.shared.deletePhoto(relativePath: path)
                        }
                        dismiss()
                    }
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
    
    struct Currency {
        let symbol: String
        let name:   String

        static let all: [Currency] = [
            Currency(symbol: "$",  name: "US Dollar"),
            Currency(symbol: "€",  name: "Euro"),
            Currency(symbol: "£",  name: "British Pound"),
            Currency(symbol: "¥",  name: "Japanese Yen"),
            Currency(symbol: "₱",  name: "Philippine Peso"),
            Currency(symbol: "₩",  name: "South Korean Won"),
            Currency(symbol: "₹",  name: "Indian Rupee"),
            Currency(symbol: "₺",  name: "Turkish Lira"),
            Currency(symbol: "₴",  name: "Ukrainian Hryvnia"),
            Currency(symbol: "R$", name: "Brazilian Real"),
            Currency(symbol: "MX$",name: "Mexican Peso"),
            Currency(symbol: "C$", name: "Canadian Dollar"),
            Currency(symbol: "A$", name: "Australian Dollar"),
            Currency(symbol: "CHF",name: "Swiss Franc"),
            Currency(symbol: "kr", name: "Swedish Krona"),
            Currency(symbol: "zł", name: "Polish Zloty"),
            Currency(symbol: "Kč", name: "Czech Koruna"),
            Currency(symbol: "Rp", name: "Indonesian Rupiah"),
            Currency(symbol: "₦",  name: "Nigerian Naira"),
            Currency(symbol: "KSh",name: "Kenyan Shilling"),
            Currency(symbol: "EGP",name: "Egyptian Pound"),
            Currency(symbol: "AED",name: "UAE Dirham"),
            Currency(symbol: "SAR",name: "Saudi Riyal"),
            Currency(symbol: "HK$",name: "Hong Kong Dollar"),
            Currency(symbol: "SGD",name: "Singapore Dollar"),
        ]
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
        client.photoPath    = savedPhotoPath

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
