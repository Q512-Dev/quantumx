#!/usr/bin/env bash
# Build a fully static Linux x64 QuantumX binary with musl libc, from this repository's source.
#
# Why musl: a fully static *glibc* binary loads the host's NSS modules (libnss_*.so) at run time
# when it resolves a host name. If the host glibc differs from the one the binary was built with,
# that can crash (seen as "Floating point exception (core dumped)" right after the summary on an
# Ubuntu rig). musl resolves names itself and never loads host NSS modules.
#
# Usage: packaging/linux/build-quantumx.sh [OUTPUT_DIR]
# Env:   JOBS=<n>              parallel build jobs (default: nproc)
#        MUSL_TOOLCHAIN=<dir>  existing extracted musl.cc toolchain (x86_64-linux-musl-cross)
# Needs: cmake, make, curl, perl (host tools only; the compiler comes from the musl.cc toolchain)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
WORK="${REPO_ROOT}/compile-linux-musl"     # build tree, toolchain, static dependency prefix (not committed)
DEPS="${WORK}/deps-prefix"
OUT="${1:-${REPO_ROOT}/release-files/QuantumX-linux-x64}"
JOBS="${JOBS:-$(nproc)}"

UV_VERSION="1.53.0"
HWLOC_VERSION="2.15.0"
OPENSSL_VERSION="3.5.9"
ZLIB_VERSION="1.3.1"
ZSTD_VERSION="1.5.7"
MUSL_TC_SHA256="c5d410d9f82a4f24c549fe5d24f988f85b2679b452413a9f7e5f7b956f2fe7ea"

mkdir -p "${WORK}/deps-src" "${DEPS}"

fetch() { # url file
  [ -s "$2" ] || curl -fL --retry 3 -o "$2" "$1"
}

# musl cross toolchain (GCC 11.2.1 + musl) from musl.cc
TC="${MUSL_TOOLCHAIN:-${WORK}/toolchain/x86_64-linux-musl-cross}"
if [ ! -x "${TC}/bin/x86_64-linux-musl-g++" ]; then
  mkdir -p "${WORK}/toolchain"
  fetch "https://musl.cc/x86_64-linux-musl-cross.tgz" "${WORK}/toolchain/x86_64-linux-musl-cross.tgz"
  echo "${MUSL_TC_SHA256}  ${WORK}/toolchain/x86_64-linux-musl-cross.tgz" | sha256sum -c -
  tar -xzf "${WORK}/toolchain/x86_64-linux-musl-cross.tgz" -C "${WORK}/toolchain"
fi
CC="${TC}/bin/x86_64-linux-musl-gcc"
CXX="${TC}/bin/x86_64-linux-musl-g++"

TOOLCHAIN_FILE="${WORK}/musl-x86_64.cmake"
cat > "${TOOLCHAIN_FILE}" <<TCF
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER ${CC})
set(CMAKE_CXX_COMPILER ${CXX})
set(CMAKE_AR ${TC}/bin/x86_64-linux-musl-ar)
set(CMAKE_RANLIB ${TC}/bin/x86_64-linux-musl-ranlib)
set(CMAKE_FIND_ROOT_PATH ${TC}/x86_64-linux-musl ${DEPS})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY BOTH)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE BOTH)
TCF

cd "${WORK}/deps-src"

if [ ! -f "${DEPS}/lib/libuv.a" ]; then
  fetch "https://dist.libuv.org/dist/v${UV_VERSION}/libuv-v${UV_VERSION}.tar.gz" "libuv-v${UV_VERSION}.tar.gz"
  rm -rf "libuv-v${UV_VERSION}"; tar -xzf "libuv-v${UV_VERSION}.tar.gz"
  cmake -S "libuv-v${UV_VERSION}" -B "libuv-v${UV_VERSION}/bld" -DCMAKE_TOOLCHAIN_FILE="${TOOLCHAIN_FILE}" \
        -DCMAKE_BUILD_TYPE=Release -DLIBUV_BUILD_SHARED=OFF -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX="${DEPS}"
  cmake --build "libuv-v${UV_VERSION}/bld" -j"${JOBS}"
  cmake --install "libuv-v${UV_VERSION}/bld"
fi

if [ ! -f "${DEPS}/lib/libhwloc.a" ]; then
  fetch "https://download.open-mpi.org/release/hwloc/v2.15/hwloc-${HWLOC_VERSION}.tar.gz" "hwloc-${HWLOC_VERSION}.tar.gz"
  rm -rf "hwloc-${HWLOC_VERSION}"; tar -xzf "hwloc-${HWLOC_VERSION}.tar.gz"
  ( cd "hwloc-${HWLOC_VERSION}"
    CC="${CC}" ./configure --host=x86_64-linux-musl --prefix="${DEPS}" --disable-shared --enable-static \
                --disable-io --disable-libudev --disable-libxml2 --disable-cairo --disable-opencl \
                --disable-cuda --disable-nvml --disable-rsmi --disable-levelzero --disable-pci
    make -j"${JOBS}" && make install )
