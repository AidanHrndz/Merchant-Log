//
//  MLDatabase.hpp
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

#pragma once
#include "../Models/MLClient.hpp"
#include "../Models/MLTransaction.hpp"
#include "../Models/MLPayment.hpp"
#include "../Models/MLCategory.hpp"
#include <vector>
#include <string>
#include <cstdint>

struct sqlite3;

namespace ML {

class Database {
public:
    explicit Database(const std::string& dbPath);
    ~Database();

    Database(const Database&)            = delete;
    Database& operator=(const Database&) = delete;

    bool        isOpen()     const;
    std::string lastError()  const;

    // ── Clients ───────────────────────────────────────────────
    bool insertClient(Client& client);
    bool updateClient(const Client& client);
    bool archiveClient(int64_t clientId, bool archived);
    bool deleteClient(int64_t clientId);

    std::vector<Client> fetchClients(const std::string& nameFilter = "",
                                     const std::string& cityFilter = "",
                                     bool includeArchived = false);
    Client fetchClient(int64_t clientId);
    void   populateBalances(std::vector<Client>& clients);

    // ── Transactions ──────────────────────────────────────────
    bool insertTransaction(Transaction& txn);
    bool updateTransaction(const Transaction& txn);
    bool deleteTransaction(int64_t txnId);

    std::vector<Transaction> fetchTransactions(int64_t clientId);
    std::vector<Transaction> fetchTransactionsByCategory(int64_t categoryId);
    std::vector<Transaction> fetchOverdueTransactions();

    // ── Payments ──────────────────────────────────────────────
    bool insertPayment(Payment& payment);
    bool deletePayment(int64_t paymentId);

    std::vector<Payment> fetchPayments(int64_t clientId);

    // ── Categories ────────────────────────────────────────────
    bool insertCategory(Category& cat);
    bool updateCategory(const Category& cat);
    bool deleteCategory(int64_t catId);

    std::vector<Category> fetchAllCategories();

    // ── Analytics ─────────────────────────────────────────────
    double totalOutstandingAllClients();
    double totalCollectedThisMonth();
    int    countOverdueAccounts();

    // ── Debt aging ────────────────────────────────────────────
    static DebtAge computeDebtAge(int64_t oldestUnpaidTimestamp,
                                  int64_t nowTimestamp);

private:
    sqlite3*    db_   = nullptr;
    std::string error_;

    bool openOrCreate(const std::string& path);
    bool applySchema();
    bool exec(const std::string& sql);
    void beginTransaction();
    void commit();
    void rollback();
};

} // namespace ML
