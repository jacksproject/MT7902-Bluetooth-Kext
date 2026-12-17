#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Static checks that run anywhere (Linux CI or your Mac): plists, firmware hash,
# shell syntax, and, when clang plus a MacKernelSDK checkout are available, a
# cross-compile of the kext sources to Mach-O objects (no linking).
#
#   sh Tools/check.sh [path-to-MacKernelSDK]
set -eu
R="$(cd "$(dirname "$0")/.." && pwd)"
cd "$R"
fail=0
bad() { echo "FAIL: $*" >&2; fail=1; }

echo "== plists"
python3 -I - "$R" <<'PY' || fail=1
import plistlib, sys, os
r = sys.argv[1]
ok = True
def load(p, subst=False):
    b = open(os.path.join(r, p), 'rb').read()
    if subst:
        b = b.replace(b'@BUNDLE_ID@', b'com.example.T').replace(b'@VERSION@', b'1.0.0')
    return plistlib.loads(b)
def masks(d):
    out = {}
    for k, v in d['IOKitPersonalities'].items():
        if v.get('IOClass') == 'AppleUSBHostMergeProperties':
            m = v['IOProviderMergeProperties']
            if (m['idVendor'], m['idProduct']) != (0x0489, 0xE0D8):
                print('FAIL: %s does not mask to 0489:E0D8' % k); return None
            out[k] = (v['idVendor'], v['idProduct'])
    return out
full = load('Source/Info.plist.in', True)
po = load('Prebuilt/MT7902BT-PlistOnly.kext/Contents/Info.plist')
load('EFI-Snippets/config-snippets.plist')
mf, mp = masks(full), masks(po)
if mf is None or mp is None or mf != mp or not mf:
    print('FAIL: USB ID masks differ between the full and the plist-only kext, or are empty'); ok = False
if 'MT7902BT' not in full['IOKitPersonalities'] or full['IOKitPersonalities']['MT7902BT']['IOClass'] != 'MT7902BT':
    print('FAIL: driver personality missing'); ok = False
if 'CFBundleExecutable' in po:
    print('FAIL: plist-only kext must not name an executable'); ok = False
print('masks:', ', '.join('%04X:%04X' % v for v in mf.values()))
sys.exit(0 if ok else 1)
PY

echo "== firmware"
( cd Firmware && if command -v sha256sum >/dev/null 2>&1; then sha256sum -c SHA256SUMS; else shasum -a 256 -c SHA256SUMS; fi ) || bad "firmware hash"

echo "== shell syntax"
for f in build.sh setup-bluetooth.sh Tools/*.sh; do sh -n "$f" 2>/dev/null || bash -n "$f" || bad "$f"; done

echo "== extra USB id generator"
sh Tools/make-personality.sh 13d3 3579 | python3 -I -c '
import plistlib,sys
d=plistlib.loads(("<plist version=\"1.0\"><dict>"+sys.stdin.read()+"</dict></plist>").encode())
assert list(d)==["MT7902 Bluetooth 13D3:3579"]' || bad "make-personality.sh output"

SDK="${1:-${MACKERNELSDK:-}}"
if [ -n "$SDK" ] && [ -d "$SDK/Headers" ] && command -v clang >/dev/null 2>&1; then
    echo "== cross-compile (objects only)"
    T=$(mktemp -d)
    set -- -target x86_64-apple-macos11.0 -mkernel -nostdinc -fno-builtin -fno-common -O2 \
        '-DMT7902BT_VERSION_STR="1.0.0"' -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
        -ISource "-I$SDK/Headers" "-I$SDK/Headers/IOKit" -Wall -Wextra -Wno-unused-parameter -Werror
    clang++ -x c++ -std=gnu++17 -fno-exceptions -fno-rtti -fapple-kext "$@" -c Source/MT7902BT.cpp -o "$T/a.o" || bad "MT7902BT.cpp"
    clang -x c "$@" -DMT7902BT_BUNDLE_ID=com.example.T -c Source/MT7902BT_info.c -o "$T/b.o" || bad "MT7902BT_info.c"
    rm -rf "$T"
else
    echo "== cross-compile skipped (no clang or no MacKernelSDK path given)"
fi

[ "$fail" -eq 0 ] && echo "ALL CHECKS PASSED" || { echo "CHECKS FAILED" >&2; exit 1; }
