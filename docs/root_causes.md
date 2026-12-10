# Root Causes — Technical Breakdown

Why core Android TV functionality is broken on the JMSB200A and what the fix does at the system level.

---

## 1. Home Key — `user_setup_complete=0`

Firmware 24.1.39 ships with `user_setup_complete=0` in the secure settings store. This flag tells Android whether the first-boot provisioning wizard has completed.

`PhoneWindowManager.interceptKeyBeforeDispatching()` checks this flag before routing any key event. When it is `0`, `KEYCODE_HOME` is consumed by the setup activity — not forwarded to whichever app is registered as the default home. The launcher preference in `package-restrictions.xml` is correct; it just never gets reached.

On firmware 25.1.9 this flag is `1` out of the box because the provisioning flow completes during first boot. On 24.1.39 it doesn't — likely because Jio's FTI setup app was disabled before it could write the flag.

**Fix:** Set `user_setup_complete=1`, `device_provisioned=1`, `tv_user_setup_complete=1`. No reboot needed; the key routing change takes effect immediately.

---

## 2. Mic/Voice Key — Two Separate Settings, One Missed

Android TV uses **two distinct** secure settings for voice:

| Setting | Purpose | Katniss class path |
|---|---|---|
| `voice_interaction_service` | Assistant UI session manager | `...KatnissVoiceInteractionService` |
| `voice_recognition_service` | Speech-to-text engine | `...KatnissRecognitionService` |

These have **different class paths**. Every existing guide (and most ADB debloat scripts) only sets `voice_interaction_service`. On firmware 24.1.39, `voice_recognition_service` ships pointing at:
```
com.android.app.jio.voiceassist/.voice.VoiceService.VoiceServiceWrapper
```
That app is disabled. Android tries to bind the STT engine, gets nothing, and the mic key fires but speech recognition silently fails — the assistant session starts and immediately collapses.

**Fix:** Set both settings to Katniss. The recognition service class path is:
```
com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
```

**Boot persistence:** These settings can be reset by a Jio OTA or system restore. The `jio-fixes` Magisk module's `service.sh` re-applies them on every boot after `sys.boot_completed=1`.

---

## 3. Google Assistant Settings Crash — Jio App Intercepting Settings Navigation

When you navigate to Settings → Device Preferences → Google Assistant, `TvSettingsActivity` launches an Intent to show the voice interaction service's settings fragment.

`com.android.app.jio.voiceassist` is registered as a `VoiceInteractionService` in its manifest. Android's `PackageManager.resolveService()` picks it up. Settings tries to open Jio's settings UI; the app doesn't respond (broken/partially disabled); Settings waits on a Binder call that never returns; the system's ANR watchdog kills the Settings activity. This manifests as the whole Settings app crashing or the box hanging.

**Fix:** `pm disable-user --user 0 com.android.app.jio.voiceassist` removes it from the resolver. Settings now correctly finds only Katniss and navigates to it without crashing.

---

## 4. Inactivity Sleep Overlay — System Priv-App Not in 25.1.9

`com.jiostb.inactivitytimer` lives at `/system/priv-app/JioSTBInactivityTimer/`. It runs as a persistent service, reads `jio_inactivity_config` from global settings, and when no key events are received for the configured duration it:
1. Draws a fullscreen `TYPE_APPLICATION_OVERLAY` window with a countdown warning
2. Calls `PowerManager.goToSleep()` when the countdown expires

The default config on 24.1.39 is `inactivity_window_timeout=1680000` (28 minutes). The app is **absent from firmware 25.1.9**.

**Three-layer fix:**
- **Layer 1 (settings):** Set `inactivity_window_timeout=0` and `inactivity_status=false`. The app reads this at runtime and disarms itself without needing a restart.
- **Layer 2 (pm disable):** `pm disable-user --user 0` prevents the service from starting on future boots.
- **Layer 3 (Magisk `.replace`):** An empty `.replace` file placed at `system/priv-app/JioSTBInactivityTimer/.replace` inside a Magisk module causes Magisk's overlayfs to present an **empty directory** at that path on the read-only system partition. The APK becomes invisible to the package manager entirely. Requires reboot to activate.

---

## 5. Critical Jio Packages That Must Stay Enabled

Several Jio packages look like UI bloat but sit in the hardware/driver layer:

