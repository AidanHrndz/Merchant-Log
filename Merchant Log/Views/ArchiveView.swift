//
//  ArchiveView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 6/3/26.
//

import SwiftUI

struct ArchiveView: View {
    @StateObject private var vm = ClientListVM()
    @State private var showingRestoreAlert = false
    @State private var clientToRestore: MLClientObject?

    var body: some View {
        Group {
            if vm.clients.isEmpty {
                emptyState
            } else {
                clientList
            }
        }
        .navigationTitle("Archived Clients")
        .navigationBarTitleDisplayMode(.large)
        .onAppear { loadArchived() }
        .alert("Restore Client", isPresented: $showingRestoreAlert) {
            Button("Restore") {
                if let client = clientToRestore {
                    restore(client)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let client = clientToRestore {
                Text("Move \(client.name) back to your active client list?")
            }
        }
    }

    // ── Empty state ───────────────────────────────────────────────────────────

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "archivebox")
                .font(.system(size: 56))
                .foregroundColor(.secondary)
            Text("No archived clients")
                .font(.title3)
                .fontWeight(.medium)
            Text("Swipe left on a client in your main list to archive them")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .padding()
    }

    // ── Client list ───────────────────────────────────────────────────────────

    private var clientList: some View {
        List {
            ForEach(vm.clients, id: \.clientId) { client in
                archivedRow(client)
                    .swipeActions(edge: .leading) {
                        Button {
                            clientToRestore    = client
                            showingRestoreAlert = true
                        } label: {
                            Label("Restore", systemImage: "arrow.uturn.backward")
                        }
                        .tint(.green)
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            vm.delete(client)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func archivedRow(_ client: MLClientObject) -> some View {
        HStack(spacing: 14) {
            // Avatar
            ZStack {
                Circle()
                    .fill(Color.secondary.opacity(0.15))
                Text(initials(client.name))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text(client.name)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                if !client.city.isEmpty {
                    Text(client.city)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("\(client.currencySymbol)\(client.outstandingBalance, specifier: "%.2f")")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                Text("Archived")
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .foregroundColor(.secondary)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
    }

    // ── Actions ───────────────────────────────────────────────────────────────

//    private func loadArchived() {
//        let all = MLDatabaseBridge.fetchClients(
//            withName: "",
//            city: "",
//            includeArchived: true
//        )
//
//        vm.clients = all.filter { $0.isArchived }
//    }
//
//    private func restore(_ client: MLClientObject) {
//        // Call bridge directly — bypasses ClientListVM entirely
//        let success = MLDatabaseBridge.archiveClient(client.clientId, archived: false)
//        print("[Archive] clientId=\(client.clientId) isArchived=\(client.isArchived) success=\(success) error=\(MLDatabaseBridge.lastError())")
//
//        // Force UI refresh
//        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
//            loadArchived()
//        }
//    }
    private func loadArchived() {
        vm.clients = MLDatabaseBridge.fetchClients(
            withName: "",
            city: "",
            includeArchived: true
        )
    }

    private func restore(_ client: MLClientObject) {
        MLDatabaseBridge.archiveClient(client.clientId, archived: false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            loadArchived()
        }
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(separator: " ")
        switch parts.count {
        case 0:  return "?"
        case 1:  return String(parts[0].prefix(1)).uppercased()
        default: return (String(parts[0].prefix(1)) + String(parts[1].prefix(1))).uppercased()
        }
    }
}