fi

if [ ! -f "${DEPS}/lib/libcrypto.a" ]; then
  fetch "https://github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz" "openssl-${OPENSSL_VERSION}.tar.gz"
  rm -rf "openssl-${OPENSSL_VERSION}"; tar -xzf "openssl-${OPENSSL_VERSION}.tar.gz"
  ( cd "openssl-${OPENSSL_VERSION}"
    CC="${CC}" ./Configure linux-x86_64 --prefix="${DEPS}" --libdir=lib no-shared no-module no-dso \
                no-pinshared no-apps no-tests no-docs no-makedepend no-legacy no-engine no-autoload-config -O2
    make -j"${JOBS}" build_libs && make install_dev )
fi

# zlib + zstd: static CMake's FindOpenSSL adds them for static OpenSSL builds.
if [ ! -f "${DEPS}/lib/libz.a" ]; then
  fetch "https://github.com/madler/zlib/releases/download/v${ZLIB_VERSION}/zlib-${ZLIB_VERSION}.tar.gz" "zlib-${ZLIB_VERSION}.tar.gz"
  rm -rf "zlib-${ZLIB_VERSION}"; tar -xzf "zlib-${ZLIB_VERSION}.tar.gz"
  ( cd "zlib-${ZLIB_VERSION}"
    CC="${CC}" ./configure --prefix="${DEPS}" --static
    make -j"${JOBS}" && make install )
fi

if [ ! -f "${DEPS}/lib/libzstd.a" ]; then
  fetch "https://github.com/facebook/zstd/releases/download/v${ZSTD_VERSION}/zstd-${ZSTD_VERSION}.tar.gz" "zstd-${ZSTD_VERSION}.tar.gz"
  rm -rf "zstd-${ZSTD_VERSION}"; tar -xzf "zstd-${ZSTD_VERSION}.tar.gz"
  ( cd "zstd-${ZSTD_VERSION}"
    make -j"${JOBS}" CC="${CC}" -C lib libzstd.a
    cp lib/libzstd.a "${DEPS}/lib/"
    cp lib/zstd.h lib/zdict.h lib/zstd_errors.h "${DEPS}/include/" )
fi

cmake -S "${REPO_ROOT}" -B "${WORK}/miner" -DCMAKE_TOOLCHAIN_FILE="${TOOLCHAIN_FILE}" \
      -DCMAKE_BUILD_TYPE=Release -DBUILD_STATIC=ON -DXMRIG_DEPS="${DEPS}" \
      -DWITH_OPENCL=OFF -DWITH_CUDA=OFF \
      -DWITH_CN_LITE=OFF -DWITH_CN_HEAVY=OFF -DWITH_CN_PICO=OFF -DWITH_CN_FEMTO=OFF \
      -DWITH_ARGON2=OFF -DWITH_KAWPOW=OFF -DWITH_GHOSTRIDER=OFF \
      -DZLIB_LIBRARY="${DEPS}/lib/libz.a" -DZLIB_INCLUDE_DIR="${DEPS}/include" \
      -DCMAKE_EXE_LINKER_FLAGS="-L${DEPS}/lib"
cmake --build "${WORK}/miner" -j"${JOBS}"

BIN="${WORK}/miner/QuantumX"
[ -f "$BIN" ] || { echo "ERROR: built QuantumX binary not found." >&2; exit 3; }
if readelf -l "$BIN" | grep -q INTERP || readelf -d "$BIN" | grep -q NEEDED; then
  echo "ERROR: QuantumX is not fully statically linked:" >&2
  readelf -l "$BIN" | grep INTERP >&2 || true
  readelf -d "$BIN" | grep NEEDED >&2 || true
  exit 4
fi
if strings "$BIN" | grep -q "libnss_"; then
  echo "ERROR: QuantumX references glibc NSS modules (libnss_)." >&2
  exit 5
fi
file "$BIN"

mkdir -p "$OUT"
install -m 0755 "$BIN" "$OUT/QuantumX"
cp "${SCRIPT_DIR}/../quantumx.json.example" "$OUT/quantumx.json.example"
cp "${SCRIPT_DIR}/start-quantumx.sh" "$OUT/start-quantumx.sh"
chmod +x "$OUT/start-quantumx.sh"
cp "${REPO_ROOT}/LICENSE" "$OUT/LICENSE"
cp "${REPO_ROOT}/NOTICE" "$OUT/NOTICE"
[ -f "${REPO_ROOT}/README.md" ] && cp "${REPO_ROOT}/README.md" "$OUT/README.md"
echo "QuantumX Linux package staged at: $OUT"
