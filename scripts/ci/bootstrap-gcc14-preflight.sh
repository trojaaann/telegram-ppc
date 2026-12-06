#!/usr/bin/env bash
set -euo pipefail

: "${PREFLIGHT_ROOT:?PREFLIGHT_ROOT is required}"
: "${PREFLIGHT_SDK_ROOT:?PREFLIGHT_SDK_ROOT is required}"
: "${PREFLIGHT_X86_64_AS:?PREFLIGHT_X86_64_AS is required}"
: "${PREFLIGHT_X86_64_LD:?PREFLIGHT_X86_64_LD is required}"
: "${PREFLIGHT_GCC_COMMIT:=5e090fc0112f86cbcaebb6065ad97ea599868505}"

SRC="$PREFLIGHT_ROOT/src/gcc-14-branch"
BUILD="$PREFLIGHT_ROOT/build/gcc-x86_64"
PREFIX="$PREFLIGHT_ROOT/gcc/x86_64-apple-darwin9"
BIN="$PREFLIGHT_ROOT/bin"
JOBS="${PREFLIGHT_JOBS:-2}"
mkdir -p "$PREFLIGHT_ROOT/src" "$BUILD" "$PREFIX" "$BIN"

if [ ! -d "$SRC/.git" ]; then
  git clone --depth 1 --branch gcc-14-2-darwin https://github.com/iains/gcc-14-branch.git "$SRC"
fi
git -C "$SRC" fetch --depth 1 origin "$PREFLIGHT_GCC_COMMIT"
git -C "$SRC" checkout --detach FETCH_HEAD
test "$(git -C "$SRC" rev-parse HEAD)" = "$PREFLIGHT_GCC_COMMIT"
test "$(cat "$SRC/gcc/BASE-VER")" = "14.2.0"

if [ ! -d "$SRC/gmp" ]; then
  (cd "$SRC" && ./contrib/download_prerequisites)
fi

export PATH="$BIN:$PATH"
if [ ! -x "$PREFIX/bin/x86_64-apple-darwin9-g++" ]; then
  (
    cd "$BUILD"
    "$SRC/configure" \
      --target=x86_64-apple-darwin9 \
      --prefix="$PREFIX" \
      --with-sysroot="$PREFLIGHT_SDK_ROOT" \
      --enable-languages=c,c++ \
      --disable-multilib \
      --disable-nls \
      --disable-libstdcxx-pch \
      --disable-libgomp \
      --disable-libssp \
      --disable-libquadmath \
      --enable-checking=release \
      --without-isl \
      --with-system-zlib \
      --with-as="$PREFLIGHT_X86_64_AS" \
      --with-ld="$PREFLIGHT_X86_64_LD"
    make -j"$JOBS" all-gcc all-target-libgcc
    ln -sf /bin/true "$BUILD/gcc/dsymutil"
    make -j"$JOBS"
    make install
  )
fi

CXX="$PREFIX/bin/x86_64-apple-darwin9-g++"
CC="$PREFIX/bin/x86_64-apple-darwin9-gcc"
test -x "$CXX"
test -x "$CC"
test "$($CXX -dumpmachine)" = "x86_64-apple-darwin9"
"$CXX" --version | head -n 1

echo "PREFLIGHT_X86_64_CC=$CC" >> "$GITHUB_ENV"
echo "PREFLIGHT_X86_64_CXX=$CXX" >> "$GITHUB_ENV"
echo "PREFLIGHT_GCC_PREFIX=$PREFIX" >> "$GITHUB_ENV"
