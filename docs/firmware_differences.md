# Firmware Differences: `24.1.39` vs `25.1.9` (JMSB200A)

Both firmware builds run on the same **Jio JMSB200A** hardware (Android TV 11), so the root causes and patch logic are largely shared — with a few critical differences.

---

## Summary Matrix

| Component / Fix | `24.1.39` | `25.1.9` | Notes |
|---|---|---|---|
| **`boot.img` (Magisk root)** | **Firmware-specific** | **Firmware-specific** | Never flash `boot.img` across firmwares or slots. Always pull and patch the target box's own `boot_<slot>.img`. |
| **`services.jar`, `PackageInstaller.apk`, `DroidTvSettings.apk`** | **Firmware-specific** | **Firmware-specific** | Different builds/byte sizes between `24.1.39` and `25.1.9`. Pull from your own box and apply the same [Smali patches](smali_patches.md). |
| **`user_setup_complete=0` (Home key broken)** | **Broken out of box** | Usually `1` | `24.1.39` leaves `user_setup_complete=0`; `25.1.9` completes provisioning, though `tv_user_setup_complete=1` + disabling `setupwraith` is still needed with GApps. |
| **`com.jiostb.inactivitytimer` (28-min sleep overlay)** | **Present & active** | **Absent** | Only exists on `24.1.39`. The `.replace` in `magisk-module/` hides it on `24.1.39` and is harmless on `25.1.9`. |
| **Bundled Katniss (Google app)** | Older (`v4.9.0`, ignores `KEYCODE_ASSIST`) | Newer (`v7.55+`) | On `24.1.39`, update Katniss via Play Store / Aurora Store for voice search to respond properly. |
| **Settings → Google Assistant crash** | Happens if `voiceassist` enabled | Happens if `voiceassist` enabled | Disabling `com.android.app.jio.voiceassist` fixes it on both. |
| **`voice_recognition_service` fix (`service.sh`)** | **Required** | **Recommended** | Both need `voice_recognition_service` pointed at `KatnissRecognitionService`. |
| **9 Jio hardware packages allowlist** | **Same** | **Same** | Never disable `com.jio.remote.btserver`, `com.jio.sdk`, or the overlays on either firmware. |
| **Overlays, `bootanimation.zip`, `keylayout`, `system.prop`, `post-fs-data.sh`** | **Universal** | **Universal** | Static RROs (`DoubleTapHomeOverlay.apk`, `TvSettingsOverlay.apk`), bootanim, keylayout, and props work identically on both. |
| **MindTheGapps (`MGM`) fixes** | **Same** | **Same** | Moving GSF to `/product/priv-app` and extracting `armeabi-v7a` `.so` libs into `lib/arm/` applies to both. |
