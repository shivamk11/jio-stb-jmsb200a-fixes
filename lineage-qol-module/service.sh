#!/system/bin/sh
MODDIR=/data/adb/modules/jmsb200a-lineage-qol
while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
echo 0 > /cache/.jio_los_boot_count 2>/dev/null || true
echo 0 > /data/adb/.jio_los_boot_count 2>/dev/null || true
sleep 2

# 1. BLE remote reconnect fix (/data/vendor/bluetooth + disable bg Wi-Fi scan)
mkdir -p /data/vendor/bluetooth
chown bluetooth:bluetooth /data/vendor/bluetooth
chmod 0770 /data/vendor/bluetooth
restorecon -R /data/vendor/bluetooth 2>/dev/null || true
settings put global wifi_scan_always_enabled 0

# 2. HDMI-CEC single power button (only if unset so user toggles stick)
for key in hdmi_control_enabled hdmi_control_auto_device_off_enabled hdmi_control_auto_wakeup_enabled hdmi_control_volume_control_enabled; do
  CUR=$(settings get global "$key" 2>/dev/null | tr -d '\r')
  case "$CUR" in
    ""|null) settings put global "$key" 1 ;;
  esac
done

# 3. Device display name, Sleep (never deep-suspend when idle, match stock JioOS),
#    Screensaver (Backdrop), Voice/Assistant (Katniss) & network / ADB QoL
settings put global device_name "JMSB200A"
settings put secure sleep_timeout -1
settings put global adb_allowed_connection_time 0
settings put global captive_portal_mode 0
settings put global captive_portal_detection_enabled 0
settings put global network_avoid_bad_wifi 0
settings put global wifi_scan_throttle_enabled 0
settings put global google_cast_status 1

if pm path com.google.android.backdrop >/dev/null 2>&1; then
  settings put secure screensaver_components com.google.android.backdrop/com.google.android.backdrop.Backdrop
  settings put secure screensaver_enabled 1
fi

if pm path com.google.android.katniss >/dev/null 2>&1; then
  settings put secure voice_interaction_service com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
  settings put secure assistant com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
  if dumpsys package com.google.android.katniss 2>/dev/null | grep -q "com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService"; then
    settings put secure voice_recognition_service com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
  else
    settings put secure voice_recognition_service com.google.android.katniss/com.google.android.apps.gsa.binaries.tv.serviceapi.KatnissRecognitionService
  fi
  pm grant com.google.android.katniss android.permission.RECORD_AUDIO 2>/dev/null || true
fi

# 4. Animations & 2 GB RAM / zRAM / Freezer tuning
settings put global window_animation_scale 0.5
settings put global transition_animation_scale 0.5
settings put global animator_duration_scale 0.5
echo 0 > /proc/sys/vm/page-cluster
echo 60 > /proc/sys/vm/swappiness
echo 50 > /proc/sys/vm/vfs_cache_pressure
device_config put activity_manager max_cached_processes 12 2>/dev/null || true
device_config put activity_manager_native_boot use_freezer true 2>/dev/null || true

# 5. HDMI Dolby Digital+ / Atmos passthrough & clean single HDCP 2.2 start
#    (wrapper skips cold-boot start during bootanim; we start it once here,
#    with no phy reset or 10s delay).
settings put global encoded_surround_output 0
settings put global digital_audio_format 1
if [ "$(cat /sys/class/amhdmitx/amhdmitx0/hpd_state 2>/dev/null | tr -d '\r\n ')" = "1" ]; then
  WAIT_BA=0
  while [ "$(getprop init.svc.bootanim)" = "running" ] && [ "$WAIT_BA" -lt 15 ]; do
    sleep 1
    WAIT_BA=$((WAIT_BA + 1))
  done
  sleep 1
  if ! pgrep -x hdcp_tx22 >/dev/null 2>&1; then
    CUR_MODE=$(cat /sys/class/amhdmitx/amhdmitx0/hdcp_mode 2>/dev/null | tr -d '\r\n ')
    if [ "$CUR_MODE" != "22" ]; then
      echo 0 > /sys/class/amhdmitx/amhdmitx0/phy 2>/dev/null || true
      sleep 1
    fi
    printf '2' > /sys/class/amhdmitx/amhdmitx0/hdcp_mode 2>/dev/null || true
    sleep 0.5
    if [ "$CUR_MODE" != "22" ]; then
      echo 1 > /sys/class/amhdmitx/amhdmitx0/phy 2>/dev/null || true
      sleep 1
    fi
    start hdcp_tx22 >/dev/null 2>&1 || true
  fi
  CLASSPATH="$MODDIR/hdmi_plug.jar" /system/bin/app_process / HdmiPlug 1 >/dev/null 2>&1 || true
fi
cmd media_session volume --stream 3 --set 15 >/dev/null 2>&1 || true

# 5b. Prevent Netflix (-14) false-positive "not optimized" dialog on background startService
if pm path com.netflix.ninja >/dev/null 2>&1; then
  dumpsys deviceidle whitelist +com.netflix.ninja >/dev/null 2>&1 || true
fi

# 6. Start HPD + Wake HDCP watcher
if ! pgrep -f "$MODDIR/hdmi_watch.sh" >/dev/null 2>&1; then
  nohup sh "$MODDIR/hdmi_watch.sh" >/dev/null 2>&1 &
fi

# 7. PlayIntegrityFix: enforce flags & expiry-aware 24h auto-refresh (active if installed)
PIF_DIR="/data/adb/modules/playintegrityfix"
refresh_pif_if_stale() {
  [ -d "$PIF_DIR" ] && [ ! -f "$PIF_DIR/disable" ] || return 0
  if [ -f "$PIF_DIR/custom.pif.prop" ]; then
    sed -i 's/^spoofProvider=0/spoofProvider=1/; s/^spoofVendingFinger=0/spoofVendingFinger=1/' "$PIF_DIR/custom.pif.prop" 2>/dev/null || true
  fi
  [ -f "$PIF_DIR/autopif4.sh" ] || return 0
  NEED_REFRESH=0
  if [ ! -f "$PIF_DIR/custom.pif.prop" ]; then
    NEED_REFRESH=1
  else
    EXPIRY=$(sed -n 's/^# *Estimated Expiry: *\([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\).*/\1/p' "$PIF_DIR/custom.pif.prop" | head -n 1)
    TODAY=$(date +%Y-%m-%d 2>/dev/null)
    if [ -n "$EXPIRY" ] && [ -n "$TODAY" ]; then
      [ "$TODAY" \> "$EXPIRY" ] || [ "$TODAY" = "$EXPIRY" ] && NEED_REFRESH=1
    elif [ -n "$(find "$PIF_DIR/custom.pif.prop" -mtime +21 2>/dev/null)" ]; then
      NEED_REFRESH=1
    fi
  fi
  if [ "$NEED_REFRESH" = "1" ]; then
    TRIES=0
    while [ "$TRIES" -lt 12 ]; do
      ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1 && break
      sleep 5
      TRIES=$((TRIES + 1))
    done
    sh "$PIF_DIR/autopif4.sh" >/dev/null 2>&1 && \
      sed -i 's/^spoofProvider=0/spoofProvider=1/; s/^spoofVendingFinger=0/spoofVendingFinger=1/' "$PIF_DIR/custom.pif.prop" 2>/dev/null && \
      sh "$PIF_DIR/killpi.sh" >/dev/null 2>&1 || true
  fi
}
if [ -d "$PIF_DIR" ] && [ ! -f "$PIF_DIR/disable" ]; then
  (
    while true; do
      refresh_pif_if_stale
      sleep 86400
    done
  ) &
fi
