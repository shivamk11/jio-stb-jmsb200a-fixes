# Jio STB JMSB200A — Fixes & Setup Guide (LineageOS 18.1 TV + Stock JioOS)

Single repo covering **both** setups for the **Jio Set-Top Box (`JMSB200A`)**:

| Option | Zip in this repo | Source folder | Status |
|---|---|---|---|
| **LineageOS 18.1 TV v2** (`18.1-20261215-UNOFFICIAL-jmsc200a`) | [`jmsb200a-lineage-qol-v1.0.zip`](jmsb200a-lineage-qol-v1.0.zip) | [`lineage-qol-module/`](lineage-qol-module/) | Verified daily driver (4K HDR + Dolby Atmos, Cast, Google TV Remote, clean HDCP 2.2) |
| **Stock JioOS** (`24.1.39` & `25.1.9`) | [`jio-fixes.zip`](jio-fixes.zip) (`v1.7`) | [`magisk-module/`](magisk-module/) | Verified daily driver (Home, Mic, Play Store **without PIF/Zygisk**, Netflix 4K HDR + Atmos **with AV1 hang fix**, Quick Settings tile, 60 FPS bootanim, Wi-Fi/Cast tuning, OTA lock, CEC, Hi-Res BT) |

---

## Option A — LineageOS 18.1 TV v2 (`jmsb200a-lineage-qol-v1.0.zip`)

> **What's fixed automatically by `jmsb200a-lineage-qol-v1.0.zip`:**
> - **Clean single HDCP 2.2 boot start** (`system/vendor/bin/hdcp_tx22` wrapper + `service.sh` + `hdmi_watch.sh`): eliminates mid-bootanim blank screen, handles HDMI hotplug (`hdmi_plug.jar`), and keeps `FSM STATE_AUTH` with `mailbox_err=0` (single 1–2s handshake flash after home screen).
> - **Stock `25.1.9` certified identity** (`post-fs-data.sh`): `resetprop -n` sets `Jio` / `JMSB200A` / `MSTB` / `4KOTTSTB` / `25.1.9` release-keys fingerprint while keeping `ro.debuggable=1` and `ro.adb.secure=0`. Includes a bootloop guard.
> - **Netflix `(-14)` *"not optimized"* warning fix**: adds `com.netflix.ninja` to the Doze whitelist on boot.
> - **Netflix AV1 loading hang fix**: comments out only `OMX.amlogic.av1.decoder.awesome2.secure` in Magisk-mounted `system/vendor/etc/media_codecs.xml` (non-secure AV1 and secure HEVC remain enabled). Netflix plays **4K HEVC HDR + Dolby Atmos** immediately.
> - **Google Cast (`mediashell`) `signRSA` fix**: creates the `mediashell_app` SELinux domain via `magiskpolicy --live` in `post-fs-data.sh` (before `zygote`) and mounts `system_ext_seapp_contexts` + `system_ext_mac_permissions.xml` (`signRSA_err=0`, `ssl_auth_err=0`).
> - **Android TV Remote Service fix**: static RRO `TvRemoteOverlay.apk` sets `config_tvRemoteServicePackage` (`0x01040251`) to `com.google.android.tv.remote.service` so `system_server` binds `AtvRemoteProviderService` and registers the virtual `uinput` remote cleanly.
> - **Backdrop screensaver & Katniss voice defaults**: switches screensaver to `com.google.android.backdrop/.Backdrop`, sets `voice_interaction_service` / `assistant` / `voice_recognition_service` to Katniss (auto-detecting old vs modern class name), and grants `RECORD_AUDIO`.
> - **Display / HDR / Audio / CEC Settings**: replaces LineageOS `TwoPanelSettingsOverlay` with Amlogic `DroidTvSettings.apk` + `services.jar` + `com.android.tv.settings.amlogic.xml`.
> - **Hi-Res BT props & Jio BLE remote keylayout** (`system.prop`, `Vendor_2717_Product_32b9.kl`).

