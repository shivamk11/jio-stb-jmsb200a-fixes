#!/bin/bash
# =============================================================================
# apply_all_fixes.sh — Full fix script for Jio JMSB200A (firmware 24.1.39)
# =============================================================================
# Usage: ./apply_all_fixes.sh
# Prerequisites: ADB connected, Magisk + root working
# =============================================================================

set -euo pipefail

# ---- CONFIGURE THESE ----
BOX_IP="192.168.4.28"
BOX_PORT="5555"
BOX="adb -s ${BOX_IP}:${BOX_PORT}"
CYTV_UID="10047"       # Check with: adb shell dumpsys package com.gathin.tvhome | grep userId
# -------------------------

echo "======================================================================"
echo " Jio JMSB200A Full Fix Script"
echo " Target: ${BOX_IP}:${BOX_PORT}"
echo "======================================================================"
echo ""

# Verify connection
echo "[*] Verifying ADB connection..."
if ! $BOX shell echo "connected" >/dev/null 2>&1; then
  echo "[!] Cannot reach ${BOX_IP}:${BOX_PORT}. Run: adb connect ${BOX_IP}:${BOX_PORT}"
  exit 1
fi

# Verify root
echo "[*] Verifying root..."
ROOT_CHECK=$($BOX shell su -c 'id' 2>/dev/null | grep uid=0 || true)
if [ -z "$ROOT_CHECK" ]; then
  echo "[!] Root not available. Magisk must be installed and su allowed."
  exit 1
fi
echo "[+] Root confirmed: $ROOT_CHECK"
echo ""

# ===========================================================================
echo "=== STEP 1: Fix provisioning flags (Home key fix) ==="
# ===========================================================================
$BOX shell settings put secure user_setup_complete 1
$BOX shell settings put global device_provisioned 1
$BOX shell settings put secure tv_user_setup_complete 1
echo "[+] Provisioning flags set."

# ===========================================================================
echo ""
echo "=== STEP 2: Set CleanYourTV as default launcher ==="
# ===========================================================================
$BOX shell cmd package set-home-activity com.gathin.tvhome/.MainActivity || true
echo "[+] Home activity set."

# ===========================================================================
echo ""
echo "=== STEP 3: Fix voice services (mic key fix) ==="
# ===========================================================================
# voice_interaction_service — the assistant UI
$BOX shell settings put secure voice_interaction_service \
  "com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService"

# assistant shortcut
$BOX shell settings put secure assistant \
  "com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService"

# voice_recognition_service — the STT engine (DIFFERENT class path!)
$BOX shell settings put secure voice_recognition_service \
  "com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService"

echo "[+] Voice services configured."

# ===========================================================================
echo ""
echo "=== STEP 4: Enable Gboard ==="
# ===========================================================================
$BOX shell ime enable com.google.android.inputmethod.latin/.LatinIME || true
$BOX shell ime set com.google.android.inputmethod.latin/.LatinIME || true
echo "[+] Gboard set as default IME."

# ===========================================================================
echo ""
echo "=== STEP 5: Fix screensaver to Google Backdrop ==="
# ===========================================================================
$BOX shell settings put secure screensaver_components \
  "com.google.android.backdrop/com.google.android.backdrop.Backdrop"
$BOX shell settings put global active_dream \
  "com.google.android.backdrop/com.google.android.backdrop.Backdrop"
$BOX shell settings put global saved_config_dream \
  "com.google.android.backdrop/com.google.android.backdrop.Backdrop"
echo "[+] Screensaver set to Google Backdrop."

# ===========================================================================
echo ""
echo "=== STEP 6: Enable HDMI-CEC ==="
# ===========================================================================
$BOX shell settings put global hdmi_control_enabled 1
$BOX shell settings put global hdmi_control_auto_device_off_enabled 1
$BOX shell settings put global hdmi_cec_volume_control_enabled 1
echo "[+] HDMI-CEC enabled."

# ===========================================================================
echo ""
echo "=== STEP 7: Disable Jio inactivity timer (overlay fix) ==="
# ===========================================================================
$BOX shell settings put global jio_inactivity_config \
  '{"inactivity_status_modified_time":1420050614948,"inactivity_status":false,"inactivity_window_timeout":0}'
$BOX shell settings put global jio_inactivity_dismiss 1
$BOX shell settings put secure sleep_timeout 2147483647
$BOX shell settings put system screen_off_timeout 2147483647
$BOX shell pm disable-user --user 0 com.jiostb.inactivitytimer 2>/dev/null || true

# Magisk .replace file to hide the system APK
$BOX shell su -c 'mkdir -p /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer && touch /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer/.replace'
echo "[+] Inactivity timer disabled (reboot required for Magisk .replace to take effect)."

# ===========================================================================
echo ""
echo "=== STEP 8: Disable Jio Voice Assistant (Settings crash fix) ==="
# ===========================================================================
$BOX shell pm disable-user --user 0 com.android.app.jio.voiceassist 2>/dev/null || true
$BOX shell am force-stop com.android.app.jio.voiceassist 2>/dev/null || true
echo "[+] Jio Voice Assistant disabled."

# ===========================================================================
echo ""
echo "=== STEP 9: Enable MicBridge accessibility service ==="
# ===========================================================================
# Check if MicBridge is installed
MICBRIDGE=$($BOX shell pm list packages dev.dedsec.micbridge 2>/dev/null | grep -c micbridge || true)
if [ "$MICBRIDGE" -gt 0 ]; then
  $BOX shell settings put secure enabled_accessibility_services \
    "dev.dedsec.micbridge/.MicA11yService"
  $BOX shell settings put secure accessibility_enabled 1
  echo "[+] MicBridge accessibility service enabled."
