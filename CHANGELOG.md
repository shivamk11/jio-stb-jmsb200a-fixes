# Changelog

All notable changes to `jio-stb-jmsb200a-fixes` — covering both **LineageOS 18.1 TV** (`jmsb200a-lineage-qol-v1.0.zip`) and **Stock JioOS `24.1.39` / `25.1.9`** (`jio-fixes.zip`) — are documented in this file.

---

## LineageOS 18.1 TV (`jmsb200a-lineage-qol-v1.0.zip`)

### [v1.0] — 2026-12-25
First complete, cold-boot-verified QoL Magisk module for **LineageOS 18.1 TV v2 (`18.1-20261215-UNOFFICIAL-jmsc200a`)** on **`JMSB200A`**.

#### Added & Fixed
- **Clean Single HDCP 2.2 Boot Start (`system/vendor/bin/hdcp_tx22` + `service.sh` + `hdmi_watch.sh`):**
  - Captures the box's own `/vendor/bin/hdcp_tx22` into `real/hdcp_tx22` during install (`customize.sh`) and wraps it so `systemcontrol` cannot race bootanim/SurfaceFlinger.
  - Starts `hdcp_tx22` once cleanly after `init.svc.bootanim` stops (`printf '2' > hdcp_mode`, no newline), eliminating mid-bootanim blank screens and giving a single 1–2s handshake flash (`FSM STATE_AUTH`, `mailbox_err=0`).
  - `hdmi_watch.sh` handles HDMI HPD hotplug (`hdmi_plug.jar` → `HDMI Out 0x400`, `STREAM_MUSIC=15`) and only restarts `hdcp_tx22` on wake when missing, duplicated, wrong mode, or logging mailbox errors.
- **Stock `25.1.9` Certified Identity (`post-fs-data.sh`):**
  - Uses `magisk resetprop -n` (keeps `ro.debuggable=1` / `ro.adb.secure=0`) to spoof `Jio` / `JMSB200A` / `MSTB` / `4KOTTSTB` / `Jio/4KOTTSTB/MSTB:11/25.1.9/1:user/release-keys` + `verifiedbootstate=green` + `vbmeta.device_state=locked` + partition build props.
  - Includes bootloop guard (`case "$CNT" in ''|*[!0-9]*) CNT=0 ;; esac`).
- **Netflix `(-14)` *"This device is not optimized for Netflix"* Dialog Fix (`service.sh`):**
  - Adds `com.netflix.ninja` to the Doze whitelist (`dumpsys deviceidle whitelist +com.netflix.ninja`) so `AlwaysFreshNewJobService` can start `NetflixService` without `Background start not allowed`.
- **Netflix AV1 Loading Hang Fix (`system/vendor/etc/media_codecs.xml`):**
  - Comments out only `OMX.amlogic.av1.decoder.awesome2.secure` (whose `ammvdec_av1_v4l` resets with `es frames buffering: 0` on both LineageOS and stock `25.1.9`). Non-secure AV1 and secure HEVC remain enabled — Netflix plays **4K HEVC HDR + Dolby Atmos** immediately.
- **Google Cast (`com.google.android.apps.mediashell`) `signRSA` Fix (`post-fs-data.sh` + `system/system_ext/etc/selinux/`):**
  - Creates the `mediashell_app` SELinux domain via `magiskpolicy --live` in `post-fs-data.sh` (before `zygote`) and adds `system_ext_seapp_contexts` + `system_ext_mac_permissions.xml` so `/vendor/lib/libwvhidl.so` accepts Cast `signRSA` calls (`signRSA_err=0`, `ssl_auth_err=0`).
- **Android TV Remote Service Fix (`system/product/overlay/TvRemoteOverlay/TvRemoteOverlay.apk`):**
  - Static RRO targeting `android` that sets `config_tvRemoteServicePackage` (`0x01040251`, empty in LineageOS 18.1) to `com.google.android.tv.remote.service` so `TvRemoteProviderWatcher` binds `AtvRemoteProviderService` and registers the `uinput` virtual remote cleanly instead of crashing on disconnect.
- **Full Display / HDR / CEC Settings (`DroidTvSettings.apk` + `services.jar` + `com.android.tv.settings.amlogic.xml`):**
  - Replaces `TwoPanelSettingsOverlay` with Amlogic `DroidTvSettings` (usable resolution, HDR policy, audio formats, and CEC volume control toggles).
