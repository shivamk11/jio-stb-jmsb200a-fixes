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
| 4 | **Box sleeps after 28 min of no key press** | `com.jiostb.inactivitytimer` system app with a hardcoded overlay |
| 5 | **Re-enabling packages after debloat kills the remote** | 9 Jio packages look like bloat but control Bluetooth remote and UI overlays |

The **Magisk module** (`magisk-module/`) persists the fixes across reboots and handles the deeper system-level fixes that `adb shell settings` alone cannot reach — see [Magisk Module](#magisk-module) below.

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

## Quick Fix (One Magisk Zip)

Download **`jio-fixes.zip`** from [**Releases**](https://github.com/shivamk11/jio-stb-jmsb200a-fixes/releases/latest) and flash it in Magisk Manager (or via ADB):

```bash
adb push jio-fixes.zip /sdcard/
adb shell su -c 'magisk --install-module /sdcard/jio-fixes.zip'
adb reboot
```

**What `jio-fixes.zip` does automatically:**
- Detects your firmware (`24.1.39` or `25.1.9`) in `customize.sh`, installs only the matching patched `services.jar`, `PackageInstaller.apk`, and `DroidTvSettings.apk` (or skips them cleanly on other firmwares while keeping all universal fixes), deletes unused files, and clears `/data/system/package_cache/*`.
- Applies provisioning flags (`user_setup_complete=1`, `device_provisioned=1`, `tv_user_setup_complete=1`), voice settings (`voice_recognition_service`, `voice_interaction_service`, `assistant`), HDMI-CEC settings, captive portal bypass, Backdrop screensaver, and inactivity timer disables on every boot via `service.sh`.
- Disables `com.android.app.jio.voiceassist`, `com.jiostb.inactivitytimer`, `com.google.android.tungsten.setupwraith`, and `com.droidlogic.mictoggle`; grants `RECORD_AUDIO` to Katniss; auto-enables `MicBridge` accessibility if installed; and ensures the critical Jio hardware packages stay enabled.
- Automatically fixes an installed **`MGM` (`MindTheGapps`)** module if found at `/data/adb/modules/MGM` (moves `GoogleServicesFramework` to `/product/priv-app/`, merges its permissions XML, and extracts 32-bit `lib/arm/*.so` for GmsCore, Cast, Katniss, and Play Store).
- Applies `DoubleTapHomeOverlay.apk`, `TvSettingsOverlay.apk`, `bootanimation.zip`, `sleep_wakeup_sound.mp3`, `Vendor_2717_Product_32b9.kl`, and `.replace` markers systemlessly.

### What you still need outside `jio-fixes.zip`
`jio-fixes.zip` handles all system patches, settings, and `MGM` layout fixes, **except** these items which you arrange yourself:
1. **Unlocked bootloader + SELinux Permissive + Magisk root** (must already be done before flashing any Magisk zip).
2. **A launcher** (e.g., Projectivy, FLauncher, CleanYourTV) — install it **before** rebooting, because `jio-fixes.zip` hides the stock `JioLauncher`.
3. **GApps (`MindTheGapps` / `MGM` Magisk module)** — flash `MGM` **first**, then flash `jio-fixes.zip` (so `customize.sh` auto-fixes `MGM` for you).
4. **Optional Play Store / GitHub APKs** (only if you want those features):
   - **Android TV Remote Service** (`com.google.android.tv.remote.service`) — `services.jar` in `jio-fixes.zip` already enables the system binding for it; install/update the APK from Play Store for phone-app remote control.
   - **MicBridge** (`dev.dedsec.micbridge`) — required on some setups for the physical remote mic button; once installed, `service.sh` auto-enables its Accessibility service on boot.
   - **Katniss update** (`com.google.android.katniss`) — if you are on `24.1.39`, update Google app from Play Store so `KEYCODE_ASSIST` responds properly.

### Optional: Full Debloat + Verification via ADB
If you also want to disable the remaining ~40 optional Jio bloat packages (or verify everything post-reboot):

```bash
git clone https://github.com/shivamk11/jio-stb-jmsb200a-fixes
cd jio-stb-jmsb200a-fixes

# Edit the IP at the top of the scripts, then:
chmod +x scripts/apply_all_fixes.sh scripts/verify_all.sh
./scripts/apply_all_fixes.sh
./scripts/verify_all.sh
```

---

## Fix 1 — Home Key

**Symptom:** Home button on remote does nothing, or launches the Jio setup wizard.

**Root cause:** `user_setup_complete` is `0` (for example, when initial Wi-Fi/FTI setup is skipped before debloating). Android's `PhoneWindowManager` intercepts `KEYCODE_HOME` and routes it to the setup activity instead of your default launcher. Apply this on all firmwares.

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

1. `voice_recognition_service` points at `com.android.app.jio.voiceassist` (a disabled Jio app). This is the STT engine setting — different from `voice_interaction_service`. **Every existing guide only sets the interaction service and misses this one.**
2. The Jio remote sends the mic button on a hardware keycode that must be mapped to `VOICE_ASSIST` in the kernel's keylayout file for the device (`Vendor_2717_Product_32b9.kl`). The Magisk module includes this keylayout.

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

These settings can be reset by a Jio OTA. The Magisk module's `service.sh` re-applies them on every boot.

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

**Root cause:** `com.jiostb.inactivitytimer` is a system priv-app. It reads `jio_inactivity_config` from global settings and sleeps the box when idle. Apply all three layers regardless of firmware (if the APK is absent on your build, `.replace` is simply a no-op).

```bash
# Disable via app's own config (immediate effect)
adb shell settings put global jio_inactivity_config \
  '{"inactivity_status_modified_time":1420050614948,"inactivity_status":false,"inactivity_window_timeout":0}'
adb shell settings put global jio_inactivity_dismiss 1

# Prevent restart on boot
adb shell pm disable-user --user 0 com.jiostb.inactivitytimer
```

The Magisk module's `.replace` file hides the system APK entirely — the most permanent fix, taking effect after reboot.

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

If you accidentally disabled any of these: `adb shell pm enable <package>`

For the full categorized list, see [docs/package_allowlist.md](docs/package_allowlist.md).

---

## Magisk Module

The module handles everything that `adb shell settings` alone cannot — framework patches, persistent system properties, keylayout files, and system APK replacements. It is **required** for a fully working box, not optional.

### What it contains

Included directly in `magisk-module/`:
```
magisk-module/
├── module.prop
├── service.sh                              # Voice assistant fix (runs every boot)
├── post-fs-data.sh                         # Boot animation fix (runs before data mount)
├── system.prop                             # HDMI-CEC + boot video system properties
└── system/
    ├── media/
    │   ├── bootanimation.zip               # Clean 4-dot boot animation (no Jio video)
    │   └── sleep_wakeup_sound.mp3          # 0-byte file to mute Jio sleep/wake chime
    ├── priv-app/
    │   ├── JioLauncher/.replace            # Hides stock Jio launcher
    │   └── JioSTBInactivityTimer/.replace  # Hides inactivity timer APK
    ├── product/overlay/
    │   ├── DoubleTapHomeOverlay.apk        # Double-tap Home opens Recent Apps
    │   └── TvSettingsOverlay.apk           # Exposes HDR Policy in Display & Sound
    └── usr/keylayout/
        └── Vendor_2717_Product_32b9.kl     # Keylayout (incl. Xiaomi RC hotkeys & VOICE_ASSIST)
```

Firmware-specific patched binaries (build from your own box's stock files — see [docs/smali_patches.md](docs/smali_patches.md)):
```
magisk-module/system/
├── framework/services.jar                  # 10 Smali edits (HDMI-CEC, remote keys, signature bypass)
├── priv-app/PackageInstaller/
│   ├── .replace
│   └── PackageInstaller.apk                # 1 Smali edit (enable sideloading)
└── system_ext/priv-app/DroidTvSettings/
    ├── .replace
    └── DroidTvSettings.apk                 # 6 edits (CEC volume toggle + BLE remote pairing)
```

### Component breakdown

**`service.sh` — Voice assistant persistence**
Runs after every boot once `sys.boot_completed=1`. Re-applies all three voice service settings (`voice_interaction_service`, `assistant`, `voice_recognition_service`) so a Jio OTA or system restore cannot silently break the mic key again.

**`post-fs-data.sh` — Boot animation**
Runs before the data partition is mounted. Disables Jio's proprietary boot video (`persist.vendor.media.bootvideo=0`, `persist.sys.bootvideo=0`) and restarts `bootanim` so `bootanimation.zip` plays instead.

**`system.prop` — HDMI-CEC + boot video**
Sets system properties at boot:
- `persist.jio.hdmi.cec.enable=true` — enables HDMI-CEC
- `persist.vendor.media.bootvideo=0` / `persist.sys.bootvideo=0` — disables Jio boot video

**`services.jar` — HDMI-CEC, Remote Keys & Signature Bypass (10 Smali edits)**
Pull your own box's `/system/framework/services.jar` and apply the 10 Smali edits in [docs/smali_patches.md](docs/smali_patches.md):
- **HDMI-CEC:** Enables PCM volume passthrough to TV, falls back to local 0–100 slider when CEC volume is off, removes the *"set up universal remote"* toast, and restores AOSP `handleUserControlPressed` so your TV remote controls the STB.
- **Remote & Voice:** Stops Jio from hijacking `KEYCODE_VOICE_ASSIST`, stops `GlobalKeyManager` from swallowing hotkeys for the uninstalled Jio launcher, and adds Google TV's `com.google.android.tv.remote.service` to `TvRemoteProviderWatcher`.
- **Signature bypass:** Allows patched `DroidTvSettings.apk` to keep `android.uid.system`.

**`PackageInstaller.apk` — Sideloading Fix (1 Smali edit)**
Stock Jio firmware sets `mSuppressAppInstall = 1` to block sideloaded APKs. Changing it to `0` restores native APK installation.

**`DroidTvSettings.apk` — CEC Volume Toggle & BLE Remote Pairing (6 edits)**
Adds the **CEC volume control** switch in `hdmicec.xml` / `HdmiCecFragment` and fixes `BluetoothScanner` / `BluetoothDevicePairer` / `InputDeviceCriteria` so third-party BLE HID remotes can pair in **Add accessory**.

**Overlays & Keylayout**
- `DoubleTapHomeOverlay.apk` — sets `config_doubleTapOnHomeBehavior=1` (double-tap Home opens Recent Apps).
- `TvSettingsOverlay.apk` — exposes HDR Policy in Display & Sound.
- `Vendor_2717_Product_32b9.kl` — `Generic.kl` with `BUTTON_1`/`BUTTON_2` for Xiaomi Mi Box S RC hotkeys and `VOICE_ASSIST` mappings.

**`.replace` files — System APK hiding**
Empty files that tell Magisk's overlayfs to hide `JioLauncher` and `JioSTBInactivityTimer` without modifying the read-only system partition.

> [!IMPORTANT]
> `services.jar`, `PackageInstaller.apk`, and `DroidTvSettings.apk` differ between firmware `24.1.39` and `25.1.9` and are **not** included as prebuilt binaries in this repo. Follow [docs/smali_patches.md](docs/smali_patches.md) to patch your own firmware's files, and see [docs/firmware_differences.md](docs/firmware_differences.md) for what differs across firmwares.

### Installing the module

> [!NOTE]
> `apply_all_fixes.sh` sets up `service.sh`, the `.replace` files, and `module.prop` directly via ADB. For the binary components (`services.jar`, `PackageInstaller.apk`, `DroidTvSettings.apk`, overlay APKs, keylayout), install the full module zip via Magisk Manager.

```bash
# Package the module
cd magisk-module
zip -r ../jio-fixes.zip .

# Push and install
adb push ../jio-fixes.zip /sdcard/
adb shell su -c 'magisk --install-module /sdcard/jio-fixes.zip'
adb reboot
```

Or install through Magisk Manager UI: Local install → select `jio-fixes.zip`.

---

## Verify Everything

```bash
chmod +x scripts/verify_all.sh
./scripts/verify_all.sh
```

Expected output: all checks passed.

---

## Files

```
├── scripts/
│   ├── apply_all_fixes.sh      # ADB settings fixes + basic Magisk module scaffold
│   └── verify_all.sh           # Post-reboot verification
├── magisk-module/              # Universal Magisk module assets (overlays, scripts, keylayout, bootanim)
└── docs/
    ├── root_causes.md          # Technical explanation of each issue
    ├── package_allowlist.md    # Full Jio package list — keep vs disable
    ├── smali_patches.md        # Exact Smali edits for services.jar, PackageInstaller, DroidTvSettings + MGM
    └── firmware_differences.md # What differs between 24.1.39 and 25.1.9 vs what is universal
```

---

## Why Does This Happen?

Short answer: when initial provisioning is skipped (`user_setup_complete=0`), `voice_recognition_service` points at a Jio app, the Jio inactivity timer triggers sleep overlays, and stock `services.jar`/`PackageInstaller`/`DroidTvSettings` restrict sideloading, HDMI-CEC, and BLE remotes. Apply all fixes regardless of firmware — only `boot.img` and the three patched system binaries need to be built from your own firmware's files. See [docs/root_causes.md](docs/root_causes.md) and [docs/firmware_differences.md](docs/firmware_differences.md) for details.
