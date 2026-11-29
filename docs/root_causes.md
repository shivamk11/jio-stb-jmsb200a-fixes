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