### LineageOS 18.1 Flash & Setup Steps
1. **Back up stock environment & configs** (serial, MAC, `/vendor/etc`, `hdcp/pairing.bin`).
2. **Prepare bootloader env:** `otg_device=1`, SELinux `permissive`, and `vbmeta` `flags=0x03`.
3. **Flash LineageOS 18.1 TV v2** (`18.1-20261215-UNOFFICIAL-jmsc200a`), then **Wipe data / factory reset** in Recovery (use a USB keyboard).
4. **Re-apply env**, flash **Fixed MindTheGapps** (Android 11 ARM TV), and install **Magisk** (tested with Magisk 31.1).
   > **Note:** Keep active slot on `_a` — never switch active slots to `_b`.
5. **Install `jmsb200a-lineage-qol-v1.0.zip`** in Magisk (and optionally `jio_remote_remapper`):
   ```bash
   adb -s YOUR_BOX_IP:5555 push jmsb200a-lineage-qol-v1.0.zip /sdcard/
   adb -s YOUR_BOX_IP:5555 shell su -c 'magisk --install-module /sdcard/jmsb200a-lineage-qol-v1.0.zip'
   adb -s YOUR_BOX_IP:5555 reboot
   ```
   *(No `PlayIntegrityFork` needed — Netflix 4K HDR + Dolby Atmos works out of the box.)*
6. **Update the 4 old 2020/2021 MindTheGapps APKs** (required for Google TV Remote discovery `_androidtvremote2._tcp.` and modern GMS/Cast/voice compatibility):
   - `com.google.android.gms` → `26.49.34` (or latest via Play Store)
   - `com.google.android.apps.mediashell` → `3.74+`
   - `com.google.android.tv.remote.service` → `7.1+`
   - `com.google.android.katniss` → `7.55+`
7. **Install your launcher & apps** (e.g. CleanYourTV, JioBleMic, Netflix, Prime Video, Hotstar, Apple TV, Plex, Jellyfin, YouTube, LocalSend).

---

## Option B — Stock JioOS (`24.1.39` & `25.1.9`, `jio-fixes.zip`)

Turn a locked **Jio Set-Top Box (`JMSB200A`)** into a clean, working **Android TV** box (with working Home button, Voice/Mic button, Google Play Store, HDMI-CEC, Bluetooth remote pairing, and no 28-minute sleep popup).

Tested on both firmware **`24.1.39`** and **`25.1.9`**.

---

## Before You Start: What You Need

- A **Windows, Mac, or Linux computer** on the same Wi-Fi/network as your Jio box
- A **USB keyboard** (needed once during Factory Reset)
- `adb` (Android Platform Tools) installed on your computer
- Patience — follow the phases **in exact order**

---

## The Big Picture (All 8 Steps)

> **Short answer:** Flashing `MGM` (GApps) + `jio-fixes.zip` gets you 90% of the way, **but** you still need the steps before Magisk (unlock ADB, unlock bootloader, SELinux permissive, root `boot.img`) and a couple of quick ADB commands after (freezing Jio OTA updates, setting your default launcher, and optional Play Store updates).

Here is the complete order from a brand-new stock box:

