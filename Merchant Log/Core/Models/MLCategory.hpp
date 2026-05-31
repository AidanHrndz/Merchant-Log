//
//  MLCategory.hpp
//  Merchant Log
//
//  Created by Aidan Hernandez Solis on 5/19/26.
//

#pragma once
#include <string>
#include <cstdint>

namespace ML {

struct Category {
    int64_t     id       = 0;
    std::string name;
    std::string colorHex = "#378ADD";
};

} // namespace ML
