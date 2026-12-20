//
//  MLClient.hpp
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

#pragma once
#include <string>
#include <cstdint>

namespace ML {

// Client payment status — drives the green / yellow / red color in the UI.
// Based on how long ago the client LAST MADE A PAYMENT (only while they owe money):
//   Current = paid within 7 days (or owes nothing)   -> green
//   Warning = last payment 8–14 days ago             -> yellow
//   Overdue = last payment more than 14 days ago     -> red
// Calculated at read time, never stored.
// (The type is still called DebtAge so the bridge and Swift code keep compiling.)
enum class DebtAge {
    Current,
    Warning,
    Overdue
};

struct Client {
    int64_t     id              = 0;
    std::string name;
    std::string city;
    std::string address;
    std::string phone;
    std::string photoPath;
    std::string currencySymbol  = "$";
    std::string notes;
    bool        isArchived      = false;
    int64_t     createdAt       = 0;   // Unix timestamp

    // Computed fields (populated by the C++ engine, not from DB columns)
    double      totalOwed       = 0.0;
    double      totalPaid       = 0.0;
    int64_t     oldestUnpaidAt  = 0;   // earliest unpaid transaction date
    int64_t     lastPaymentAt   = 0;   // most recent REAL payment (0 = never paid)
    DebtAge     debtAge         = DebtAge::Current;   // payment status, see above

    double outstandingBalance() const { return totalOwed - totalPaid; }
};

} // namespace ML