else
  echo "[!] MicBridge not installed. Install dev.dedsec.micbridge APK first."
fi

# ===========================================================================
echo ""
echo "=== STEP 10: Fix CleanYourTV file ownership ==="
# ===========================================================================
$BOX shell su -c "chown -R ${CYTV_UID}:ext_data_rw /sdcard/Android/data/com.gathin.tvhome/files/ 2>/dev/null || true"
$BOX shell pm grant com.gathin.tvhome android.permission.ACCESS_FINE_LOCATION 2>/dev/null || true
$BOX shell pm grant com.gathin.tvhome android.permission.ACCESS_COARSE_LOCATION 2>/dev/null || true
echo "[+] CleanYourTV permissions set."

# ===========================================================================
echo ""
echo "=== STEP 11: Re-enable critical Jio hardware packages ==="
# ===========================================================================
# These must stay enabled — they control BT remote, overlays, SDK
CRITICAL_PKGS=(
  com.jio.doubletaphome.overlay
  com.jio.overlay.common
  com.jio.remote.btserver
  com.jio.sdk
  com.jio.stb.bluetooth.profile.overlay
  com.jio.stb.rcuupdate
  com.jio.stb.settings.provider.overlay
  com.jio.tvsettings.overlay
  com.rjil.jiostbsetting
)

for pkg in "${CRITICAL_PKGS[@]}"; do
  $BOX shell pm enable "$pkg" 2>/dev/null || true
  echo "  [+] Enabled: $pkg"
done

# ===========================================================================
echo ""
echo "=== STEP 12: Disable Jio bloat (safe packages only) ==="
# ===========================================================================
DISABLE_PKGS=(
  com.android.app.jio.voiceassist
  com.android.talkback
  com.droidlogic.mictoggle
  com.etvwin.androidtv
  com.hoichoi.mitv
  com.inn.nvengineer
  com.jio.media.jionewsstb
  com.jio.myhome.mediasharedmp
  com.jio.screensaver
  com.jio.stb.bot
  com.jio.stb.catv
  com.jio.store
  com.jio.web
  com.jiostb.inactivitytimer
  com.reverie.swalekh.abctv
  com.suntv.sunnxt
  com.zee5.aosp
  in.startv.hotstar
  com.aksys.jiogamepad
  com.jio.adc.aka
  com.jio.adc.embedded
  com.jio.appoptimizer
  com.jio.backgroundscheduler
  com.jio.bioscopecontentservice
  com.jio.dialserver
  com.jio.httpupdate
  com.jio.smartmemorymanager
  com.jio.stb.remotediagnose
  com.jio.stb.tifextn
  com.jio.stbadservice
  com.jio.stbwidget
  com.jio.systemstats
  com.jio.tr069client
  com.jio.universalsetup
  com.jio.usbupdate
  com.jiostb.fti
  com.media.jio.sso.stb
  com.netflix.partnertoken
  com.omni.sci
  com.omni.simplesetup
  com.rjil.jio.stb.commandreceiver
  com.rjil.podlogservice
  com.rjl.mobileremote.receiver
  com.jio.controlcentre
  com.jio.product.exploremyremote
  com.jio.profileutility
  com.jio.stb.hotellauncher
  com.jio.rcuupdate
  com.jio.media.livetv
  com.jio.media.jiotvplus
  com.jio.myjiotv
  com.jio.jiocloudpc
  com.jio.jiocall
  com.jio.jiopay
  com.jio.yt
  com.jio.media.jiobeats
  com.jiotv.sonyliv
  com.jiostb.jiogames
  com.iwedia.ui.rjio.launcher.reliance
)

for pkg in "${DISABLE_PKGS[@]}"; do
  installed=$($BOX shell pm list packages "$pkg" 2>/dev/null | grep -c "^package:${pkg}$" || true)
  if [ "$installed" -gt 0 ]; then
    result=$($BOX shell pm disable-user --user 0 "$pkg" 2>&1 || true)
    if echo "$result" | grep -q "new state: disabled"; then
      echo "  [+] Disabled: $pkg"
    elif echo "$result" | grep -q "SecurityException"; then
      echo "  [!] SecurityException (skipped): $pkg"
    else
      echo "  [-] Already disabled or not present: $pkg"
    fi
  else
    echo "  [skip] Not installed: $pkg"
  fi
done

# ===========================================================================
echo ""
echo "=== STEP 13: Install Magisk service.sh for voice persistence ==="
# ===========================================================================
$BOX shell su -c 'mkdir -p /data/adb/modules/jio-fixes'

# Write module.prop if not present
$BOX shell su -c 'cat > /data/adb/modules/jio-fixes/module.prop << EOF
id=jio-fixes
name=Jio Fixes
version=v1.0
versionCode=1
author=community
description=Persist Katniss voice settings and hide inactivity timer
EOF'

# Write service.sh
$BOX shell su -c 'cat > /data/adb/modules/jio-fixes/service.sh << '"'"'SVCEOF'"'"'
#!/system/bin/sh
while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
sleep 3
settings put secure voice_interaction_service com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure assistant com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure voice_recognition_service com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
SVCEOF'
$BOX shell su -c 'chmod 755 /data/adb/modules/jio-fixes/service.sh'

echo "[+] Magisk jio-fixes module installed."

# ===========================================================================
echo ""
echo "======================================================================"
echo " All fixes applied!"
echo " "
echo " NEXT STEPS:"
echo "   1. Reboot the box: adb -s ${BOX_IP}:${BOX_PORT} reboot"
echo "   2. Wait ~60 seconds, reconnect"
echo "   3. Run verify_all.sh to confirm everything works"
echo "======================================================================"
