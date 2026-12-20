//
//  MLPayment.hpp
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

#pragma once
#include <string>
#include <cstdint>
#include <optional>

namespace ML {

struct Payment {
    int64_t                  id            = 0;
    int64_t                  clientId      = 0;
    std::optional<int64_t>   transactionId;
    double                   amount        = 0.0;
    std::string              note;
    std::optional<std::string> photoPath;
    int64_t                  paidAt        = 0;
    // true for manual balance corrections (Edit Balance). They change what a
    // client owes but are NOT money collected, so analytics ignore them.
    bool                     isAdjustment  = false;
};

} // namespace ML
