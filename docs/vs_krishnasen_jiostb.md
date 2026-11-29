# Comparison with `krishnasen2401/jiostb` (`1CLICK_POST_ADB_SETUP`)

If you ran `1CLICK_POST_ADB_SETUP` from [`krishnasen2401/jiostb`](https://github.com/krishnasen2401/jiostb) before using this repo, here is the exact difference in packages and APKs.

---

## 1. Additional Packages Disabled (Beyond `krishnasen2401/jiostb`)

`1CLICK_POST_ADB_SETUP` (`post_adb_setup.py`) disables ~17 core OTA/telemetry packages (`SAFE_DEBLOAT_PACKAGES`) plus the stock launcher.

### Core Broken / Conflicting Packages (disabled automatically by `jio-fixes.zip`)
| Package | Why we disable it |
|---|---|
| `com.android.app.jio.voiceassist` | Crashes Settings → Google Assistant & hijacks `voice_recognition_service` |
| `com.jiostb.inactivitytimer` | Shows the 28-minute sleep overlay & puts box to sleep (also hidden via `.replace`) |
| `com.google.android.tungsten.setupwraith` | Causes a black screen after flashing GApps (`MGM`) |
| `com.droidlogic.mictoggle` | Conflicts with Google Assistant (`Katniss`) / `MicBridge` |

### Additional Bloat & ISP Packages (in `docs/package_allowlist.md` / `apply_all_fixes.sh`)
- **Protected in `krishnasen2401/jiostb`, disabled here (safe once rooted with GApps):**
  - `com.jio.tr069client` — `krishnasen` keeps it enabled so non-root boxes keep TCP 5555 ADB alive; once rooted with Magisk & RSA-authorized ADB, disabling it stops ISP TR-069 remote management.
  - `com.jio.store` — `krishnasen` keeps it for non-GMS boxes; unnecessary once you have Play Store via `MGM` GApps.
  - `com.media.jio.sso.stb` — `krishnasen` keeps it for JioTV+/LiveTV login; safe to disable if you don't use JioTV+.
- **Extra Jio system/UI bloat:** `com.jiostb.fti`, `com.rjil.podlogservice`, `com.rjl.mobileremote.receiver`, `com.jio.dialserver`, `com.jio.smartmemorymanager`, `com.jio.stbwidget`, `com.jio.stb.bot`, `com.jio.stb.tifextn`, `com.jio.controlcentre`, `com.jio.product.exploremyremote`, `com.jio.profileutility`, `com.jio.stb.hotellauncher`, `com.jio.rcuupdate` (duplicate; keep `com.jio.stb.rcuupdate`), `com.aksys.jiogamepad`, `com.omni.sci`, `com.omni.simplesetup`, `com.inn.nvengineer`, `com.android.talkback`, `com.reverie.swalekh.abctv`.
- **Optional Jio/bundled OTT apps:** `com.jio.media.livetv`, `com.jio.media.jiotvplus`, `com.jio.media.jiobeats`, `com.jio.media.jionewsstb`, `com.jio.myjiotv`, `com.jio.yt`, `com.jio.web`, `com.jio.jiocloudpc`, `com.jio.jiocall`, `com.jio.jiopay`, `com.jiotv.sonyliv`, `com.jiostb.jiogames`, `com.jio.stb.catv`, `in.startv.hotstar`, `com.suntv.sunnxt`, `com.zee5.aosp`, `com.etvwin.androidtv`, `com.hoichoi.mitv`.

---

## 2. Packages Explicitly Re-Enabled / Protected

`post_adb_setup.py` itself does not disable these, **but** aggressive debloat scripts and earlier guides often disabled them (which breaks the Bluetooth remote, overlays, and Settings). `jio-fixes.zip` (`service.sh`) explicitly runs `pm enable` on all 11 if any were disabled:

- `com.jio.remote.btserver` (Bluetooth remote RFCOMM server)
- `com.jio.sdk` (shared Jio hardware SDK)
- `com.jio.doubletaphome.overlay`, `com.jio.overlay.common`, `com.jio.stb.bluetooth.profile.overlay`, `com.jio.stb.settings.provider.overlay`, `com.jio.tvsettings.overlay`
- `com.jio.stb.rcuupdate` (remote firmware updater)
- `com.rjil.jiostbsetting` (STB settings ContentProvider)
- `com.jio.stb.jioservice`
- `com.iwedia.bluetoothconnectionservice`

---

## 3. Additional Core APKs / Binaries Installed to Restore Stock Android TV

| Component | Source | Purpose |
|---|---|---|
| Patched `services.jar`, `PackageInstaller.apk`, `DroidTvSettings.apk` | Included in `jio-fixes.zip` (for `24.1.39` & `25.1.9`) | HDMI-CEC volume & TV-remote control, sideloading, BLE remote pairing, mic key routing, Android TV Remote Service binding |
| `DoubleTapHomeOverlay.apk`, `TvSettingsOverlay.apk` | Included in `jio-fixes.zip` | Double-tap Home → Recent Apps; exposes HDR Policy in Settings |
| `MindTheGapps` (`MGM` Magisk module) | User-flashed, auto-fixed by `jio-fixes.zip` | Play Store (`Tubesky`), Play Services (`PrebuiltGmsCorePano`), GSF, Google Assistant (`Katniss`), Google Cast (`AndroidMediaShell`), Backdrop |
| `dev.dedsec.micbridge` (`MicBridge`) | Bundled in `krishnasen2401/jiostb` or GitHub; auto-enabled by `jio-fixes.zip` | Routes physical remote mic button to Katniss / third-party apps |
| `com.google.android.tv.remote.service` (Android TV Remote Service) | Play Store | Allows controlling the box from the Google TV phone app |
| Updated `com.google.android.katniss` (Google App for Android TV) | Play Store | Required on `24.1.39` (stock v4.9.0 ignores `KEYCODE_ASSIST`) |
| `com.google.android.inputmethod.latin` (Gboard) | Play Store (optional) | Replaces Jio's default keyboard |
| Custom Home Launcher | User choice (before reboot) | Replaces hidden `JioLauncher` |
