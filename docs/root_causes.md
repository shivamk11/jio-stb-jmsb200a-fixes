# Root Causes — Technical Deep Dive

This document explains the technical root cause of each issue on the JMSB200A running firmware 24.1.39, and why the fix works.

---

## 1. `user_setup_complete=0` — The Root of All Evil

Firmware 24.1.39 ships the box with `user_setup_complete=0` in the secure settings store. This is a flag that Android's setup wizard (`SetupWizard`) uses to track whether the first-boot provisioning has been completed.

The flag is checked in:
- **`PhoneWindowManager.interceptKeyBeforeDispatching()`** — before routing any key event, the system checks whether setup is complete. If not, `KEYCODE_HOME` is consumed by the setup activity.
- **`DefaultHomePicker`** — the home app selection logic skips user-specified launchers during setup, forcing the Jio FTI launcher.

On **firmware 25.1.9**, the provisioning flow completes automatically during first boot, setting this to `1`. On 24.1.39, it never completes — possibly because the Jio FTI app was disabled before setup finished.

**What `user_setup_complete=1` does**: Signals Android that setup is done, allowing `PhoneWindowManager` to route Home key events to the actual default launcher. The launcher preference was always correct in `package-restrictions.xml`; it just wasn't being reached.

---

## 2. `voice_recognition_service` vs `voice_interaction_service` — The Most Subtle Bug

Android TV uses **two separate** secure settings for voice:

| Setting | Purpose | Katniss class path |
|---|---|---|
| `voice_interaction_service` | The assistant UI session manager | `com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService` |
| `voice_recognition_service` | The speech-to-text engine | `com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService` |

Notice the **different class paths** — the interaction service uses the short relative path `.search.serviceapi.KatnissVoiceInteractionService`, while the recognition service uses the full absolute path `com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService`.

On firmware 24.1.39, `voice_recognition_service` was set to:
```
com.android.app.jio.voiceassist/.voice.VoiceService.VoiceServiceWrapper
```

This is the Jio voice app, which was also disabled. When Android tries to start the STT engine and the bound service is gone, the mic button's keyevent fires but nothing handles the speech recognition, so Katniss's assistant session starts but immediately fails silently.

**Why every guide misses this**: Most guides — and even the original Box 1 Magisk `service.sh` — only set `voice_interaction_service`. The recognition service was not on the radar.

---

## 3. MicBridge — The Missing Link

The Jio JMSB200A remote sends the mic button as a hardware key event. The standard Android `KEYCODE_ASSIST` handling in `PhoneWindowManager` calls `startVoiceAssist()`, which starts a Katniss session. But the mic button on Jio's remote sends a **different keycode** than `KEYCODE_ASSIST` on some firmware versions.

`dev.dedsec.micbridge` is an accessibility service that:
1. Receives key events system-wide via `AccessibilityService.onKeyEvent()`
2. Detects the mic button's specific keycode
3. Fires a broadcast or intent that triggers Katniss correctly

Without MicBridge in `enabled_accessibility_services`, the mic button press is received but not routed to Katniss.

---

## 4. Katniss Version — Minimum 7.x Required

Katniss `4.9.0` (versionCode 13003570) was the version bundled with firmware 24.1.39. This version predates the unified `KEYCODE_ASSIST` handling in Katniss's `VoiceInteractionService` implementation. It listens for a narrower set of triggers and does not properly bind when invoked from MicBridge's accessibility event path.

Katniss `7.55.87+964183260.01` (versionCode 15040477) on firmware 25.1.9 handles both `KEYCODE_ASSIST` and accessibility-service-triggered launches correctly.

---

## 5. `com.jiostb.inactivitytimer` — System App Not in 25.1.9

This is a priv-app bundled at `/system/priv-app/JioSTBInactivityTimer/JioSTBInactivityTimer.apk`. It runs as a persistent background service and reads:
```json
{"inactivity_status":true,"inactivity_window_timeout":1680000}
```
(28 minutes = 1,680,000 ms) from the `jio_inactivity_config` global setting.

When no key events are received for the configured duration, it draws a fullscreen overlay warning (via `WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY`) and then calls `PowerManager.goToSleep()`.

**Why it's not on 25.1.9**: The app was removed in that firmware version, presumably replaced by standard Android screen timeout settings.

**Three-layer fix**:
1. **Settings**: Set `inactivity_window_timeout=0` and `inactivity_status=false` — the app reads this and disables itself without restart
2. **`pm disable`**: Prevents the service from starting on next boot
3. **Magisk `.replace`**: An empty file at `system/priv-app/JioSTBInactivityTimer/.replace` in a Magisk module causes Magisk's overlayfs to present an empty directory at that path, hiding the system APK entirely. Takes effect after reboot.

---

## 6. CleanYourTV UID Mismatch

Android assigns UIDs to installed user apps sequentially starting at 10000. The UID an app receives depends on what other apps were installed before it.

On firmware 25.1.9 (Box 1), `com.gathin.tvhome` was installed at some point and received UID `10125`.  
On firmware 24.1.39 (Box 2), with fewer pre-installed user apps, it received UID `10047`.

Files in `/sdcard/Android/data/com.gathin.tvhome/files/` are owned by the UID. If files were `adb push`ed from Box 1, they'd be owned by `10125:ext_data_rw`, which Box 2's `10047` UID cannot read.

**Fix**: `chown -R 10047:ext_data_rw /sdcard/Android/data/com.gathin.tvhome/files/`

Always check the actual UID with `dumpsys package com.gathin.tvhome | grep userId` before running this.

---

## 7. `com.android.app.jio.voiceassist` — The Settings Crash

When you navigate to Settings → Device Preferences → Google Assistant, Android's `TvSettingsActivity` launches an Intent to show the voice interaction service settings. With `voice_interaction_service` pointing at Katniss, it should launch Katniss's settings fragment.

However, `com.android.app.jio.voiceassist` registers itself as a `VoiceInteractionService` in the manifest and was not properly deregistered. The Settings app resolves it via `PackageManager.resolveService()` and tries to show Jio's settings UI. Since the app is broken/partially disabled, the Settings activity hangs waiting for the Jio app to respond, and the system eventually kills it — manifesting as a crash.

**Fix**: `pm disable-user --user 0 com.android.app.jio.voiceassist` removes it from the resolver set, so Settings correctly finds only Katniss.

---

## 8. Accidental Debloat of Hardware Packages

The initial debloat script (copied from generic Jio debloat guides) listed packages that look like Jio UI bloat but are actually used by the hardware driver layer:

- `com.jio.remote.btserver` — the Bluetooth RFCOMM server that pairs and receives commands from the physical BT remote control. Disabling this makes the remote work over IR only (if supported) or not at all.
- `com.jio.sdk` — a shared library package imported by several Jio system components. Disabling it causes cascading failures.
- `com.jio.stb.bluetooth.profile.overlay` / `com.jio.stb.settings.provider.overlay` / other overlays — these override default Android TV overlay values (button mappings, settings defaults) with device-specific ones. Without them, some settings pages show wrong options.

**Lesson**: Always test with the remote after any debloat session. If the remote stops responding, re-enable all Jio BT and overlay packages first.