- **Audio & Remote Keylayout (`system.prop` + `Vendor_2717_Product_32b9.kl`):**
  - Includes Hi-Res Bluetooth audio codec props and stock Jio BLE remote keylayout.
- **Backdrop Screensaver & Katniss Voice Defaults (`service.sh`):**
  - Sets `screensaver_components` to `com.google.android.backdrop/.Backdrop`, configures `voice_interaction_service` / `assistant` / `voice_recognition_service` for Katniss (auto-detects old vs `7.55+` class name), and grants `RECORD_AUDIO`.
- **Overnight Deep-Suspend & 1.4→2.2 Handshake Fixes (`service.sh`):**
  - Sets `sleep_timeout=-1` (matching stock JioOS) so idle boxes stay on Backdrop instead of entering un-wakeable Amlogic `deep` suspend overnight.
  - Pulses `phy 0 → 1` before starting `hdcp_tx22` when `hdcp_mode != 22` so the TV cleanly re-syncs if `systemcontrol` fell back to HDCP 1.4 during boot.

---

## Stock JioOS `24.1.39` / `25.1.9` (`jio-fixes.zip`)

## [v1.7] — 2027-01-01
### Fixed
- **Netflix Next-Episode / 20% Loading Hang (`system/vendor/etc/media_codecs.xml`):** Commented out **only** `OMX.amlogic.av1.decoder.awesome2.secure` (whose `ammvdec_av1_v4l` resets with `es frames buffering: 0` on stock `25.1.9` just like on LineageOS 18.1 — verified live on Box 1 during Netflix binge playback). Non-secure `OMX.amlogic.av1.decoder.awesome2` (YouTube/Plex/etc.) and secure HEVC (`OMX.amlogic.hevc.decoder.awesome2.secure`) remain enabled, so Netflix plays **4K HEVC HDR + Dolby Atmos** immediately without stalling.

## [v1.6] — 2026-12-27
### Added
- **60 FPS Google TV Boot Animation (`system/media/bootanimation.zip`):** Replaced boot animation with the interpolated `720×414 @ 60fps` Google TV animation (`Stored`, credit: `abhii-0510/JMSC200A-GoogleTV-OS`).
- **Patched `FranklinSystemExtras.apk` (`system/system_ext/priv-app/FranklinSystemExtras/`):**
  - Integrated Quick Settings sheet (with `clear_ram_now.sh` hook for one-tap *Optimize RAM*) and Recent Apps switcher (`privapp-permissions-franklin-extras.xml` included; no conflicting overlays).
  - Rebuilt from source: **Display & sound** tile now opens real Amlogic `com.android.tv.settings/.device.displaysound.DisplaySoundActivity` (`"HDR, CEC, Audio"` subtitle), replaced missing Sleep icon glyph (`\u23FB`) with `💤`, and moved `LEANBACK_LAUNCHER` onto `.QuickSettingsActivity` for a single CleanYourTV **Quick Settings** tile (also mappable in `hotkeys.conf`).
- **Stop Unused `lnt_dtvkit` Daemon (`service.sh`):** Loops briefly after `dev.bootcomplete=1` to stop `lnt.hardware.dtvkit@1.0-service` (saves ~2% continuous idle CPU & 89 MB VmSize on `JMSB200A`).
- **Realtek `rtl88x2es` Wi-Fi / Cast / Miracast Tuning (`service.sh`):** Sets `en_fwps=0`, `tpt_mode=0`, `scan_deny=0`, raises UDP/IGMP buffers (`rmem_max=4MB`, `rmem_default=1MB`, `wmem_max=2MB`, `netdev_max_backlog=2500`, `igmp_max_memberships=64`, `optmem_max=65536`), sets `send_action_app_error=0`, `stay_on_while_plugged_in=0`, `sleep_timeout=-1`, and Doze-whitelists `mediashell`, `downloads`, and `vending`.
- **Stripped `SetupWraithPrebuilt` + Extra Safe Debloat (`SetupWraithPrebuilt/.replace`, `customize.sh`, `service.sh`):** Physically hides/removes `SetupWraithPrebuilt` (stops first-boot crash/black screen completely) and disables unused TV packages (`providers.calendar`, `syncadapters.calendar`, `feedback`, `onetimeinitializer`, `wallpaperbackup`, `dreams.basic`, plus `jio.keyboard.swarachakra` only when Gboard is installed).

