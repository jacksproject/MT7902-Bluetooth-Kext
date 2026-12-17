# MT7902-Bluetooth-Kext

Bluetooth-only kext for the **MediaTek MT7902** combo card on a Hackintosh, tested target: Asus Vivobook 15 (M1502YA), macOS 15 and 26, OpenCore.
It is the Bluetooth half of [MT7902WiFi](https://github.com/jacksproject/MT7902-WiFi-Kext), split into its own kext so it can be used with any (or no) Wi-Fi kext. Native macOS Bluetooth is used: **`BlueToolFixup` is required**, `SimpleMtkBtFw` / `SimpleMtkBtPatcher` are not.

> Status: assembled from the working method in MT7902WiFi / YYavicWiFi. The author of that method has not confirmed it on MT7902 hardware, and this repo was written without access to a Mac. The sources are checked by CI (cross-compile of the C++, plist and shell checks, then a full build on a macOS runner), but nobody has booted it yet. Please report results.

## How it works

| Piece | What it does |
| :--- | :--- |
| `MT7902BT.kext` USB personality | `AppleUSBHostMergeProperties` rewrites the Bluetooth USB ID `13D3:3579` to `0489:E0D8`, the MT7922 ID that macOS's `bluetoothd` already knows |
| `MT7902BT` class (IOResources match) | writes NVRAM `bluetoothInternalControllerInfo` (14 zero bytes) and `bluetoothExternalDongleFailed` (1 zero byte), so `bluetoothd` uses the USB controller. Result in `ioreg -l \| grep mt7902-bt` |
| `setup-bluetooth.sh` | installs the MT7902 firmware to `/etc/bluetool/` (as the MT7922 name `bluetoothd` asks for, and its own); on macOS 26 makes the one-byte BlueToolFixup change |
| `BlueToolFixup` + `Lilu` | stock Acidanthera kexts; allow a third-party USB controller |

## Get it

* **Release / CI artifact**: every push builds on GitHub Actions. Download `MT7902BT-<version>.zip` from the latest [release](../../releases) or from the **Actions** run (Artifacts). It contains the built kext, the plist-only fallback, firmware, scripts and snippets.
* **Build it yourself** (Mac with full Xcode): `bash build.sh` gives `build/MT7902BT.kext`. It fetches the pinned MacKernelSDK itself. No Xcode project is involved, just clang.
* **No build at all**: `Prebuilt/MT7902BT-PlistOnly.kext` has the USB ID mask only (no executable). With it the two NVRAM values must be in `config.plist`; see `EFI-Snippets/config-snippets.plist`.

Use either the full kext or the plist-only one, not both.

## Install

1. Copy `MT7902BT.kext`, `Lilu.kext` and `BlueToolFixup.kext` ([BrcmPatchRAM](https://github.com/acidanthera/BrcmPatchRAM/releases) 2.7.2, take BlueToolFixup only) to `EFI/OC/Kexts/`. Add them under `Kernel -> Add` in this order: Lilu, BlueToolFixup, MT7902BT (entries in `EFI-Snippets/config-snippets.plist`).
2. Mount the EFI partition, then run once from this folder:
   ```sh
   sudo sh setup-bluetooth.sh
   # or: sudo sh setup-bluetooth.sh /Volumes/EFI/EFI/OC/Kexts/BlueToolFixup.kext
   ```
   Existing firmware files are backed up as `.orig`; `sudo sh setup-bluetooth.sh --uninstall` restores them. On macOS 15 the BlueToolFixup step is skipped. The script only edits BlueToolFixup if it finds the exact expected bytes once, and keeps a backup in your home folder.
3. Remove `SimpleMtkBtFw`, `SimpleMtkBtPatcher` and `-btlfxboardid -btlfxallowanyaddr` if present.
4. The Bluetooth USB port must be mapped as **internal** in your USB map.
5. **Shut down completely** (about 30 s without power), start, and check System Information -> Bluetooth (`Transport: USB`, `State: On`).

## Boot arguments

| Boot-arg | Effect |
| :--- | :--- |
| `-mt7902btoff` (or `-mt7902nobt`) | the kext does not write NVRAM (set the values in `config.plist` yourself) |

## Different USB ID

Included: `13D3:3579`, `13D3:3580`, `13D3:3594`, `13D3:3596`, `0489:E156`, `0E8D:1EDE` (the MT7902 Bluetooth IDs listed in Linux btusb patches). Find yours with `ioreg -p IOUSB -l -w0 | grep -E '"(idVendor|idProduct)"'` (decimal), then:

```sh
sh Tools/make-personality.sh <vid-hex> <pid-hex>
```

Paste the printed entry into `IOKitPersonalities` of `Source/Info.plist.in` and `Prebuilt/MT7902BT-PlistOnly.kext/Contents/Info.plist` (`sh Tools/check.sh` verifies both agree), or just into the built kext's `Info.plist`. A pull request with your ID is welcome.

## With MT7902WiFi.kext

It still contains the same USB ID personalities and NVRAM code. Running both is harmless. For a clean split, boot with `-mt7902nobt` and delete its `MT7902 Bluetooth ...` / `MT7922 Bluetooth ...` personalities.

## Troubleshooting

* `ioreg -l | grep mt7902-bt` should show `bluetoothInternalControllerInfo=written` (first boot) then `=present`. Nothing: the kext did not load (check `kextstat | grep -i mt7902`, `ocvalidate`, kext order).
* `bluetoothd` shows `HCI initialization failed`: check both firmware files in `/etc/bluetool/`, and that the mask matched: the Bluetooth USB device should report `idVendor` 1161 and `idProduct` 57560.
* macOS 26, log shows `HCI Transport is set to USB` without `SRS`: the BlueToolFixup byte is not changed yet; rerun the script.
* Always cold boot after changing anything Bluetooth related.
* AirPods may pause audio: the clock fix existed only in `SimpleMtkBtPatcher`.
* Please include `log show --last boot | grep -i -E "MT7902BT|bluetoothd"` in issues.

## Development

```sh
sh Tools/check.sh [path/to/MacKernelSDK]   # plists, firmware hash, shell syntax, cross-compile (needs clang)
bash build.sh                                # macOS + Xcode only
```

CI (`.github/workflows/build.yml`): `check` on Linux (shellcheck, `Tools/check.sh`), then `build` on `macos-15` (build, verify, package). Pushing a tag `vX.Y.Z` that matches `VERSION` publishes a release.

## Credits and licences

* Method and code: MT7902WiFi / YYavicWiFi by Yusufcan Yavic and jacksproject (GPL-3.0-or-later).
* `BlueToolFixup` and `Lilu`: Acidanthera. Build SDK: [acidanthera/MacKernelSDK](https://github.com/acidanthera/MacKernelSDK).
* Firmware `BT_RAM_CODE_MT7902_1_1_hdr.bin`: MediaTek, redistributed under `Licenses/LICENCE.mediatek` (not covered by the GPL).
* This repository: GPL-3.0-or-later, see `LICENSE`.
