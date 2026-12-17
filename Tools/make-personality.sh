#!/bin/sh
# Prints an extra IOKitPersonalities entry for Prebuilt/MT7902BT-PlistOnly.kext/Contents/Info.plist
# so a Bluetooth USB ID other than 13D3:3579 is masked to 0489:E0D8 as well.
#
#   sh make-personality.sh 13d3 3579        (VID PID in hex, as shown by lsusb / System Information)
#
# Find your ID in macOS:  ioreg -p IOUSB -l -w0 | grep -E '"(idVendor|idProduct)"'   (decimal)
# Paste the output inside <dict> ... </dict> of IOKitPersonalities in BOTH Source/Info.plist.in and
# Prebuilt/MT7902BT-PlistOnly.kext/Contents/Info.plist (Tools/check.sh verifies they match).
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
[ $# -eq 2 ] || { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1; }
V=$(printf '%s' "$1" | sed 's/^0[xX]//'); P=$(printf '%s' "$2" | sed 's/^0[xX]//')
case "$V$P" in *[!0-9a-fA-F]*|"") echo "error: VID and PID must be hex" >&2; exit 1 ;; esac
VD=$(printf '%d' "0x$V"); PD=$(printf '%d' "0x$P")
VU=$(printf '%s' "$V" | tr a-f A-F); PU=$(printf '%s' "$P" | tr a-f A-F)
cat <<EOF
		<key>MT7902 Bluetooth $VU:$PU</key>
		<dict>
			<key>CFBundleIdentifier</key>
			<string>com.apple.driver.AppleUSBHostMergeProperties</string>
			<key>IOClass</key>
			<string>AppleUSBHostMergeProperties</string>
			<key>IOProviderClass</key>
			<string>IOUSBHostDevice</string>
			<key>IOProviderMergeProperties</key>
			<dict>
				<key>idProduct</key>
				<integer>57560</integer>
				<key>idVendor</key>
				<integer>1161</integer>
			</dict>
			<key>idProduct</key>
			<integer>$PD</integer>
			<key>idVendor</key>
			<integer>$VD</integer>
		</dict>
EOF
