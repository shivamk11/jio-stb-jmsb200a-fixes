# Jio STB JMSB200A — Core Fixes

Fixes for broken core Android TV functionality on the **Jio JMSB200A** set-top box. Tested on firmware `24.1.39` and `25.1.9`.

This repo does **not** tell you what apps to install or how to set up your launcher. It only fixes things that should work on a stock Android TV box but don't.

---

## What This Fixes

| # | Broken | Root Cause |
|---|---|---|
| 1 | **Home key does nothing** | `user_setup_complete=0` — Android intercepts the key before it reaches the launcher |
| 2 | **Mic/voice key does nothing** | `voice_recognition_service` points at a disabled Jio app instead of Google |
| 3 | **Settings → Device Preferences → Google Assistant crashes/hangs** | Jio voice assistant app intercepts the Settings navigation path |
| 4 | **Box sleeps after 28 min of no key press** | `com.jiostb.inactivitytimer` system app running with a hardcoded overlay |
| 5 | **Re-enabling packages accidentally kills the remote** | 9 Jio packages look like bloat but control Bluetooth remote and UI overlays |

---

## Prerequisites

- ADB enabled: **Settings → Device Preferences → About → Build number** (tap 7×) → **Developer Options → Network debugging**
- Magisk installed with root working: `adb shell su -c id` must return `uid=0`
- Mac or Linux host with `adb` in PATH

```bash
adb connect YOUR_BOX_IP:5555
adb -s YOUR_BOX_IP:5555 shell su -c id   # → uid=0(root)
```

---

## Quick Fix

```bash
git clone https://github.com/shivamk11/jio-stb-jmsb200a-fixes
cd jio-stb-jmsb200a-fixes

# Edit the IP at the top of the script
nano scripts/apply_all_fixes.sh

chmod +x scripts/apply_all_fixes.sh
./scripts/apply_all_fixes.sh

# Reboot, then verify
adb -s YOUR_BOX_IP:5555 reboot
# wait ~60 seconds
chmod +x scripts/verify_all.sh
./scripts/verify_all.sh
```

---

## Fix 1 — Home Key

**Symptom:** Home button on remote does nothing, or launches the Jio setup wizard.

**Root cause:** `user_setup_complete` is `0`. Android's `PhoneWindowManager` intercepts `KEYCODE_HOME` and routes it to the setup activity instead of your default launcher. This is a firmware 24.1.39 bug — the provisioning flow never completes automatically.

```bash
adb shell settings put secure user_setup_complete 1
adb shell settings put global device_provisioned 1
adb shell settings put secure tv_user_setup_complete 1
```

No reboot needed. Home key works immediately.

---

## Fix 2 — Mic / Voice Key

**Symptom:** Pressing the mic button does nothing. Google voice search doesn't activate.

**Root cause:** Two compounding issues:

1. `voice_recognition_service` points at `com.android.app.jio.voiceassist` (a disabled Jio app). This is the STT engine setting — different from `voice_interaction_service`. Every existing guide only sets the interaction service and misses this one.
2. On firmware 24.1.39, Katniss ships as v4.9.0 which doesn't respond to `KEYCODE_ASSIST`. Update it via the Play Store or Aurora Store on the box.

> **The critical distinction:**
> - `voice_interaction_service` → assistant UI session manager
> - `voice_recognition_service` → speech-to-text engine ← **different class path, commonly missed**

```bash
# Assistant UI
adb shell settings put secure voice_interaction_service \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

adb shell settings put secure assistant \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

# STT engine — note the different class path
adb shell settings put secure voice_recognition_service \
  com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
```

