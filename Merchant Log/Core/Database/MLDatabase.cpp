//
//  MLDatabase.cpp
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//
#include "MLDatabase.hpp"
#include "MLSchema.hpp"
#include <sqlite3.h>
#include <chrono>
#include <stdexcept>
#include <ctime>

namespace ML {

// ── Helpers ───────────────────────────────────────────────────────────────────

static int64_t nowUnix() {
    using namespace std::chrono;
    return duration_cast<seconds>(system_clock::now().time_since_epoch()).count();
}

static int daysBetween(int64_t earlier, int64_t later) {
    int64_t diff = later - earlier;
    return static_cast<int>(diff / 86400);
}

// ── Lifecycle ─────────────────────────────────────────────────────────────────

Database::Database(const std::string& dbPath) {
    if (!openOrCreate(dbPath))
        throw std::runtime_error("MLDatabase: failed to open: " + error_);
}

Database::~Database() {
    if (db_) { sqlite3_close(db_); db_ = nullptr; }
}

bool Database::isOpen()    const { return db_ != nullptr; }
std::string Database::lastError() const { return error_; }

bool Database::openOrCreate(const std::string& path) {
    int rc = sqlite3_open(path.c_str(), &db_);
    if (rc != SQLITE_OK) { error_ = sqlite3_errmsg(db_); return false; }
    exec("PRAGMA journal_mode=WAL;");
    exec("PRAGMA foreign_keys=ON;");
    return applySchema();
}

bool Database::applySchema() {
    beginTransaction();
    bool ok = exec(kCreateMeta)
           && exec(kCreateClients)
           && exec(kCreateCategories)
           && exec(kCreateTransactions)
           && exec(kCreatePayments);
    if (ok) {
        exec("INSERT OR IGNORE INTO meta(key,value) VALUES('schema_version','"
             + std::to_string(kCurrentSchemaVersion) + "');");
        commit();
    } else {
        rollback();
    }
    return ok;
}

bool Database::exec(const std::string& sql) {
    char* errMsg = nullptr;
    int rc = sqlite3_exec(db_, sql.c_str(), nullptr, nullptr, &errMsg);
    if (rc != SQLITE_OK) {
        error_ = errMsg ? errMsg : "unknown error";
        sqlite3_free(errMsg);
        return false;
    }
    return true;
}

void Database::beginTransaction() { exec("BEGIN;"); }
void Database::commit()           { exec("COMMIT;"); }
void Database::rollback()         { exec("ROLLBACK;"); }

// ── Debt aging ────────────────────────────────────────────────────────────────

DebtAge Database::computeDebtAge(int64_t oldestUnpaid, int64_t now) {
    if (oldestUnpaid == 0) return DebtAge::Current;
    int days = daysBetween(oldestUnpaid, now);
    if (days <= 30) return DebtAge::Current;
    if (days <= 60) return DebtAge::Warning;
    return DebtAge::Overdue;
}

// ── Clients ───────────────────────────────────────────────────────────────────

bool Database::insertClient(Client& client) {
    client.createdAt = nowUnix();
    const char* sql =
        "INSERT INTO clients(name,city,address,phone,photo_path,"
        "currency_symbol,notes,is_archived,created_at) "
        "VALUES(?,?,?,?,?,?,?,?,?);";
    sqlite3_stmt* stmt = nullptr;
    if (sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr) != SQLITE_OK) {
        error_ = sqlite3_errmsg(db_); return false;
    }
    sqlite3_bind_text(stmt,  1, client.name.c_str(),           -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  2, client.city.c_str(),           -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  3, client.address.c_str(),        -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  4, client.phone.c_str(),          -1, SQLITE_TRANSIENT);
    client.photoPath.empty()
        ? sqlite3_bind_null(stmt, 5)
        : sqlite3_bind_text(stmt, 5, client.photoPath.c_str(), -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  6, client.currencySymbol.c_str(), -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  7, client.notes.c_str(),          -1, SQLITE_TRANSIENT);
    sqlite3_bind_int(stmt,   8, client.isArchived ? 1 : 0);
    sqlite3_bind_int64(stmt, 9, client.createdAt);

    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (ok) client.id = sqlite3_last_insert_rowid(db_);
    else    error_    = sqlite3_errmsg(db_);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::updateClient(const Client& client) {
    const char* sql =
        "UPDATE clients SET name=?,city=?,address=?,phone=?,photo_path=?,"
        "currency_symbol=?,notes=?,is_archived=? WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    if (sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr) != SQLITE_OK) {
        error_ = sqlite3_errmsg(db_); return false;
    }
    sqlite3_bind_text(stmt,  1, client.name.c_str(),           -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  2, client.city.c_str(),           -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  3, client.address.c_str(),        -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  4, client.phone.c_str(),          -1, SQLITE_TRANSIENT);
    client.photoPath.empty()
        ? sqlite3_bind_null(stmt, 5)
        : sqlite3_bind_text(stmt, 5, client.photoPath.c_str(), -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  6, client.currencySymbol.c_str(), -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  7, client.notes.c_str(),          -1, SQLITE_TRANSIENT);
    sqlite3_bind_int(stmt,   8, client.isArchived ? 1 : 0);
    sqlite3_bind_int64(stmt, 9, client.id);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (!ok) error_ = sqlite3_errmsg(db_);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::archiveClient(int64_t clientId, bool archived) {
    const char* sql = "UPDATE clients SET is_archived=? WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int(stmt,   1, archived ? 1 : 0);
    sqlite3_bind_int64(stmt, 2, clientId);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::deleteClient(int64_t clientId) {
    const char* sql = "DELETE FROM clients WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, clientId);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    sqlite3_finalize(stmt);
    return ok;
}

static Client clientFromStmt(sqlite3_stmt* stmt) {
    Client c;
    auto text = [&](int i) -> std::string {
        auto* t = reinterpret_cast<const char*>(sqlite3_column_text(stmt, i));
        return t ? t : "";
    };
    c.id             = sqlite3_column_int64(stmt, 0);
    c.name           = text(1);
    c.city           = text(2);
    c.address        = text(3);
    c.phone          = text(4);
    c.photoPath      = text(5);
    c.currencySymbol = text(6);
    c.notes          = text(7);
    c.isArchived     = sqlite3_column_int(stmt, 8) != 0;
    c.createdAt      = sqlite3_column_int64(stmt, 9);
    return c;
}

//std::vector<Client> Database::fetchClients(const std::string& nameFilter,
//                                            const std::string& cityFilter,
//                                            bool includeArchived) {
//    std::string sql =
//        "SELECT id,name,city,address,phone,photo_path,currency_symbol,"
//        "notes,is_archived,created_at FROM clients WHERE 1=1";
//    if (!includeArchived)    sql += " AND is_archived=0";
//    if (!nameFilter.empty()) sql += " AND name LIKE ?";
//    if (!cityFilter.empty()) sql += " AND city LIKE ?";
//    sql += " ORDER BY name ASC;";
//
//    sqlite3_stmt* stmt = nullptr;
//    sqlite3_prepare_v2(db_, sql.c_str(), -1, &stmt, nullptr);
//
//    int idx = 1;
//    std::string namePat = "%" + nameFilter + "%";
//    std::string cityPat = "%" + cityFilter + "%";
//    if (!nameFilter.empty()) sqlite3_bind_text(stmt, idx++, namePat.c_str(), -1, SQLITE_TRANSIENT);
//    if (!cityFilter.empty()) sqlite3_bind_text(stmt, idx++, cityPat.c_str(), -1, SQLITE_TRANSIENT);
//
//    std::vector<Client> results;
//    while (sqlite3_step(stmt) == SQLITE_ROW)
//        results.push_back(clientFromStmt(stmt));
//    sqlite3_finalize(stmt);
//    return results;
//}
std::vector<Client> Database::fetchClients(const std::string& nameFilter,
                                            const std::string& cityFilter,
                                            bool includeArchived) {
    std::string sql =
        "SELECT id,name,city,address,phone,photo_path,currency_symbol,"
        "notes,is_archived,created_at FROM clients WHERE ";

    // Key fix: never mix archived and active in one query
    if (includeArchived) {
        sql += "is_archived=1";          // archived view: ONLY archived
    } else {
        sql += "is_archived=0";          // main list: ONLY active
    }

    if (!nameFilter.empty()) sql += " AND name LIKE ?";
    if (!cityFilter.empty()) sql += " AND city LIKE ?";
    sql += " ORDER BY name ASC;";

    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql.c_str(), -1, &stmt, nullptr);

    int idx = 1;
    std::string namePat = "%" + nameFilter + "%";
    std::string cityPat = "%" + cityFilter + "%";
    if (!nameFilter.empty())
        sqlite3_bind_text(stmt, idx++, namePat.c_str(), -1, SQLITE_TRANSIENT);
    if (!cityFilter.empty())
        sqlite3_bind_text(stmt, idx++, cityPat.c_str(), -1, SQLITE_TRANSIENT);

    std::vector<Client> results;
    while (sqlite3_step(stmt) == SQLITE_ROW)
        results.push_back(clientFromStmt(stmt));
    sqlite3_finalize(stmt);
    return results;
}

Client Database::fetchClient(int64_t clientId) {
    const char* sql =
        "SELECT id,name,city,address,phone,photo_path,currency_symbol,"
        "notes,is_archived,created_at FROM clients WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, clientId);
    Client c;
    if (sqlite3_step(stmt) == SQLITE_ROW) c = clientFromStmt(stmt);
    sqlite3_finalize(stmt);
    return c;
}

void Database::populateBalances(std::vector<Client>& clients) {
    int64_t now = nowUnix();
    for (auto& c : clients) {
        {
            const char* sql =
                "SELECT COALESCE(SUM(price*quantity),0) FROM transactions WHERE client_id=?;";
            sqlite3_stmt* stmt = nullptr;
            sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
            sqlite3_bind_int64(stmt, 1, c.id);
            if (sqlite3_step(stmt) == SQLITE_ROW)
                c.totalOwed = sqlite3_column_double(stmt, 0);
            sqlite3_finalize(stmt);
        }
        {
            const char* sql =
                "SELECT COALESCE(SUM(amount),0) FROM payments WHERE client_id=?;";
            sqlite3_stmt* stmt = nullptr;
            sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
            sqlite3_bind_int64(stmt, 1, c.id);
            if (sqlite3_step(stmt) == SQLITE_ROW)
                c.totalPaid = sqlite3_column_double(stmt, 0);
            sqlite3_finalize(stmt);
        }
        {
            const char* sql =
                "SELECT MIN(delivered_at) FROM transactions WHERE client_id=? "
                "AND (price*quantity) > ("
                "    SELECT COALESCE(SUM(p.amount),0) FROM payments p "
                "    WHERE p.transaction_id=transactions.id"
                ");";
            sqlite3_stmt* stmt = nullptr;
            sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
            sqlite3_bind_int64(stmt, 1, c.id);
            if (sqlite3_step(stmt) == SQLITE_ROW)
                c.oldestUnpaidAt = sqlite3_column_int64(stmt, 0);
            sqlite3_finalize(stmt);
        }
        c.debtAge = computeDebtAge(c.oldestUnpaidAt, now);
    }
}

// ── Transactions ──────────────────────────────────────────────────────────────

bool Database::insertTransaction(Transaction& txn) {
    txn.createdAt = nowUnix();
    const char* sql =
        "INSERT INTO transactions(client_id,category_id,item_description,"
        "price,quantity,photo_path,delivered_at,due_date,created_at) "
        "VALUES(?,?,?,?,?,?,?,?,?);";
    sqlite3_stmt* stmt = nullptr;
    if (sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr) != SQLITE_OK) {
        error_ = sqlite3_errmsg(db_); return false;
    }
    sqlite3_bind_int64(stmt, 1, txn.clientId);
    txn.categoryId
        ? sqlite3_bind_int64(stmt, 2, *txn.categoryId)
        : sqlite3_bind_null(stmt,  2);
    sqlite3_bind_text(stmt,   3, txn.itemDescription.c_str(), -1, SQLITE_TRANSIENT);
    sqlite3_bind_double(stmt, 4, txn.price);
    sqlite3_bind_int(stmt,    5, txn.quantity);
    (txn.photoPath && !txn.photoPath->empty())
        ? sqlite3_bind_text(stmt, 6, txn.photoPath->c_str(), -1, SQLITE_TRANSIENT)
        : sqlite3_bind_null(stmt, 6);
    sqlite3_bind_int64(stmt,  7, txn.deliveredAt);
    txn.dueDate
        ? sqlite3_bind_int64(stmt, 8, *txn.dueDate)
        : sqlite3_bind_null(stmt,  8);
    sqlite3_bind_int64(stmt,  9, txn.createdAt);

    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (ok) txn.id = sqlite3_last_insert_rowid(db_);
    else    error_ = sqlite3_errmsg(db_);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::updateTransaction(const Transaction& txn) {
    const char* sql =
        "UPDATE transactions SET category_id=?,item_description=?,price=?,"
        "quantity=?,photo_path=?,delivered_at=?,due_date=? WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    if (sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr) != SQLITE_OK) {
        error_ = sqlite3_errmsg(db_); return false;
    }
    txn.categoryId
        ? sqlite3_bind_int64(stmt, 1, *txn.categoryId)
        : sqlite3_bind_null(stmt,  1);
    sqlite3_bind_text(stmt,   2, txn.itemDescription.c_str(), -1, SQLITE_TRANSIENT);
    sqlite3_bind_double(stmt, 3, txn.price);
    sqlite3_bind_int(stmt,    4, txn.quantity);
    (txn.photoPath && !txn.photoPath->empty())
        ? sqlite3_bind_text(stmt, 5, txn.photoPath->c_str(), -1, SQLITE_TRANSIENT)
        : sqlite3_bind_null(stmt, 5);
    sqlite3_bind_int64(stmt,  6, txn.deliveredAt);
    txn.dueDate
        ? sqlite3_bind_int64(stmt, 7, *txn.dueDate)
        : sqlite3_bind_null(stmt,  7);
    sqlite3_bind_int64(stmt,  8, txn.id);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (!ok) error_ = sqlite3_errmsg(db_);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::deleteTransaction(int64_t txnId) {
    const char* sql = "DELETE FROM transactions WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, txnId);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    sqlite3_finalize(stmt);
    return ok;
}

static Transaction txnFromStmt(sqlite3_stmt* stmt) {
    Transaction t;
    auto text = [&](int i) -> std::string {
        auto* s = reinterpret_cast<const char*>(sqlite3_column_text(stmt, i));
        return s ? s : "";
    };
    t.id              = sqlite3_column_int64(stmt, 0);
    t.clientId        = sqlite3_column_int64(stmt, 1);
    if (sqlite3_column_type(stmt, 2) != SQLITE_NULL)
        t.categoryId  = sqlite3_column_int64(stmt, 2);
    t.itemDescription = text(3);
    t.price           = sqlite3_column_double(stmt, 4);
    t.quantity        = sqlite3_column_int(stmt, 5);
    if (sqlite3_column_type(stmt, 6) != SQLITE_NULL) {
        std::string p = text(6);
        if (!p.empty()) t.photoPath = p;
    }
    t.deliveredAt     = sqlite3_column_int64(stmt, 7);
    if (sqlite3_column_type(stmt, 8) != SQLITE_NULL)
        t.dueDate     = sqlite3_column_int64(stmt, 8);
    t.createdAt       = sqlite3_column_int64(stmt, 9);
    return t;
}

std::vector<Transaction> Database::fetchTransactions(int64_t clientId) {
    const char* sql =
        "SELECT id,client_id,category_id,item_description,price,quantity,"
        "photo_path,delivered_at,due_date,created_at "
        "FROM transactions WHERE client_id=? ORDER BY delivered_at DESC;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, clientId);
    std::vector<Transaction> results;
    while (sqlite3_step(stmt) == SQLITE_ROW)
        results.push_back(txnFromStmt(stmt));
    sqlite3_finalize(stmt);
    return results;
}

std::vector<Transaction> Database::fetchTransactionsByCategory(int64_t categoryId) {
    const char* sql =
        "SELECT id,client_id,category_id,item_description,price,quantity,"
        "photo_path,delivered_at,due_date,created_at "
        "FROM transactions WHERE category_id=? ORDER BY delivered_at DESC;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, categoryId);
    std::vector<Transaction> results;
    while (sqlite3_step(stmt) == SQLITE_ROW)
        results.push_back(txnFromStmt(stmt));
    sqlite3_finalize(stmt);
    return results;
}

std::vector<Transaction> Database::fetchOverdueTransactions() {
    int64_t now = nowUnix();
    const char* sql =
        "SELECT id,client_id,category_id,item_description,price,quantity,"
        "photo_path,delivered_at,due_date,created_at "
        "FROM transactions WHERE due_date IS NOT NULL AND due_date < ? "
        "ORDER BY due_date ASC;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, now);
    std::vector<Transaction> results;
    while (sqlite3_step(stmt) == SQLITE_ROW)
        results.push_back(txnFromStmt(stmt));
    sqlite3_finalize(stmt);
    return results;
}

// ── Payments ──────────────────────────────────────────────────────────────────

bool Database::insertPayment(Payment& payment) {
    if (payment.paidAt == 0) payment.paidAt = nowUnix();
    const char* sql =
        "INSERT INTO payments(client_id,transaction_id,amount,note,photo_path,paid_at) "
        "VALUES(?,?,?,?,?,?);";
    sqlite3_stmt* stmt = nullptr;
    if (sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr) != SQLITE_OK) {
        error_ = sqlite3_errmsg(db_); return false;
    }
    sqlite3_bind_int64(stmt,  1, payment.clientId);
    payment.transactionId
        ? sqlite3_bind_int64(stmt, 2, *payment.transactionId)
        : sqlite3_bind_null(stmt,  2);
    sqlite3_bind_double(stmt, 3, payment.amount);
    sqlite3_bind_text(stmt,   4, payment.note.c_str(), -1, SQLITE_TRANSIENT);
    (payment.photoPath && !payment.photoPath->empty())
        ? sqlite3_bind_text(stmt, 5, payment.photoPath->c_str(), -1, SQLITE_TRANSIENT)
        : sqlite3_bind_null(stmt, 5);
    sqlite3_bind_int64(stmt,  6, payment.paidAt);

    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (ok) payment.id = sqlite3_last_insert_rowid(db_);
    else    error_     = sqlite3_errmsg(db_);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::deletePayment(int64_t paymentId) {
    const char* sql = "DELETE FROM payments WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, paymentId);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    sqlite3_finalize(stmt);
    return ok;
}

std::vector<Payment> Database::fetchPayments(int64_t clientId) {
    const char* sql =
        "SELECT id,client_id,transaction_id,amount,note,photo_path,paid_at "
        "FROM payments WHERE client_id=? ORDER BY paid_at DESC;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, clientId);
    std::vector<Payment> results;
    while (sqlite3_step(stmt) == SQLITE_ROW) {
        Payment p;
        auto text = [&](int i) -> std::string {
            auto* s = reinterpret_cast<const char*>(sqlite3_column_text(stmt, i));
            return s ? s : "";
        };
        p.id       = sqlite3_column_int64(stmt, 0);
        p.clientId = sqlite3_column_int64(stmt, 1);
        if (sqlite3_column_type(stmt, 2) != SQLITE_NULL)
            p.transactionId = sqlite3_column_int64(stmt, 2);
        p.amount = sqlite3_column_double(stmt, 3);
        p.note   = text(4);
        if (sqlite3_column_type(stmt, 5) != SQLITE_NULL) {
            std::string ph = text(5);
            if (!ph.empty()) p.photoPath = ph;
        }
        p.paidAt = sqlite3_column_int64(stmt, 6);
        results.push_back(p);
    }
    sqlite3_finalize(stmt);
    return results;
}

// ── Categories ────────────────────────────────────────────────────────────────

bool Database::insertCategory(Category& cat) {
    const char* sql = "INSERT INTO categories(name,color_hex) VALUES(?,?);";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_text(stmt, 1, cat.name.c_str(),     -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt, 2, cat.colorHex.c_str(), -1, SQLITE_TRANSIENT);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (ok) cat.id = sqlite3_last_insert_rowid(db_);
    else    error_ = sqlite3_errmsg(db_);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::updateCategory(const Category& cat) {
    const char* sql = "UPDATE categories SET name=?,color_hex=? WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_text(stmt,  1, cat.name.c_str(),     -1, SQLITE_TRANSIENT);
    sqlite3_bind_text(stmt,  2, cat.colorHex.c_str(), -1, SQLITE_TRANSIENT);
    sqlite3_bind_int64(stmt, 3, cat.id);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    if (!ok) error_ = sqlite3_errmsg(db_);
    sqlite3_finalize(stmt);
    return ok;
}

bool Database::deleteCategory(int64_t catId) {
    const char* sql = "DELETE FROM categories WHERE id=?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, catId);
    bool ok = (sqlite3_step(stmt) == SQLITE_DONE);
    sqlite3_finalize(stmt);
    return ok;
}

std::vector<Category> Database::fetchAllCategories() {
    const char* sql = "SELECT id,name,color_hex FROM categories ORDER BY name;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    std::vector<Category> results;
    while (sqlite3_step(stmt) == SQLITE_ROW) {
        Category cat;
        auto text = [&](int i) -> std::string {
            auto* s = reinterpret_cast<const char*>(sqlite3_column_text(stmt, i));
            return s ? s : "";
        };
        cat.id       = sqlite3_column_int64(stmt, 0);
        cat.name     = text(1);
        cat.colorHex = text(2);
        results.push_back(cat);
    }
    sqlite3_finalize(stmt);
    return results;
}

// ── Analytics ─────────────────────────────────────────────────────────────────

double Database::totalOutstandingAllClients() {
    const char* sql =
        "SELECT "
        "(SELECT COALESCE(SUM(price*quantity),0) FROM transactions) - "
        "(SELECT COALESCE(SUM(amount),0) FROM payments);";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    double result = 0.0;
    if (sqlite3_step(stmt) == SQLITE_ROW)
        result = sqlite3_column_double(stmt, 0);
    sqlite3_finalize(stmt);
    return result;
}

double Database::totalCollectedThisMonth() {
    std::time_t now = std::time(nullptr);
    std::tm* t = std::localtime(&now);
    t->tm_mday = 1;
    t->tm_hour = 0; t->tm_min = 0; t->tm_sec = 0;
    int64_t monthStart = static_cast<int64_t>(std::mktime(t));

    const char* sql =
        "SELECT COALESCE(SUM(amount),0) FROM payments WHERE paid_at >= ?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, monthStart);
    double result = 0.0;
    if (sqlite3_step(stmt) == SQLITE_ROW)
        result = sqlite3_column_double(stmt, 0);
    sqlite3_finalize(stmt);
    return result;
}

int Database::countOverdueAccounts() {
    int64_t now = nowUnix();
    const char* sql =
        "SELECT COUNT(DISTINCT client_id) FROM transactions "
        "WHERE due_date IS NOT NULL AND due_date < ?;";
    sqlite3_stmt* stmt = nullptr;
    sqlite3_prepare_v2(db_, sql, -1, &stmt, nullptr);
    sqlite3_bind_int64(stmt, 1, now);
    int result = 0;
    if (sqlite3_step(stmt) == SQLITE_ROW)
        result = sqlite3_column_int(stmt, 0);
    sqlite3_finalize(stmt);
    return result;
}

} // namespace ML
