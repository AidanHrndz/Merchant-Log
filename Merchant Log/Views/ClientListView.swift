//
//  ClientListView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

//import SwiftUI
//
//struct ClientListView: View {
//    var body: some View {
//        NavigationView {
//            Text("Clients coming in Section 6")
//                .navigationTitle("Clients")
//        }
//    }
//}

import SwiftUI

struct ClientListView: View {
    @StateObject private var vm = ClientListVM()
    @State private var showAddClient  = false
    @State private var quickAddClient: MLClientObject? = nil

    var body: some View {
        NavigationView {
            Group {
                if vm.clients.isEmpty {
                    emptyState
                } else {
                    clientList
                }
            }
            .navigationTitle("Clients")
            .searchable(text: $vm.searchName, prompt: "Search by name")
            .onChange(of: vm.searchName) { vm.load() }
            .onChange(of: vm.searchCity) { vm.load() }
            .onAppear { vm.load() }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    NavigationLink(destination: ArchiveView()) {
                        Image(systemName: "archivebox")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAddClient = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                }
            }
            .sheet(isPresented: $showAddClient) {
                AddClientView { vm.load() }
            }
            .sheet(item: $quickAddClient) { client in
                QuickAddView(client: client) { vm.load() }
            }
        }
    }

    // ── Empty state ───────────────────────────────────────────────────────────

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2")
                .font(.system(size: 56))
                .foregroundColor(.secondary)
            Text("No clients yet")
                .font(.title3)
                .fontWeight(.medium)
            Text("Tap + to add your first client")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Button {
                showAddClient = true
            } label: {
                Label("Add Client", systemImage: "plus")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.green)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }
            .padding(.top, 4)
        }
        .padding()
    }

    // ── Client list ───────────────────────────────────────────────────────────

    private var clientList: some View {
        VStack(spacing: 0) {
            // City filter bar
            HStack {
                Image(systemName: "mappin.circle")
                    .foregroundColor(.secondary)
                TextField("Filter by city", text: $vm.searchCity)
                    .autocorrectionDisabled()
                if !vm.searchCity.isEmpty {
                    Button {
                        vm.searchCity = ""
                        vm.load()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemBackground))

            List {
                ForEach(vm.clients, id: \.clientId) { client in
                    HStack(spacing: 0) {
                        // Tapping the row opens the profile
                        NavigationLink(destination: ClientDetailView(client: client)) {
                            clientRow(client)
                        }

                        // Quick add + button on the right
                        Button {
                            quickAddClient = client
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.green)
                                .padding(.leading, 8)
                        }
                        .buttonStyle(.plain)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            vm.delete(client)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        Button {
                            vm.archive(client)
                        } label: {
                            Label("Archive", systemImage: "archivebox")
                        }
                        .tint(.orange)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    // ── Single row ────────────────────────────────────────────────────────────

    private func clientRow(_ client: MLClientObject) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(debtAgeColor(client.debtAge).opacity(0.15))
                Text(initials(client.name))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(debtAgeColor(client.debtAge))
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text(client.name)
                    .font(.body)
                    .fontWeight(.medium)
                if !client.city.isEmpty {
                    Text(client.city)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("\(client.currencySymbol)\(client.outstandingBalance, specifier: "%.2f")")
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundColor(client.outstandingBalance > 0 ? .red : .green)
                debtAgeBadge(client.debtAge)
            }
        }
        .padding(.vertical, 4)
    }

    // ── Debt age helpers ──────────────────────────────────────────────────────

    private func debtAgeColor(_ age: MLDebtAge) -> Color {
        switch age.rawValue {
        case 0:  return .green
        case 1:  return .orange
        case 2:  return .red
        default: return .green
        }
    }

    @ViewBuilder
    private func debtAgeBadge(_ age: MLDebtAge) -> some View {
        switch age.rawValue {
        case 1:
            Text("30+ days")
                .font(.caption2)
                .fontWeight(.medium)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.orange.opacity(0.15))
                .foregroundColor(.orange)
                .clipShape(Capsule())
        case 2:
            Text("60+ days")
                .font(.caption2)
                .fontWeight(.medium)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.red.opacity(0.15))
                .foregroundColor(.red)
                .clipShape(Capsule())
        default:
            EmptyView()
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

// Make MLClientObject usable with .sheet(item:)
extension MLClientObject: Identifiable {
    public var id: Int64 { clientId }
}
