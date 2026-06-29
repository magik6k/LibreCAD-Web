#!/usr/bin/env bash
set -euo pipefail
source /opt/emsdk/emsdk_env.sh

SRC_DIR="${1:-/work}"
BUILD_DIR="${2:-/build}"

cmake -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$EMSDK/upstream/emscripten/cmake/Modules/Platform/Emscripten.cmake" \
    -DCMAKE_PREFIX_PATH="$QT_WASM_PATH" \
    -DQT_HOST_PATH="$QT_HOST_PATH" \
    -DCMAKE_BUILD_TYPE=Release \
    -S "$SRC_DIR" -B "$BUILD_DIR"

cmake --build "$BUILD_DIR"