1. **Unlock ADB** (using `krishnasen2401/jiostb`)
2. **Unlock Bootloader & Factory Reset** (using `JFC-Group/Housekeeping-PoC`)
3. **Unlock ADB again** (after reset) **+ Run `1CLICK_POST_ADB_SETUP`** (freezes Jio updates so you don't lose ADB)
4. **Set SELinux to Permissive & Root with Magisk** (using `JFC-Group/Housekeeping-PoC`)
5. **Install your own Home Launcher** (so you have a home screen when Jio's launcher is hidden)
6. **Flash 2 Magisk Zips** (`MGM` GApps first, then **`jio-fixes.zip`** from this repo)
7. **Run final ADB commands** (set default launcher, optional debloat)
8. **Reboot & enjoy** (optionally update Google app & install Android TV Remote from Play Store)

---

## Step-by-Step Walkthrough

### Step 1 — Unlock ADB on Your Stock Box
Use **[krishnasen2401/jiostb](https://github.com/krishnasen2401/jiostb)**:
- Follow its README to run the captive lab (`UNLOCK_ADB_WIFI.bat` / `UNLOCK_ADB_ETHERNET.bat` on Windows, or `mac_captive_lab.py` + `mock_acs_universal.py` on Mac/Linux).
- Once done, accept the **"Allow USB debugging"** popup on your TV screen.
- Test from your computer:
  ```bash
  adb connect YOUR_BOX_IP:5555
  adb -s YOUR_BOX_IP:5555 shell echo ok   # should print: ok
  ```

---

### Step 2 — Unlock Bootloader & Factory Reset
Use **[JFC-Group/Housekeeping-PoC](https://github.com/JFC-Group/Housekeeping-PoC)**:
1. Unlock the bootloader:
   ```bash
   ./unlock.sh unlock
   ```
2. Reboot to recovery and **Wipe data / factory reset** (plug in a USB keyboard to navigate the recovery menu):
   ```bash
   adb -s YOUR_BOX_IP:5555 reboot recovery
   ```

---

### Step 3 — Unlock ADB Again & Freeze Jio Updates
After the factory reset, ADB is turned off again:
1. Run Step 1 again (`krishnasen2401/jiostb`) to re-enable ADB.
2. Run **`1CLICK_POST_ADB_SETUP`** from `krishnasen2401/jiostb` (on Windows double-click `1CLICK_POST_ADB_SETUP.bat`; on Mac/Linux run `python3 post_adb_setup.py`).
   - **Why this matters:** It freezes Jio's OTA updaters so Jio can never auto-update the box and take away ADB/root, and disables basic Jio ad/telemetry bloat.

---

### Step 4 — Set SELinux Permissive & Install Magisk (Root)
Still using **[JFC-Group/Housekeeping-PoC](https://github.com/JFC-Group/Housekeeping-PoC)**:
1. Set SELinux to Permissive and reboot:
   ```bash
   ./unlock.sh selinux
   # wait for box to reboot, then check:
   adb -s YOUR_BOX_IP:5555 shell getenforce   # should print: Permissive
   ```
2. Back up your box's stock `boot.img` using `pull_boot.sh` (note your active slot with `getprop ro.boot.slot_suffix`, e.g. `_a` or `_b`).
   > **Warning:** Never flash a `boot.img` from another box or firmware. Always use your own box's `boot.img`.
3. Install the **Magisk APK** on the box (`adb install Magisk.apk`) and a file manager (like Material Files) so Magisk can pick `boot_stock.img`.
4. Open **Magisk → Install → Select and Patch a File** → pick your `boot_stock.img`.
5. Flash the patched `magisk_patched-*.img` back to `/dev/block/by-name/boot<slot>` using `rootshell2.jar` (`dd`) as described in `Housekeeping-PoC`, then reboot.
6. **Grant root to ADB Shell:** Open **Magisk → Superuser** → tap `+` → menu → enable **Show system apps** and **Show core apps** → find **`Shell`** (`com.android.shell`) and toggle it ON.
   - Verify on your computer:
     ```bash
     adb -s YOUR_BOX_IP:5555 shell su -c id   # should print: uid=0(root)
     ```

---

### Step 5 — Install a Home Launcher (Important!)
`jio-fixes.zip` hides the stock Jio launcher. **Install your preferred Android TV launcher now** (e.g., Projectivy Launcher, FLauncher, CleanYourTV, etc.) before flashing `jio-fixes.zip`:
```bash
adb -s YOUR_BOX_IP:5555 install your-launcher.apk
```

---

### Step 6 — Flash the 2 Magisk Zips (GApps + `jio-fixes.zip`)
1. **First, flash GApps (pre-fixed for `JMSB200A`):**
   - Download [`MindTheGapps-11.0.0-arm-ATV-JMSB200A-fixed.zip`](https://github.com/shivamk11/jio-stb-jmsb200a-fixes/releases/tag/gapps-fixed-v1.0) from this repo's Releases *(already has `GoogleServicesFramework` in `/product/priv-app/`, merged GSF privapp XML, all 31 extracted 32-bit `lib/arm/*.so` libs, and `SetupWraithPrebuilt` stripped)*.
   - Flash it in **Magisk → Modules → Install from storage** (**do not reboot yet**).
2. **Second, flash [`jio-fixes.zip`](https://github.com/shivamk11/jio-stb-jmsb200a-fixes/releases/latest) from this repo:**
   - Download `jio-fixes.zip` from [**Releases**](https://github.com/shivamk11/jio-stb-jmsb200a-fixes/releases/latest).
   - Flash it in **Magisk → Modules → Install from storage** (or via ADB):
     ```bash
     adb -s YOUR_BOX_IP:5555 push jio-fixes.zip /sdcard/
     adb -s YOUR_BOX_IP:5555 shell su -c 'magisk --install-module /sdcard/jio-fixes.zip'
     ```
3. **Now reboot:**
   ```bash
   adb -s YOUR_BOX_IP:5555 reboot
   ```

#### What `jio-fixes.zip` does for you automatically
- **Conditional GApps (`MGM` / `MindTheGapps`) auto-fix:** Checks if `GoogleServicesFramework`, GSF privapp XML, 32-bit `lib/arm/*.so` libs, or `SetupWraithPrebuilt` need fixing — if you flashed our pre-fixed `gapps-fixed-v1.0` zip, it cleanly skips those steps; if you used an unfixed GApps zip, it fixes only what's missing automatically.
- **Patches system binaries (all-in-one for `24.1.39` & `25.1.9`):** Bundles and installs firmware-matched `services.jar`, `PackageInstaller.apk`, and `DroidTvSettings.apk` (fixes HDMI-CEC volume, TV remote control of the box, sideloading, BLE remote pairing, mic key routing, `android.settings.SETTINGS` priority over Jio Settings, and Android TV Remote Service binding) and clears `package_cache`. On any other firmware, it skips those 3 binaries cleanly and still applies all universal fixes.
- **Hardens OTA & TR-069 Lock:** Hides `TR069`, `JioHttpUpdate`, `JioUsbUpdate`, `JioBackgroundScheduler`, and Jio bloat/ad APKs via Magisk `.replace`, sinkholes Jio OTA/TR-069 & ad/promo domains (`jtvp.cms.jio.com`, `siglyapi.jio.com`) in `/etc/hosts`, and sets `ota_disable_automatic_update=1`, `jio_software_update_download=0`, and `adb_allowed_connection_time=0` on boot.
- **Built-in Bootloop Guard (`post-fs-data.sh` + `service.sh`):** Counts failed boots in `/cache/.jio_fixes_boot_count` and automatically disables Magisk modules if `sys.boot_completed=1` is not reached 3 times in a row.
- **Hi-Res Bluetooth Audio (`system.prop`):** Disables A2DP DSP offload (`persist.bluetooth.a2dp_offload.disabled=true`) and enables software **LDAC** (auto + ABR), **aptX / aptX-HD**, and **AAC** with `4096` BT ring buffers.
- **PlayIntegrityFix Auto-Refresh (`service.sh`):** When `PlayIntegrityFork` is installed, automatically enforces `spoofProvider=1` + `spoofVendingFinger=1` and refreshes the Pixel Canary fingerprint via `autopif4.sh` if older than 21 days.
- **Fixes core bugs on every boot (`service.sh`):**
  - Fixes **Home button** (`user_setup_complete=1`, `device_provisioned=1`, `tv_user_setup_complete=1`)
  - Fixes **Mic / Voice button** (`voice_interaction_service`, `assistant`, and `voice_recognition_service` → Google Katniss + `RECORD_AUDIO` permission)
  - Fixes **Settings → Google Assistant crash** (disables `com.android.app.jio.voiceassist`)
  - Stops the **28-minute sleep popup** (disables `com.jiostb.inactivitytimer` + hides APK + sets timeout to `0`)
  - Disables `SetupWraith` (prevents black screen after GApps) and `com.droidlogic.mictoggle`
  - Turns on **HDMI-CEC**, disables captive portal popups, sets Google Backdrop screensaver, and keeps the 9 critical Jio hardware/Bluetooth remote packages enabled
- **60 FPS Google TV boot animation & optional clean splash logo:** Replaces Jio's boot video with the interpolated `720×414 @ 60fps` Google TV animation (`system/media/bootanimation.zip`) and mutes the wake chime. On `JMSB200A`, you can also replace `/mnt/vendor/odm_ext/logo_files/bootup.bmp` (exact `6,220,938`-byte `1920×1080` 24bpp BMP) with `clean_bootup.bmp` from `abhii-0510/JMSC200A-GoogleTV-OS`.
- **Patched `FranklinSystemExtras.apk` (Quick Settings + Recent Apps):** Adds a single **Quick Settings** tile (rebuilt so *Display & sound* opens real Amlogic `DisplaySoundActivity`, Sleep icon fixed to `💤`, and *Optimize RAM* hooks `clear_ram_now.sh`) with zero conflicting overlays.
- **Netflix secure-AV1 20% loading hang fix (`system/vendor/etc/media_codecs.xml`):** Comments out only `OMX.amlogic.av1.decoder.awesome2.secure` (`ammvdec_av1_v4l` resets with `es frames buffering: 0` on stock `25.1.9` too). Non-secure AV1 and secure HEVC remain enabled for instant 4K HEVC HDR + Dolby Atmos.
- **Unused `lnt_dtvkit` daemon stopped + `rtl88x2es` Wi-Fi/Cast/UDP tuning:** Saves ~2% continuous idle CPU, disables Wi-Fi power save (`en_fwps=0`, `tpt_mode=0`, `scan_deny=0`), raises UDP/IGMP buffers (`4MB` rmem / `2MB` wmem), sets `sleep_timeout=-1`, and Doze-whitelists `mediashell`, `downloads`, and `vending`.

---

### Step 7 — Final Manual Commands (After Reboot)
Once your box boots back up, run these quick commands from your computer (or ask an AI agent with ADB access to run them):

1. **Set your installed launcher as the default Home screen:**
   ```bash
   # Replace with your launcher's package/activity (example: Projectivy or CleanYourTV)
   adb -s YOUR_BOX_IP:5555 shell cmd package set-home-activity com.your.launcher/.MainActivity
   ```
2. **(Optional) Disable remaining Jio media/telemetry bloat & verify everything:**
   ```bash
   git clone https://github.com/shivamk11/jio-stb-jmsb200a-fixes
   cd jio-stb-jmsb200a-fixes
   # Edit BOX_IP at the top of scripts/apply_all_fixes.sh and scripts/verify_all.sh
   chmod +x scripts/apply_all_fixes.sh scripts/verify_all.sh
   ./scripts/apply_all_fixes.sh
   ./scripts/verify_all.sh
   ```
   *(If you already ran `1CLICK_POST_ADB_SETUP` in Step 3, you can just run `./scripts/verify_all.sh` to confirm all checks pass.)*

---

### Step 8 — Optional Play Store / Community Extras
Everything core now works. If you want these extras:
- **Update Google App (`Katniss`)** from Play Store (especially on `24.1.39`, where the bundled v4.9.0 is old and ignores the mic key until updated).
- **Android TV Remote Service** (`com.google.android.tv.remote.service`): install/update from Play Store if you want to control the box from the Google TV app on your phone (`jio-fixes.zip` already enables the system binding for it).
- **MicBridge** (`dev.dedsec.micbridge`): if your remote's mic button still needs key interception in third-party apps, install MicBridge — `jio-fixes.zip` automatically enables its Accessibility service on boot.
- **Gboard**: install from Play Store and set as default keyboard (`ime enable` / `ime set`) if you don't want Jio's keyboard.
- **Play Store search & install work without `PlayIntegrityFork` / Zygisk:** Verified on a clean stock `25.1.9` + `MGM` + `jio-fixes.zip` install with `user_setup_complete=1` — dropping PIF/Zygisk frees ~60 MB RAM (`com.google.android.gms.unstable`). If you still ever see `403` / *"Device isn't Play Protect certified"*, `jio-fixes.zip` keeps dormant PIF auto-refresh support (`spoofProvider=1`, `spoofVendingFinger=1`, expiry-aware 24h loop) that activates automatically if `playintegrityfix` is installed. See [docs/root_causes.md](docs/root_causes.md#9-play-store-search--install-403-this-device-isnt-play-protect-certified).
- **Remote Shortcut Remapping**: Install `jio_remote_remapper` from `themayankraut/OpenJioSTB-Systemless` for Triple-Tap to Map on TV + WebUI (`http://<STB_IP>:8080`), or use Key Mapper for custom combos.

---

## Troubleshooting & Reference Docs

| Doc | What's inside |
|---|---|
| [CHANGELOG.md](CHANGELOG.md) | Release history for `jio-fixes.zip` (`v1.0`–`v1.6`) and `jmsb200a-lineage-qol` (`v1.0`) |
| [docs/root_causes.md](docs/root_causes.md) | Deep technical explanation of why Home, Mic, Assistant Settings, and the sleep overlay broke |
| [docs/package_allowlist.md](docs/package_allowlist.md) | Which 9 Jio packages **must never be disabled** (or your remote breaks) vs ~40 safe to disable |
| [docs/smali_patches.md](docs/smali_patches.md) | All 18 Smali/Manifest edits in `services.jar`, `PackageInstaller.apk`, and `DroidTvSettings.apk` (if you're on a firmware other than `24.1.39` / `25.1.9`) |
| [docs/firmware_differences.md](docs/firmware_differences.md) | Side-by-side comparison of `24.1.39` vs `25.1.9` |
| [docs/vs_krishnasen_jiostb.md](docs/vs_krishnasen_jiostb.md) | Package & APK differences compared to `krishnasen2401/jiostb` |

---

## Credits
- **[abhii-0510/JMSC200A-GoogleTV-OS](https://github.com/abhii-0510/JMSC200A-GoogleTV-OS)** — `FranklinSystemExtras.apk` source (Quick Settings & Recents), `clear_ram_now.sh`, 60 FPS Google TV boot animation, clean `android [tv]` `bootup.bmp`, Realtek `rtl88x2es` Wi-Fi/Cast/UDP tuning, and `stop lnt_dtvkit`
- **[themayankraut/OpenJioSTB-Systemless](https://github.com/themayankraut/OpenJioSTB-Systemless)** — Bootloop protector, Hi-Res Bluetooth codec props, `jio_assistant_mic`, and `jio_remote_remapper`
- **[krishnasen2401/jiostb](https://github.com/krishnasen2401/jiostb)** — ADB unlocker, `1CLICK_POST_ADB_SETUP`, and `dnshole` ad domains
- **[JFC-Group/Housekeeping-PoC](https://github.com/JFC-Group/Housekeeping-PoC)** — Bootloader unlock, SELinux permissive, and `boot.img` root tools
- **[usefulnpc/JMSC200A-lineage-os-tv](https://github.com/usefulnpc/JMSC200A-lineage-os-tv)** — Base LineageOS 18.1 Android TV firmware port
- **[topjohnwu/Magisk](https://github.com/topjohnwu/Magisk)** — Systemless root & hosts
- **[LineageOS/MindTheGapps](https://wiki.lineageos.org/gapps/)** — Android 11 TV Google Apps
- **[Massacre80/franklin-os](https://github.com/Massacre80/franklin-os)** — Franklin OS UI design inspiration
- **[Gathin23/cleanyourtv](https://github.com/Gathin23/cleanyourtv)** — CleanYourTV launcher