### Notes
- Confirmed Play Store **search and install** both work cleanly on stock `25.1.9` + `MGM` + `jio-fixes.zip` **without `PlayIntegrityFork` or Zygisk** (frees ~60 MB RAM). Dormant PIF auto-refresh remains in `service.sh` only if manually installed.

## [v1.5] — 2026-12-23
### Fixed
- **Expiry-Aware PlayIntegrityFix Refresh (`service.sh`)**: Parses `# Estimated Expiry: YYYY-MM-DD` directly from `custom.pif.prop` and refreshes when today ≥ expiry (falling back to `-mtime +21` if no expiry line exists), preventing expired Canary props generated less than 21 days earlier from waiting too long.

## [v1.4] — 2026-12-11
### Changed
- **24h Periodic PlayIntegrityFix Refresh (`service.sh`)**: Runs a zero-overhead 24h background loop in addition to the boot check, so `custom.pif.prop` automatically refreshes after 21 days even if the box is never rebooted (e.g. only put to sleep).

## [v1.3] — 2026-12-11
### Added
- **Built-in Bootloop Guard** (`post-fs-data.sh` + `service.sh`): Tracks consecutive failed boots in `/cache/.jio_fixes_boot_count` and automatically disables Magisk modules if `sys.boot_completed=1` is not reached 3 times in a row.
- **Hi-Res Bluetooth Audio Codecs** (`system.prop`): Disables A2DP DSP offload (`persist.bluetooth.a2dp_offload.disabled=true`) and enables software **LDAC** (auto + ABR), **aptX / aptX-HD**, and **AAC** with `4096` BT ring buffers.
- **Expanded Jio Ad/Promo Sinkhole** (`system/etc/hosts`): Added `jtvp.cms.jio.com` and `siglyapi.jio.com` from `krishnasen2401/jiostb` `dnshole`.

## [v1.2] — 2026-12-10
### Added
- **Automatic PlayIntegrityFix Refresh** (`customize.sh` + `service.sh`): Enforces `spoofProvider=1` and `spoofVendingFinger=1` in `custom.pif.prop` and automatically runs `autopif4.sh` + `killpi.sh` on boot (once network is up) if `custom.pif.prop` is missing or older than 21 days.

## [v1.1] — 2026-12-10
### Added
- **All-in-One `jio-fixes.zip`**: Bundled firmware-matched `services.jar`, `PackageInstaller.apk` (`mSuppressAppInstall=0`), and `DroidTvSettings.apk` for both `24.1.39` and `25.1.9` directly inside the release zip, removing any legacy `jio-fw-patches` split module on upgrade.
- **Android TV Settings Priority Fix** (`DroidTvSettings.apk`): Set `android:priority="1000"` on `com.android.tv.settings.MainSettings` (`android.settings.SETTINGS`) for both `24.1.39` and `25.1.9` so launcher Settings buttons open Android TV Settings instead of Jio Settings (`priority="999"`).
- **Hardened OTA & TR-069 Lock**: Added Magisk `.replace` overlays for `TR069`, `JioHttpUpdate`, `JioUsbUpdate`, `JioBackgroundScheduler`, and Jio bloat/ad APKs, `/system/etc/hosts` sinkhole for 12 Jio OTA/heartbeat/push domains, and boot-time OTA/ADB locks (`ota_disable_automatic_update=1`, `jio_software_update_download=0`, `adb_allowed_connection_time=0`).
- **Zygisk Auto-Enable**: Ensures `zygisk=1` when `playintegrityfix` is installed.
- **Expanded Verification** (`scripts/verify_all.sh`): Increased checks to 32 items including firmware binaries, OTA locks, `android.settings.SETTINGS` resolution, and `userId=1000`.

## [v1.0] — 2026-11-30
### Added
- Initial universal Magisk module (`jio-fixes.zip`) supporting both `24.1.39` and `25.1.9`.
- Provisioning flags, Katniss voice/assistant routing, `voiceassist` & `inactivitytimer` fixes, HDMI-CEC, `MicBridge` auto-enable, `MGM` GApps auto-fix, keylayout, overlays, and custom bootanimation.