- **`com.jio.remote.btserver`** — Bluetooth RFCOMM server that pairs and receives commands from the physical BT remote. Disabling this makes the remote non-functional (falls back to IR only, if supported).
- **`com.jio.sdk`** — Shared library package imported by other Jio system components in the hardware abstraction layer.
- **Overlay packages** (`com.jio.doubletaphome.overlay`, `com.jio.stb.bluetooth.profile.overlay`, `com.jio.stb.settings.provider.overlay`, `com.jio.tvsettings.overlay`, `com.jio.overlay.common`) — These use Android's RRO (Runtime Resource Overlay) system to override default AOSP values with device-specific ones. Without them, button mappings and settings pages show wrong behaviour.
- **`com.jio.stb.rcuupdate`** — Remote control firmware update mechanism.
- **`com.rjil.jiostbsetting`** — STB settings ContentProvider. Other settings components query it; disabling it cascades.

If you disabled any of these, `pm enable <package>` restores them immediately without a reboot.

---

## 6. Why Dolby Vision Is Not Enabled (Hardware Efuse + Boot-Order Limit)

Even though the JMSB200A uses the Amlogic `sc2_s905x4_ah212` SoC and `aml_media.ko` includes `amdolby_vision` hooks (`register_dv_functions`) and `dolby_vision_efuse_bypass`, hardware Dolby Vision output cannot be enabled on this board:

1. **Silicon efuse (`reg_value = 0x118`, `dv capability = 6`):** Loading `dovi.ko` from a licensed `sc2` Android 11 device (`xiaomi/jaws`) with `dolby_vision_efuse_bypass=Y`, registering the 6 `OMX.amlogic.dolby-vision.*` decoders in `/vendor/etc/media_codecs.xml`, and patching `hwcomposer.amlogic.so` to advertise `DolbyVision1=1` (`mSupportedHdrTypes=[1, 2, 3]`) successfully triggers `LLDV` (`LL_YCbCr_422_12BIT`, `dv_type=2`) — the TV displays the Dolby Vision logo, audio plays, and `dovi.ko` parses every RPU frame (`meta(224), comp(1800)`), **but the video output is black** (even with `debug_bypass_vpp_pq=1`). This indicates the hardware Dolby Vision compositor block on this SoC variant is gated in silicon.
2. **Boot-order / `dm-verity` constraint:** `hwcomposer` starts at ~8.3s into boot before Magisk mounts `/vendor` overlays or runs `post-fs-data.sh` (~10.2s), and `vendor-verity` / `odm-verity` are enforcing (`ro.boot.veritymode=enforcing`).

For Dolby Vision files (Profile 5/8) on this box, use a player with GPU/shader-based dynamic tone mapping to HDR10 (such as Kodi 21+ with `libplacebo`).

---

## 7. Performance & Memory Tuning (2 GB RAM / zRAM / Persistent Jio Bloat)

On a 2 GB RAM (`2038 MB`) Amlogic `S905X4` unit running Android 11, stock settings leave very little free memory (`~352 MB` available, `542 MB` swapped to zRAM, frequent `lmkd` churn, and `logd` processing >130 MB/day). The Magisk module applies safe, non-breaking optimizations:

1. **Magisk `.replace` for persistent Jio system-UID bloat (`~202 MB` RAM):**
   `com.jiostb.fti` (`JioSTBSetup`), `com.rjil.podlogservice` (`PODLogService`), `com.jio.appoptimizer` (`JioAppOptimizer`), `com.rjil.jio.stb.commandreceiver` (`JioCommandReceiver`), and `com.jio.adc.aka` (`AKA`) are marked `persistent` under `system` UID, so `pm disable-user` alone does not prevent Android from launching them at boot. Hiding their `/system/priv-app/*` directories via Magisk `.replace` removes them cleanly without touching the 9 hardware/BT/overlay packages required by the remote and Settings.
2. **zRAM & VM tuning (`service.sh`):**
   - `vm.page-cluster=0` — Stock Linux defaults to `3` ($2^3 = 8$ pages read-ahead per swap fault), designed for mechanical HDDs. Because zRAM is RAM-backed with zero seek latency, `page-cluster=0` (standard AOSP/Android zRAM practice) fetches only the requested 1 page per fault, avoiding wasted CPU decompression cycles and UI stutter.
   - `vm.swappiness=60`, `vm.vfs_cache_pressure=50` — Reduces premature swapping of active UI/app pages and retains filesystem dentry/inode caches longer.
