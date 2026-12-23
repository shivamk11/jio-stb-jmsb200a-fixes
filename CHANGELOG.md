# Changelog

All notable changes to `jio-stb-jmsb200a-fixes` (`jio-fixes.zip`) are documented in this file.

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
