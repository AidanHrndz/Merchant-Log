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
            // Total outstanding: one line per currency, never mixed
            currencyCard(
                title: "Total Outstanding",
                icon: "dollarsign.circle.fill",
                lines: vm.currencyTotals.map { (symbol: $0.symbol, amount: $0.outstanding) },
                color: .red
            )

            // Collected + overdue side by side
            HStack(alignment: .top, spacing: 12) {
                currencyCard(
                    title: "Collected This Month",
                    icon: "arrow.down.circle.fill",
                    lines: vm.currencyTotals.map { (symbol: $0.symbol, amount: $0.collectedThisMonth) },
                    color: .green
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

    // Card listing an amount per currency. Zero amounts are shown in green/secondary
    // so "Total Outstanding" reads as good news when nobody owes anything.
    private func currencyCard(
        title: LocalizedStringKey,
        icon: String,
        lines: [(symbol: String, amount: Double)],
        color: Color
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 28))
                .foregroundColor(color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                if lines.isEmpty {
                    Text(formattedAmount(0, symbol: "$"))
                        .font(.title3).fontWeight(.bold)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        Text(formattedAmount(line.amount, symbol: line.symbol))
                            .font(lines.count == 1 ? .title3 : .headline)
                            .fontWeight(.bold)
                            .foregroundColor(line.amount > 0 ? color : .secondary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .frame(maxWidth: .infinity)
    }

    private func statCard(
        title: LocalizedStringKey,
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
            Text("Payment Status")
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
                        title: "No payment in over 14 days",
                        clients: vm.overdueClients,
                        color: .red
                    )
                }
                // Warning bucket
                if !vm.warningClients.isEmpty {
                    debtBucket(
                        title: "Last payment 8–14 days ago",
                        clients: vm.warningClients,
                        color: .orange
                    )
                }
                // Current bucket
                if !vm.currentClients.isEmpty {
                    debtBucket(
                        title: "Paid in the last 7 days",
                        clients: vm.currentClients,
                        color: .green
                    )
                }
                Text("Only clients who owe money are listed. The color follows the date of their last payment.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func debtBucket(
        title: LocalizedStringKey,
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
                            Text([client.city, client.lastPaymentText]
                                    .filter { !$0.isEmpty }
                                    .joined(separator: " · "))
                                .font(.caption)
                                .foregroundColor(.secondary)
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

    private func formattedAmount(_ amount: Double, symbol: String) -> String {
        "\(symbol)\(String(format: "%.2f", amount))"
    }
}
