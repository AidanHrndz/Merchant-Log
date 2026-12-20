//
//  MLSchema.hpp
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

#pragma once
#include <string>

namespace ML {

constexpr int kCurrentSchemaVersion = 2;

inline const std::string kCreateClients = R"sql(
CREATE TABLE IF NOT EXISTS clients (
    id               INTEGER PRIMARY KEY AUTOINCREMENT,
    name             TEXT    NOT NULL,
    city             TEXT    NOT NULL DEFAULT '',
    address          TEXT    NOT NULL DEFAULT '',
    phone            TEXT    NOT NULL DEFAULT '',
    photo_path       TEXT,
    currency_symbol  TEXT    NOT NULL DEFAULT '$',
    notes            TEXT    NOT NULL DEFAULT '',
    is_archived      INTEGER NOT NULL DEFAULT 0,
    created_at       INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_clients_city ON clients(city);
CREATE INDEX IF NOT EXISTS idx_clients_name ON clients(name);
)sql";

inline const std::string kCreateCategories = R"sql(
CREATE TABLE IF NOT EXISTS categories (
    id        INTEGER PRIMARY KEY AUTOINCREMENT,
    name      TEXT NOT NULL UNIQUE,
    color_hex TEXT NOT NULL DEFAULT '#378ADD'
);
)sql";

inline const std::string kCreateTransactions = R"sql(
CREATE TABLE IF NOT EXISTS transactions (
    id               INTEGER PRIMARY KEY AUTOINCREMENT,
    client_id        INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
    category_id      INTEGER REFERENCES categories(id) ON DELETE SET NULL,
    item_description TEXT    NOT NULL,
    price            REAL    NOT NULL DEFAULT 0.0,
    quantity         INTEGER NOT NULL DEFAULT 1,
    photo_path       TEXT,
    delivered_at     INTEGER NOT NULL,
    due_date         INTEGER,
    created_at       INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_txn_client   ON transactions(client_id);
CREATE INDEX IF NOT EXISTS idx_txn_category ON transactions(category_id);
CREATE INDEX IF NOT EXISTS idx_txn_due      ON transactions(due_date);
)sql";

inline const std::string kCreatePayments = R"sql(
CREATE TABLE IF NOT EXISTS payments (
    id             INTEGER PRIMARY KEY AUTOINCREMENT,
    client_id      INTEGER NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
    transaction_id INTEGER REFERENCES transactions(id) ON DELETE SET NULL,
    amount         REAL    NOT NULL DEFAULT 0.0,
    note           TEXT    NOT NULL DEFAULT '',
    photo_path     TEXT,
    paid_at        INTEGER NOT NULL,
    is_adjustment  INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_pay_client ON payments(client_id);
)sql";

inline const std::string kCreateMeta = R"sql(
CREATE TABLE IF NOT EXISTS meta (
    key   TEXT PRIMARY KEY,
    value TEXT NOT NULL
);
)sql";

} // namespace ML
