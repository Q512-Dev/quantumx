#!/usr/bin/env bash
# Build a statically linked Linux x64 QuantumX binary from this repository's source.
# Usage: packaging/linux/build-quantumx.sh [OUTPUT_DIR]
# Env:   JOBS=<n>   parallel build jobs (default: nproc)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
WORK="${REPO_ROOT}/compile-linux"          # build tree + static dependency prefix (not committed)
DEPS="${WORK}/deps-prefix"
OUT="${1:-${REPO_ROOT}/release-files/QuantumX-linux-x64}"
JOBS="${JOBS:-$(nproc)}"

UV_VERSION="1.53.0"
HWLOC_VERSION="2.15.0"
OPENSSL_VERSION="3.5.9"

mkdir -p "${WORK}/deps-src" "${DEPS}"
cd "${WORK}/deps-src"

fetch() { # url file
  [ -s "$2" ] || curl -fL --retry 3 -o "$2" "$1"
}

if [ ! -f "${DEPS}/lib/libuv.a" ]; then
  fetch "https://dist.libuv.org/dist/v${UV_VERSION}/libuv-v${UV_VERSION}.tar.gz" "libuv-v${UV_VERSION}.tar.gz"
  rm -rf "libuv-v${UV_VERSION}"; tar -xzf "libuv-v${UV_VERSION}.tar.gz"
  cmake -S "libuv-v${UV_VERSION}" -B "libuv-v${UV_VERSION}/bld" -DCMAKE_BUILD_TYPE=Release \
        -DLIBUV_BUILD_SHARED=OFF -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX="${DEPS}"
  cmake --build "libuv-v${UV_VERSION}/bld" -j"${JOBS}"
  cmake --install "libuv-v${UV_VERSION}/bld"
fi

if [ ! -f "${DEPS}/lib/libhwloc.a" ]; then
  fetch "https://download.open-mpi.org/release/hwloc/v2.15/hwloc-${HWLOC_VERSION}.tar.gz" "hwloc-${HWLOC_VERSION}.tar.gz"
  rm -rf "hwloc-${HWLOC_VERSION}"; tar -xzf "hwloc-${HWLOC_VERSION}.tar.gz"
  ( cd "hwloc-${HWLOC_VERSION}"
    ./configure --prefix="${DEPS}" --disable-shared --enable-static --disable-io --disable-libudev \
                --disable-libxml2 --disable-cairo --disable-opencl --disable-cuda --disable-nvml \
                --disable-rsmi --disable-levelzero --disable-pci
    make -j"${JOBS}" && make install )
fi

if [ ! -f "${DEPS}/lib/libcrypto.a" ]; then
  fetch "https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz" "openssl-${OPENSSL_VERSION}.tar.gz"
  rm -rf "openssl-${OPENSSL_VERSION}"; tar -xzf "openssl-${OPENSSL_VERSION}.tar.gz"
  ( cd "openssl-${OPENSSL_VERSION}"
    ./config --prefix="${DEPS}" --libdir=lib no-shared no-module no-dso no-pinshared no-apps no-tests \
             no-docs no-makedepend no-legacy no-engine no-autoload-config -O2
    make -j"${JOBS}" build_libs && make install_dev )
fi

cmake -S "${REPO_ROOT}" -B "${WORK}/miner" -DCMAKE_BUILD_TYPE=Release -DBUILD_STATIC=ON \
      -DXMRIG_DEPS="${DEPS}" -DWITH_OPENCL=OFF -DWITH_CUDA=OFF
cmake --build "${WORK}/miner" -j"${JOBS}"

BIN="${WORK}/miner/QuantumX"
[ -f "$BIN" ] || { echo "ERROR: built QuantumX binary not found." >&2; exit 3; }
if ldd "$BIN" 2>&1 | grep -qv "not a dynamic executable"; then
  echo "WARNING: QuantumX is not fully statically linked:" >&2
  ldd "$BIN" >&2 || true
fi

mkdir -p "$OUT"
install -m 0755 "$BIN" "$OUT/QuantumX"
cp "${SCRIPT_DIR}/../quantumx.json.example" "$OUT/quantumx.json.example"
cp "${SCRIPT_DIR}/start-quantumx.sh" "$OUT/start-quantumx.sh"
chmod +x "$OUT/start-quantumx.sh"
cp "${REPO_ROOT}/LICENSE" "$OUT/LICENSE"
cp "${REPO_ROOT}/NOTICE" "$OUT/NOTICE"
echo "QuantumX Linux package staged at: $OUT"
