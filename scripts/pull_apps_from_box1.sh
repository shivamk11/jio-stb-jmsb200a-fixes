#!/bin/bash
# =============================================================================
# pull_apps_from_box1.sh — Pull APKs from a 25.1.9 reference box and install
#                          them on the target 24.1.39 box
# =============================================================================
# Usage: ./pull_apps_from_box1.sh
# Requires: Both boxes reachable over ADB, root on target box
# =============================================================================

set -euo pipefail

SOURCE_IP="192.168.4.37"
TARGET_IP="192.168.4.28"
PORT="5555"
SRC="adb -s ${SOURCE_IP}:${PORT}"
TGT="adb -s ${TARGET_IP}:${PORT}"
TMPDIR="/tmp/box1_apks_$(date +%s)"

mkdir -p "$TMPDIR"

echo "[*] Pulling APKs from ${SOURCE_IP} and installing to ${TARGET_IP}"
echo ""

# List of packages to pull and install
PACKAGES=(
  com.apple.atve.androidtv.appletv
  com.google.android.inputmethod.latin
  com.google.android.youtube.tv
  com.google.android.katniss
  dev.dedsec.micbridge
  io.github.sds100.keymapper
  io.github.wingedpanther.openshelf
  me.zhanghai.android.files
  org.jellyfin.androidtv
  org.localsend.localsend_app
  com.plexapp.android
  com.nuvio.tv
  com.mixplorer
  com.hamondev.shevery
  com.user.androidsettings
  com.user.jiosettings
  com.gathin.tvhome
)

for pkg in "${PACKAGES[@]}"; do
  echo "--- $pkg ---"
  PKG_DIR="${TMPDIR}/${pkg}"
  mkdir -p "$PKG_DIR"

  # Get all APK paths (may be split APKs)
  PATHS=$($SRC shell pm path "$pkg" 2>/dev/null | sed 's/^package://' | tr -d '\r' || true)

  if [ -z "$PATHS" ]; then
    echo "  [!] $pkg not found on source box — skipping"
    continue
  fi

  APKS=()
  for path in $PATHS; do
    fname=$(basename "$path")
    $SRC pull "$path" "${PKG_DIR}/${fname}"
    APKS+=("${PKG_DIR}/${fname}")
  done

  echo "  Pulled ${#APKS[@]} APK(s)"

  # Install to target
  if [ "${#APKS[@]}" -eq 1 ]; then
    $TGT install -r -d "${APKS[0]}" && echo "  [+] Installed" || echo "  [!] Install failed"
  else
    $TGT install-multiple -r -d "${APKS[@]}" && echo "  [+] Installed (split)" || echo "  [!] Install failed"
  fi
  echo ""
done

echo "[+] Done. APKs saved in: $TMPDIR"
