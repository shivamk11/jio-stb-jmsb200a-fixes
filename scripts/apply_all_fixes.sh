#!/bin/bash
# =============================================================================
# apply_all_fixes.sh — Core Android TV fixes for Jio JMSB200A
# =============================================================================
# Fixes: Home key, Mic/Voice key, Google Assistant Settings crash,
#        Jio inactivity sleep overlay, accidental debloat of hardware packages.
#
# Usage: ./apply_all_fixes.sh
# Prerequisites: ADB connected, Magisk + root working
# =============================================================================

set -euo pipefail

# ---- SET YOUR BOX IP ----
BOX_IP="192.168.4.28"
BOX_PORT="5555"
BOX="adb -s ${BOX_IP}:${BOX_PORT}"
# -------------------------

echo "======================================================================"
echo " Jio JMSB200A — Core Fix Script"
echo " Target: ${BOX_IP}:${BOX_PORT}"
echo "======================================================================"
echo ""

# Verify ADB connection
echo "[*] Checking ADB connection..."
if ! $BOX shell echo ok >/dev/null 2>&1; then
  echo "[!] Cannot reach ${BOX_IP}:${BOX_PORT}"
  echo "    Run: adb connect ${BOX_IP}:${BOX_PORT}"
  exit 1
fi

# Verify root
echo "[*] Checking root..."
ROOT=$($BOX shell su -c 'id' 2>/dev/null | grep uid=0 || true)
if [ -z "$ROOT" ]; then
  echo "[!] Root not available. Magisk must be installed and su allowed."
  exit 1
fi
echo "[+] Root OK: $ROOT"
echo ""

# =============================================================================
echo "=== FIX 1: Home key (provisioning flags) ==="
# =============================================================================
$BOX shell settings put secure user_setup_complete 1
$BOX shell settings put global device_provisioned 1
$BOX shell settings put secure tv_user_setup_complete 1
echo "[+] user_setup_complete=1, device_provisioned=1"

# =============================================================================
echo ""
echo "=== FIX 2: Mic/voice key (voice services) ==="
# =============================================================================
# voice_interaction_service — the assistant UI
$BOX shell settings put secure voice_interaction_service \
  "com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService"

# assistant shortcut
$BOX shell settings put secure assistant \
  "com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService"

# voice_recognition_service — the STT engine (DIFFERENT class path — commonly missed)
$BOX shell settings put secure voice_recognition_service \
  "com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService"

echo "[+] Voice services pointed at Katniss"

# =============================================================================
echo ""
echo "=== FIX 3: Google Assistant Settings crash ==="
# =============================================================================
$BOX shell pm disable-user --user 0 com.android.app.jio.voiceassist 2>/dev/null || true
$BOX shell am force-stop com.android.app.jio.voiceassist 2>/dev/null || true
echo "[+] com.android.app.jio.voiceassist disabled and stopped"

# =============================================================================
echo ""
echo "=== FIX 4: Inactivity sleep overlay ==="
# =============================================================================
# Layer 1: disable via app's own config
$BOX shell settings put global jio_inactivity_config \
  '{"inactivity_status_modified_time":1420050614948,"inactivity_status":false,"inactivity_window_timeout":0}'
$BOX shell settings put global jio_inactivity_dismiss 1

# Layer 2: prevent restart on boot
$BOX shell pm disable-user --user 0 com.jiostb.inactivitytimer 2>/dev/null || true

# Layer 3: hide system APK via Magisk .replace
$BOX shell su -c \
  'mkdir -p /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer && \
   touch /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer/.replace'

echo "[+] Inactivity timer disabled (reboot required for Magisk .replace)"

# =============================================================================
echo ""
echo "=== FIX 5: Re-enable critical Jio hardware packages ==="
# =============================================================================
# These control Bluetooth remote, overlays, and settings — must stay enabled
CRITICAL=(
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
for pkg in "${CRITICAL[@]}"; do
  $BOX shell pm enable "$pkg" 2>/dev/null && echo "  [+] enabled: $pkg" || true
done

# =============================================================================
echo ""
echo "=== FIX 6: Install Magisk module for boot persistence ==="
# =============================================================================
$BOX shell su -c 'mkdir -p /data/adb/modules/jio-fixes'

$BOX shell su -c 'cat > /data/adb/modules/jio-fixes/module.prop << EOF
id=jio-fixes
name=Jio Fixes
version=v1.0
versionCode=1
author=community
description=Persist Katniss voice settings and hide inactivity timer APK
EOF'

$BOX shell su -c 'cat > /data/adb/modules/jio-fixes/service.sh << '"'"'EOF'"'"'
#!/system/bin/sh
while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
sleep 3
settings put secure voice_interaction_service com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure assistant com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure voice_recognition_service com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
EOF'
$BOX shell su -c 'chmod 755 /data/adb/modules/jio-fixes/service.sh'

echo "[+] Magisk jio-fixes module installed"

# =============================================================================
echo ""
echo "======================================================================"
echo " Done. Now reboot:"
echo "   adb -s ${BOX_IP}:${BOX_PORT} reboot"
echo " Then verify:"
echo "   ./scripts/verify_all.sh"
echo "======================================================================"
