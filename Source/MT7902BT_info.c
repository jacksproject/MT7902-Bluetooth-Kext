/* SPDX-License-Identifier: GPL-3.0-or-later
 * MT7902BT kmod info. Derived from MT7902AirWiFiLayer_info.c (Yusufcan Yavic).
 * MT7902BT_BUNDLE_ID and MT7902BT_VERSION_STR come from build.sh (-D). */
#include <mach/mach_types.h>

#ifndef MT7902BT_BUNDLE_ID
#define MT7902BT_BUNDLE_ID com.hackintosh.MT7902BT
#endif
#ifndef MT7902BT_VERSION_STR
#define MT7902BT_VERSION_STR "0.0.0"
#endif

extern kern_return_t _start(kmod_info_t *ki, void *data);
extern kern_return_t _stop(kmod_info_t *ki, void *data);

/* KMOD_EXPLICIT_DECL stringifies its first argument, so the bundle id macro has
 * to be expanded first: go through one more macro level. */
#define MT7902BT_KMOD_DECL(name, version, start, stop) KMOD_EXPLICIT_DECL(name, version, start, stop)
__attribute__((visibility("default"))) MT7902BT_KMOD_DECL(MT7902BT_BUNDLE_ID, MT7902BT_VERSION_STR, _start, _stop)
__private_extern__ kmod_start_func_t *_realmain = 0;
__private_extern__ kmod_stop_func_t *_antimain = 0;
__private_extern__ int _kext_apple_cc = __APPLE_CC__ ;
