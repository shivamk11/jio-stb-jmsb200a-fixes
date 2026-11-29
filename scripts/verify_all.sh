#!/bin/bash
# =============================================================================
# verify_all.sh — Post-reboot verification for Jio JMSB200A fixes
# =============================================================================

BOX_IP="192.168.4.28"
BOX_PORT="5555"
BOX="adb -s ${BOX_IP}:${BOX_PORT}"

PASS=0; FAIL=0

check() {
  local name="$1"; local cmd="$2"; local expected="$3"
  local result
  result=$(eval "$cmd" 2>/dev/null | tr -d '\r')
  if echo "$result" | grep -q "$expected"; then
    echo "  ✅ $name"
    ((PASS++))
  else
    echo "  ❌ $name"
    echo "     Expected: $expected"
    echo "     Got:      $result"
    ((FAIL++))
  fi
}

echo "======================================================================"
echo " Verification: Jio JMSB200A"
echo " Target: ${BOX_IP}:${BOX_PORT}"
echo "======================================================================"
echo ""

echo "--- Provisioning flags ---"
check "user_setup_complete=1" \
  "$BOX shell settings get secure user_setup_complete" "1"
check "device_provisioned=1" \
  "$BOX shell settings get global device_provisioned" "1"

echo ""
echo "--- Voice services ---"
check "voice_recognition_service → Katniss" \
  "$BOX shell settings get secure voice_recognition_service" "KatnissRecognitionService"
check "voice_interaction_service → Katniss" \
  "$BOX shell settings get secure voice_interaction_service" "KatnissVoiceInteractionService"

echo ""
echo "--- Jio bloat disabled ---"
# inactivitytimer: either disabled (shows in -d list) OR fully hidden by Magisk .replace (not in list at all)
INACTIV_PKG=$($BOX shell pm list packages -d | grep inactivitytimer || true)
INACTIV_PKG_ALL=$($BOX shell pm list packages | grep inactivitytimer || true)
if [ -n "$INACTIV_PKG" ]; then
  echo "  ✅ Jio inactivity timer — disabled (pm)"
  ((PASS++))
elif [ -z "$INACTIV_PKG_ALL" ]; then
  echo "  ✅ Jio inactivity timer — hidden by Magisk .replace (best)"
  ((PASS++))
else
  echo "  ❌ Jio inactivity timer — still ENABLED"
  ((FAIL++))
fi
check "Jio voice assist disabled" \
  "$BOX shell pm list packages -d | grep voiceassist" "voiceassist"
check "Jio screensaver disabled" \
  "$BOX shell pm list packages -d | grep jio.screensaver" "jio.screensaver"

echo ""
echo "--- Inactivity timer not running ---"
INACTIV_PID=$($BOX shell ps -A 2>/dev/null | grep inactiv | grep -v grep || true)
if [ -z "$INACTIV_PID" ]; then
  echo "  ✅ inactivitytimer process not running"
  ((PASS++))
else
  echo "  ❌ inactivitytimer still running: $INACTIV_PID"
  ((FAIL++))
fi

echo ""
echo "--- Critical apps running ---"
KATNISS=$($BOX shell ps -A 2>/dev/null | grep katniss | grep -v grep || true)
if [ -n "$KATNISS" ]; then
  echo "  ✅ Katniss running"
  ((PASS++))
else
  echo "  ❌ Katniss NOT running"
  ((FAIL++))
fi

MICBRIDGE=$($BOX shell ps -A 2>/dev/null | grep micbridge | grep -v grep || true)
if [ -n "$MICBRIDGE" ]; then
  echo "  ✅ MicBridge running"
  ((PASS++))
else
  echo "  ❌ MicBridge NOT running (is it installed and accessibility enabled?)"
  ((FAIL++))
fi

CYTV=$($BOX shell ps -A 2>/dev/null | grep gathin | grep -v grep || true)
if [ -n "$CYTV" ]; then
  echo "  ✅ CleanYourTV running"
  ((PASS++))
else
  echo "  ❌ CleanYourTV NOT running"
  ((FAIL++))
fi

echo ""
echo "--- Critical Jio hardware packages still enabled ---"
for pkg in com.jio.remote.btserver com.jio.sdk com.rjil.jiostbsetting; do
  DISABLED=$($BOX shell pm list packages -d | grep "^package:$pkg$" || true)
  if [ -z "$DISABLED" ]; then
    echo "  ✅ $pkg — enabled"
    ((PASS++))
  else
    echo "  ❌ $pkg — DISABLED (should be enabled!)"
    ((FAIL++))
  fi
done

echo ""
echo "--- Screensaver ---"
check "screensaver → Backdrop" \
  "$BOX shell settings get secure screensaver_components" "backdrop.Backdrop"

echo ""
echo "--- HDMI-CEC ---"
check "hdmi_control_enabled=1" \
  "$BOX shell settings get global hdmi_control_enabled" "1"

echo ""
echo "======================================================================"
echo " Results: ${PASS} passed, ${FAIL} failed"
if [ "$FAIL" -eq 0 ]; then
  echo " 🎉 All checks passed!"
else
  echo " ⚠️  Some checks failed. See above for details."
fi
echo "======================================================================"
