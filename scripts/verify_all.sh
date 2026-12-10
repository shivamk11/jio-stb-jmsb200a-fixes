#!/bin/bash
# =============================================================================
# verify_all.sh — Verify core Android TV fixes on Jio JMSB200A
# =============================================================================

BOX_IP="${1:-192.168.4.28}"
BOX_PORT="${2:-5555}"
BOX="adb -s ${BOX_IP}:${BOX_PORT}"

PASS=0; FAIL=0

check() {
  local name="$1" cmd="$2" expected="$3"
  local result
  result=$(eval "$cmd" 2>/dev/null | tr -d '\r')
  if echo "$result" | grep -q "$expected"; then
    echo "  ✅ $name"
    ((PASS++))
  else
    echo "  ❌ $name"
    echo "     Expected to contain: $expected"
    echo "     Got: $result"
    ((FAIL++))
  fi
}

echo "======================================================================"
echo " Verification: Jio JMSB200A core fixes"
echo " Target: ${BOX_IP}:${BOX_PORT}"
echo "======================================================================"

echo ""
echo "--- Fix 1: Home key (provisioning) ---"
check "user_setup_complete=1"  "$BOX shell settings get secure user_setup_complete"  "1"
check "device_provisioned=1"   "$BOX shell settings get global device_provisioned"   "1"

echo ""
echo "--- Fix 2: Mic/voice key (voice services) ---"
check "voice_recognition_service → Katniss" \
  "$BOX shell settings get secure voice_recognition_service" "KatnissRecognitionService"
check "voice_interaction_service → Katniss" \
  "$BOX shell settings get secure voice_interaction_service" "KatnissVoiceInteractionService"
check "assistant → Katniss" \
  "$BOX shell settings get secure assistant" "KatnissVoiceInteractionService"

echo ""
echo "--- Fix 3: Jio voice assist disabled (Settings crash fix) ---"
check "com.android.app.jio.voiceassist disabled" \
  "$BOX shell pm list packages -d | grep voiceassist" "voiceassist"

echo ""
echo "--- Fix 4: Inactivity timer ---"
# Package: either disabled (shows in -d list) or fully hidden by Magisk (not in list at all)
TIMER_DISABLED=$($BOX shell pm list packages -d | grep inactivitytimer || true)
TIMER_ANY=$($BOX shell pm list packages | grep inactivitytimer || true)
if [ -n "$TIMER_DISABLED" ]; then
  echo "  ✅ inactivitytimer — disabled via pm"
  ((PASS++))
elif [ -z "$TIMER_ANY" ]; then
  echo "  ✅ inactivitytimer — hidden by Magisk .replace (best)"
  ((PASS++))
else
  echo "  ❌ inactivitytimer — still ENABLED"
  ((FAIL++))
fi

# Process: must not be running
TIMER_PROC=$($BOX shell ps -A 2>/dev/null | grep inactiv | grep -v grep || true)
if [ -z "$TIMER_PROC" ]; then
  echo "  ✅ inactivitytimer process not running"
  ((PASS++))
else
  echo "  ❌ inactivitytimer still running: $TIMER_PROC"
  echo "     (Reboot required for Magisk .replace to take effect)"
  ((FAIL++))
fi

echo ""
echo "--- Fix 5: Critical Jio hardware packages still enabled ---"
for pkg in \
  com.jio.remote.btserver \
  com.jio.sdk \
  com.jio.doubletaphome.overlay \
  com.jio.overlay.common \
  com.jio.stb.bluetooth.profile.overlay \
  com.jio.stb.rcuupdate \
  com.jio.stb.settings.provider.overlay \
  com.jio.tvsettings.overlay \
  com.rjil.jiostbsetting
do
  DISABLED=$($BOX shell pm list packages -d | grep "^package:${pkg}$" || true)
  if [ -z "$DISABLED" ]; then
    echo "  ✅ $pkg — enabled"
    ((PASS++))
  else
    echo "  ❌ $pkg — DISABLED (will break remote or settings)"
    ((FAIL++))
  fi
done

echo ""
echo "--- Magisk module ---"
SVCSH=$($BOX shell su -c 'test -f /data/adb/modules/jio-fixes/service.sh && echo found' 2>/dev/null || true)
if [ "$SVCSH" = "found" ]; then
  echo "  ✅ jio-fixes/service.sh installed"
  ((PASS++))
else
  echo "  ❌ jio-fixes/service.sh not found"
  ((FAIL++))
fi

REPLACE=$($BOX shell su -c 'test -f /data/adb/modules/jio-fixes/system/priv-app/JioSTBInactivityTimer/.replace && echo found' 2>/dev/null || true)
if [ "$REPLACE" = "found" ]; then
  echo "  ✅ jio-fixes .replace file installed"
  ((PASS++))
else
  echo "  ❌ jio-fixes .replace file not found"
  ((FAIL++))
fi

echo ""
echo "--- OTA & TR-069 Lock ---"
check "ota_disable_automatic_update=1" "$BOX shell settings get global ota_disable_automatic_update" "1"
check "jio_software_update_download=0" "$BOX shell settings get secure jio_software_update_download" "0"
check "adb_allowed_connection_time=0"  "$BOX shell settings get global adb_allowed_connection_time" "0"
check "Jio OTA domains sinkholed in /etc/hosts" "$BOX shell grep -c 'fota.slv.kai.jiophone.net' /etc/hosts" "1"
for dir in TR069 JioHttpUpdate JioUsbUpdate JioBackgroundScheduler; do
  OTA_REP=$($BOX shell su -c "test -f /data/adb/modules/jio-fixes/system/priv-app/$dir/.replace && echo found" 2>/dev/null || true)
  if [ "$OTA_REP" = "found" ]; then
    echo "  ✅ $dir hidden via .replace"
    ((PASS++))
  else
    echo "  ❌ $dir .replace not found"
    ((FAIL++))
  fi
done

echo ""
echo "--- All-in-one Firmware Patches ---"
for fwfile in \
  "system/framework/services.jar" \
  "system/priv-app/PackageInstaller/PackageInstaller.apk" \
  "system/system_ext/priv-app/DroidTvSettings/DroidTvSettings.apk"
do
  HAS_FW=$($BOX shell su -c "test -f /data/adb/modules/jio-fixes/$fwfile && echo found" 2>/dev/null || true)
  if [ "$HAS_FW" = "found" ]; then
    echo "  ✅ jio-fixes/$fwfile installed"
    ((PASS++))
  else
    echo "  ❌ jio-fixes/$fwfile not found"
    ((FAIL++))
  fi
done
check "android.settings.SETTINGS → Android TV Settings" "$BOX shell cmd package resolve-activity -a android.settings.SETTINGS | grep packageName=" "com.android.tv.settings"
check "DroidTvSettings uid=1000" "$BOX shell dumpsys package com.android.tv.settings | grep -m1 userId=" "userId=1000"

echo ""
echo "======================================================================"
echo " Results: ${PASS} passed, ${FAIL} failed"
if [ "$FAIL" -eq 0 ]; then
  echo " 🎉 All checks passed! Core Android TV functionality restored."
else
  echo " ⚠️  Some checks failed — see above."
fi
echo "======================================================================"
