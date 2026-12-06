#!/usr/bin/env bash
set -euo pipefail

: "${PREFLIGHT_ROOT:?PREFLIGHT_ROOT is required}"
: "${PREFLIGHT_OSXCROSS_COMMIT:=96ffef4483bae03a11def1d239a2cc7a50a3d34b}"
: "${PREFLIGHT_SDK_URL:=https://github.com/phracker/MacOSX-SDKs/releases/download/11.3/MacOSX10.5.sdk.tar.xz}"

SRC="$PREFLIGHT_ROOT/src"
OSXCROSS="$SRC/osxcross"
TARGET="$PREFLIGHT_ROOT/osxcross-target"
BIN="$PREFLIGHT_ROOT/bin"
SDK="$TARGET/SDK/MacOSX10.5.sdk"
mkdir -p "$SRC" "$BIN"

if [ ! -d "$OSXCROSS/.git" ]; then
  git clone --depth 1 --branch osxcross-1.1 https://github.com/tpoechtrager/osxcross.git "$OSXCROSS"
fi
git -C "$OSXCROSS" fetch --depth 1 origin "$PREFLIGHT_OSXCROSS_COMMIT"
git -C "$OSXCROSS" checkout --detach FETCH_HEAD
test "$(git -C "$OSXCROSS" rev-parse HEAD)" = "$PREFLIGHT_OSXCROSS_COMMIT"

mkdir -p "$OSXCROSS/tarballs"
if [ ! -f "$OSXCROSS/tarballs/MacOSX10.5.sdk.tar.xz" ]; then
  curl -fL "$PREFLIGHT_SDK_URL" -o "$OSXCROSS/tarballs/MacOSX10.5.sdk.tar.xz"
fi

if [ ! -x "$TARGET/bin/x86_64-apple-darwin9-lipo" ]; then
  (
    cd "$OSXCROSS"
    export TARGET_DIR="$TARGET"
    export UNATTENDED=1
    export OSX_VERSION_MIN=10.4
    ./build.sh
  )
fi

test -d "$SDK"
for tool in as ld ar ranlib nm lipo otool install_name_tool; do
  path="$TARGET/bin/x86_64-apple-darwin9-$tool"
  if [ ! -x "$path" ]; then
    echo "Missing osxcross target tool: $path" >&2
    exit 1
  fi
  ln -sf "$path" "$BIN/x86_64-apple-darwin9-$tool"
done

echo "PREFLIGHT_SDK_ROOT=$SDK" >> "$GITHUB_ENV"
echo "PREFLIGHT_BIN=$BIN" >> "$GITHUB_ENV"
echo "PREFLIGHT_TARGET_BIN=$TARGET/bin" >> "$GITHUB_ENV"
echo "PREFLIGHT_X86_64_AS=$BIN/x86_64-apple-darwin9-as" >> "$GITHUB_ENV"
echo "PREFLIGHT_X86_64_LD=$BIN/x86_64-apple-darwin9-ld" >> "$GITHUB_ENV"
