#!/bin/bash
# Run from the folder that contains "Merchant Log/" (the project root):
#   bash tests/run_engine_tests.sh
# Needs a C++17 compiler and SQLite3 (both ship with Xcode's command line tools).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
CORE="${1:-$HERE/../Merchant Log/Core}"
OUT="$(mktemp -d)/engine_tests"
${CXX:-clang++} -std=c++17 -Wall -Wextra -I"$CORE/Database" -I"$CORE/Models" \
  "$HERE/engine_tests.cpp" "$CORE/Database/MLDatabase.cpp" -lsqlite3 -o "$OUT"
"$OUT"