These settings survive until something resets them (e.g. a Jio OTA). Install the [Magisk module](#magisk-module) to re-apply them on every boot.

---

## Fix 3 — Google Assistant Settings Crash

**Symptom:** Settings → Device Preferences → Google Assistant hangs or crashes the Settings app entirely.

**Root cause:** `com.android.app.jio.voiceassist` registers itself as a `VoiceInteractionService` and intercepts the Settings navigation. When Settings tries to open its UI and gets no response (the app is broken), the Settings activity deadlocks and the system kills it.

```bash
adb shell pm disable-user --user 0 com.android.app.jio.voiceassist
adb shell am force-stop com.android.app.jio.voiceassist
```

---

## Fix 4 — Inactivity Sleep Overlay

**Symptom:** After ~28 minutes of no key press, a fullscreen overlay appears saying the box will sleep, then the box sleeps.

**Root cause:** `com.jiostb.inactivitytimer` is a system priv-app at `/system/priv-app/JioSTBInactivityTimer/`. It reads `jio_inactivity_config` from global settings and draws a `TYPE_APPLICATION_OVERLAY` window when idle. It is not present on firmware 25.1.9.

Three-layer fix (apply all three for full coverage):

```bash
# Layer 1: Tell the app to disable itself via its own config
adb shell settings put global jio_inactivity_config \
  '{"inactivity_status_modified_time":1420050614948,"inactivity_status":false,"inactivity_window_timeout":0}'
adb shell settings put global jio_inactivity_dismiss 1

# Layer 2: Prevent it from starting on next boot
adb shell pm disable-user --user 0 com.jiostb.inactivitytimer

# Layer 3: Hide the system APK via Magisk (survives OTA resets)
adb shell su -c 'mkdir -p /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer'
adb shell su -c 'touch /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer/.replace'
```

Reboot after Layer 3. After reboot, `ps -A | grep inactiv` should return nothing.

---

## Fix 5 — Safe Debloat (What to Keep vs Disable)

> [!CAUTION]
> These 9 packages look like Jio bloat but **must stay enabled**. Disabling them kills the Bluetooth remote, UI overlays, and settings.

| Package | Why keep it |
|---|---|
| `com.jio.remote.btserver` | Bluetooth remote RFCOMM server — disabling this kills the remote |
| `com.jio.sdk` | Shared SDK used by hardware abstraction components |
| `com.jio.doubletaphome.overlay` | Home button behavior overlay |
| `com.jio.overlay.common` | Common UI overlays |
| `com.jio.stb.bluetooth.profile.overlay` | BT profile overlay |
| `com.jio.stb.rcuupdate` | Remote firmware updater |
| `com.jio.stb.settings.provider.overlay` | Settings ContentProvider overlay |
| `com.jio.tvsettings.overlay` | TV settings overlay |
| `com.rjil.jiostbsetting` | STB settings provider |

If you accidentally disabled any of these:
```bash
adb shell pm enable com.jio.remote.btserver
# repeat for each package above
```

For the full categorized list of what is safe to disable, see [docs/package_allowlist.md](docs/package_allowlist.md).

---

## Magisk Module

The `magisk-module/` directory contains the `jio-fixes` module. It does two things:

1. **`service.sh`** — re-applies the three voice service settings on every boot, so a Jio OTA or system reset can't break mic/voice again.
2. **`.replace` file** — hides the `JioSTBInactivityTimer` system APK via Magisk's overlayfs so it can never load.

**Install via ADB:**
```bash
# The module is already set up on the box if you ran apply_all_fixes.sh.
# To install fresh on a new box:
cd magisk-module
zip -r ../jio-fixes.zip .
adb push ../jio-fixes.zip /sdcard/
adb shell su -c 'magisk --install-module /sdcard/jio-fixes.zip'
adb reboot
```

---

## Verify Everything

```bash
chmod +x scripts/verify_all.sh
./scripts/verify_all.sh
```

Expected output: **16 passed, 0 failed 🎉**

---

## Files

```
├── scripts/
│   ├── apply_all_fixes.sh   # Run this first
│   └── verify_all.sh        # Run after reboot to confirm
├── magisk-module/           # Magisk module for boot persistence
│   ├── module.prop
│   ├── service.sh           # Re-applies voice settings on every boot
│   └── system/priv-app/JioSTBInactivityTimer/.replace
└── docs/
    ├── root_causes.md       # Technical explanation of each issue
    └── package_allowlist.md # Full Jio package list — keep vs disable
```

---

## Why Does This Happen?

Short answer: firmware `24.1.39` ships with `user_setup_complete=0` (provisioning never finished), `voice_recognition_service` pointing at a Jio app, and an active inactivity timer that isn't in newer firmware. See [docs/root_causes.md](docs/root_causes.md) for the full technical breakdown.
