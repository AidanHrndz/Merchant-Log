//
//  MLTransaction.hpp
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

#pragma once
#include <string>
#include <cstdint>
#include <optional>

namespace ML {

struct Transaction {
    int64_t                  id              = 0;
    int64_t                  clientId        = 0;
    std::optional<int64_t>   categoryId;
    std::string              itemDescription;
    double                   price           = 0.0;
    int                      quantity        = 1;
    std::optional<std::string> photoPath;
    int64_t                  deliveredAt     = 0;
    std::optional<int64_t>   dueDate;
    int64_t                  createdAt       = 0;

    double totalValue() const { return price * quantity; }
};

} // namespace ML