3. **Android 11 Cached Apps Freezer & Process Cap (`service.sh`):**
   - `device_config put activity_manager_native_boot use_freezer true` — Official AOSP Android 11+ feature (`cgroup v2` freezer, verified supported in `/sys/fs/cgroup/freezer`) that suspends CPU execution for cached background apps instead of letting them burn CPU or thrash `lmkd`.
   - `device_config put activity_manager max_cached_processes 12` (down from AOSP `32`) — Bounds idle cached apps on 2 GB RAM to curb zRAM/LMK thrashing while leaving foreground apps, active playback, and system/casting services unrestricted (no `appops` `RUN_IN_BACKGROUND` blocks are applied).
4. **AOSP `logd` buffer size (`system.prop`):**
   - `persist.logd.size=262144` (256 KB, AOSP default vs Jio's 1 MB `1048576`) reduces `logd` memory and CPU overhead.
5. **Snappier UI transitions (`service.sh`):**
   - `window_animation_scale`, `transition_animation_scale`, and `animator_duration_scale` set to `0.5`.

---

## 8. Universal Remote Setup (`com.omni.simplesetup` Missing EDID Properties)

`com.omni.simplesetup` (`JioSimpleSetup.apk`) reads `sys.edid.omni.manuname`, `sys.edid.omni.monitorname`, and `sys.edid.omni.portnumber` in `HdmiManager.getEdidInfo()`. When those properties are empty, Auto Setup (`mSetupMode=1`, which pushes IR codesets from the APK's 10,961-entry `WittDbManager` database over BLE GATT) aborts with `onEdidInfoNotFound` and falls back to Manual Hold-and-Search (`mSetupMode=3`, `dbType=1`), which does not respond on the `OMNI 43 Dedicated V3` (`A.0.3.A.1.9.19202`) remote.

`service.sh` dynamically parses `/sys/class/amhdmitx/amhdmitx0/edid` at boot (`Rx Manufacturer Name`, `Rx Monitor Name` / `Rx Product Name`, and `Source Physical Address[a.b.c.d]`) and populates `sys.edid.omni.*` so Universal Remote Auto Setup works on any TV.

On firmware `25.1.9+` (`com.jio.universalsetup`, Weida remote), `IrDbManager$SQL_Runnable` has a first-run bug where it deletes `/data/data/com.jio.universalsetup/` when `dbdelete111` in `irlearn.xml` is `false`, then fails `mkdir()` on `databases/` and crashes with a `NullPointerException` in `WeidaManager.getAllVendorsByDatabase()`. `service.sh` pre-seeds `irlearn.xml` with `dbdelete111=true` so `ir_db` extracts cleanly.

---

## 9. Play Store Search / Install 403 (`This device isn't Play Protect certified`)

Because `JMSB200A` (`Jio/4KOTTSTB/MSTB`) is an uncertified AOSP build running MindTheGapps (`MGM`), once Play Store (`com.android.vending`) and Google Play Services (`com.google.android.gms`) self-update, Play Store enforces Play Protect certification on searches and new app installs (`Volley` HTTP `403` on `/fdfe/getCluster` and `NetworkRequestException: This device isn't Play Protect certified`), even if pending updates still work.

There are two ways to fix this:

1. **One-time GSF Android ID registration (persists until `/data` is wiped):**
   - Read `android_id` from `/data/user/0/com.google.android.gsf/databases/gservices.db` (`SELECT value FROM main WHERE name='android_id';`).
   - Register that ID at `https://www.google.com/android/uncertified/` using the Google account signed in on the box.
   - Clear Play Store data and trigger a GMS checkin:
     ```sh
     pm clear com.android.vending
     am broadcast -a android.server.checkin.CHECKIN -n com.google.android.gms/.checkin.CheckinService
     ```
2. **Automated spoofing via Zygisk + PlayIntegrityFork (`osm0sis/PlayIntegrityFork`):**
   - Enable **Zygisk** in Magisk (`magisk --sqlite "REPLACE INTO settings (key,value) VALUES('zygisk',1);"`).
   - Flash `PlayIntegrityFork` (ships `zygisk/armeabi-v7a.so` for 32-bit Android 11) and reboot.
   - Run `/data/adb/modules/playintegrityfix/autopif4.sh` (or tap **Action** in Magisk → Modules) whenever Google revokes the spoofed fingerprint.
