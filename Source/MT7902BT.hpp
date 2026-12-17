// SPDX-License-Identifier: GPL-3.0-or-later
// MT7902BT: Bluetooth helper for the MediaTek MT7902 on macOS (Hackintosh).
// Derived from the Bluetooth setup of MT7902WiFi / YYavicWiFi (Yusufcan Yavic).
#ifndef MT7902BT_HPP
#define MT7902BT_HPP

#include <IOKit/IOService.h>

/*
 * One-shot helper. Matches IOResources, writes the two NVRAM values that make
 * macOS's bluetoothd use a USB Bluetooth controller (see MT7902BT.cpp) and
 * publishes the result as the registry property "mt7902-bt".
 *
 * The USB ID mask itself (13D3:3579 -> 0489:E0D8) is done by the
 * AppleUSBHostMergeProperties personalities in Info.plist, not by this class.
 */
class MT7902BT : public IOService {
    OSDeclareDefaultStructors(MT7902BT)

public:
    bool start(IOService *provider) override;
    void stop(IOService *provider) override;

private:
    void applyNvram(void);
    void setStatus(const char *text);
};

#endif /* MT7902BT_HPP */
