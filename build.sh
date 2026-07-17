#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
OUTPUT="$BUILD_DIR/libadbc_driver_kdbx.so"

echo "=== adbc-driver-kdbx build ==="

# 1. Ensure submodule is initialized
if [ ! -f "$PROJECT_DIR/thirdparty/nanoarrow/CMakeLists.txt" ]; then
    echo "[1/4] Initializing nanoarrow submodule..."
    git -C "$PROJECT_DIR" submodule update --init --depth 1 thirdparty/nanoarrow
else
    echo "[1/4] nanoarrow submodule OK"
fi

# 2. Configure
echo "[2/4] CMake configure..."
cmake -S "$PROJECT_DIR" -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Release

# 3. Build
echo "[3/4] Building..."
cmake --build "$BUILD_DIR" -j"$(nproc)"

# 4. Verify
echo "[4/4] Verifying..."
if [ -f "$OUTPUT" ]; then
    echo "OK: $OUTPUT ($(du -h "$OUTPUT" | cut -f1))"
    file "$OUTPUT"
else
    echo "FAIL: $OUTPUT not found"
    exit 1
fi
