#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds MT7902BT.kext (x86_64) with plain clang, no Xcode project needed.
# Recipe taken from the MT7902AirWiFiLayer build in MT7902WiFi.
#
#   ./build.sh                       build into ./build/MT7902BT.kext
#   MT7902BT_VERSION=1.2.0 ./build.sh
#
# Environment:
#   MT7902BT_VERSION  version string (default: contents of VERSION)
#   MT7902BT_BID      bundle id (default com.hackintosh.MT7902BT)
#   MACKERNELSDK      path to an acidanthera/MacKernelSDK checkout; if unset the
#                     script clones it to ./MacKernelSDK (pinned in MACKERNELSDK_REF)
#   DEVELOPER_DIR     Xcode to use (default: xcode-select -p)
set -euo pipefail

D="$(cd "$(dirname "$0")" && pwd)"
VERSION="${MT7902BT_VERSION:-$(tr -d ' \n' < "$D/VERSION")}"
BID="${MT7902BT_BID:-com.hackintosh.MT7902BT}"
NAME=MT7902BT
OUT="$D/build"
TARGET=x86_64-apple-macos11.0

[ "$(uname -s)" = Darwin ] || { echo "error: build.sh needs macOS with Xcode (use CI or a Mac)" >&2; exit 1; }

# --- MacKernelSDK ---
SDK="${MACKERNELSDK:-$D/MacKernelSDK}"
if [ ! -d "$SDK/Headers" ]; then
    REF="$(tr -d ' \n' < "$D/MACKERNELSDK_REF")"
    echo "Fetching MacKernelSDK @ $REF"
    rm -rf "$SDK"
    git clone https://github.com/acidanthera/MacKernelSDK "$SDK"
    git -C "$SDK" checkout --quiet "$REF"
fi

# --- toolchain ---
XC="${DEVELOPER_DIR:-$(xcode-select -p)}"
CXX="$(DEVELOPER_DIR=$XC xcrun -f clang++)"
CC="$(DEVELOPER_DIR=$XC xcrun -f clang)"
KSDK="$(DEVELOPER_DIR=$XC xcrun --sdk macosx --show-sdk-path)"

COMMON=(-target "$TARGET" -mkernel -nostdinc -fno-builtin -fno-common -O2 -g
        -DMT7902BT_VERSION_STR="\"$VERSION\"" -DMT7902BT_BUNDLE_ID="$BID"
        -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT
        -I"$D/Source" -I"$SDK/Headers" -I"$SDK/Headers/IOKit"
        -isystem "$KSDK/System/Library/Frameworks/Kernel.framework/Headers"
        -fmacro-prefix-map="$D/=" -fdebug-prefix-map="$D/="
        -Wall -Wextra -Wno-unused-parameter -Werror=implicit-function-declaration)

rm -rf "$OUT"
mkdir -p "$OUT/obj" "$OUT/$NAME.kext/Contents/MacOS"

echo "Compiling..."
"$CXX" -x c++ -std=gnu++17 -fno-exceptions -fno-rtti -fapple-kext "${COMMON[@]}" \
    -c "$D/Source/MT7902BT.cpp" -o "$OUT/obj/MT7902BT.o"
"$CC" -x c "${COMMON[@]}" -c "$D/Source/MT7902BT_info.c" -o "$OUT/obj/MT7902BT_info.o"

echo "Linking..."
"$CXX" -target "$TARGET" -nostdlib -Xlinker -kext \
    -L"$SDK/Library/x86_64" -L"$SDK/Library/universal" -L"$KSDK/usr/lib" \
    "$OUT/obj/MT7902BT.o" "$OUT/obj/MT7902BT_info.o" \
    -lkmodc++ -lkmod -lcc_kext -lkmod \
    -o "$OUT/$NAME.kext/Contents/MacOS/$NAME"

# no build-machine paths in the release binary
strip -S "$OUT/$NAME.kext/Contents/MacOS/$NAME"

echo "Info.plist..."
sed -e "s|@BUNDLE_ID@|$BID|g" -e "s|@VERSION@|$VERSION|g" \
    "$D/Source/Info.plist.in" > "$OUT/$NAME.kext/Contents/Info.plist"
plutil -lint "$OUT/$NAME.kext/Contents/Info.plist"

# sanity: the binary must be x86_64 and carry the kmod info symbol
ARCHS="$(lipo -archs "$OUT/$NAME.kext/Contents/MacOS/$NAME")"
[ "$ARCHS" = x86_64 ] || { echo "error: unexpected architectures: $ARCHS" >&2; exit 1; }
SYMS="$(nm "$OUT/$NAME.kext/Contents/MacOS/$NAME")"
case "$SYMS" in *_kmod_info*) ;; *) echo "error: kmod_info missing from binary" >&2; exit 1 ;; esac
file "$OUT/$NAME.kext/Contents/MacOS/$NAME"

echo "kext: $OUT/$NAME.kext"
