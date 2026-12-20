//
//  ClientDetailView.swift
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/26/26.
//

import SwiftUI

struct ClientDetailView: View {
    @StateObject private var vm: ClientDetailVM
    @State private var showAddPayment:     Bool                  = false
    @State private var showAddTransaction: Bool                  = false
    @State private var showEditClient:     Bool                  = false
    @State private var transactionToEdit:  MLTransactionObject?  = nil
    @State private var selectedTab:        Int                   = 0
    @State private var showShareSheet:     Bool                  = false
    @State private var shareItems:         [Any]                 = []
    @State private var showEditBalance: Bool = false
    @State private var showTransactionSearch: Bool = false

    init(client: MLClientObject) {
        _vm = StateObject(wrappedValue: ClientDetailVM(client: client))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                balanceHeader
                tabPicker
                switch selectedTab {
                case 0: transactionsTab
                case 1: paymentsTab
                case 2: infoTab
                default: EmptyView()
                }
            }
        }
        .navigationTitle(vm.client.name)
        .navigationBarTitleDisplayMode(.large)
        .onAppear { vm.load() }
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        showEditClient = true
                    } label: {
                        Label("Edit Client", systemImage: "pencil")
                    }
                    Button {
                        showEditBalance = true
                    } label: {
                        Label("Edit Balance", systemImage: "scalemass")
                    }

                    Divider()

                    Button {
                        exportPDF()
                    } label: {
                        Label("Share Statement (PDF)", systemImage: "doc.richtext")
                    }
                    Button {
                        exportCSV()
                    } label: {
                        Label("Export CSV", systemImage: "tablecells")
                    }
                    if !vm.client.phone.isEmpty {
                        Button {
                            sendSMS()
                        } label: {
                            Label("Send SMS Reminder", systemImage: "message")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                Button {
                    withAnimation {
                        showTransactionSearch.toggle()
                        if !showTransactionSearch {
                            vm.searchText = ""
                        }
                    }
                } label: {
                    Image(systemName: showTransactionSearch
                          ? "magnifyingglass.circle.fill"
                          : "magnifyingglass")
                        .foregroundColor(showTransactionSearch ? .green : .primary)
                }

                Button {
                    showAddTransaction = true
                } label: {
                    Image(systemName: "cart.badge.plus")
                }

                Button {
                    showAddPayment = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundColor(.green)
                }
            }
        }
        .sheet(isPresented: $showAddPayment) {
            AddPaymentView(client: vm.client) { vm.load() }
        }
        .sheet(isPresented: $showAddTransaction) {
            AddTransactionView(client: vm.client) { vm.load() }
        }
        .sheet(isPresented: $showEditClient) {
            EditClientView(client: vm.client) { vm.load() }
        }
        .sheet(item: $transactionToEdit) { txn in
            EditTransactionView(
                transaction: txn,
                client: vm.client
            ) { vm.load() }
        }
        .sheet(isPresented: $showShareSheet) {
            ShareSheet(items: shareItems)
        }
        .sheet(isPresented: $showEditBalance) {
            EditBalanceView(client: vm.client) { vm.load() }
        }
    }

    //Balance header 

    private var balanceHeader: some View {
        VStack(spacing: 8) {
            Text("Outstanding Balance")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text("\(vm.client.currencySymbol)\(vm.client.outstandingBalance, specifier: "%.2f")")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .foregroundColor(vm.client.outstandingBalance > 0 ? .red : .green)

            HStack(spacing: 20) {
                VStack {
                    Text("Total Owed")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(vm.client.currencySymbol)\(vm.client.totalOwed, specifier: "%.2f")")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                Divider().frame(height: 30)
                VStack {
                    Text("Total Paid")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(vm.client.currencySymbol)\(vm.client.totalPaid, specifier: "%.2f")")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
            }
            .padding(.top, 4)
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    //Tab picker
    private var tabPicker: some View {
        Picker("Tab", selection: $selectedTab) {
            Text("Transactions").tag(0)
            Text("Payments").tag(1)
            Text("Info").tag(2)
        }
        .pickerStyle(.segmented)
        .padding()
        .background(Color(.systemGroupedBackground))
    }

    //Transactions tab

    private var transactionsTab: some View {
        LazyVStack(spacing: 0) {
            // Search bar — visible when toggled
            if showTransactionSearch {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search transactions", text: $vm.searchText)
                        .autocorrectionDisabled()
                    if !vm.searchText.isEmpty {
                        Button {
                            vm.searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 4)
            }

            if vm.filteredTransactions.isEmpty {
                emptyMessage(
                    icon: vm.searchText.isEmpty ? "cart" : "magnifyingglass",
                    title: vm.searchText.isEmpty ? "No transactions" : "No results",
                    subtitle: vm.searchText.isEmpty
                        ? "Tap the cart button to add one"
                        : "Try a different search term"
                )
            } else {
                ForEach(vm.filteredTransactions, id: \.transactionId) { txn in
                    transactionRow(txn)
                    Divider().padding(.leading, 16)
                }
            }
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private func transactionRow(_ txn: MLTransactionObject) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(txn.itemDescription)
                    .font(.body)
                    .fontWeight(.medium)
                HStack(spacing: 6) {
                    if txn.categoryId > 0 {
                        Text(vm.categoryName(for: txn.categoryId))
                            .font(.caption)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(.blue)
                            .clipShape(Capsule())
                    }
                    Text(dateString(txn.deliveredAt))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 10) {
                if let path = txn.photoPath,
                   let thumb = PhotoService.shared.thumbnail(relativePath: path) {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(vm.client.currencySymbol)\(txn.totalValue, specifier: "%.2f")")
                        .fontWeight(.semibold)
                        .foregroundColor(.red)
                    if txn.quantity > 1 {
                        Text("qty \(txn.quantity)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .swipeActions(edge: .leading) {
            Button {
                transactionToEdit = txn
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            .tint(.blue)
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                vm.deleteTransaction(txn)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    //Payments tab

    private var paymentsTab: some View {
        LazyVStack(spacing: 0) {
            if vm.payments.isEmpty {
                emptyMessage(
                    icon: "dollarsign.circle",
                    title: "No payments yet",
                    subtitle: "Tap + to record a payment"
                )
            } else {
                ForEach(vm.payments, id: \.paymentId) { pay in
                    paymentRow(pay)
                    Divider().padding(.leading, 16)
                }
            }
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private func paymentRow(_ pay: MLPaymentObject) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
                .font(.title3)

            VStack(alignment: .leading, spacing: 4) {
                Text(pay.note.isEmpty ? "Payment received" : pay.note)
                    .font(.body)
                    .foregroundColor(pay.note.isEmpty ? .secondary : .primary)
                Text(dateString(pay.paidAt))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            HStack(spacing: 10) {
                if let path = pay.photoPath,
                   let thumb = PhotoService.shared.thumbnail(relativePath: path) {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 40, height: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                Text("+\(vm.client.currencySymbol)\(pay.amount, specifier: "%.2f")")
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                vm.deletePayment(pay)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    //Info tab

    private var infoTab: some View {
        VStack(spacing: 0) {
            infoRow(label: "Phone",   value: vm.client.phone)
            Divider().padding(.leading, 16)
            infoRow(label: "City",    value: vm.client.city)
            Divider().padding(.leading, 16)
            infoRow(label: "Address", value: vm.client.address)
            Divider().padding(.leading, 16)
            infoRow(label: "Notes",   value: vm.client.notes)
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(width: 70, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .font(.subheadline)
                .foregroundColor(value.isEmpty ? .secondary : .primary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    //Export actions
    private func exportPDF() {
        guard let url = SharingService.shared.generateStatementPDF(
            client:       vm.client,
            transactions: vm.transactions,
            payments:     vm.payments,
            categories:   vm.categories
        ) else { return }
        shareItems     = [url]
        showShareSheet = true
    }

    private func exportCSV() {
        guard let url = SharingService.shared.generateCSV(
            client:       vm.client,
            transactions: vm.transactions,
            payments:     vm.payments,
            categories:   vm.categories
        ) else { return }
        shareItems     = [url]
        showShareSheet = true
    }

    private func sendSMS() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root  = scene.windows.first?.rootViewController else { return }
        SharingService.shared.sendSMSReminder(
            to:             vm.client.phone,
            clientName:     vm.client.name,
            outstanding:    vm.client.outstandingBalance,
            currencySymbol: vm.client.currencySymbol,
            from:           root
        )
    }

    //Helpers

    private func emptyMessage(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 36))
                .foregroundColor(.secondary)
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
            Text(subtitle)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(40)
        .frame(maxWidth: .infinity)
    }

    private func dateString(_ timestamp: Int64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let f    = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: date)
    }
}

//Extensions

extension MLTransactionObject: Identifiable {
    public var id: Int64 { transactionId }
}

//ShareSheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(
        _ uiViewController: UIActivityViewController,
        context: Context
    ) {}
}
