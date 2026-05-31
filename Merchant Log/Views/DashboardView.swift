//
//  Dashboard.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

//import SwiftUI
//
//struct DashboardView: View {
//    var body: some View {
//        NavigationView {
//            Text("Dashboard coming in Section 8")
//                .navigationTitle("Dashboard")
//        }
//    }
//}

import SwiftUI

struct DashboardView: View {
    @StateObject private var vm = DashboardVM()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    summaryCards
                    debtAgeSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Dashboard")
            .onAppear { vm.load() }
        }
    }

    // ── Summary cards ─────────────────────────────────────────────────────────

    private var summaryCards: some View {
        VStack(spacing: 12) {
            // Total outstanding — full width
            statCard(
                title: "Total Outstanding",
                value: formattedAmount(vm.totalOutstanding),
                icon: "dollarsign.circle.fill",
                color: vm.totalOutstanding > 0 ? .red : .green,
                fullWidth: true
            )

            // Collected + overdue side by side
            HStack(spacing: 12) {
                statCard(
                    title: "Collected This Month",
                    value: formattedAmount(vm.collectedThisMonth),
                    icon: "arrow.down.circle.fill",
                    color: .green,
                    fullWidth: false
                )
                statCard(
                    title: "Overdue Accounts",
                    value: "\(vm.overdueCount)",
                    icon: "exclamationmark.circle.fill",
                    color: vm.overdueCount > 0 ? .red : .secondary,
                    fullWidth: false
                )
            }
        }
    }

    private func statCard(
        title: String,
        value: String,
        icon: String,
        color: Color,
        fullWidth: Bool
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 28))
                .foregroundColor(color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(fullWidth ? .title : .title3)
                    .fontWeight(.bold)
                    .foregroundColor(color)
            }
            Spacer()
        }
        .padding(16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .frame(maxWidth: fullWidth ? .infinity : nil)
        .frame(minWidth: 0, maxWidth: fullWidth ? .infinity : .infinity)
    }

    // ── Debt age breakdown ────────────────────────────────────────────────────

    private var debtAgeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Debt Age Breakdown")
                .font(.headline)
                .padding(.horizontal, 4)

            if vm.overdueClients.isEmpty && vm.warningClients.isEmpty && vm.currentClients.isEmpty {
                Text("No outstanding balances")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(32)
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                // Overdue bucket
                if !vm.overdueClients.isEmpty {
                    debtBucket(
                        title: "60+ Days Overdue",
                        clients: vm.overdueClients,
                        color: .red
                    )
                }
                // Warning bucket
                if !vm.warningClients.isEmpty {
                    debtBucket(
                        title: "30–60 Days",
                        clients: vm.warningClients,
                        color: .orange
                    )
                }
                // Current bucket
                if !vm.currentClients.isEmpty {
                    debtBucket(
                        title: "Under 30 Days",
                        clients: vm.currentClients,
                        color: .green
                    )
                }
            }
        }
    }

    private func debtBucket(
        title: String,
        clients: [MLClientObject],
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Bucket header
            HStack {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(color)
                Spacer()
                Text("\(clients.count) client\(clients.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(color.opacity(0.08))

            // Client rows
            ForEach(clients, id: \.clientId) { client in
                NavigationLink(destination: ClientDetailView(client: client)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(client.name)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            if !client.city.isEmpty {
                                Text(client.city)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        Text("\(client.currencySymbol)\(client.outstandingBalance, specifier: "%.2f")")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(color)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
                if client.clientId != clients.last?.clientId {
                    Divider().padding(.leading, 14)
                }
            }
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private func formattedAmount(_ amount: Double) -> String {
        String(format: "$%.2f", amount)
    }
}
