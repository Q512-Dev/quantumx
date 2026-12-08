#!/usr/bin/env bash
# Cross-compile a static Windows x64 QuantumX.exe from Linux using MinGW-w64 (posix thread model).
# The resulting exe imports only Windows system DLLs (no libstdc++/libgcc/libwinpthread/libuv DLLs).
# Usage: packaging/windows/build-quantumx.sh [OUTPUT_DIR]
# Env:   JOBS=<n>   parallel build jobs (default: nproc)
# Needs: gcc-mingw-w64-x86-64 / g++-mingw-w64-x86-64 (posix variant), cmake, make, curl, perl
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
WORK="${REPO_ROOT}/compile-win"            # build tree + static dependency prefix (not committed)
DEPS="${WORK}/deps-prefix"
OUT="${1:-${REPO_ROOT}/release-files/QuantumX-windows-x64}"
JOBS="${JOBS:-$(nproc)}"
HOST="x86_64-w64-mingw32"
CC="${HOST}-gcc-posix"
CXX="${HOST}-g++-posix"

UV_VERSION="1.53.0"
HWLOC_VERSION="2.15.0"
OPENSSL_VERSION="3.5.9"

command -v "$CXX" >/dev/null || { echo "ERROR: $CXX not found (install g++-mingw-w64-x86-64)." >&2; exit 1; }
if ! "$CXX" -v 2>&1 | grep -q "Thread model: posix"; then
  echo "ERROR: $CXX is not the posix-thread variant of MinGW-w64." >&2; exit 1
fi

# Toolchain file for CMake.
TOOLCHAIN="${WORK}/mingw-w64-x86_64.cmake"
mkdir -p "${WORK}/deps-src" "${DEPS}"
cat > "$TOOLCHAIN" <<TC
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER ${CC})
set(CMAKE_CXX_COMPILER ${CXX})
set(CMAKE_RC_COMPILER ${HOST}-windres)
set(CMAKE_FIND_ROOT_PATH /usr/${HOST})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY BOTH)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE BOTH)
TC

# Debian's MinGW headers are lower-case; some XMRig Windows sources include mixed-case names
# (Windows.h, Shobjidl.h, Objbase.h). On Windows itself this does not matter; on Linux it does.
CASEFIX="${WORK}/casefix-include"
mkdir -p "$CASEFIX"
for h in Windows.h Shobjidl.h Objbase.h; do
  low="$(echo "$h" | tr 'A-Z' 'a-z')"
  [ -e "${CASEFIX}/${h}" ] || ln -s "/usr/${HOST}/include/${low}" "${CASEFIX}/${h}"
done

cd "${WORK}/deps-src"
fetch() { [ -s "$2" ] || curl -fL --retry 3 -o "$2" "$1"; }

if [ ! -f "${DEPS}/lib/libuv.a" ]; then
  fetch "https://dist.libuv.org/dist/v${UV_VERSION}/libuv-v${UV_VERSION}.tar.gz" "libuv-v${UV_VERSION}.tar.gz"
  rm -rf "libuv-v${UV_VERSION}"; tar -xzf "libuv-v${UV_VERSION}.tar.gz"
  cmake -S "libuv-v${UV_VERSION}" -B "libuv-v${UV_VERSION}/bld" -DCMAKE_TOOLCHAIN_FILE="${TOOLCHAIN}" \
        -DCMAKE_BUILD_TYPE=Release -DLIBUV_BUILD_SHARED=OFF -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX="${DEPS}"
  cmake --build "libuv-v${UV_VERSION}/bld" -j"${JOBS}"
  cmake --install "libuv-v${UV_VERSION}/bld"
fi

if [ ! -f "${DEPS}/lib/libhwloc.a" ]; then
  fetch "https://download.open-mpi.org/release/hwloc/v2.15/hwloc-${HWLOC_VERSION}.tar.gz" "hwloc-${HWLOC_VERSION}.tar.gz"
  rm -rf "hwloc-${HWLOC_VERSION}"; tar -xzf "hwloc-${HWLOC_VERSION}.tar.gz"
  ( cd "hwloc-${HWLOC_VERSION}"
    ./configure --host="${HOST}" CC="${CC}" --prefix="${DEPS}" --disable-shared --enable-static \
                --disable-io --disable-libxml2 --disable-cairo
    make -j"${JOBS}" && make install )
fi

if [ ! -f "${DEPS}/lib/libcrypto.a" ]; then
  fetch "https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz" "openssl-${OPENSSL_VERSION}.tar.gz"
  rm -rf "openssl-${OPENSSL_VERSION}"; tar -xzf "openssl-${OPENSSL_VERSION}.tar.gz"
  ( cd "openssl-${OPENSSL_VERSION}"
    ./Configure mingw64 --cross-compile-prefix="${HOST}-" --prefix="${DEPS}" --libdir=lib no-shared \
                no-module no-dso no-pinshared no-apps no-tests no-docs no-makedepend no-legacy \
                no-engine no-autoload-config -O2
    make -j"${JOBS}" build_libs && make install_dev )
fi

cmake -S "${REPO_ROOT}" -B "${WORK}/miner" -DCMAKE_TOOLCHAIN_FILE="${TOOLCHAIN}" \
      -DCMAKE_BUILD_TYPE=Release -DBUILD_STATIC=ON -DXMRIG_DEPS="${DEPS}" \
      -DWITH_OPENCL=OFF -DWITH_CUDA=OFF \
      -DWITH_CN_LITE=OFF -DWITH_CN_HEAVY=OFF -DWITH_CN_PICO=OFF -DWITH_CN_FEMTO=OFF \
      -DWITH_ARGON2=OFF -DWITH_KAWPOW=OFF -DWITH_GHOSTRIDER=OFF \
      -DCMAKE_C_FLAGS="-I${CASEFIX}" -DCMAKE_CXX_FLAGS="-I${CASEFIX}"
cmake --build "${WORK}/miner" -j"${JOBS}"

BIN="${WORK}/miner/QuantumX.exe"
[ -f "$BIN" ] || { echo "ERROR: built QuantumX.exe not found." >&2; exit 3; }
echo "Imported DLLs (should be Windows system DLLs only):"
"${HOST}-objdump" -p "$BIN" | grep "DLL Name" || true

mkdir -p "$OUT"
cp "$BIN" "$OUT/QuantumX.exe"
cp "${SCRIPT_DIR}/../quantumx.json.example" "$OUT/quantumx.json.example"
cp "${SCRIPT_DIR}/Start-QuantumX.bat" "$OUT/Start-QuantumX.bat"
cp "${REPO_ROOT}/LICENSE" "$OUT/LICENSE"
cp "${REPO_ROOT}/NOTICE" "$OUT/NOTICE"
echo "QuantumX Windows package staged at: $OUT"
