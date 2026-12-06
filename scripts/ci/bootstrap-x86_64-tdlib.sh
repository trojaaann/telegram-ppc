#!/usr/bin/env bash
set -euo pipefail

: "${TELEGRAM_PPC_CI_ROOT:?TELEGRAM_PPC_CI_ROOT is required}"
: "${TELEGRAM_PPC_TDLIB_VERSION:=v1.8.71}"
: "${TELEGRAM_PPC_X86_64_CC:?x86_64 C compiler is required}"
: "${TELEGRAM_PPC_X86_64_CXX:?x86_64 C++ compiler is required}"
: "${TELEGRAM_PPC_SDK_ROOT:?Darwin SDK is required}"
: "${TELEGRAM_PPC_X86_64_OPENSSL_ROOT:?x86_64 OpenSSL root is required}"
: "${TELEGRAM_PPC_X86_64_ZLIB_ROOT:?x86_64 zlib root is required}"
: "${TELEGRAM_PPC_LIPO:?lipo is required}"

src_root="$TELEGRAM_PPC_CI_ROOT/src"
td_src="$src_root/td"
build_dir="$TELEGRAM_PPC_CI_ROOT/build"
install_dir="$TELEGRAM_PPC_CI_ROOT/install"
openssl_root="$TELEGRAM_PPC_X86_64_OPENSSL_ROOT"
zlib_root="$TELEGRAM_PPC_X86_64_ZLIB_ROOT"
tdjson="$install_dir/lib/libtdjson.dylib"

mkdir -p "$src_root" "$build_dir"

if [ ! -d "$td_src/.git" ]; then
  git clone --depth 1 --branch "$TELEGRAM_PPC_TDLIB_VERSION" \
    https://github.com/tdlib/td.git "$td_src"
else
  current_tag="$(git -C "$td_src" describe --tags --exact-match 2>/dev/null || true)"
  if [ "$current_tag" != "$TELEGRAM_PPC_TDLIB_VERSION" ]; then
    rm -rf "$td_src"
    git clone --depth 1 --branch "$TELEGRAM_PPC_TDLIB_VERSION" \
      https://github.com/tdlib/td.git "$td_src"
  fi
fi

if [ ! -f "$tdjson" ]; then
  cmake -S "$td_src" -B "$build_dir" -G "Unix Makefiles" \
    -DCMAKE_SYSTEM_NAME=Darwin \
    -DCMAKE_C_COMPILER="$TELEGRAM_PPC_X86_64_CC" \
    -DCMAKE_CXX_COMPILER="$TELEGRAM_PPC_X86_64_CXX" \
    -DCMAKE_OSX_SYSROOT="$TELEGRAM_PPC_SDK_ROOT" \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=10.5 \
    -DCMAKE_OSX_ARCHITECTURES=x86_64 \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$install_dir" \
    -DZLIB_ROOT="$zlib_root" \
    -DZLIB_LIBRARY="$zlib_root/lib/libz.a" \
    -DZLIB_INCLUDE_DIR="$zlib_root/include" \
    -DOPENSSL_ROOT_DIR="$openssl_root" \
    -DOPENSSL_USE_STATIC_LIBS=TRUE \
    -DOPENSSL_SSL_LIBRARY="$openssl_root/lib/libssl.a" \
    -DOPENSSL_CRYPTO_LIBRARY="$openssl_root/lib/libcrypto.a" \
    -DOPENSSL_INCLUDE_DIR="$openssl_root/include" \
    -DTD_ENABLE_DOTNET=OFF \
    -DTD_ENABLE_JNI=OFF \
    -DTD_ENABLE_LTO=OFF \
    -DTD_ENABLE_TESTS=OFF

  cmake --build "$build_dir" --target tdjson -- -j"${TELEGRAM_PPC_JOBS:-2}"
  cmake --install "$build_dir"
fi

test -f "$tdjson"
"$TELEGRAM_PPC_LIPO" "$tdjson" -verify_arch x86_64
echo "Built TDLib $TELEGRAM_PPC_TDLIB_VERSION for x86_64: $tdjson"
