# Jio STB JMSB200A — Root, Debloat & Fix Guide

> **Community documentation** for rooting, debloating, and fixing the Jio Set-Top Box (JMSB200A) — covering both firmware versions (`24.1.39` and `25.1.9`).

This guide documents every issue encountered on a factory-fresh JMSB200A running firmware **24.1.39** and the exact fixes applied to bring it to parity with a **25.1.9** box. It is meant for anyone who has already rooted their box with Magisk and wants a reproducible, automated setup.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Device Overview](#device-overview)
3. [What Was Broken and Why](#what-was-broken-and-why)
4. [Quick Start (Automated Fix)](#quick-start-automated-fix)
5. [Issue-by-Issue Breakdown](#issue-by-issue-breakdown)
6. [Debloat — What to Disable vs Keep](#debloat--what-to-disable-vs-keep)
7. [Magisk Module (jio-fixes)](#magisk-module-jio-fixes)
8. [Apps to Install](#apps-to-install)
9. [Verification Checklist](#verification-checklist)
10. [Known Limitations](#known-limitations)
11. [Contributing](#contributing)

---

## Prerequisites

| Requirement | Notes |
|---|---|
| **ADB enabled on the box** | Settings → Device Preferences → About → Build number (7× tap) → Developer Options → USB debugging + Network debugging |
| **Magisk installed** | Follow [Magisk on Jio STB guide](https://github.com/topjohnwu/Magisk) — requires a temporary boot image patch |
| **Root access working** | `adb shell su -c 'id'` must return `uid=0(root)` |
| **MGM GApps module** | Google Play and GApps, installed as a Magisk module |
| **Mac/Linux host** | Scripts use bash; on Windows use WSL2 |
| **ADB tools** | `brew install android-platform-tools` or download from Google |

Connect to your box:
```bash
adb connect 192.168.x.x:5555
adb -s 192.168.x.x:5555 shell id   # should print uid=0 if root is working
```

---

## Device Overview

| Property | Box 1 (Reference) | Box 2 (Target — 24.1.39) |
|---|---|---|
| Model | JMSB200A | JMSB200A |
| Firmware | 25.1.9 | 24.1.39 |
| Active slot | `_a` | `_b` |
| Android version | Android TV 11+ | Android TV 11 |
| `user_setup_complete` | 1 | **0** ← root cause of many issues |

---

## What Was Broken and Why

> [!IMPORTANT]
> The core root cause of **12 distinct issues** on firmware 24.1.39 is that the provisioning flow never completed: `user_setup_complete=0`. This one flag causes the Android `PhoneWindowManager` to intercept keys before they reach the launcher, and cascades into broken Home key, broken mic key, and a Jio assistant crash.

See [docs/root_causes.md](docs/root_causes.md) for the full technical deep-dive.

Summary of issues found:

| # | Issue | Root Cause |
|---|---|---|
| 1 | **Home key broken** | `user_setup_complete=0`; setup wraith intercepts `KEYCODE_HOME` |
| 2 | **Mic/Voice key broken** | `voice_recognition_service` pointing at Jio's disabled app + old Katniss |
| 3 | **MicBridge not installed** | `dev.dedsec.micbridge` absent; needed for mic accessibility interception |
| 4 | **Katniss too old** | v4.9.0 on 24.1.39 vs v7.55 needed; old Katniss ignores `KEYCODE_ASSIST` |
| 5 | **26 apps missing** | Never installed; needs manual pull from a 25.1.9 box or sideload |
| 6 | **9 Jio hardware packages accidentally disabled** | Overzealous debloating disabled remote BT, overlays, SDK |
| 7 | **Gboard not default IME** | Jio Swarachakra set as default |
| 8 | **Screensaver points to Jio** | `active_dream` / `screensaver_components` set to `com.jio.screensaver` |
| 9 | **HDMI-CEC not fully enabled** | Settings not set to 1 |
| 10 | **CleanYourTV file ownership wrong** | UID is `10047` on 24.1.39, not `10125`; wallpaper/config unreadable |
| 11 | **Google Assistant Settings crash** | `com.android.app.jio.voiceassist` enabled + intercepting Settings path |
| 12 | **Jio inactivity overlay** | `com.jiostb.inactivitytimer` active with 28-min timeout; not in 25.1.9 |

---

## Quick Start (Automated Fix)

```bash
# Clone this repo
git clone https://github.com/YOUR_USERNAME/jio-stb-jmsb200a-fixes
cd jio-stb-jmsb200a-fixes

# Edit the target IP address in the script
nano scripts/apply_all_fixes.sh   # Change BOX_IP at the top

# Run the full fix
chmod +x scripts/apply_all_fixes.sh
./scripts/apply_all_fixes.sh
```

> [!WARNING]
> The script assumes Magisk and root are already working. It will not root your box for you.

---

## Issue-by-Issue Breakdown

### Issue 1: Home Key Broken

**Symptom:** Pressing the Home button on the remote does nothing, or takes you to the Jio setup wizard instead of the launcher.

**Root cause:** `settings get secure user_setup_complete` returns `0`. Android's `PhoneWindowManager.interceptKeyBeforeDispatching()` skips Home key routing when setup is marked incomplete, sending the event to the setup activity instead.

**Fix:**
```bash
adb shell settings put secure user_setup_complete 1
adb shell settings put global device_provisioned 1
adb shell settings put secure tv_user_setup_complete 1
adb shell cmd package set-home-activity com.gathin.tvhome/.MainActivity
```

---

### Issue 2: Mic/Voice Key Broken

**Symptom:** Pressing the mic button on the remote does nothing. Google Assistant does not activate.

**Root cause (layered):**
1. `voice_recognition_service` was set to `com.android.app.jio.voiceassist/.voice.VoiceService.VoiceServiceWrapper` — a Jio service that was also disabled, so Android fell back to nothing.
2. Even after fixing the setting, Katniss `4.9.0` (shipped with 24.1.39) doesn't respond to `KEYCODE_ASSIST`. You need Katniss `7.x` (versionCode ≥ 15040477).

> [!IMPORTANT]
> `voice_recognition_service` and `voice_interaction_service` have **different class paths** for Katniss. This is the most common mistake — every guide only mentions `voice_interaction_service`.

**Fix:**
```bash
# voice_interaction_service (the assistant UI)
adb shell settings put secure voice_interaction_service \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

# assistant (same as above)
adb shell settings put secure assistant \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

# voice_recognition_service (the STT engine — DIFFERENT class path!)
adb shell settings put secure voice_recognition_service \
  com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
```

Then upgrade Katniss (see [Apps to Install](#apps-to-install)).

---

### Issue 3: MicBridge Not Installed

**Symptom:** Even after Katniss settings are correct, the physical mic button doesn't work.

**Root cause:** `dev.dedsec.micbridge` is a small accessibility service that intercepts the mic key hardware event and routes it to Katniss. Without it, the button press is consumed by the system but never forwarded.

**Fix:**
```bash
# Install MicBridge APK (get from GitHub or pull from a working box)
adb install -r micbridge.apk

# Enable the accessibility service
adb shell settings put secure enabled_accessibility_services \
  dev.dedsec.micbridge/.MicA11yService
adb shell settings put secure accessibility_enabled 1
```

MicBridge APK: https://github.com/d4rken-org/mic-bridge (or pull from a working box with `adb pull`)

---

### Issue 4: Katniss Version Too Old

**Symptom:** Mic key still not working after all settings are correct.

**Root cause:** Katniss `4.9.0` (versionCode 13003570) on firmware 24.1.39 does not properly handle `KEYCODE_ASSIST`. You need versionCode ≥ 15040477 (`7.55.87+964183260.01`).

**Fix:** Pull and install Katniss from a 25.1.9 box (it's a split APK — base + 3 config splits):
```bash
# Pull from a working box
adb -s BOX1_IP:5555 shell pm path com.google.android.katniss
# Returns all split paths — pull each one, then:
adb -s BOX2_IP:5555 install-multiple -r -d base.apk split_config.1.apk split_config.2.apk split_config.3.apk
```

---

### Issue 5: 26 Apps Missing

Apps present on 25.1.9 but absent on a fresh 24.1.39 box:

| Package | App name |
|---|---|
| `com.apple.atve.androidtv.appletv` | Apple TV |
| `com.google.android.inputmethod.latin` | Gboard |
| `com.google.android.youtube.tv` | YouTube for TV |
| `com.hamondev.shevery` | Shevery |
| `com.mixplorer` | MiXplorer |
| `com.nuvio.tv` | Nuvio |
| `com.plexapp.android` | Plex |
| `com.topjohnwu.magisk` | Magisk |
| `com.user.androidsettings` | Android Settings shortcut |
| `com.user.jiosettings` | Jio Settings shortcut |
| `dev.dedsec.micbridge` | MicBridge |
| `io.github.sds100.keymapper` | KeyMapper |
| `io.github.wingedpanther.openshelf` | OpenShelf |
| `me.zhanghai.android.files` | Material Files |
| `org.jellyfin.androidtv` | Jellyfin |
| `org.localsend.localsend_app` | LocalSend |
| `com.google.android.katniss` | Google Katniss (updated) |
| `com.gathin.tvhome` | CleanYourTV |

Pull and install from a working 25.1.9 box using `scripts/pull_apps_from_box1.sh`.

---

### Issue 6: 9 Jio Hardware Packages Accidentally Disabled

> [!CAUTION]
> These packages look like bloat but are **required** for the remote, Bluetooth, overlays, and settings to work. **Do NOT disable them.**

| Package | Purpose |
|---|---|
| `com.jio.doubletaphome.overlay` | Home button double-tap overlay |
| `com.jio.overlay.common` | Common UI overlays |
| `com.jio.remote.btserver` | Bluetooth remote server |
| `com.jio.sdk` | Jio SDK used by other apps |
| `com.jio.stb.bluetooth.profile.overlay` | BT profile overlay |
| `com.jio.stb.rcuupdate` | Remote control firmware update |
| `com.jio.stb.settings.provider.overlay` | Settings provider overlay |
| `com.jio.tvsettings.overlay` | TV settings overlay |
| `com.rjil.jiostbsetting` | STB settings provider |

If you accidentally disabled any of these, re-enable with:
```bash
adb shell pm enable com.jio.remote.btserver
# ... (repeat for each)
```

---

### Issue 7: Gboard Not Set as Default IME

**Fix:**
```bash
adb shell ime enable com.google.android.inputmethod.latin/.LatinIME
adb shell ime set com.google.android.inputmethod.latin/.LatinIME
```

---

### Issue 8: Screensaver Points to Jio

**Fix:**
```bash
adb shell settings put secure screensaver_components \
  com.google.android.backdrop/com.google.android.backdrop.Backdrop
adb shell settings put global active_dream \
  com.google.android.backdrop/com.google.android.backdrop.Backdrop
adb shell settings put global saved_config_dream \
  com.google.android.backdrop/com.google.android.backdrop.Backdrop
```

---

### Issue 9: HDMI-CEC Settings

**Fix:**
```bash
adb shell settings put global hdmi_control_enabled 1
adb shell settings put global hdmi_control_auto_device_off_enabled 1
adb shell settings put global hdmi_cec_volume_control_enabled 1
```

---

### Issue 10: CleanYourTV File Ownership Wrong

On firmware 24.1.39, CleanYourTV (`com.gathin.tvhome`) gets installed with UID `10047`, but on 25.1.9 it was `10125`. If wallpaper files were copied from Box 1, they'll have wrong ownership.

**Fix:**
```bash
# Check the actual UID on your box
adb shell dumpsys package com.gathin.tvhome | grep userId
# Then chown with that UID
adb shell su -c 'chown -R 10047:ext_data_rw /sdcard/Android/data/com.gathin.tvhome/files/'

# Also grant location permissions (needed for weather widget)
adb shell pm grant com.gathin.tvhome android.permission.ACCESS_FINE_LOCATION
adb shell pm grant com.gathin.tvhome android.permission.ACCESS_COARSE_LOCATION
```

---

### Issue 11: Google Assistant Settings Crash

**Symptom:** Going to Settings → Device Preferences → Google Assistant crashes or hangs the entire box.

**Root cause:** `com.android.app.jio.voiceassist` is registered as the voice assistant handler and intercepts the Settings navigation. When Android tries to launch the Jio voice app (which is broken/disabled), it hangs the Settings activity.

**Fix:**
```bash
adb shell pm disable-user --user 0 com.android.app.jio.voiceassist
adb shell am force-stop com.android.app.jio.voiceassist
```

---

### Issue 12: Jio Inactivity Timer Overlay

**Symptom:** After ~28 minutes of no key press, an overlay appears saying "No key press detected, box will sleep." The box then sleeps.

**Root cause:** `com.jiostb.inactivitytimer` is a system priv-app (`/system/priv-app/JioSTBInactivityTimer/`) that runs continuously and shows this overlay. It reads configuration from `jio_inactivity_config` global setting. It is **not present** on firmware 25.1.9.

**Fix (3 layers):**
```bash
# Layer 1: Disable via settings (takes effect immediately)
adb shell settings put global jio_inactivity_config \
  '{"inactivity_status_modified_time":1420050614948,"inactivity_status":false,"inactivity_window_timeout":0}'
adb shell settings put global jio_inactivity_dismiss 1
adb shell settings put secure sleep_timeout 2147483647
adb shell settings put system screen_off_timeout 2147483647

# Layer 2: Disable the package
adb shell pm disable-user --user 0 com.jiostb.inactivitytimer

# Layer 3: Magisk .replace file (hides system APK on boot — most permanent)
adb shell su -c 'mkdir -p /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer'
adb shell su -c 'touch /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer/.replace'
```

Reboot after Layer 3 for the Magisk hide to take effect.

---

## Debloat — What to Disable vs Keep

See [docs/package_allowlist.md](docs/package_allowlist.md) for the complete categorized list.

**TL;DR:**
- **Safe to disable** (40+ packages): Jio media apps, Jio voice assistant, Jio screensaver, Jio FTI setup, Jio inactivity timer, Jio store, etc.
- **Must keep enabled** (9 critical packages): The ones listed in Issue 6 above.
- **Uninstallable as user apps**: Most Jio apps are system-signed and cannot be uninstalled — only disabled. Use `pm disable-user --user 0 <package>`.
- **Magisk `.replace` trick**: For apps that resist `pm disable` (SecurityException), create an empty `.replace` file in a Magisk module at the same path as the system APK.

---

## Magisk Module (jio-fixes)

The `magisk-module/` directory in this repo contains the full `jio-fixes` Magisk module that persists critical settings across reboots.

### Module structure

```
jio-fixes/
├── module.prop
├── service.sh          ← re-applies voice settings on every boot
├── post-fs-data.sh     ← (optional) runs before data mount
└── system/
    └── priv-app/
        └── JioSTBInactivityTimer/
            └── .replace    ← hides system inactivity timer APK
```

### `service.sh` contents

```sh
#!/system/bin/sh
while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
sleep 3

# Voice interaction service (the assistant UI)
settings put secure voice_interaction_service \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

# Assistant shortcut
settings put secure assistant \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

# Voice recognition service (the STT engine — DIFFERENT class path!)
settings put secure voice_recognition_service \
  com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
```

> [!NOTE]
> This `service.sh` also includes the `voice_recognition_service` fix — missing from most guides and from the original Box 1 setup. It's recommended to add this line to Box 1's `service.sh` as well.

### Installing the module

```bash
# Method 1: via Magisk Manager UI (upload the zip)
# Method 2: via ADB
adb push jio-fixes.zip /sdcard/
adb shell su -c 'magisk --install-module /sdcard/jio-fixes.zip'
adb reboot
```

---

## Apps to Install

Use `scripts/pull_apps_from_box1.sh` to pull all required APKs from a working 25.1.9 reference box and install them to the target box. If you don't have a reference box, install each APK manually from their respective sources:

| App | Source |
|---|---|
| Gboard | Google Play (via Aurora Store or Play Store) |
| YouTube TV | Google Play |
| MicBridge | https://github.com/d4rken-org/mic-bridge |
| KeyMapper | https://github.com/sds100/KeyMapper |
| LocalSend | https://github.com/localsend/localsend |
| Jellyfin | https://github.com/jellyfin/jellyfin-androidtv |
| Material Files | https://github.com/zhanghai/MaterialFiles |
| Plex | https://www.plex.tv/media-server-downloads/ |
| CleanYourTV | https://cleanurplex.com (beta APK — contact developer) |
| Katniss | Pull from a 25.1.9 box (not distributable) |

---

## Verification Checklist

After running all fixes and rebooting:

```bash
BOX="adb -s YOUR_BOX_IP:5555"

# 1. Home key
$BOX shell input keyevent KEYCODE_HOME
# → Should land on CleanYourTV launcher

# 2. Mic key (press physical button, or simulate):
$BOX shell input keyevent KEYCODE_ASSIST
# → Katniss overlay should appear

# 3. user_setup_complete
$BOX shell settings get secure user_setup_complete   # → 1

# 4. Voice recognition service
$BOX shell settings get secure voice_recognition_service
# → com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService

# 5. Inactivity timer
$BOX shell pm list packages -d | grep inactivitytimer   # → empty (disabled)
$BOX shell ps -A | grep inactiv                          # → empty after reboot

# 6. MicBridge running
$BOX shell ps -A | grep micbridge   # → dev.dedsec.micbridge process

# 7. Katniss running
$BOX shell ps -A | grep katniss    # → both :interactor and :search

# 8. Jio voice assist disabled
$BOX shell pm list packages -d | grep voiceassist   # → com.android.app.jio.voiceassist

# 9. Settings → Device Preferences → Google Assistant → Should NOT crash
```

---

## Known Limitations

- **System APK uninstall**: Jio system apps cannot be truly uninstalled without modifying the system partition. `pm disable-user` and Magisk `.replace` are the best options.
- **Firmware OTA**: If Jio pushes a firmware OTA, `user_setup_complete` may be reset to 0 again. The Magisk `service.sh` re-applies voice settings but not the provisioning flags. Keep this runbook for reference.
- **Katniss updates**: The updated Katniss APK must be pulled from a 25.1.9 box — it's a Google-signed app and cannot be redistributed here.
- **`com.jio.jiosmartsecurityserver`**: Resists `pm disable` with SecurityException. Harmless if left enabled.

---

## Contributing

PRs welcome! Especially for:
- Findings on other firmware versions
- Automated verification scripts
- Alternative APK sources for apps that need a reference box

Please include your firmware version and device model in any issue/PR.

---

*Documented by the community, for the community. Not affiliated with Jio, Google, or any device manufacturer.*
