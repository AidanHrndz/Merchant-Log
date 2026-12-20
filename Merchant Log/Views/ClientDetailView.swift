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
    @State private var photoToView:        PhotoRef?             = nil
    @State private var selectedTxn:        MLTransactionObject?  = nil
    @State private var showTxnActions:     Bool                  = false
    @State private var txnToDelete:        MLTransactionObject?  = nil
    @State private var showTxnDeleteConfirm: Bool                = false
    @State private var selectedPayment:    MLPaymentObject?      = nil
    @State private var showPaymentActions: Bool                  = false
    @State private var paymentToDelete:    MLPaymentObject?      = nil
    @State private var showPaymentDeleteConfirm: Bool            = false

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
        .fullScreenCover(item: $photoToView) { ref in
            PhotoViewer(path: ref.path)
        }
        // Tap a transaction: Edit / Delete
        .confirmationDialog("Transaction", isPresented: $showTxnActions,
                            titleVisibility: .visible, presenting: selectedTxn) { txn in
            Button("Edit") { transactionToEdit = txn }
            Button("Delete", role: .destructive) {
                txnToDelete = txn
                showTxnDeleteConfirm = true
            }
            Button("Cancel", role: .cancel) {}
        } message: { txn in
            Text(txn.itemDescription)
        }
        .alert("Delete Transaction?", isPresented: $showTxnDeleteConfirm) {
            Button("Delete", role: .destructive) {
                if let txn = txnToDelete { vm.deleteTransaction(txn) }
                txnToDelete = nil
            }
            Button("Cancel", role: .cancel) { txnToDelete = nil }
        } message: {
            Text("This lowers what the client owes by this amount. It cannot be undone.")
        }
        // Tap a payment: Delete
        .confirmationDialog("Payment", isPresented: $showPaymentActions,
                            titleVisibility: .visible, presenting: selectedPayment) { pay in
            Button("Delete", role: .destructive) {
                paymentToDelete = pay
                showPaymentDeleteConfirm = true
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Delete Payment?", isPresented: $showPaymentDeleteConfirm) {
            Button("Delete", role: .destructive) {
                if let pay = paymentToDelete { vm.deletePayment(pay) }
                paymentToDelete = nil
            }
            Button("Cancel", role: .cancel) { paymentToDelete = nil }
        } message: {
            Text("The balance goes back up by this amount. It cannot be undone.")
        }
    }

    //Balance header 

    private var balanceHeader: some View {
        VStack(spacing: 8) {
            ClientAvatar(name: vm.client.name, photoPath: vm.client.photoPath, tint: vm.client.statusColor, size: 72)
                .onTapGesture {
                    if let path = vm.client.photoPath, !path.isEmpty {
                        photoToView = PhotoRef(path: path)
                    }
                }
                .padding(.bottom, 4)
            Text("Outstanding Balance")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text("\(vm.client.currencySymbol)\(vm.client.outstandingBalance, specifier: "%.2f")")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .foregroundColor(vm.client.outstandingBalance > 0 ? .red : .green)

            // Green / yellow / red by last payment (only while they owe money)
            if vm.client.outstandingBalance > 0 {
                Label(vm.client.lastPaymentText, systemImage: "clock")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(vm.client.statusColor)
            }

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

            // Category filter chips (only categories this client has sales in)
            if !vm.usedCategories.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(label: Text("All"), id: 0)
                        ForEach(vm.usedCategories, id: \.categoryId) { cat in
                            categoryChip(label: Text(cat.name), id: cat.categoryId)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }

            if vm.filteredTransactions.isEmpty {
                emptyMessage(
                    icon: vm.isFiltering ? "magnifyingglass" : "cart",
                    title: vm.isFiltering ? "No results" : "No transactions",
                    subtitle: vm.isFiltering
                        ? "Try a different search term"
                        : "Tap the cart button to add one"
                )
            } else {
                ForEach(vm.filteredTransactions, id: \.transactionId) { txn in
                    transactionRow(txn)
                    Divider().padding(.leading, 16)
                }
                Text("Tap a row to edit or delete")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 10)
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
                        .onTapGesture { photoToView = PhotoRef(path: path) }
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
        // swipeActions only work inside a List; these rows live in a ScrollView, so
        // a tap opens an Edit / Delete menu instead.
        .contentShape(Rectangle())
        .onTapGesture {
            selectedTxn    = txn
            showTxnActions = true
        }
    }

    private func categoryChip(label: Text, id: Int64) -> some View {
        let selected = vm.categoryFilter == id
        return Button {
            vm.categoryFilter = id
        } label: {
            label
                .font(.caption)
                .fontWeight(.medium)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? Color.green : Color(.secondarySystemBackground))
                .foregroundColor(selected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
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
                Text("Tap a row to delete")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 10)
            }
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding()
    }

    private func paymentRow(_ pay: MLPaymentObject) -> some View {
        HStack(spacing: 14) {
            Image(systemName: pay.isAdjustment ? "slider.horizontal.3" : "checkmark.circle.fill")
                .foregroundColor(pay.isAdjustment ? .orange : .green)
                .font(.title3)

            VStack(alignment: .leading, spacing: 4) {
                Text(pay.note.isEmpty ? "Payment received" : pay.note)
                    .font(.body)
                    .foregroundColor(pay.note.isEmpty ? .secondary : .primary)
                HStack(spacing: 6) {
                    Text(dateString(pay.paidAt))
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if pay.isAdjustment {
                        Text("Adjustment")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundColor(.orange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.15))
                            .clipShape(Capsule())
                    }
                }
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
                        .onTapGesture { photoToView = PhotoRef(path: path) }
                }
                // Payments show "+" (money received). Adjustments show their effect on
                // what the client owes: "−" lowers the balance, "+" raises it.
                let sign = pay.isAdjustment ? (pay.amount >= 0 ? "−" : "+") : "+"
                Text("\(sign)\(vm.client.currencySymbol)\(abs(pay.amount), specifier: "%.2f")")
                    .fontWeight(.semibold)
                    .foregroundColor(pay.isAdjustment ? .orange : .green)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            selectedPayment    = pay
            showPaymentActions = true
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
