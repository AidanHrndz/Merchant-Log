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

struct CurrencyTotal {
    std::string symbol;
    double      outstanding        = 0.0;
    double      collectedThisMonth = 0.0;
};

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
    // Totals are per currency: adding $ and pesos together is meaningless.
    // outstanding  = sum of positive balances of ACTIVE (non-archived) clients
    // collectedThisMonth = real payments only (corrections excluded), all clients
    std::vector<CurrencyTotal> analyticsByCurrency();
    // Sums of the above across currencies. Only meaningful if every client
    // uses one currency; the UI should use analyticsByCurrency() instead.
    double totalOutstandingAllClients();
    double totalCollectedThisMonth();
    // Active clients that still owe money AND have an unpaid transaction past due.
    int    countOverdueAccounts();

    // ── Backup ────────────────────────────────────────────────
    // Writes a complete, consistent copy of the database to `path` (any existing
    // file there is replaced). Safe while the app is running, WAL included.
    bool backupTo(const std::string& path);

    // ── Payment status (green / yellow / red) ─────────────────
    // Days since the last real payment. Thresholds: <=7 green, <=14 yellow, else red.
    static constexpr int kGreenMaxDays  = 7;
    static constexpr int kYellowMaxDays = 14;

    // balance <= 0           -> Current (owes nothing, nothing to chase)
    // else reference date is the last real payment, or if the client never paid,
    // the date they started owing (owingSince).
    static DebtAge computePaymentStatus(int64_t lastPaymentAt,
                                        int64_t owingSince,
                                        double  balance,
                                        int64_t now);

    // Total rows changed since this database was opened. Goes up whenever anything
    // is saved; the auto-backup uses it to know whether there is something new.
    int64_t changeCount() const;

private:
    sqlite3*    db_   = nullptr;
    std::string error_;

    bool openOrCreate(const std::string& path);
    bool applySchema();
    bool migrateIfNeeded();
    bool columnExists(const std::string& table, const std::string& column);

    // Result of walking a client's ledger (see computeAging in the .cpp).
    struct Aging {
        double  totalOwed        = 0.0;
        double  totalPaid        = 0.0;
        int64_t oldestUnpaidAt   = 0;     // 0 = nothing unpaid
        int64_t lastPaymentAt    = 0;     // newest real (non-adjustment) payment, 0 = never
        bool    hasPastDueUnpaid = false; // an unpaid transaction is past its due date
        double  balance() const { return totalOwed - totalPaid; }
    };
    Aging computeAging(int64_t clientId, int64_t now);
    bool exec(const std::string& sql);
    void beginTransaction();
    void commit();
    void rollback();
};

} // namespace ML
