// SPDX-License-Identifier: GPL-3.0-or-later
// MT7902BT: Bluetooth helper for the MediaTek MT7902 on macOS (Hackintosh).
// The NVRAM logic is taken from yy_bt_nvram() in MT7902WiFi / YYavicWiFi
// (Copyright (C) 2026 Yusufcan Yavic, GPL-3.0-or-later).

#include "MT7902BT.hpp"

#include <IOKit/IOLib.h>
#include <IOKit/IODeviceTreeSupport.h>   // gIODTPlane
#include <IOKit/IORegistryEntry.h>
#include <libkern/c++/OSData.h>
#include <libkern/libkern.h>
#include <pexpert/pexpert.h>             // PE_parse_boot_argn
#include <string.h>

#define super IOService
OSDefineMetaClassAndStructors(MT7902BT, IOService)

#ifndef MT7902BT_VERSION_STR
#define MT7902BT_VERSION_STR "dev"
#endif

/*
 * bluetoothd only uses a USB Bluetooth controller when the Mac reports no
 * internal controller and no failed external dongle. On a real Mac these are
 * set by the firmware; on a Hackintosh they must be set here (or in config.plist).
 */
#define BT_NVRAM_GUID "7C436110-AB2A-4BBB-A880-FE41995C9F82"

struct NvramVar {
    const char  *key;      // "GUID:name"
    unsigned int len;      // length of the all-zero value
};

static const NvramVar kNvramVars[] = {
    { BT_NVRAM_GUID ":bluetoothInternalControllerInfo", 14 },
    { BT_NVRAM_GUID ":bluetoothExternalDongleFailed",    1 },
};
#define NVRAM_VAR_COUNT (sizeof(kNvramVars) / sizeof(kNvramVars[0]))
// "GUID:" prefix length, to print the bare variable name
#define NVRAM_PREFIX_LEN (sizeof(BT_NVRAM_GUID))

void MT7902BT::setStatus(const char *text)
{
    setProperty("mt7902-bt", text);
}

bool MT7902BT::start(IOService *provider)
{
    if (!super::start(provider))
        return false;

    setProperty("mt7902-bt-version", MT7902BT_VERSION_STR);

    uint32_t v = 0;
    if (PE_parse_boot_argn("-mt7902btoff", &v, sizeof(v)) ||
        PE_parse_boot_argn("-mt7902nobt", &v, sizeof(v))) {
        IOLog("MT7902BT: NVRAM setup off (boot-arg)\n");
        setStatus("off (boot-arg)");
    } else {
        applyNvram();
    }

    registerService();
    return true;
}

void MT7902BT::stop(IOService *provider)
{
    super::stop(provider);
}

void MT7902BT::applyNvram(void)
{
    static const uint8_t zeros[14] = { 0 };   // longest value is 14 bytes
    char res[160];
    size_t rl = 0;
    res[0] = '\0';

    IORegistryEntry *nv = IORegistryEntry::fromPath("/options", gIODTPlane);
    if (nv == NULL) {
        IOLog("MT7902BT: NVRAM /options not found\n");
        setStatus("NVRAM /options not found");
        return;
    }

    for (unsigned int i = 0; i < NVRAM_VAR_COUNT; i++) {
        const char *name = kNvramVars[i].key + NVRAM_PREFIX_LEN;
        const unsigned int len = kNvramVars[i].len;
        const char *state;

        OSObject *cur = nv->copyProperty(kNvramVars[i].key);
        OSData *d = OSDynamicCast(OSData, cur);
        bool same = d != NULL && d->getLength() == len &&
                    memcmp(d->getBytesNoCopy(), zeros, len) == 0;
        if (cur != NULL)
            cur->release();

        if (same) {
            state = "present";
        } else {
            OSData *nd = OSData::withBytes(zeros, len);
            bool ok = nd != NULL && nv->setProperty(kNvramVars[i].key, nd);
            if (nd != NULL)
                nd->release();
            state = ok ? "written" : "FAILED";
        }
        IOLog("MT7902BT: NVRAM %s %s\n", name, state);

        if (rl < sizeof(res) - 1) {
            int n = snprintf(res + rl, sizeof(res) - rl, "%s%s=%s", rl ? " " : "", name, state);
            if (n > 0)
                rl += (size_t)n;
            if (rl >= sizeof(res))
                rl = sizeof(res) - 1;
        }
    }

    nv->release();
    setStatus(res);
}
