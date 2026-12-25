#!/usr/bin/env bash
# Unit tests of NearlyKit. Works on macOS and on Linux with Swift 6.1+.
set -euo pipefail
cd "$(dirname "$0")/../ios/NearlyKit"
FLAGS=()
# Some Linux Swift builds ship libswiftObservation with an unresolved (never called) symbol.
[ "$(uname)" = Linux ] && FLAGS=(-Xlinker --unresolved-symbols=ignore-in-shared-libs)
swift test ${FLAGS[@]+"${FLAGS[@]}"} "$@"
