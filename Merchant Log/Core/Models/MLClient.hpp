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

// Debt age bucket — drives color-coding in the UI.
// Calculated at read time, never stored.
enum class DebtAge {
    Current,   // 0–30 days
    Warning,   // 31–60 days
    Overdue    // 60+ days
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
    DebtAge     debtAge         = DebtAge::Current;

    double outstandingBalance() const { return totalOwed - totalPaid; }
};

} // namespace ML
